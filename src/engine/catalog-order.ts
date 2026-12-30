import type { QuizSummary } from './types.ts'

/** Dans un chapitre, un titre de la forme « Titre – Niveau n » désigne
 * une variante de difficulté du même titre de base.
 * On ne modifie ni les métadonnées ni les identifiants des quiz. */
export function quizFamily(quiz: QuizSummary): string {
  const title = quiz.title.normalize('NFC').trim()
  const suffix = /\s+[-–—]\s+niveau\s+([1-4])$/iu.exec(title)
  const base = suffix && Number(suffix[1]) === quiz.difficulty
    ? title.slice(0, suffix.index).trim() : title
  return base.replace(/\s+/gu, ' ').toLocaleLowerCase('fr')
}

/** Appelée pour une seule matière d'un niveau scolaire. Conserve l'ordre
 * de première apparition des chapitres et séries (fourni par le catalogue),
 * puis affiche ensemble toutes les difficultés d'une série. */
export function orderSubjectQuizzes(quizzes: readonly QuizSummary[]): QuizSummary[] {
  const chapters = new Map<string, Map<string, QuizSummary[]>>()
  for (const quiz of quizzes) {
    if (!chapters.has(quiz.chapter)) chapters.set(quiz.chapter, new Map())
    const families = chapters.get(quiz.chapter)!
    const family = quizFamily(quiz)
    if (!families.has(family)) families.set(family, [])
    families.get(family)!.push(quiz)
  }
  return [...chapters.values()].flatMap(families =>
    [...families.values()].flatMap(series =>
      series.sort((a, b) => a.difficulty - b.difficulty ||
        a.title.localeCompare(b.title, 'fr') || a.id.localeCompare(b.id, 'fr'))))
}
