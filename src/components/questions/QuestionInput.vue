<script setup lang="ts">
import { computed } from 'vue'
import MathText from '../MathText.vue'
import type { Answer, PublicQuestion } from '../../engine/types.ts'
import { validNumericInput } from '../../engine/numeric.ts'

const props = defineProps<{ question: PublicQuestion; selected?: Answer; disabled?: boolean }>()
const emit = defineEmits<{ select: [answer: Answer] }>()
const multiple = computed(() => Array.isArray(props.selected) ? props.selected : [])
function toggle(id: string) {
  const q = props.question
  if (q.type !== 'multiple_choice') return
  const ids = new Set(multiple.value)
  if (ids.has(id)) ids.delete(id); else ids.add(id)
  emit('select',q.options.filter(o => ids.has(o.id)).map(o=>o.id))
}
const invalidNumber = computed(() => props.question.type === 'numeric' && typeof props.selected === 'string' &&
  props.selected.trim().length > 0 && !validNumericInput(props.selected))
</script>

<template>
  <fieldset class="question-options" :disabled="disabled">
    <legend tabindex="-1"><MathText :text="question.prompt" /></legend>
    <template v-if="question.type === 'single_choice' || question.type === 'multiple_choice'">
      <p class="question-instruction">{{ question.type === 'multiple_choice' ? 'Coche toutes les bonnes réponses.' : 'Choisis une seule réponse.' }}</p>
      <label v-for="option in question.options" :key="option.id" class="option"
        :class="{ 'option-selected': question.type === 'multiple_choice' ? multiple.includes(option.id) : selected === option.id }">
        <input v-if="question.type === 'multiple_choice'" type="checkbox" :value="option.id" :checked="multiple.includes(option.id)" @change="toggle(option.id)" />
        <input v-else type="radio" :name="question.id" :value="option.id" :checked="selected === option.id" @change="emit('select',option.id)" />
        <MathText :text="option.text" />
      </label>
    </template>
    <template v-else-if="question.type === 'true_false'">
      <p class="question-instruction">Cette affirmation est-elle vraie ou fausse ?</p>
      <label v-for="choice in [true,false]" :key="String(choice)" class="option" :class="{'option-selected': selected === choice}">
        <input type="radio" :name="question.id" :checked="selected === choice" @change="emit('select',choice)" />
        <span>{{ choice ? 'Vrai' : 'Faux' }}</span>
      </label>
    </template>
    <template v-else>
      <p class="question-instruction" id="number-instruction">Saisis un nombre, avec une virgule ou un point si nécessaire. La notation scientifique (1e-3) est acceptée.</p>
      <label for="numeric-answer" class="numeric-label">Ta réponse</label>
      <div class="numeric-input-row">
        <input id="numeric-answer" type="text" inputmode="text" maxlength="64" autocomplete="off" spellcheck="false"
          :value="typeof selected === 'string' ? selected : ''" aria-describedby="number-instruction" :aria-invalid="invalidNumber"
          @input="emit('select',($event.target as HTMLInputElement).value)" />
        <span v-if="question.unit" class="numeric-unit">{{ question.unit }}</span>
      </div>
      <p v-if="invalidNumber" class="inline-error" role="status">Entre un nombre valide, sans unité dans le champ.</p>
    </template>
  </fieldset>
</template>
