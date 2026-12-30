import test from 'node:test'
import assert from 'node:assert/strict'
import { drawQuestions } from '../../src/engine/draw.ts'
import { validateQuiz } from '../../src/engine/validation.ts'
import example from '../../content/examples/seconde-ses-production-01.json' with {type:'json'}
const bank = Array.from({length:20},(_,i)=>({id:i,skills:['skill-'+i%4]}))
test('tirage équilibré, sans doublons, ordre de la banque préservé',()=>{
  let seed=23
  const rng=()=>{seed=(seed*1664525+1013904223)>>>0;return seed/4294967296}
  const picked=drawQuestions(bank,8,rng)
  assert.equal(picked.length,8)
  assert.equal(new Set(picked.map(q=>q.id)).size,8)
  assert.deepEqual(picked.map(q=>q.id),picked.map(q=>q.id).sort((a,b)=>a-b))
  for(let i=0;i<4;i++)assert.equal(picked.filter(q=>q.skills[0]==='skill-'+i).length,2)
  assert.notDeepEqual(drawQuestions(bank,8,rng),picked)
})
test('petites banques : compléments sans répétition si une compétence manque de questions',()=>{
  const questions=[{skills:['a']},...Array.from({length:6},()=>({skills:['b']}))]
  assert.equal(drawQuestions(questions,5).length,5)
  assert.throws(()=>drawQuestions(questions,8),/Taille/)
})
test('contrat JSON : le tirage est facultatif, réserve au format 2, strictement inférieur à la banque',()=>{
  const v2={...example,schemaVersion:2}
  assert.equal(validateQuiz({...v2,drawCount:4}).drawCount,4)
  assert.equal(validateQuiz(v2).drawCount,undefined)
  for(const drawCount of [0,1.5,example.questions.length,100,'4',null]) assert.throws(()=>validateQuiz({...v2,drawCount}))
  assert.throws(()=>validateQuiz({...example,drawCount:4}))
})
