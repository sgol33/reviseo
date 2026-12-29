import { validateQuiz } from '../engine/validation.ts'
import type { Quiz } from '../engine/types.ts'

// Adaptateur local : sera remplacé par un chargement depuis Supabase.
export function loadDemoQuizzes(): Quiz[] {
  const sources = import.meta.glob<unknown>(
    '../../content/examples/*.json', { eager: true, import: 'default' },
  )
  const quizzes = Object.values(sources).map(validateQuiz)
  const ids = new Set<string>()
  for (const quiz of quizzes) {
    if (ids.has(quiz.id)) throw new Error(`Identifiant de quiz en double : ${quiz.id}.`)
    ids.add(quiz.id)
  }
  return quizzes.sort((left, right) =>
    left.subject.localeCompare(right.subject, 'fr') ||
    left.difficulty - right.difficulty ||
    left.title.localeCompare(right.title, 'fr'),
  )
}
