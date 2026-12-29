import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { publicQuiz, summarize } from '../../src/services/demo.ts'
import { scoreQuiz } from '../../src/engine/quiz.ts'
import type { Quiz } from '../../src/engine/types.ts'

const quiz = JSON.parse(readFileSync(new URL('../../content/examples/seconde-ses-production-01.json', import.meta.url), 'utf8')) as Quiz

test('le modèle public utilisé dans QuizView ne contient ni réponse ni explication', () => {
  const view = publicQuiz(quiz)
  assert.equal(view.questions.length, quiz.questions.length)
  for (const question of view.questions) {
    assert.equal(Object.hasOwn(question, 'answer'), false)
    assert.equal(Object.hasOwn(question, 'explanation'), false)
  }
  assert.ok(quiz.questions.every(question => Boolean(question.answer)))
})

test('le catalogue contient un compteur, pas le contenu du quiz', () => {
  const summary = summarize(quiz)
  assert.equal(summary.questionCount, quiz.questions.length)
  assert.equal(Object.hasOwn(summary, 'questions'), false)
})

test('la correction est portée par le résultat de la tentative', () => {
  const answers = Object.fromEntries(quiz.questions.map(question => [question.id, question.answer]))
  const result = scoreQuiz(quiz, answers)
  assert.equal(result.answers[0]?.explanation, quiz.questions[0]?.explanation)
  assert.equal(result.score, quiz.questions.length)
})
