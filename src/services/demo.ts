import { loadDemoQuizzes } from './catalog.ts'
import { scoreQuiz } from '../engine/quiz.ts'
import { drawQuestions } from '../engine/draw.ts'
import type { PublicQuiz, Quiz, QuizSummary } from '../engine/types.ts'
import type { QuizRepository } from './repository.ts'

/** Même modèle de lecture que Supabase ; jamais de corrigé dans QuizView. */
export function publicQuiz(quiz: Quiz): PublicQuiz {
  const { questions, ...metadata } = quiz
  return {
    ...metadata,
    questions: questions.map(question => {
      if (question.type === 'numeric') {
        const { answer: _answer, explanation: _explanation, tolerance: _tolerance, ...publicPart } = question
        return publicPart
      }
      const { answer: _answer, explanation: _explanation, ...publicPart } = question
      return publicPart
    }),
  }
}

export function summarize(quiz: Quiz): QuizSummary {
  const { questions, ...metadata } = quiz
  return { ...metadata, questionCount: questions.length }
}

export function createDemoRepository(): QuizRepository {
  // Les quiz d'exemple sont publics et intentionnellement fournis en mode démo.
  const quizzes = loadDemoQuizzes()
  function getQuiz(id: string, version: number): Quiz {
    const quiz = quizzes.find(item => item.id === id && item.version === version)
    if (!quiz) throw new Error('Ce quiz de démonstration est indisponible.')
    return quiz
  }
  let current: {attemptId:string;quiz:Quiz} | undefined
  return {
    async list() { return quizzes.map(summarize) },
    async get(id, version, attemptId) {
      const full = getQuiz(id, version)
      const {drawCount,...metadata} = full
      const quiz = drawCount === undefined ? full : {...metadata,questions:drawQuestions(full.questions,drawCount)}
      current = {attemptId,quiz}
      return {...publicQuiz(quiz),...(drawCount === undefined ? {} : {drawCount})}
    },
    async submit(attemptId, quiz, answers) {
      if (!current || current.attemptId !== attemptId || current.quiz.id !== quiz.id || current.quiz.version !== quiz.version) {
        throw new Error('Ce tirage de démonstration n’est plus disponible.')
      }
      return scoreQuiz(current.quiz, answers)
    },
    async history() { return [] },
  }
}
