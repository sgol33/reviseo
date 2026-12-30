import type { Answers, AttemptSummary, PublicQuiz, QuizResult, QuizSummary } from '../engine/types.ts'

/** Les écrans ne connaissent ni l'origine du catalogue ni les bonnes réponses. */
export interface QuizRepository {
  list(): Promise<QuizSummary[]>
  get(id: string, version: number, attemptId: string, drawCount?: number): Promise<PublicQuiz>
  submit(attemptId: string, quiz: PublicQuiz, answers: Answers): Promise<QuizResult>
  history(userId: string): Promise<AttemptSummary[]>
}
