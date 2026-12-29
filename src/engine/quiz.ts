import type { Answers, PublicQuiz, Quiz, QuizResult } from './types.ts'

/** Invariants entre champs, en complément de la validation JSON Schema. */
export function assertQuizConsistency(quiz: Quiz): void {
  if (quiz.questions.length === 0) {
    throw new Error('Un quiz doit contenir au moins une question.')
  }
  const questionIds = new Set<string>()
  for (const question of quiz.questions) {
    if (questionIds.has(question.id)) {
      throw new Error(`Question en double : ${question.id}.`)
    }
    questionIds.add(question.id)
    const optionIds = new Set(question.options.map(option => option.id))
    if (optionIds.size !== question.options.length) {
      throw new Error(`Propositions en double : ${question.id}.`)
    }
    if (!optionIds.has(question.answer)) {
      throw new Error(`Réponse correcte inconnue : ${question.id}.`)
    }
  }
}

export function answeredCount(quiz: PublicQuiz, answers: Answers): number {
  return quiz.questions.filter(question =>
    Object.hasOwn(answers, question.id) &&
    question.options.some(option => option.id === answers[question.id]),
  ).length
}

/**
 * Correction du prototype local uniquement : les exemples publics ont des
 * corrigés visibles dans leurs sources. En production, la même règle de
 * notation sera implémentée côté Supabase, jamais sur des réponses secrètes
 * téléchargées par l'élève.
 */
export function scoreQuiz(quiz: Quiz, answers: Answers): QuizResult {
  assertQuizConsistency(quiz)
  const questionIds = new Set(quiz.questions.map(question => question.id))
  for (const questionId of Object.keys(answers)) {
    if (!questionIds.has(questionId)) {
      throw new Error(`Question inconnue : ${questionId}.`)
    }
  }
  const results = quiz.questions.map(question => {
    const selected = answers[question.id]
    if (!Object.hasOwn(answers, question.id) ||
        !question.options.some(option => option.id === selected)) {
      throw new Error(`Réponse manquante ou invalide : ${question.id}.`)
    }
    return {
      questionId: question.id,
      selectedOptionId: selected,
      correctOptionId: question.answer,
      isCorrect: selected === question.answer,
      explanation: question.explanation,
    }
  })
  const score = results.filter(result => result.isCorrect).length
  return {
    quizId: quiz.id,
    quizVersion: quiz.version,
    score,
    total: results.length,
    percentage: Math.round(score / results.length * 100),
    answers: results,
  }
}
