/** Contrat de contenu v1. Aucun composant ni appel réseau dans le moteur. */
export type Difficulty = 1 | 2 | 3 | 4

export interface Option {
  id: string
  text: string
}

export interface SingleChoiceQuestion {
  id: string
  type: 'single_choice'
  prompt: string
  options: Option[]
  answer: string
  explanation: string
  skills: string[]
}

export type Question = SingleChoiceQuestion

export interface Quiz {
  schemaVersion: 1
  id: string
  version: number
  title: string
  educationLevel: string
  subject: string
  chapter: string
  difficulty: Difficulty
  description?: string
  questions: Question[]
}

export type Answers = Readonly<Record<string, string>>

export interface QuestionResult {
  questionId: string
  selectedOptionId: string
  correctOptionId: string
  isCorrect: boolean
}

export interface QuizResult {
  quizId: string
  quizVersion: number
  score: number
  total: number
  percentage: number
  answers: QuestionResult[]
}
