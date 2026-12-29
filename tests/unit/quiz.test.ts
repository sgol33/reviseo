import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, readdirSync } from 'node:fs'
import { assertQuizConsistency, answeredCount, scoreQuiz } from '../../src/engine/quiz.ts'
import type { Quiz } from '../../src/engine/types.ts'

const directory = new URL('../../content/examples/', import.meta.url)
const quizzes = readdirSync(directory).filter(name => name.endsWith('.json')).map(name =>
  JSON.parse(readFileSync(new URL(name, directory), 'utf8')) as Quiz,
)
const quiz = quizzes[0]!
const complete = (quiz: Quiz) => Object.fromEntries(quiz.questions.map(q => [q.id, q.answer]))

test('le catalogue contient des exemples cohérents et distincts', () => {
  assert.ok(quizzes.length >= 1)
  assert.equal(new Set(quizzes.map(item => item.id)).size, quizzes.length)
  for (const item of quizzes) assert.doesNotThrow(() => assertQuizConsistency(item))
})

test('toutes les bonnes réponses donnent un score de 100 %', () => {
  for (const item of quizzes) {
    const result = scoreQuiz(item, complete(item))
    assert.equal(result.score, item.questions.length)
    assert.equal(result.percentage, 100)
    assert.equal(result.quizVersion, item.version)
    assert.ok(result.answers.every(answer => answer.isCorrect))
  }
})

test('les réponses toutes fausses donnent un score nul', () => {
  const wrong = Object.fromEntries(quiz.questions.map(q => [q.id, q.options.find(o => o.id !== q.answer)!.id]))
  const result = scoreQuiz(quiz, wrong)
  assert.equal(result.score, 0)
  assert.equal(result.percentage, 0)
  assert.ok(result.answers.every(answer => !answer.isCorrect))
})

test('une seule erreur est localisée et la note est calculée correctement', () => {
  const answers = complete(quiz)
  const question = quiz.questions[0]!
  answers[question.id] = question.options.find(o => o.id !== question.answer)!.id
  const result = scoreQuiz(quiz, answers)
  assert.equal(result.score, quiz.questions.length - 1)
  assert.equal(result.percentage, Math.round(100 * (quiz.questions.length - 1) / quiz.questions.length))
  assert.equal(result.answers[0]?.questionId, question.id)
  assert.equal(result.answers[0]?.correctOptionId, question.answer)
  assert.equal(result.answers[0]?.isCorrect, false)
})

test('une tentative incomplète est refusée', () => {
  assert.throws(() => scoreQuiz(quiz, {}), /manquante/)
})

test('une proposition inexistante est refusée', () => {
  const answers = complete(quiz)
  answers[quiz.questions[0]!.id] = 'inconnue'
  assert.throws(() => scoreQuiz(quiz, answers), /invalide/)
})

test('une question inconnue dans une tentative est refusée', () => {
  assert.throws(() => scoreQuiz(quiz, { ...complete(quiz), intrus: 'a' }), /inconnue/)
})

test('le compteur ne compte que les réponses valides à des questions existantes', () => {
  const q = quiz.questions[0]!
  assert.equal(answeredCount(quiz, {}), 0)
  assert.equal(answeredCount(quiz, { [q.id]: q.answer, intrus: 'a' }), 1)
  assert.equal(answeredCount(quiz, { [q.id]: 'introuvable' }), 0)
})

test('les identifiants de question dupliqués sont refusés', () => {
  const item = structuredClone(quiz)
  item.questions.push(item.questions[0]!)
  assert.throws(() => assertQuizConsistency(item), /Question en double/)
})

test('les identifiants de proposition dupliqués sont refusés', () => {
  const item = structuredClone(quiz)
  const q = item.questions[0]!
  q.options.push(q.options[0]!)
  assert.throws(() => assertQuizConsistency(item), /Propositions en double/)
})

test('la réponse correcte doit être une proposition existante', () => {
  const item = structuredClone(quiz)
  item.questions[0]!.answer = 'introuvable'
  assert.throws(() => assertQuizConsistency(item), /Réponse correcte inconnue/)
})

test('un quiz vide est refusé', () => {
  assert.throws(() => assertQuizConsistency({ ...quiz, questions: [] }), /au moins une question/)
})
