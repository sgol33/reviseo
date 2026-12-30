<script setup lang="ts">
import { computed, nextTick, ref } from 'vue'
import MathText from '../components/MathText.vue'
import type { Answer, Answers, PublicQuiz } from '../engine/types.ts'
import { answeredCount, validAnswer } from '../engine/quiz.ts'
import QuestionInput from '../components/questions/QuestionInput.vue'
import QuizProgress from '../components/QuizProgress.vue'

const props = defineProps<{ quiz: PublicQuiz; submitting: boolean; submitError: string }>()
const emit = defineEmits<{ finish: [answers: Answers]; quit: [] }>()

const index = ref(0)
const submissionAttempted = ref(false)
const answers = ref<Record<string, Answer>>({})
const questionCard = ref<HTMLElement | null>(null)
const question = computed(() => props.quiz.questions[index.value]!)
const count = computed(() => answeredCount(props.quiz, answers.value))
const selected = computed(() =>
  Object.hasOwn(answers.value, question.value.id) ? answers.value[question.value.id] : undefined,
)
const selectedValid = computed(() => validAnswer(question.value,selected.value))
const isLast = computed(() => index.value === props.quiz.questions.length - 1)

function select(option: Answer) {
  answers.value = { ...answers.value, [question.value.id]: option }
}

async function goTo(next: number) {
  index.value = next
  await nextTick()
  questionCard.value?.querySelector<HTMLElement>('legend')?.focus()
}

function next() {
  if (!selectedValid.value || props.submitting) return
  if (isLast.value) {
    if (count.value === props.quiz.questions.length) {
      submissionAttempted.value = true
      const payload = {...answers.value}
      for (const q of props.quiz.questions) {
        if (q.type === 'numeric' && typeof payload[q.id] === 'string') payload[q.id] = (payload[q.id] as string).trim()
      }
      emit('finish', payload)
    }
  } else {
    void goTo(index.value + 1)
  }
}

function quit() {
  if (!count.value || window.confirm('Quitter ce quiz ? Les réponses de cette tentative seront perdues.')) {
    emit('quit')
  }
}
</script>

<template>
  <section class="quiz-screen">
    <button class="text-button" type="button" :disabled="submitting" @click="quit">← Quitter le quiz</button>
    <div class="quiz-heading">
      <p class="muted">{{ quiz.educationLevel }} · {{ quiz.subject }} · Niveau {{ quiz.difficulty }}</p>
      <h1 tabindex="-1"><MathText :text="quiz.title" /></h1>
    </div>
    <QuizProgress :current="index + 1" :total="quiz.questions.length" :answered="count" />
    <div ref="questionCard" class="question-card">
      <QuestionInput :key="question.id" :question="question" :selected="selected" :disabled="submissionAttempted" @select="select" />
    </div>
    <p v-if="submitError" class="inline-error submission-error" role="alert">{{ submitError }}</p>
    <div class="quiz-navigation">
      <button class="secondary-button" type="button" :disabled="index === 0 || submissionAttempted" @click="goTo(index - 1)">Précédente</button>
      <button class="primary-button" type="button" :disabled="submitting || !selectedValid || (isLast && count < quiz.questions.length)" @click="next">
        {{ submitting ? 'Enregistrement…' : (submissionAttempted ? 'Réessayer' : (isLast ? 'Voir ma correction' : 'Suivante')) }} <span aria-hidden="true">→</span>
      </button>
    </div>
  </section>
</template>
