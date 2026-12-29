import test from 'node:test'
import assert from 'node:assert/strict'
import example from '../../content/examples/seconde-ses-production-01.json' with { type: 'json' }
import { MAX_IMPORT_BYTES, parseQuizImport } from '../../src/engine/import.ts'

const parse = (value: unknown) => parseQuizImport(JSON.stringify(value))
test('import JSON valide et contenu UTF-8 avec BOM', () => {
  assert.deepEqual(parse(example),example)
  assert.deepEqual(parseQuizImport('\uFEFF'+JSON.stringify(example)),example)
})
test('JSON incorrect et fichier > 1 Mio refusés', () => {
  assert.throws(() => parseQuizImport('{oops'),/JSON valide/)
  assert.throws(() => parseQuizImport('é'.repeat(MAX_IMPORT_BYTES)),/1 Mio/)
})
test('import refuse champ additionnel et version hors plage', () => {
  assert.throws(() => parse({...example,role:'admin'}),/Format de quiz non valide/)
  assert.throws(() => parse({...example,version:2147483648}),/Format de quiz non valide/)
})
test('import refuse les compétences dupliquées et > 20 compétences', () => {
  const value = structuredClone(example)
  value.questions[0].skills = ['test','test']
  assert.throws(() => parse(value),/Format de quiz non valide/)
  value.questions[0].skills = Array.from({length:21},(_,i)=>`competence-${i}`)
  assert.throws(() => parse(value),/Format de quiz non valide/)
})
test('import refuse les quiz multiples et corrigé incohérent', () => {
  assert.throws(() => parse([example]),/Format de quiz non valide/)
  const value = structuredClone(example)
  value.questions[0].answer = 'introuvable'
  assert.throws(() => parse(value),/Réponse correcte inconnue/)
})

test('les erreurs de validation du JSON sont formulées en français', () => {
  assert.throws(() => parse({schemaVersion:1}), /champ obligatoire manquant : « id »/)
  assert.throws(() => parse({...example,difficulty:5}), /doit être inférieur ou égal à 4/)
})
