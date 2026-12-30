<script setup lang="ts">
import { computed } from 'vue'
import MathText from '../components/MathText.vue'
import type { QuizSummary } from '../engine/types.ts'
import { orderSubjectQuizzes } from '../engine/catalog-order.ts'

const props = defineProps<{ quizzes: QuizSummary[]; busy?: boolean }>()
const emit = defineEmits<{ start: [quiz: QuizSummary] }>()

const groups = computed(() => {
  const levels = new Map<string, Map<string, QuizSummary[]>>()
  for (const quiz of props.quizzes) {
    if (!levels.has(quiz.educationLevel)) levels.set(quiz.educationLevel, new Map())
    const subjects = levels.get(quiz.educationLevel)!
    if (!subjects.has(quiz.subject)) subjects.set(quiz.subject, [])
    subjects.get(quiz.subject)!.push(quiz)
  }
  return Array.from(levels, ([level, subjects]) => ({
    level,
    subjects: Array.from(subjects, ([subject, quizzes]) => ({ subject, quizzes: orderSubjectQuizzes(quizzes) })),
  }))
})
</script>

<template>
  <section class="page-intro">
    <h1 tabindex="-1">Mes révisions</h1>
    <p>Choisis un quiz et révise à ton rythme.</p>
  </section>
  <p v-if="!groups.length" class="empty-state">Aucun quiz disponible.</p>
  <section v-for="group in groups" :key="group.level" class="level-section">
    <h2>{{ group.level }}</h2>
    <section v-for="subject in group.subjects" :key="subject.subject" class="subject-section">
      <h3>{{ subject.subject }}</h3>
      <div class="quiz-grid">
        <article v-for="quiz in subject.quizzes" :key="quiz.id" class="quiz-card">
          <div class="quiz-meta">
            <span>{{ quiz.chapter }}</span>
            <span class="difficulty">Niveau {{ quiz.difficulty }} / 4</span>
          </div>
          <h4><MathText :text="quiz.title" /></h4>
          <p v-if="quiz.description"><MathText :text="quiz.description" /></p>
          <div class="quiz-card-footer">
            <span>{{ quiz.drawCount ?? quiz.questionCount }} questions<span v-if="quiz.drawCount"> parmi {{ quiz.questionCount }}</span></span>
            <button type="button" class="primary-button" :disabled="busy" @click="emit('start', quiz)">Commencer <span aria-hidden="true">→</span></button>
          </div>
        </article>
      </div>
    </section>
  </section>
</template>
