import test from 'node:test'
import assert from 'node:assert/strict'
import { orderSubjectQuizzes, quizFamily } from '../../src/engine/catalog-order.ts'
import type { Difficulty, QuizSummary } from '../../src/engine/types.ts'

function quiz(id: string, title: string, difficulty: Difficulty, chapter = 'Œuvre'): QuizSummary {
  return { id, title, difficulty, chapter, schemaVersion: 2, version: 1,
    educationLevel: 'Seconde', subject: 'Français', questionCount: 12 }
}
const ids = (quizzes: readonly QuizSummary[]) => quizzes.map(q => q.id)

test('les niveaux des cinq actes sont adjacents, sans mélanger les actes', () => {
  const acts = ['I', 'II', 'III', 'IV', 'V']
  const catalog = ([1, 2, 3, 4] as const).flatMap(level => acts.map(act =>
    quiz(act + level, 'Titre – Acte ' + act + (level > 1 ? ' – Niveau ' + level : ''), level)))
  assert.deepEqual(ids(orderSubjectQuizzes(catalog)), acts.flatMap(act => [1,2,3,4].map(level=>act+level)))
  assert.deepEqual(ids(catalog).slice(0,5), ['I1','II1','III1','IV1','V1'])
})

test('la difficulté croît même quand les niveaux sont livrés dans le désordre', () => {
  const items = [quiz('three','Titre — Niveau 3',3), quiz('two','Titre - Niveau 2',2),quiz('one','Titre',1)]
  assert.deepEqual(ids(orderSubjectQuizzes(items)), ['one','two','three'])
})

test('le regroupement reste limité au chapitre et conserve l’ordre des séries distinctes', () => {
  const items = [quiz('a1','Titre',1,'A'), quiz('b1','Titre',1,'B'),
    quiz('a-other','Autre titre',2,'A'), quiz('b2','Titre – Niveau 2',2,'B'),
    quiz('a2','Titre – Niveau 2',2,'A')]
  assert.deepEqual(ids(orderSubjectQuizzes(items)), ['a1','a2','a-other','b1','b2'])
})

test('un suffixe contradictoire n’est pas assimilé à une variante', () => {
  assert.notEqual(quizFamily(quiz('x','Titre – Niveau 2',1)),quizFamily(quiz('y','Titre',1)))
  assert.equal(quizFamily(quiz('x','Titre – NIVEAU 2',2)),quizFamily(quiz('y','titre',1)))
  assert.equal(quizFamily(quiz('a','De la première à la seconde',1)),'de la première à la seconde')
})

test('un catalogue vide est accepté et les objets restent intacts', () => {
  assert.deepEqual(orderSubjectQuizzes([]),[])
  const item = Object.freeze(quiz('only','Sujet sans variante',2))
  assert.equal(orderSubjectQuizzes([item])[0],item)
})
