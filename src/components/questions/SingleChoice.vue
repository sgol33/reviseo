<script setup lang="ts">
import type { SingleChoiceQuestion } from '../../engine/types.ts'

defineProps<{ question: SingleChoiceQuestion; selected?: string }>()
const emit = defineEmits<{ select: [optionId: string] }>()
</script>

<template>
  <fieldset class="question-options">
    <legend tabindex="-1">{{ question.prompt }}</legend>
    <p class="question-instruction">Choisis une seule réponse.</p>
    <label
      v-for="option in question.options"
      :key="option.id"
      class="option"
      :class="{ 'option-selected': selected === option.id }"
    >
      <input
        type="radio"
        :name="question.id"
        :value="option.id"
        :checked="selected === option.id"
        @change="emit('select', option.id)"
      />
      <span>{{ option.text }}</span>
    </label>
  </fieldset>
</template>
