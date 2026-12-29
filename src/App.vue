<script setup lang="ts">
import { ref, nextTick } from 'vue'
import CatalogView from './views/CatalogView.vue'
import QuizView from './views/QuizView.vue'
import ResultsView from './views/ResultsView.vue'
import PwaInstall from './components/PwaInstall.vue'
import { loadDemoQuizzes } from './services/catalog.ts'
import type { Quiz, QuizResult } from './engine/types.ts'

type Screen = 'catalog' | 'quiz' | 'results'
const screen = ref<Screen>('catalog')
const quizzes = ref<Quiz[]>([])
const error = ref('')
const selectedQuiz = ref<Quiz | null>(null)
const result = ref<QuizResult | null>(null)
const attempt = ref(0)

try {
  quizzes.value = loadDemoQuizzes()
} catch (cause) {
  console.error(cause)
  error.value = 'Impossible de charger le catalogue de démonstration. Vérifie les fichiers JSON.'
}

async function navigate(next: Screen) {
  screen.value = next
  await nextTick()
  window.scrollTo(0, 0)
  document.querySelector<HTMLElement>('main h1')?.focus()
}

function start(quiz: Quiz) {
  selectedQuiz.value = quiz
  result.value = null
  attempt.value++
  void navigate('quiz')
}

function finish(value: QuizResult) {
  result.value = value
  void navigate('results')
}

function retry() {
  if (selectedQuiz.value) start(selectedQuiz.value)
}

function home() {
  selectedQuiz.value = null
  result.value = null
  void navigate('catalog')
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
      <div v-if="error" role="alert" class="error-state">{{ error }}</div>
      <CatalogView v-else-if="screen === 'catalog'" :quizzes="quizzes" @start="start" />
      <QuizView v-else-if="screen === 'quiz' && selectedQuiz" :key="attempt" :quiz="selectedQuiz" @finish="finish" @quit="home" />
      <ResultsView v-else-if="screen === 'results' && selectedQuiz && result" :quiz="selectedQuiz" :result="result" @retry="retry" @home="home" />
    </main>
    <footer class="site-footer">Version de démonstration — aucun compte ni résultat enregistré.</footer>
  </div>
</template>
