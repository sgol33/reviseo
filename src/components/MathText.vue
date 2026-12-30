<script setup lang="ts">
import { computed } from 'vue'
import { renderMathText } from '../presentation/math.ts'

const props = defineProps<{ text: string }>()
const parts = computed(() => renderMathText(props.text))
</script>

<template>
  <span class="math-text"><template v-for="(part, index) in parts" :key="index"><span v-if="part.kind === 'math'" :class="part.display ? 'math-display' : 'math-inline'" v-html="part.html"></span><span v-else-if="part.kind === 'error'" class="math-error" title="Formule LaTeX non reconnue">{{ part.text }}</span><template v-else>{{ part.text }}</template></template></span>
</template>
