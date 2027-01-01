<script setup lang="ts">
import { ref, nextTick, onMounted, onBeforeUnmount, computed } from 'vue'
import CatalogView from './views/CatalogView.vue'
import QuizView from './views/QuizView.vue'
import ResultsView from './views/ResultsView.vue'
import LoginView from './views/LoginView.vue'
import HistoryView from './views/HistoryView.vue'
import FlashcardsView from './views/FlashcardsView.vue'
import { cloudFlashRepository } from './services/flashcards.ts'
import { demoFlashRepository } from './services/flash-demo.ts'
import AdminImportView from './views/AdminImportView.vue'
import AdminProgressView from './views/AdminProgressView.vue'
import { listStudents, getStudentProgress, getStudentAttempt } from './services/progress.ts'
import { publishQuiz } from './services/admin.ts'
import PwaInstall from './components/PwaInstall.vue'
import { createDemoRepository } from './services/demo.ts'
import { createCloudRepository } from './services/cloud.ts'
import { supabase, getProfile } from './services/supabase.ts'
import type { QuizRepository } from './services/repository.ts'
import type { Answers, AttemptSummary, Profile, PublicQuiz, QuizResult, QuizSummary, Quiz } from './engine/types.ts'

type Screen = 'catalog' | 'quiz' | 'results' | 'history' | 'admin' | 'progress' | 'flashcards'
type Phase = 'demo' | 'checking' | 'signed_out' | 'signed_in' | 'profile_error'
const connected = Boolean(supabase)
const phase = ref<Phase>(connected ? 'checking' : 'demo')
const screen = ref<Screen>('catalog')
const quizzes = ref<QuizSummary[]>([])
const selectedQuiz = ref<PublicQuiz | null>(null)
const selectedSummary = ref<QuizSummary | null>(null)
const result = ref<QuizResult | null>(null)
const profile = ref<Profile | null>(null)
const flashBusy = ref(false)
const flashRepository = computed(() => supabase && profile.value ? cloudFlashRepository(supabase,profile.value.userId) : demoFlashRepository)
const attempts = ref<AttemptSummary[]>([])
const attempt = ref(0)
let attemptId = ''
let activeUser: string | null | undefined
let generation = 0
let unsubscribe: (() => void) | undefined
let repository: QuizRepository | null = null

const catalogLoading = ref(false)
const starting = ref(false)
const submitting = ref(false)
const loginBusy = ref(false)
const historyLoading = ref(false)
const adminBusy = ref(false)
const catalogError = ref('')
const actionError = ref('')
const submitError = ref('')
const authError = ref('')
const historyError = ref('')

try {
  repository = supabase ? createCloudRepository(supabase) : createDemoRepository()
} catch {
  catalogError.value = 'Impossible de charger le catalogue de démonstration.'
}

const roleLabel = computed(() => profile.value?.role === 'admin'
  ? 'Administrateur' : profile.value?.role === 'teacher' ? 'Enseignant' : 'Élève')
const message = (error: unknown, fallback: string) => error instanceof Error ? error.message : fallback

async function navigate(next: Screen) {
  screen.value = next
  await nextTick()
  window.scrollTo(0, 0)
  document.querySelector<HTMLElement>('main h1')?.focus()
}

function clearAccountData() {
  // Aucune donnée de l'utilisateur précédent ne reste dans l'interface.
  quizzes.value = []
  selectedQuiz.value = null
  selectedSummary.value = null
  result.value = null
  profile.value = null
  attempts.value = []
  screen.value = 'catalog'
  flashBusy.value = false
  attemptId = ''
  catalogLoading.value = starting.value = submitting.value = historyLoading.value = adminBusy.value = false
  catalogError.value = actionError.value = submitError.value = historyError.value = ''
}

async function loadCatalog() {
  if (!repository || catalogLoading.value) return
  const stamp = generation
  catalogLoading.value = true
  catalogError.value = ''
  actionError.value = ''
  try {
    const list = await repository.list()
    if (stamp === generation) quizzes.value = list
  } catch (error) {
    if (stamp === generation) catalogError.value = message(error, 'Impossible de charger les quiz.')
  } finally { if (stamp === generation) catalogLoading.value = false }
}

async function loadAccount(userId: string, stamp: number) {
  try {
    const nextProfile = await getProfile(userId)
    if (stamp !== generation) return
    profile.value = nextProfile
    phase.value = 'signed_in'
    authError.value = ''
    await loadCatalog()
  } catch (error) {
    if (stamp !== generation) return
    authError.value = message(error, 'Impossible de charger le profil.')
    phase.value = 'profile_error'
  }
}

function handleIdentity(userId: string | null) {
  if (activeUser === userId) return
  activeUser = userId
  const stamp = ++generation
  clearAccountData()
  authError.value = ''
  if (!userId) {
    phase.value = 'signed_out'
    return
  }
  phase.value = 'checking'
  // Le callback d'authentification doit rester synchrone. La requête de
  // profil est exécutée hors du callback Supabase.
  window.setTimeout(() => {
    if (stamp === generation) void loadAccount(userId, stamp)
  }, 0)
}

onMounted(() => {
  if (supabase) {
    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
      handleIdentity(session?.user.id ?? null)
    })
    unsubscribe = () => subscription.unsubscribe()
  } else void loadCatalog()
})
onBeforeUnmount(() => { ++generation; unsubscribe?.() })

async function login(email: string, password: string) {
  if (!supabase || loginBusy.value) return
  loginBusy.value = true
  authError.value = ''
  try {
    const { error } = await supabase.auth.signInWithPassword({ email, password })
    if (error) authError.value = 'Connexion impossible. Vérifie ton adresse e-mail et ton mot de passe.'
  } catch {
    authError.value = 'Connexion impossible. Vérifie ta connexion Internet.'
  } finally { loginBusy.value = false }
}

async function logout() {
  if (!supabase || submitting.value || adminBusy.value || flashBusy.value) return
  if (screen.value === 'quiz' && !window.confirm('Se déconnecter ? La tentative en cours sera perdue.')) return
  actionError.value = ''
  try {
    const { error } = await supabase.auth.signOut({ scope: 'local' })
    if (error) throw error
  } catch { actionError.value = 'Impossible de se déconnecter. Réessaie.' }
}

function retryProfile() {
  if (!activeUser) return
  phase.value = 'checking'
  void loadAccount(activeUser, generation)
}

async function start(summary: QuizSummary) {
  if (!repository || starting.value || submitting.value) return
  const stamp = generation
  starting.value = true
  actionError.value = ''
  try {
    const nextAttemptId = crypto.randomUUID()
    const quiz = await repository.get(summary.id, summary.version, nextAttemptId, summary.drawCount)
    if (stamp !== generation) return
    selectedQuiz.value = quiz
    selectedSummary.value = summary
    result.value = null
    submitError.value = ''
    attemptId = nextAttemptId
    attempt.value++
    await navigate('quiz')
  } catch (error) {
    if (stamp === generation) actionError.value = message(error, 'Impossible de démarrer le quiz.')
  } finally { if (stamp === generation) starting.value = false }
}

async function finish(answers: Answers) {
  if (!repository || !selectedQuiz.value || submitting.value) return
  const stamp = generation
  submitting.value = true
  submitError.value = ''
  try {
    const value = await repository.submit(attemptId, selectedQuiz.value, answers)
    if (stamp !== generation) return
    result.value = value
    await navigate('results')
  } catch (error) {
    if (stamp === generation) submitError.value = message(error, 'Impossible de corriger le quiz.')
  } finally { if (stamp === generation) submitting.value = false }
}

function retry() {
  if (selectedSummary.value) void start(selectedSummary.value)
}

function home() {
  selectedQuiz.value = null
  selectedSummary.value = null
  result.value = null
  submitError.value = actionError.value = ''
  void navigate('catalog')
}

async function loadHistory() {
  if (!repository || !activeUser || historyLoading.value) return
  const stamp = generation
  historyLoading.value = true
  historyError.value = ''
  try {
    const records = await repository.history(activeUser)
    if (stamp === generation) attempts.value = records
  } catch (error) {
    if (stamp === generation) historyError.value = message(error, 'Historique indisponible.')
  } finally { if (stamp === generation) historyLoading.value = false }
}

async function showHistory() {
  if (screen.value === 'quiz' || submitting.value || starting.value || adminBusy.value || flashBusy.value) return
  actionError.value = ''
  await navigate('history')
  void loadHistory()
}
async function showAdmin() {
  if (profile.value?.role !== 'admin' || starting.value || submitting.value || adminBusy.value || screen.value === 'quiz' || flashBusy.value) return
  actionError.value = ''
  await navigate('admin')
}
async function showProgress() {
  if (profile.value?.role !== 'admin' || starting.value || submitting.value || adminBusy.value || screen.value === 'quiz' || flashBusy.value) return
  actionError.value = ''
  await navigate('progress')
}
function progressClient() {
  if (!supabase || profile.value?.role !== 'admin') throw new Error('Droits administrateur requis.')
  return supabase
}
async function loadStudents() { return listStudents(progressClient()) }
async function loadStudentProgress(id: string) { return getStudentProgress(progressClient(),id) }
async function loadStudentAttempt(studentId: string,attemptId: string) { return getStudentAttempt(progressClient(),studentId,attemptId) }
async function importQuiz(quiz: Quiz) {
  if (!supabase || profile.value?.role !== 'admin') throw new Error('Droits administrateur requis.')
  return publishQuiz(supabase, quiz)
}
</script>

<template>
  <div class="app">
    <header class="site-header">
      <div class="header-inner">
        <div class="brand">
          <span class="brand-mark" aria-hidden="true">R</span>
          <span>Réviséo</span>
        </div>
        <div class="header-actions"><span class="header-context">Révisions scolaires</span><PwaInstall /></div>
      </div>
    </header>
    <main class="main-content">
      <div v-if="phase === 'checking'" class="empty-state" role="status">Chargement de ton espace…</div>
      <LoginView v-else-if="phase === 'signed_out'" :busy="loginBusy" :error="authError" @login="login" />
      <div v-else-if="phase === 'profile_error'" class="error-state" role="alert">
        <p>{{ authError }}</p>
        <p v-if="actionError">{{ actionError }}</p>
        <div class="account-actions"><button class="secondary-button" @click="retryProfile">Réessayer</button><button class="text-button" @click="logout">Se déconnecter</button></div>
      </div>
      <template v-else>
        <div v-if="profile" class="account-bar">
          <div class="account-name"><strong>{{ profile.displayName }}</strong><span class="muted">{{ roleLabel }}</span></div>
          <div class="account-actions">
            <button type="button" class="secondary-button account-button" :disabled="screen === 'quiz' || starting || submitting || adminBusy || flashBusy" @click="showHistory">Mes résultats</button>
            <button v-if="profile.role === 'admin'" type="button" class="secondary-button account-button" :disabled="screen === 'quiz' || starting || submitting || adminBusy || flashBusy" @click="showProgress">Suivi des élèves</button>
            <button v-if="profile.role === 'admin'" type="button" class="secondary-button account-button" :disabled="screen === 'quiz' || starting || submitting || adminBusy || flashBusy" @click="showAdmin">Importer un quiz</button>
            <button type="button" class="text-button account-button" :disabled="submitting || adminBusy || flashBusy" @click="logout">Déconnexion</button>
          </div>
        </div>
        <p v-if="actionError" class="inline-error submission-error" role="alert">{{ actionError }}</p>
        <template v-if="screen === 'catalog'">
          <button class="flash-launch" @click="navigate('flashcards')"><span><strong>Flashcards</strong><small>Vocabulaire, traduction et phrases à trous</small></span><span aria-hidden="true">→</span></button>
          <p v-if="catalogLoading" role="status" class="empty-state">Chargement des quiz…</p>
          <div v-else-if="catalogError" class="error-state" role="alert">
            <p>{{ catalogError }}</p>
            <button v-if="repository" type="button" class="secondary-button" @click="loadCatalog">Réessayer</button>
          </div>
          <template v-else>
            <div v-if="connected" class="refresh-row"><button type="button" class="text-button" :disabled="starting" @click="loadCatalog">Actualiser le catalogue</button></div>
            <CatalogView :quizzes="quizzes" :busy="starting" @start="start" />
          </template>
        </template>
        <FlashcardsView v-else-if="screen === 'flashcards'" :key="profile?.userId ?? 'demo'" :repository="flashRepository" :admin="profile?.role === 'admin'" :demo="!connected" @busy="flashBusy = $event" @home="home" />
        <QuizView v-else-if="screen === 'quiz' && selectedQuiz" :key="attempt" :quiz="selectedQuiz"
          :submitting="submitting" :submit-error="submitError" @finish="finish" @quit="home" />
        <ResultsView v-else-if="screen === 'results' && selectedQuiz && result" :quiz="selectedQuiz" :result="result"
          @retry="retry" @home="home" />
        <AdminImportView v-else-if="screen === 'admin' && profile?.role === 'admin'" :publish="importQuiz"
          @home="home" @published="loadCatalog" @busy="adminBusy = $event" />
        <AdminProgressView v-else-if="screen === 'progress' && profile?.role === 'admin'" :key="profile.userId"
          :load-students="loadStudents" :load-progress="loadStudentProgress" :load-attempt="loadStudentAttempt" @home="home" />
        <HistoryView v-else-if="screen === 'history'" :attempts="attempts" :loading="historyLoading" :error="historyError"
          @home="home" @refresh="loadHistory" />
      </template>
    </main>
    <footer class="site-footer">{{ connected ? 'Réviséo — Révisions scolaires' : 'Version de démonstration — aucun compte ni résultat enregistré.' }}</footer>
  </div>
</template>
