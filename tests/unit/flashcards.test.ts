import test from 'node:test'
import assert from 'node:assert/strict'
import { validateFlashBundle, chooseExample, itemsFor, makeQuestion, matches, nearlyCorrect, startRound, recordAnswer, percentage, medal, diamond, projectHistory, selectionKey, deckKey, type FlashAttempt, type FlashDeck } from '../../src/engine/flashcards.ts'
const deck:FlashDeck={id:'sample',version:1,title:'Example',period:'Janvier',subject:'Anglais',educationLevel:'Seconde',cards:[
  {id:'a',en:['however','nevertheless'],fr:['cependant'],examples:[{id:'p1',text:'It rained. _____, we went out.',answers:['however','nevertheless']},{id:'p2',text:'It was cold. _____, we walked.',answers:['however','nevertheless']}]},
  {id:'b',en:['because','since'],fr:['parce que'],examples:[{id:'p1',text:'We walked _____ it was sunny.',answers:['because','since']}]},
  {id:'c',en:['and'],fr:['et'],examples:[{id:'p1',text:'Bread _____ water.',answers:['and']}]},
  {id:'d',en:['or'],fr:['ou'],examples:[{id:'p1',text:'Tea _____ coffee?',answers:['or']}]}
]}
const items=itemsFor([deck])
const bundle={schemaVersion:1,decks:[deck]}
test('contrat de paquet, rejet des doublons et de cloze sans trou',()=>{
  assert.equal(validateFlashBundle(bundle).decks[0],deck)
  assert.throws(()=>validateFlashBundle({schemaVersion:1,decks:[deck,deck]}))
  const wrong=structuredClone(bundle);wrong.decks[0].cards[0].examples[0].text='No blank'
  assert.throws(()=>validateFlashBundle(wrong))
  const duplicate=structuredClone(bundle);duplicate.decks[0].cards[0].examples[1].text=duplicate.decks[0].cards[0].examples[0].text
  assert.throws(()=>validateFlashBundle(duplicate))
})
test('toutes les cartes sont vues une fois avant le retour des erreurs',()=>{
  let r=startRound(items,()=>.999)
  assert.equal(new Set(r.queue.map(i=>i.key)).size,4)
  const first=r.queue[0].key
  r=recordAnswer(r,false)
  assert.equal(r.queue[3].key,first)
  for(let i=0;i<3;i++)r=recordAnswer(r,true)
  assert.deepEqual(r.unresolved,[first])
  assert.equal(Object.keys(r.first).length,4)
  r=recordAnswer(r,true)
  assert.equal(r.queue.length,0); assert.equal(r.first[first],false);assert.equal(r.unresolved.length,0)
})
test('les phrases ne se répètent pas avant épuisement puis tournent',()=>{
  const card=deck.cards[0]
  assert.equal(chooseExample(card,['p1']).id,'p2')
  assert.equal(chooseExample(card,['p1','p2']).id,'p1')
  assert.equal(chooseExample(card,['p1','p2','p1']).id,'p2')
})
test('QCM valide dans les deux sens, traduction et forme conjuguée contextualisée',()=>{
  for(const rng of [()=>.2,()=>.8]){
    const q=makeQuestion(items[0],items,2,[],rng)
    assert.equal(q.choices.length,4)
    assert.equal(new Set(q.choices).size,4)
    assert.equal(q.choices.filter(c=>matches(c,q.answers)).length,1)
  }
  assert.equal(makeQuestion(items[0],items,3,[]).direction,'fr-en')
  assert.equal(makeQuestion(items[0],items,4,['p1']).example?.id,'p2')
})
test('normalisation strictement orthographique et suggestions sans point gratuit',()=>{
  assert.ok(matches("  That’s   why ",["that's why"]))
  assert.ok(matches('NEVERTHELESS',['however','nevertheless']))
  assert.ok(!matches('howevr',['however']))
  assert.ok(nearlyCorrect('howevr',['however']))
  assert.ok(nearlyCorrect('howveer',['however']))
  assert.ok(!nearlyCorrect('because',['however']))
})
const attempt=(partial:Partial<FlashAttempt>={}):FlashAttempt=>({id:'s',deckKey:deckKey(deck),level:3,total:4,hintMode:true,firstCorrect:items.map(x=>x.key),unresolved:[],seen:{},completedAt:'2027-01-01T10:00:00Z',...partial})
test('paliers au premier essai, diamant réservé aux réussites espacées et sans indice',()=>{
  assert.equal(percentage(attempt({firstCorrect:items.slice(0,3).map(i=>i.key)})),75)
  assert.equal(medal(89),'Argent');assert.equal(medal(100),'Platine')
  const history=[attempt(),attempt({completedAt:'2027-01-02T10:00:00Z'}),attempt({level:4,hintMode:false}),attempt({level:4,hintMode:true,completedAt:'2027-01-02T10:00:00Z'})]
  assert.equal(diamond(history,deckKey(deck)),false)
  history.push(attempt({level:4,hintMode:false,completedAt:'2027-01-02T10:00:00Z'}))
  assert.equal(diamond(history,deckKey(deck)),true)
})
test('une révision générale alimente aussi le score de chaque chapitre',()=>{
  const other={...deck,id:'second'}
  const all=itemsFor([deck,other])
  const mixed=attempt({deckKey:selectionKey([other,deck]),total:8,firstCorrect:all.slice(0,5).map(i=>i.key)})
  assert.equal(percentage(projectHistory([mixed],[deck])[0]),100)
  assert.equal(percentage(projectHistory([mixed],[other])[0]),25)
})
