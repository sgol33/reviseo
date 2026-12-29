/** Contrat local et contrat public : les corrigés ne font pas partie du quiz
 * reçu par un élève connecté. */
export type Difficulty = 1 | 2 | 3 | 4

export interface Option { id: string; text: string }
export interface PublicQuestion {
  id: string
  type: 'single_choice'
  prompt: string
  options: Option[]
  skills: string[]
}
export interface SingleChoiceQuestion extends PublicQuestion {
  answer: string
  explanation: string
}
export type Question = SingleChoiceQuestion

export interface QuizMetadata {
  schemaVersion: 1
  id: string
  version: number
  title: string
  educationLevel: string
  subject: string
  chapter: string
  difficulty: Difficulty
  description?: string
}
export interface QuizSummary extends QuizMetadata { questionCount: number }
export interface PublicQuiz extends QuizMetadata { questions: PublicQuestion[] }
/** Un quiz complet avec ses corrigés n'existe dans le navigateur qu'en démo ou dans l'import administrateur. */
export interface Quiz extends QuizMetadata { questions: Question[] }

export type Answers = Readonly<Record<string, string>>

export interface QuestionResult {
  questionId: string
  selectedOptionId: string
  correctOptionId: string
  isCorrect: boolean
  explanation: string
}
export interface QuizResult {
  attemptId?: string
  quizId: string
  quizVersion: number
  score: number
  total: number
  percentage: number
  answers: QuestionResult[]
}
export interface AttemptSummary {
  id: string
  quizId: string
  quizVersion: number
  title: string
  score: number
  total: number
  completedAt: string
}
export interface Profile {
  userId: string
  role: 'student' | 'teacher' | 'admin'
  displayName: string
}
