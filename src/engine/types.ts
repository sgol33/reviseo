/** Le modèle public ne contient ni corrigé, ni tolérance numérique. */
export type Difficulty = 1 | 2 | 3 | 4
export interface Option { id: string; text: string }
interface QuestionBase { id: string; prompt: string; skills: string[] }
export interface PublicSingleChoice extends QuestionBase { type: 'single_choice'; options: Option[] }
export interface PublicMultipleChoice extends QuestionBase { type: 'multiple_choice'; options: Option[] }
export interface PublicTrueFalse extends QuestionBase { type: 'true_false' }
export interface PublicNumeric extends QuestionBase { type: 'numeric'; unit?: string }
export type PublicQuestion = PublicSingleChoice | PublicMultipleChoice | PublicTrueFalse | PublicNumeric
interface Correction { explanation: string }
export interface SingleChoiceQuestion extends PublicSingleChoice, Correction { answer: string }
export interface MultipleChoiceQuestion extends PublicMultipleChoice, Correction { answer: string[] }
export interface TrueFalseQuestion extends PublicTrueFalse, Correction { answer: boolean }
export interface NumericQuestion extends PublicNumeric, Correction { answer: number; tolerance?: number }
export type Question = SingleChoiceQuestion | MultipleChoiceQuestion | TrueFalseQuestion | NumericQuestion

export interface QuizMetadata {
  schemaVersion: 1 | 2
  id: string
  version: number
  title: string
  educationLevel: string
  subject: string
  chapter: string
  difficulty: Difficulty
  /** Banque facultative : nombre de questions réellement posées. */
  drawCount?: number
  description?: string
}
export interface QuizSummary extends QuizMetadata { questionCount: number }
export interface PublicQuiz extends QuizMetadata { questions: PublicQuestion[] }
/** Quiz complet uniquement en mode démo ou dans l'import administrateur. */
export interface Quiz extends QuizMetadata { questions: Question[] }

/** Le nombre saisi reste une chaîne décimale, sans arrondi avant sa correction. */
export type Answer = string | string[] | boolean
export type CorrectAnswer = Answer | number
export type Answers = Readonly<Record<string, Answer>>

export interface QuestionResult {
  questionId: string
  selectedAnswer: Answer
  correctAnswer: CorrectAnswer
  /** Compatibilité du résultat QCM v1. */
  selectedOptionId?: string
  correctOptionId?: string
  tolerance?: number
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
