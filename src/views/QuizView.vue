<script setup lang="ts">
import { computed, nextTick, ref } from 'vue'
import type { Quiz, QuizResult } from '../engine/types.ts'
import { answeredCount, scoreQuiz } from '../engine/quiz.ts'
import SingleChoice from '../components/questions/SingleChoice.vue'
import QuizProgress from '../components/QuizProgress.vue'

const props = defineProps<{ quiz: Quiz }>()
const emit = defineEmits<{ finish: [result: QuizResult]; quit: [] }>()

const index = ref(0)
const answers = ref<Record<string, string>>({})
const questionCard = ref<HTMLElement | null>(null)
const question = computed(() => props.quiz.questions[index.value]!)
const count = computed(() => answeredCount(props.quiz, answers.value))
const selected = computed(() =>
  Object.hasOwn(answers.value, question.value.id) ? answers.value[question.value.id] : undefined,
)
const isLast = computed(() => index.value === props.quiz.questions.length - 1)

function select(option: string) {
  answers.value = { ...answers.value, [question.value.id]: option }
}

async function goTo(next: number) {
  index.value = next
  await nextTick()
  questionCard.value?.querySelector<HTMLElement>('legend')?.focus()
}

function next() {
  if (!selected.value) return
  if (isLast.value) {
    if (count.value === props.quiz.questions.length) emit('finish', scoreQuiz(props.quiz, answers.value))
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
    <button class="text-button" type="button" @click="quit">← Quitter le quiz</button>
    <div class="quiz-heading">
      <p class="muted">{{ quiz.educationLevel }} · {{ quiz.subject }} · Niveau {{ quiz.difficulty }}</p>
      <h1 tabindex="-1">{{ quiz.title }}</h1>
    </div>
    <QuizProgress :current="index + 1" :total="quiz.questions.length" :answered="count" />
    <div ref="questionCard" class="question-card">
      <SingleChoice :key="question.id" :question="question" :selected="selected" @select="select" />
    </div>
    <div class="quiz-navigation">
      <button class="secondary-button" type="button" :disabled="index === 0" @click="goTo(index - 1)">Précédente</button>
      <button class="primary-button" type="button" :disabled="!selected || (isLast && count < quiz.questions.length)" @click="next">
        {{ isLast ? 'Voir ma correction' : 'Suivante' }} <span aria-hidden="true">→</span>
      </button>
    </div>
  </section>
</template>
