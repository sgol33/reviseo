import type { AttemptSummary, PublicQuestion, QuizResult } from './types.ts'

export interface StudentSummary { userId: string; displayName: string }
export interface ChapterInfo { chapterId: string; educationLevel: string; subject: string; chapter: string }
export interface Counts { correct: number; total: number }
export interface ChapterProgress extends ChapterInfo, Counts { attemptCount: number; quizCount: number }
export interface SkillProgress extends Counts { chapterId: string; skill: string }
export interface StudentAttempt extends AttemptSummary, ChapterInfo {}
export interface StudentProgress extends Counts {
  studentId: string
  attemptCount: number
  quizCount: number
  chapters: ChapterProgress[]
  skills: SkillProgress[]
  attempts: StudentAttempt[]
}
export interface StudentAttemptDetail {
  studentId: string
  result: QuizResult
  questions: PublicQuestion[]
}

export function successRate(correct: number, total: number): number | null {
  return total > 0 ? Math.round(100 * correct / total) : null
}

/** Un indicateur d'entraînement, pas une certification de maîtrise. */
export function skillStatus(skill: Counts): 'reinforce' | 'steady' | 'insufficient' {
  if (skill.total < 3) return 'insufficient'
  return skill.correct / skill.total >= .8 ? 'steady' : 'reinforce'
}

export function orderSkills(skills: readonly SkillProgress[]): SkillProgress[] {
  const priority = {reinforce: 0, insufficient: 1, steady: 2}
  return [...skills].sort((a,b) => priority[skillStatus(a)] - priority[skillStatus(b)] ||
    a.correct / a.total - b.correct / b.total || b.total - a.total ||
    a.skill.localeCompare(b.skill,'fr'))
}

/** Compare uniquement les tentatives d'un même quiz et d'une même version.
 * Les données sont fournies par le serveur de la plus récente à la plus ancienne. */
export function previousDeltas(attempts: readonly StudentAttempt[]): Map<string, number> {
  const previous = new Map<string, StudentAttempt>()
  const deltas = new Map<string, number>()
  for (const attempt of [...attempts].reverse()) {
    const key = JSON.stringify([attempt.quizId, attempt.quizVersion])
    const older = previous.get(key)
    if (older && attempt.total > 0 && older.total > 0) {
      deltas.set(attempt.id, Math.round(100 * (attempt.score/attempt.total - older.score/older.total)))
    }
    previous.set(key, attempt)
  }
  return deltas
}
