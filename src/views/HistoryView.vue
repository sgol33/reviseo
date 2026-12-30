<script setup lang="ts">
import MathText from '../components/MathText.vue'
import type { AttemptSummary } from '../engine/types.ts'

defineProps<{ attempts: AttemptSummary[]; loading: boolean; error: string }>()
const emit = defineEmits<{ home: []; refresh: [] }>()
const formatDate = (value: string) => new Date(value).toLocaleString('fr-FR', {
  dateStyle: 'medium', timeStyle: 'short',
})
</script>
<template>
  <section class="history-screen">
    <button class="text-button" type="button" @click="emit('home')">← Retour aux quiz</button>
    <h1 tabindex="-1">Mes résultats</h1>
    <p v-if="loading" class="muted" role="status">Chargement…</p>
    <div v-else-if="error" class="error-state" role="alert">
      <p>{{ error }}</p>
      <button type="button" class="secondary-button" @click="emit('refresh')">Réessayer</button>
    </div>
    <p v-else-if="!attempts.length" class="empty-state">Tu n’as pas encore terminé de quiz.</p>
    <div v-else class="history-list">
      <article v-for="attempt in attempts" :key="attempt.id" class="history-item">
        <div>
          <h2><MathText :text="attempt.title" /></h2>
          <p class="muted">{{ formatDate(attempt.completedAt) }} · Version {{ attempt.quizVersion }}</p>
        </div>
        <strong class="history-score">{{ attempt.score }} / {{ attempt.total }}</strong>
      </article>
    </div>
  </section>
</template>
