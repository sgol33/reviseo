import test from 'node:test'
import assert from 'node:assert/strict'
import fixture from '../fixtures/mixed-quiz.json' with {type:'json'}
import { validateQuiz } from '../../src/engine/validation.ts'
import { answeredCount, scoreQuiz, answerText } from '../../src/engine/quiz.ts'
import { numericMatches, validNumericInput } from '../../src/engine/numeric.ts'
import { publicQuiz } from '../../src/services/demo.ts'
import type { Answers } from '../../src/engine/types.ts'
const quiz = validateQuiz(fixture)
const correct: Answers = {q1:'a',q2:['c','a'],q3:false,q4:'0,3',q5:'5e2'}

test('le schéma 2 accepte un quiz mixte, le schéma 1 le refuse',()=>{
  assert.equal(quiz.questions.length,5)
  assert.throws(()=>validateQuiz({...fixture,schemaVersion:1}),/non valide/)
})
test('quatre types corrigés, nombres exacts aux bornes, ordre des choix indifférent, faux accepté',()=>{
  const r=scoreQuiz(quiz,correct)
  assert.equal(r.score,5)
  assert.equal(answeredCount(quiz,correct),5)
  assert.equal(r.answers[0]?.correctOptionId,'a')
  assert.equal(r.answers[2]?.correctAnswer,false)
  assert.equal(r.answers[3]?.tolerance,.1)
})
test('choix incomplet ou surnuméraire, faux et nombre incorrect sont notés sans crédit partiel',()=>{
  const r=scoreQuiz(quiz,{...correct,q2:['a'],q3:true,q4:'0,30000001',q5:'500.1'})
  assert.equal(r.score,1)
  assert.equal(scoreQuiz(quiz,{...correct,q2:['a','b','c']}).score,4)
})
test('les réponses mal formées sont refusées',()=>{
  for(const q2 of [[],['a','a'],['intrus']]) assert.throws(()=>scoreQuiz(quiz,{...correct,q2}),/invalide/)
  assert.throws(()=>scoreQuiz(quiz,{...correct,q3:'false'}),/invalide/)
  assert.throws(()=>scoreQuiz(quiz,{...correct,q5:'500 mA'}),/invalide/)
  assert.throws(()=>scoreQuiz(quiz,{...correct,q5:'NaN'}),/invalide/)
})
test('réponses numériques : virgule, signe, exposant, zéro, comparaison exacte, limites',()=>{
  for(const s of ['0','-.5','+2,5','1.2e-6','1e100','1e-100','  0,3 ']) assert.ok(validNumericInput(s),s)
  for(const s of ['','2+3','1/2','1e101','1e-101','1e999','Infinity','1,2.3','2 V','1e-']) assert.equal(validNumericInput(s),false,s)
  assert.ok(numericMatches('0.3',.2,.1)); assert.ok(numericMatches('0,1',.2,.1)); assert.equal(numericMatches('0.300000000000001',.2,.1),false)
  assert.ok(numericMatches('-1.5e-2',-.015,0)); assert.ok(numericMatches('0',0,0)); assert.ok(numericMatches('1e-100',1e-100,0))
})
test('corrigés et tolérances absents du quiz public',()=>{
  const publicView=publicQuiz(quiz)
  for(const q of publicView.questions) { assert.ok(!Object.hasOwn(q,'answer') && !Object.hasOwn(q,'explanation') && !Object.hasOwn(q,'tolerance')) }
  assert.equal(answerText(publicView.questions[1]!,['a','c']),'2 ; 4')
  assert.equal(answerText(publicView.questions[2]!,false),'Faux')
  assert.equal(answerText(publicView.questions[4]!,500),'500 mA')
})
test('le serveur doit recevoir un format équivalent : import refuse options inconnues et domaines numériques invalides',()=>{
  for(const answer of [['a','a'],['intrus']]) {
    const value=structuredClone(fixture); (value.questions[1] as any).answer=answer
    assert.throws(()=>validateQuiz(value))
  }
  for(const tolerance of [-.1,1e-101]) {
    const value=structuredClone(fixture); (value.questions[3] as any).tolerance=tolerance
    assert.throws(()=>validateQuiz(value))
  }
})
