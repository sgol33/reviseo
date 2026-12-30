import test from 'node:test'
import assert from 'node:assert/strict'
import { successRate, skillStatus, orderSkills, previousDeltas } from '../../src/engine/progress.ts'
import type { SkillProgress,StudentAttempt } from '../../src/engine/progress.ts'
import { listStudents,getStudentProgress,getStudentAttempt } from '../../src/services/progress.ts'
import type { SupabaseClient } from '@supabase/supabase-js'

test('pourcentage : absence de données, arrondi et pondération par nombre de réponses',()=>{
  assert.equal(successRate(0,0),null)
  assert.equal(successRate(0,8),0)
  assert.equal(successRate(7,8),88)
  assert.equal(successRate(1+8,2+8),90)
})
test('compétences : seuil indicatif à 80 % et minimum de trois réponses',()=>{
  assert.equal(skillStatus({correct:2,total:2}),'insufficient')
  assert.equal(skillStatus({correct:4,total:5}),'steady')
  assert.equal(skillStatus({correct:2,total:3}),'reinforce')
  assert.equal(skillStatus({correct:0,total:0}),'insufficient')
})
test('tri des compétences : erreurs d’abord, puis données insuffisantes',()=>{
  const skills:SkillProgress[]=[
    {chapterId:'a',skill:'b',correct:5,total:5},
    {chapterId:'a',skill:'c',correct:1,total:1},
    {chapterId:'a',skill:'d',correct:2,total:4},
    {chapterId:'a',skill:'e',correct:1,total:4},
  ]
  assert.deepEqual(orderSkills(skills).map(s=>s.skill),['e','d','c','b'])
  assert.deepEqual(skills.map(s=>s.skill),['b','c','d','e'])
})
test('progression : aucune comparaison entre quiz ou versions différents',()=>{
  const base={chapterId:'chapter',educationLevel:'Seconde',subject:'Maths',chapter:'Calcul',title:'Quiz',total:10,completedAt:'2026-12-30T00:00:00Z'}
  const attempts:StudentAttempt[]=[
    {...base,id:'a5',quizId:'a',quizVersion:2,score:10},
    {...base,id:'a4',quizId:'a',quizVersion:1,score:8},
    {...base,id:'b1',quizId:'b',quizVersion:1,score:10},
    {...base,id:'a3',quizId:'a',quizVersion:1,score:6},
    {...base,id:'a2',quizId:'a',quizVersion:1,score:7},
  ]
  assert.deepEqual([...previousDeltas(attempts)],[['a3',-10],['a4',20]])
})
const client = (data: unknown,error: unknown = null) => ({
  rpc:async()=>({data,error}),
}) as unknown as SupabaseClient
test('les RPC de suivi refusent une identité inattendue ou une réponse incomplète',async()=>{
  await assert.rejects(getStudentProgress(client({studentId:'other',attempts:[],chapters:[],skills:[]}), 'a'),/Impossible/)
  await assert.rejects(getStudentAttempt(client({studentId:'a',result:{attemptId:'other'}}),'a','x'),/Impossible/)
  await assert.rejects(listStudents(client([{userId:'a'}])),/Impossible/)
})
test('un refus administrateur est explicite et ne devient pas un historique vide',async()=>{
  await assert.rejects(listStudents(client(null,{code:'42501',message:'ADMIN_REQUIRED'})),/Droits administrateur/)
  await assert.rejects(getStudentProgress(client(null,{code:'42501'}),'a'),/Droits administrateur/)
})
test('liste et progression vide d’un élève acceptées',async()=>{
  assert.deepEqual(await listStudents(client([{userId:'a',displayName:'Élève'}])),[{userId:'a',displayName:'Élève'}])
  const empty={studentId:'a',attemptCount:0,quizCount:0,total:0,correct:0,attempts:[],chapters:[],skills:[]}
  assert.deepEqual(await getStudentProgress(client(empty),'a'),empty)
})
