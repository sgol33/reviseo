import { validateFlashBundle, type FlashAttempt, type FlashDeck } from '../engine/flashcards.ts'
import type { FlashRepository } from './flashcards.ts'
const deck: FlashDeck = {id:'demo-flash',version:1,period:'Démonstration',title:'Everyday activities',subject:'Anglais',educationLevel:'Seconde',cards:[
  {id:'read',en:['to read','read'],fr:['lire'],examples:[{id:'a',text:'I like to _____ before bed.',answers:['read']},{id:'b',text:'Please _____ the instructions.',answers:['read']}]},
  {id:'walk',en:['to walk','walk'],fr:['marcher'],examples:[{id:'a',text:'We _____ to school every day.',answers:['walk']}]},
  {id:'sleep',en:['to sleep','sleep'],fr:['dormir'],examples:[{id:'a',text:'Babies need to _____ a lot.',answers:['sleep']}]},
  {id:'write',en:['to write','write'],fr:['écrire'],examples:[{id:'a',text:'Please _____ your name here.',answers:['write']}]},
]}
const attempts: FlashAttempt[]=[]
let decks: FlashDeck[] = [deck]
export const demoFlashRepository: FlashRepository = {
  async list(){return [...decks]},async history(){return [...attempts]},
  async save(a){if(!attempts.some(x=>x.id===a.id)) attempts.unshift(a)},
  async publish(bundle){const incoming=validateFlashBundle(bundle).decks;decks=[...decks.filter(d=>!incoming.some(i=>i.id===d.id)),...incoming]}
}
