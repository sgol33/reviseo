<script setup lang="ts">
import { computed } from 'vue'
import MathText from '../components/MathText.vue'
import { answerText } from '../engine/quiz.ts'
import type { PublicQuiz, QuizResult } from '../engine/types.ts'

const props = defineProps<{ quiz: PublicQuiz; result: QuizResult }>()
const emit = defineEmits<{ retry: []; home: [] }>()

const corrections = computed(() => props.quiz.questions.map(question => {
  const assessment = props.result.answers.find(answer => answer.questionId === question.id)!
  return {
    question, assessment,
    selected: answerText(question, assessment.selectedAnswer),
    correct: answerText(question, assessment.correctAnswer),
  }
}))
</script>

<template>
  <section class="results-screen">
    <div class="result-summary">
      <p class="muted"><MathText :text="quiz.title" /></p>
      <h1 tabindex="-1">Quiz terminé !</h1>
      <div class="score" aria-label="Score">
        {{ result.score }}<span> / {{ result.total }}</span>
      </div>
      <p class="result-message">
        {{ result.score === result.total ? 'Toutes les réponses sont correctes.' : `${result.percentage} % de réussite. Relis les corrections ci-dessous.` }}
      </p>
      <div class="result-actions">
        <button class="primary-button" type="button" @click="emit('retry')">Recommencer</button>
        <button class="secondary-button" type="button" @click="emit('home')">Tous les quiz</button>
      </div>
    </div>
    <section class="corrections">
      <h2>Correction détaillée</h2>
      <article v-for="(item, position) in corrections" :key="item.question.id" class="correction-card">
        <div class="correction-status" :class="item.assessment.isCorrect ? 'correct' : 'incorrect'">
          <span aria-hidden="true">{{ item.assessment.isCorrect ? '✓' : '×' }}</span>
          {{ item.assessment.isCorrect ? 'Bonne réponse' : 'À revoir' }}
        </div>
        <h3>{{ position + 1 }}. <MathText :text="item.question.prompt" /></h3>
        <p><strong>Ta réponse :</strong> <MathText :text="item.selected" /></p>
        <p v-if="!item.assessment.isCorrect"><strong>Réponse correcte :</strong> <MathText :text="item.correct" /></p>
        <p v-if="item.question.type === 'numeric' && item.assessment.tolerance" class="muted">Tolérance absolue : ±{{ String(item.assessment.tolerance).replace('.',',') }}{{ item.question.unit ? ' ' + item.question.unit : '' }}</p>
        <p class="explanation"><MathText :text="item.assessment.explanation" /></p>
      </article>
    </section>
  </section>
</template>
