<script setup lang="ts">
defineProps<{ current: number; total: number; answered: number }>()
</script>

<template>
  <div class="quiz-progress">
    <div class="progress-label" aria-live="polite">
      <strong>Question {{ current }} sur {{ total }}</strong>
      <span>{{ answered }} / {{ total }} répondues</span>
    </div>
    <progress :value="answered" :max="total" :aria-label="`${answered} questions répondues sur ${total}`" />
  </div>
</template>
