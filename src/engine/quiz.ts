import type { Answer, Answers, CorrectAnswer, PublicQuestion, PublicQuiz, Question, Quiz, QuizResult } from './types.ts'
import { numericMatches, validNumericInput, validNumericValue } from './numeric.ts'

export function validAnswer(question: PublicQuestion, answer: unknown): answer is Answer {
  switch (question.type) {
    case 'single_choice': return typeof answer === 'string' && question.options.some(o => o.id === answer)
    case 'multiple_choice': return Array.isArray(answer) && answer.length > 0 && answer.length <= question.options.length &&
      new Set(answer).size === answer.length && answer.every(id => typeof id === 'string' && question.options.some(o => o.id === id))
    case 'true_false': return typeof answer === 'boolean'
    case 'numeric': return validNumericInput(answer)
  }
}

/** Invariants entre champs, en complément du JSON Schema. */
export function assertQuizConsistency(quiz: Quiz): void {
  if (quiz.questions.length === 0) throw new Error('Un quiz doit contenir au moins une question.')
  if (quiz.drawCount !== undefined && (quiz.schemaVersion !== 2 || !Number.isInteger(quiz.drawCount) || quiz.drawCount < 1 || quiz.drawCount >= quiz.questions.length)) {
    throw new Error('Le tirage nécessite le format 2 et un nombre de questions strictement inférieur à la taille de la banque.')
  }
  const questionIds = new Set<string>()
  for (const q of quiz.questions) {
    const id = q.id
    if (questionIds.has(q.id)) throw new Error(`Question en double : ${q.id}.`)
    questionIds.add(q.id)
    if (quiz.schemaVersion === 1 && q.type !== 'single_choice') throw new Error('Les nouveaux types nécessitent schemaVersion : 2.')
    if (q.type === 'single_choice' || q.type === 'multiple_choice') {
      if (new Set(q.options.map(o => o.id)).size !== q.options.length) throw new Error(`Propositions en double : ${q.id}.`)
      if (!validAnswer(q,q.answer)) throw new Error(`Réponse correcte inconnue ou incohérente : ${id}.`)
    } else if (q.type === 'numeric') {
      if (!validNumericValue(q.answer) || !validNumericValue(q.tolerance ?? 0) || (q.tolerance ?? 0) < 0) {
        throw new Error(`Valeur numérique ou tolérance invalide : ${q.id}.`)
      }
    } else if (!validAnswer(q,q.answer)) throw new Error(`Réponse correcte invalide : ${id}.`)
  }
}

export function answeredCount(quiz: PublicQuiz, answers: Answers): number {
  return quiz.questions.filter(q => Object.hasOwn(answers,q.id) && validAnswer(q,answers[q.id])).length
}

function isCorrect(q: Question, selected: Answer): boolean {
  switch (q.type) {
    case 'multiple_choice': return Array.isArray(selected) && selected.length === q.answer.length && selected.every(id => q.answer.includes(id))
    case 'numeric': return typeof selected === 'string' && numericMatches(selected,q.answer,q.tolerance)
    default: return selected === q.answer
  }
}

/** Correction locale des exemples publics. En production, PostgreSQL est la référence. */
export function scoreQuiz(quiz: Quiz, answers: Answers): QuizResult {
  assertQuizConsistency(quiz)
  const ids = new Set(quiz.questions.map(q=>q.id))
  for (const id of Object.keys(answers)) if (!ids.has(id)) throw new Error(`Question inconnue : ${id}.`)
  const results = quiz.questions.map(q => {
    const selected = answers[q.id]
    if (!Object.hasOwn(answers,q.id) || !validAnswer(q,selected)) throw new Error(`Réponse manquante ou invalide : ${q.id}.`)
    return {
      questionId:q.id, selectedAnswer:selected, correctAnswer:q.answer, isCorrect:isCorrect(q,selected), explanation:q.explanation,
      ...(q.type === 'single_choice' ? {selectedOptionId:selected as string,correctOptionId:q.answer} : {}),
      ...(q.type === 'numeric' ? {tolerance:q.tolerance ?? 0} : {}),
    }
  })
  const score = results.filter(r => r.isCorrect).length
  return {quizId:quiz.id,quizVersion:quiz.version,score,total:results.length,percentage:Math.round(100*score/results.length),answers:results}
}

export function answerText(q: PublicQuestion, value: CorrectAnswer): string {
  switch (q.type) {
    case 'single_choice': return q.options.find(o => o.id === value)?.text ?? '—'
    case 'multiple_choice': return Array.isArray(value) ? q.options.filter(o => value.includes(o.id)).map(o=>o.text).join(' ; ') : '—'
    case 'true_false': return value === true ? 'Vrai' : value === false ? 'Faux' : '—'
    case 'numeric': return `${String(value).replace('.',',')}${q.unit ? ' '+q.unit : ''}`
  }
}
