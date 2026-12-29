import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, readdirSync } from 'node:fs'
import { validateQuiz } from '../../src/engine/validation.ts'

const directory = new URL('../../content/examples/', import.meta.url)
const examples = readdirSync(directory).filter(name => name.endsWith('.json')).map(name =>
  JSON.parse(readFileSync(new URL(name, directory), 'utf8')),
)
const example = examples[0]

test('tous les quiz de démonstration respectent le schéma et les invariants', () => {
  for (const entry of examples) assert.deepEqual(validateQuiz(entry), entry)
})

test('un format JSON inconnu est refusé', () => {
  assert.throws(() => validateQuiz({ ...example, schemaVersion: 2 }), /Format de quiz non valide/)
})

test('une difficulté hors limites est refusée', () => {
  assert.throws(() => validateQuiz({ ...example, difficulty: 5 }), /Format de quiz non valide/)
})

test('un type de question non implémenté est refusé', () => {
  const value = structuredClone(example)
  value.questions[0].type = 'numeric'
  assert.throws(() => validateQuiz(value), /Format de quiz non valide/)
})

test('une explication manquante ou un énoncé blanc sont refusés', () => {
  const value = structuredClone(example)
  delete value.questions[0].explanation
  assert.throws(() => validateQuiz(value), /Format de quiz non valide/)
  value.questions[0].explanation = 'Une explication'
  value.questions[0].prompt = '   '
  assert.throws(() => validateQuiz(value), /Format de quiz non valide/)
})

test('un corrigé pointant vers une proposition inexistante est refusé', () => {
  const value = structuredClone(example)
  value.questions[0].answer = 'introuvable'
  assert.throws(() => validateQuiz(value), /Réponse correcte inconnue/)
})
