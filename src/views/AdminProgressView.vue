<script setup lang="ts">
import { computed, onMounted, onBeforeUnmount, ref, shallowRef } from 'vue'
import MathText from '../components/MathText.vue'
import { answerText } from '../engine/quiz.ts'
import { orderSkills, previousDeltas, skillStatus, successRate } from '../engine/progress.ts'
import type { StudentSummary,StudentProgress,StudentAttempt,StudentAttemptDetail } from '../engine/progress.ts'

const props = defineProps<{
  loadStudents: () => Promise<StudentSummary[]>
  loadProgress: (id: string) => Promise<StudentProgress>
  loadAttempt: (studentId: string, attemptId: string) => Promise<StudentAttemptDetail>
}>()
const emit = defineEmits<{ home: [] }>()

const students = shallowRef<StudentSummary[]>([])
const studentId = ref('')
const progression = shallowRef<StudentProgress | null>(null)
const chapterFilter = ref('')
const selectedAttempt = shallowRef<StudentAttempt | null>(null)
const detail = shallowRef<StudentAttemptDetail | null>(null)
const allAnswers = ref(false)

const listBusy = ref(false), progressBusy = ref(false), detailBusy = ref(false)
const listError = ref(''), progressError = ref(''), detailError = ref('')
let listRevision = 0, progressRevision = 0, detailRevision = 0
const message = (error: unknown, fallback: string) => error instanceof Error ? error.message : fallback

function clearDetail() {
  ++detailRevision
  selectedAttempt.value = detail.value = null
  detailBusy.value = false
  detailError.value = ''
  allAnswers.value = false
}
function clearProgress() {
  ++progressRevision
  progression.value = null
  progressBusy.value = false
  progressError.value = ''
  chapterFilter.value = ''
  clearDetail()
}

async function refreshStudents() {
  const stamp = ++listRevision
  const retained = studentId.value
  clearProgress()
  listBusy.value = true
  listError.value = ''
  students.value = []
  studentId.value = ''
  try {
    const list = await props.loadStudents()
    if (stamp !== listRevision) return
    students.value = list
    studentId.value = list.some(s=>s.userId===retained) ? retained : list.length === 1 ? list[0]!.userId : ''
    if (studentId.value) void refreshProgress()
  } catch (error) {
    if (stamp === listRevision) listError.value = message(error,'Liste des élèves indisponible.')
  } finally { if (stamp === listRevision) listBusy.value = false }
}
async function refreshProgress() {
  clearProgress()
  const id = studentId.value
  if (!id) return
  const stamp = progressRevision
  progressBusy.value = true
  try {
    const value = await props.loadProgress(id)
    if (stamp === progressRevision && id === studentId.value) progression.value = value
  } catch(error) {
    if (stamp === progressRevision) progressError.value = message(error,'Progression indisponible.')
  } finally { if (stamp === progressRevision) progressBusy.value = false }
}
function selectStudent(event: Event) {
  studentId.value = (event.target as HTMLSelectElement).value
  void refreshProgress()
}
function selectChapter(id: string) {
  chapterFilter.value = id
  clearDetail()
}
async function showAttempt(attempt: StudentAttempt) {
  if (selectedAttempt.value?.id === attempt.id && !detailError.value) { clearDetail(); return }
  clearDetail()
  const id = studentId.value
  const stamp = detailRevision
  selectedAttempt.value = attempt
  detailBusy.value = true
  try {
    const value = await props.loadAttempt(id,attempt.id)
    if (stamp === detailRevision && id === studentId.value) detail.value = value
  } catch(error) {
    if (stamp === detailRevision) detailError.value = message(error,'Détail indisponible.')
  } finally { if (stamp === detailRevision) detailBusy.value = false }
}
onMounted(refreshStudents)
onBeforeUnmount(() => { ++listRevision; clearProgress(); students.value = []; studentId.value = '' })

const pupilName = computed(()=>students.value.find(s=>s.userId===studentId.value)?.displayName ?? '')
function studentLabel(s: StudentSummary) {
  return students.value.filter(other=>other.displayName === s.displayName).length > 1
    ? s.displayName + ' · ' + s.userId.slice(0,8) : s.displayName
}
const attempts = computed(()=> (progression.value?.attempts ?? []).filter(a=>!chapterFilter.value || a.chapterId===chapterFilter.value))
const deltas = computed(()=>previousDeltas(progression.value?.attempts ?? []))
const skills = computed(()=>orderSkills((progression.value?.skills ?? []).filter(s=>!chapterFilter.value || s.chapterId===chapterFilter.value)))
function chapterName(chapterId: string) {
  const c = progression.value?.chapters.find(c=>c.chapterId===chapterId)
  return c ? c.subject + ' · ' + c.chapter : ''
}
const labels = {reinforce:'À retravailler',steady:'Bonne réussite',insufficient:'À confirmer'}
const formatDate = (value: string) => new Date(value).toLocaleString('fr-FR',{dateStyle:'medium',timeStyle:'short'})
const percent = (correct: number,total: number) => total ? successRate(correct,total)+' %' : '—'
const detailItems = computed(()=>{
  const d = detail.value
  if (!d) return []
  return d.questions.flatMap((q,index)=>{
    const a=d.result.answers.find(a=>a.questionId===q.id)
    if (!a || (!allAnswers.value && a.isCorrect)) return []
    return [{q,a,index,selected:answerText(q,a.selectedAnswer),correct:answerText(q,a.correctAnswer)}]
  })
})
</script>

<template>
  <section class="progress-screen">
    <button class="text-button" type="button" @click="emit('home')">← Retour aux quiz</button>
    <div class="page-intro">
      <h1 tabindex="-1">Suivi des élèves</h1>
      <p>Consulte les résultats enregistrés d’un compte élève.</p>
    </div>

    <div class="progress-panel student-picker">
      <label for="student-select">Élève</label>
      <div class="progress-picker-row">
        <select id="student-select" :value="studentId" :disabled="listBusy || !students.length" @change="selectStudent">
          <option value="">{{ listBusy ? 'Chargement…' : 'Choisir un élève' }}</option>
          <option v-for="s in students" :key="s.userId" :value="s.userId">{{ studentLabel(s) }}</option>
        </select>
        <button class="secondary-button" type="button" :disabled="listBusy" @click="refreshStudents">Actualiser</button>
      </div>
      <p v-if="listError" class="inline-error" role="alert">{{ listError }}</p>
      <p v-else-if="!listBusy && !students.length" class="muted">Aucun compte élève disponible.</p>
    </div>

    <p v-if="progressBusy" class="empty-state" role="status">Chargement de la progression…</p>
    <div v-else-if="progressError" class="error-state" role="alert">
      <p>{{ progressError }}</p><button class="secondary-button" @click="refreshProgress">Réessayer</button>
    </div>
    <template v-else-if="progression">
      <h2 class="progress-pupil">{{ pupilName }}</h2>
      <div class="progress-metrics">
        <div class="progress-metric"><strong>{{ progression.attemptCount }}</strong><span>tentatives terminées</span></div>
        <div class="progress-metric"><strong>{{ progression.quizCount }}</strong><span>quiz différents</span></div>
        <div class="progress-metric"><strong>{{ percent(progression.correct, progression.total) }}</strong><span>de bonnes réponses</span></div>
      </div>
      <p v-if="!progression.attemptCount" class="empty-state">Cet élève n’a pas encore terminé de quiz. Les résultats apparaîtront ici après correction.</p>
      <template v-else>
        <p class="muted">{{ progression.correct }} réponses correctes sur {{ progression.total }} au total, toutes tentatives confondues.</p>
        <section class="progress-panel">
          <h2>Progression par chapitre</h2>
          <div class="progress-chapter-list">
            <button v-for="c in progression.chapters" :key="c.chapterId" type="button" class="progress-chapter"
              :class="{'chapter-active':chapterFilter === c.chapterId}" :aria-pressed="chapterFilter === c.chapterId"
              @click="selectChapter(chapterFilter===c.chapterId?'':c.chapterId)">
              <div class="progress-chapter-head">
                <div><strong>{{ c.chapter }}</strong><span class="muted">{{ c.educationLevel }} · {{ c.subject }}</span></div>
                <strong class="progress-rate">{{ percent(c.correct,c.total) }}</strong>
              </div>
              <progress :value="c.correct" :max="c.total" :aria-label="'Réussite : '+c.chapter"></progress>
              <span class="muted">{{ c.attemptCount }} tentative{{ c.attemptCount>1?'s':'' }} · {{ c.correct }}/{{ c.total }} réponses justes</span>
            </button>
          </div>
        </section>

        <div class="progress-filter progress-panel">
          <label for="chapter-filter">Filtrer les compétences et l’historique</label>
          <select id="chapter-filter" :value="chapterFilter" @change="selectChapter(($event.target as HTMLSelectElement).value)">
            <option value="">Tous les chapitres</option>
            <option v-for="c in progression.chapters" :key="c.chapterId" :value="c.chapterId">{{ c.subject }} · {{ c.chapter }}</option>
          </select>
        </div>

        <section class="progress-panel">
          <h2>Compétences</h2>
          <p class="muted">Réussite observée sur toutes les tentatives : à retravailler sous 80 %, bonne réussite à partir de 80 %. Moins de trois réponses : à confirmer.</p>
          <p v-if="!skills.length" class="muted">Aucune compétence enregistrée pour ce chapitre.</p>
          <ul v-else class="progress-skill-list">
            <li v-for="s in skills" :key="s.chapterId+'|'+s.skill" class="progress-skill">
              <div><strong>{{ s.skill.replace(/[-_]/g,' ') }}</strong><span v-if="!chapterFilter" class="muted">{{ chapterName(s.chapterId) }}</span></div>
              <div class="skill-right"><span class="skill-status" :class="'skill-'+skillStatus(s)">{{ labels[skillStatus(s)] }}</span>
                <span>{{ s.correct }}/{{ s.total }} · {{ percent(s.correct,s.total) }}</span>
              </div>
            </li>
          </ul>
        </section>

        <section class="progress-panel">
          <h2>Historique des tentatives</h2>
          <p class="muted">Les plus récentes en premier. L’écart compare deux tentatives successives du même quiz et de la même version.</p>
          <p v-if="progression.attemptCount > progression.attempts.length" class="muted">Seules les 100 tentatives les plus récentes sont affichées ; les statistiques incluent tout l’historique.</p>
          <p v-if="!attempts.length" class="muted">Aucune tentative récente dans ce chapitre.</p>
          <div v-for="a in attempts" :key="a.id" class="progress-attempt">
            <div class="progress-attempt-head">
              <div>
                <h3><MathText :text="a.title" /></h3>
                <p class="muted">{{ a.subject }} · {{ a.chapter }}</p>
                <p class="muted">{{ formatDate(a.completedAt) }} · Version {{ a.quizVersion }}</p>
              </div>
              <div class="attempt-score">
                <strong>{{ a.score }} / {{ a.total }}</strong>
                <span v-if="deltas.has(a.id)" :class="(deltas.get(a.id)??0)>0?'correct':(deltas.get(a.id)??0)<0?'incorrect':'muted'">
                  {{ (deltas.get(a.id)??0)>0?'+':'' }}{{ deltas.get(a.id) }} pts
                </span>
              </div>
            </div>
            <button class="secondary-button detail-button" type="button" :aria-expanded="selectedAttempt?.id===a.id" @click="showAttempt(a)">
              {{ selectedAttempt?.id===a.id && !detailError ? 'Fermer le détail' : detailError && selectedAttempt?.id===a.id ? 'Réessayer' : 'Voir les erreurs' }}
            </button>
            <div v-if="selectedAttempt?.id===a.id" class="progress-detail">
              <p v-if="detailBusy" role="status" class="muted">Chargement des réponses…</p>
              <p v-else-if="detailError" role="alert" class="inline-error">{{ detailError }}</p>
              <template v-else-if="detail">
                <p><strong>{{ detail.result.total-detail.result.score }} erreur{{ detail.result.total-detail.result.score>1?'s':'' }}</strong></p>
                <label class="show-all-label"><input type="checkbox" v-model="allAnswers" /> Afficher aussi les bonnes réponses</label>
                <p v-if="!detailItems.length" class="muted">Aucune erreur pour cette tentative.</p>
                <article v-for="item in detailItems" :key="item.q.id" class="correction-card">
                  <div class="correction-status" :class="item.a.isCorrect?'correct':'incorrect'">{{ item.a.isCorrect?'Bonne réponse':'À revoir' }}</div>
                  <h3>{{ item.index+1 }}. <MathText :text="item.q.prompt" /></h3>
                  <p><strong>Réponse donnée :</strong> <MathText :text="item.selected" /></p>
                  <p v-if="!item.a.isCorrect"><strong>Réponse attendue :</strong> <MathText :text="item.correct" /></p>
                  <p v-if="item.q.type==='numeric' && item.a.tolerance" class="muted">Tolérance absolue : ±{{ String(item.a.tolerance).replace('.',',') }}{{ item.q.unit?' '+item.q.unit:'' }}</p>
                  <p class="explanation"><MathText :text="item.a.explanation" /></p>
                  <p class="muted">Compétences : {{ item.q.skills.map(s=>s.replace(/[-_]/g,' ')).join(', ') }}</p>
                </article>
              </template>
            </div>
          </div>
        </section>
      </template>
    </template>
  </section>
</template>
