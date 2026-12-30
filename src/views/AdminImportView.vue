<script setup lang="ts">
import { ref, shallowRef } from 'vue'
import MathText from '../components/MathText.vue'
import { mathWarnings } from '../presentation/math.ts'
import { MAX_IMPORT_BYTES, parseQuizImport } from '../engine/import.ts'
import { answerText } from '../engine/quiz.ts'
import type { Quiz } from '../engine/types.ts'
import type { ImportResult } from '../services/admin.ts'

const props = defineProps<{ publish: (quiz: Quiz) => Promise<ImportResult> }>()
const emit = defineEmits<{ home: []; published: []; busy: [value: boolean] }>()
const text = ref('')
const preview = shallowRef<Quiz | null>(null)
const error = ref('')
const warnings = ref<string[]>([])
const success = ref<ImportResult | null>(null)
const busy = ref(false)
let fileGeneration = 0

function clearPreview() { preview.value = null; success.value = null; error.value = ''; warnings.value = [] }
function edit() { ++fileGeneration; clearPreview() }
async function readFile(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file || busy.value) return
  const stamp = ++fileGeneration
  text.value = ''
  clearPreview()
  if (file.size > MAX_IMPORT_BYTES) { error.value = 'Le fichier dépasse la limite de 1 Mio.'; return }
  try {
    const content = await file.text()
    if (stamp !== fileGeneration) return
    text.value = content
    validate()
  } catch { if (stamp === fileGeneration) error.value = 'Impossible de lire ce fichier.' }
}
function validate() {
  clearPreview()
  try { preview.value = parseQuizImport(text.value); warnings.value = mathWarnings(preview.value) }
  catch (cause) { error.value = cause instanceof Error ? cause.message : 'Le quiz est invalide.' }
}
async function submit() {
  if (!preview.value || busy.value || warnings.value.length) return
  const quiz = preview.value
  busy.value = true
  emit('busy', true)
  error.value = ''
  try {
    success.value = await props.publish(quiz)
    ++fileGeneration
    preview.value = null
    text.value = ''
    emit('published')
  } catch (cause) { error.value = cause instanceof Error ? cause.message : 'Impossible de publier le quiz.' }
  finally { busy.value = false; emit('busy', false) }
}
</script>

<template>
  <section class="admin-screen">
    <button class="text-button" :disabled="busy" @click="emit('home')">← Retour aux quiz</button>
    <div class="page-intro">
      <h1 tabindex="-1">Importer un quiz</h1>
      <p>Choisis un fichier JSON ou colle son contenu. Vérifie le quiz avant de le publier.</p>
    </div>
    <div v-if="success" class="success-state" role="status">
      <strong>Quiz publié !</strong>
      <p>{{ success.id }} · Version {{ success.version }} · {{ success.questionCount }} questions.</p>
      <button class="secondary-button" @click="emit('home')">Voir le catalogue</button>
    </div>
    <div class="admin-card">
      <label for="import-file">Fichier JSON (1 Mio maximum)</label>
      <input id="import-file" type="file" accept=".json,application/json" :disabled="busy" @change="readFile" />
      <label for="import-content">Ou coller le JSON</label>
      <textarea id="import-content" v-model="text" :disabled="busy" rows="8" spellcheck="false" autocomplete="off" placeholder="{ &quot;schemaVersion&quot;: 1, … }" @input="edit"></textarea>
      <button class="secondary-button" :disabled="busy || !text.trim()" @click="validate">Vérifier le quiz</button>
    </div>
    <p v-if="error" class="inline-error submission-error" role="alert">{{ error }}</p>
    <template v-if="preview">
      <div v-if="warnings.length" class="inline-error submission-error" role="alert">
        <strong>Formules LaTeX à corriger avant publication :</strong>
        <ul><li v-for="warning in warnings" :key="warning">{{ warning }}</li></ul>
      </div>
      <div class="admin-card">
        <p class="correct" role="status">Format valide · {{ preview.questions.length }} questions</p>
        <h2><MathText :text="preview.title" /></h2>
        <p class="muted">{{ preview.educationLevel }} · {{ preview.subject }} · {{ preview.chapter }}</p>
        <p class="muted">{{ preview.id }} · Version {{ preview.version }} · Niveau {{ preview.difficulty }} / 4</p>
        <p v-if="preview.drawCount" class="muted">Tirage : {{ preview.drawCount }} questions parmi {{ preview.questions.length }}.</p>
        <p v-if="preview.description"><MathText :text="preview.description" /></p>
      </div>
      <div class="admin-preview">
        <h2>Aperçu des questions et corrigés</h2>
        <details v-for="(q, index) in preview.questions" :key="q.id" class="correction-card" :open="index === 0">
          <summary>{{ index + 1 }}. <MathText :text="q.prompt" /></summary>
          <ul v-if="q.type === 'single_choice' || q.type === 'multiple_choice'" class="preview-options"><li v-for="option in q.options" :key="option.id" :class="{correct: Array.isArray(q.answer) ? q.answer.includes(option.id) : option.id === q.answer}">
            <MathText :text="option.text" /><strong v-if="Array.isArray(q.answer) ? q.answer.includes(option.id) : option.id === q.answer"> — Bonne réponse</strong>
          </li></ul>
          <p v-else class="correct"><strong>Réponse correcte :</strong> <MathText :text="answerText(q,q.answer)" /></p>
          <p v-if="q.type === 'numeric'" class="muted">Tolérance absolue : ±{{ String(q.tolerance ?? 0).replace('.',',') }}</p>
          <p class="explanation"><MathText :text="q.explanation" /></p>
          <p class="muted">Compétences : {{ q.skills.join(', ') }}</p>
        </details>
      </div>
      <div class="admin-card">
        <p class="muted">La publication rend le quiz accessible aux comptes connectés. Pour corriger un quiz existant, utilise son même identifiant et la version suivante ; l’ancienne version et ses résultats sont conservés.</p>
        <button class="primary-button" :disabled="busy || warnings.length > 0" @click="submit">{{ busy ? 'Publication…' : 'Publier le quiz' }}</button>
      </div>
    </template>
  </section>
</template>
