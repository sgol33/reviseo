import test from 'node:test'
import assert from 'node:assert/strict'
import { englishVoices, pronounceable } from '../../src/engine/pronunciation.ts'
test('seules les voix anglaises effectivement disponibles peuvent être choisies',()=>{
  const voices=[
    {voiceURI:'fr',name:'Thomas',lang:'fr-FR',localService:true},
    {voiceURI:'gb',name:'Daniel',lang:'en-GB',localService:true},
    {voiceURI:'us',name:'Natural US',lang:'en-US',localService:false},
    {voiceURI:'us',name:'Duplicate',lang:'en-US',localService:false},
  ]
  assert.deepEqual(englishVoices(voices).map(v=>v.voiceURI),['us','gb'])
  assert.deepEqual(englishVoices([voices[0]]),[])
})
test('les abréviations et symboles de cours sont adaptés à la lecture orale',()=>{
  assert.equal(pronounceable('to help sb  with sth'),'to help somebody with something')
  assert.equal(pronounceable('however + adjective'),'however')
  assert.equal(pronounceable('either … or'),'either, or')
})
