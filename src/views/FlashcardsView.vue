<script setup lang="ts">
import { computed, onMounted, onBeforeUnmount, ref, shallowRef, nextTick, watch } from 'vue'
import { bestScore, deckKey, diamond, itemsFor, levelLabels, makeQuestion, matches, medal, nearlyCorrect, percentage, priorSeen, projectHistory, recordAnswer, selectionKey, startRound, validateFlashBundle, type FlashAttempt, type FlashBundle, type FlashDeck, type FlashLevel, type FlashQuestion, type FlashRound } from '../engine/flashcards.ts'
import { englishVoices, pronounceable } from '../engine/pronunciation.ts'
import type { StudentSummary } from '../engine/progress.ts'
import type { FlashRepository } from '../services/flashcards.ts'
const props=defineProps<{ repository: FlashRepository; admin: boolean; demo?: boolean }>()
const emit=defineEmits<{home:[]; busy:[value:boolean]}>()
const decks=shallowRef<FlashDeck[]>([]), history=shallowRef<FlashAttempt[]>([])
const selected=shallowRef<FlashDeck[]>([])
const state=ref<'catalog'|'levels'|'session'|'result'|'import'|'student-progress'>('catalog')
const loading=ref(false), busy=ref(false), error=ref(''), notice=ref('')
const level=ref<FlashLevel>(1), hintMode=ref(true)
const round=shallowRef<FlashRound>(), question=shallowRef<FlashQuestion>()
const answer=ref(''), flipped=ref(false), checked=ref<boolean|null>(null)
const seen=ref<Record<string,string[]>>({}), result=shallowRef<FlashAttempt>(), saved=ref(false)
const importPreview=shallowRef<FlashBundle>(), importText=ref('')
const students=ref<StudentSummary[]>([]), studentId=ref(''), studentHistory=shallowRef<FlashAttempt[]>([])
let studentGeneration=0
const selectionHistory=computed(()=>projectHistory(history.value,selected.value))
function deckHistory(d:FlashDeck){return projectHistory(history.value,[d])}
const latestStudentAttempts=computed(()=>[...studentHistory.value].sort((a,b)=>b.completedAt.localeCompare(a.completedAt)).slice(0,30))
function attemptTitle(a:FlashAttempt){return a.deckKey.split('+').map(k=>decks.value.find(d=>deckKey(d)===k)?.title??k).join(' · ')}
function missedWords(a:FlashAttempt){const correct=new Set(a.firstCorrect);return itemsFor(decks.value).filter(i=>a.deckKey.split('+').includes(deckKey(i.deck))&&!correct.has(i.key)).map(i=>i.card.en[0])}
async function openStudentProgress(){
  if(!props.repository.students)return
  state.value='student-progress';error.value='';loading.value=true;students.value=[];studentHistory.value=[];studentId.value=''
  try{students.value=await props.repository.students()}catch(e){error.value=e instanceof Error?e.message:'Liste indisponible.'}
  finally{loading.value=false}
}
async function loadStudent(){
  const stamp=++studentGeneration;studentHistory.value=[];error.value=''
  if(!studentId.value||!props.repository.studentHistory){loading.value=false;return}
  loading.value=true
  try{const rows=await props.repository.studentHistory(studentId.value);if(stamp===studentGeneration)studentHistory.value=rows}
  catch(e){if(stamp===studentGeneration)error.value=e instanceof Error?e.message:'Suivi indisponible.'}
  finally{if(stamp===studentGeneration)loading.value=false}
}
let fileGeneration=0
const levels=[1,2,3,4] as const
const groups=computed(()=>{
  const map=new Map<string,FlashDeck[]>()
  for(const d of decks.value) { const key=[d.educationLevel,d.subject,d.period].join(' · '); if(!map.has(key))map.set(key,[]); map.get(key)!.push(d) }
  return [...map.entries()]
})
const key=computed(()=>selectionKey(selected.value))
const title=computed(()=>selected.value.length===1?selected.value[0].title:'Révision générale')
const pool=computed(()=>itemsFor(selected.value))
const firstCount=computed(()=>Object.keys(round.value?.first??{}).length)
const firstPassDone=computed(()=>firstCount.value===pool.value.length)
const speechAvailable=typeof window!=='undefined' && 'speechSynthesis' in window && 'SpeechSynthesisUtterance' in window
const voices=shallowRef<SpeechSynthesisVoice[]>([])
const voiceId=ref(''), audioEnabled=ref(false), speechRate=ref(1), speaking=ref(false), speechError=ref('')
const chosenVoice=computed(()=>voices.value.find(v=>v.voiceURI===voiceId.value))
const canSpeak=computed(()=>speechAvailable && audioEnabled.value && !!chosenVoice.value)
let speechGeneration=0
function refreshVoices(){
  if(!speechAvailable)return
  voices.value=englishVoices(window.speechSynthesis.getVoices())
  if(voiceId.value&&!voices.value.some(v=>v.voiceURI===voiceId.value)){
    stopSpeech();voiceId.value='';audioEnabled.value=false
  }
}
function stopSpeech(){
  ++speechGeneration
  if(speaking.value&&speechAvailable)window.speechSynthesis.cancel()
  speaking.value=false
  speechError.value=''
}
watch([voiceId,audioEnabled,speechRate],stopSpeech)
onMounted(()=>{
  if(!speechAvailable)return
  refreshVoices()
  window.speechSynthesis.addEventListener('voiceschanged',refreshVoices)
})
onBeforeUnmount(()=>{
  stopSpeech()
  if(speechAvailable)window.speechSynthesis.removeEventListener('voiceschanged',refreshVoices)
})
const entry=ref<HTMLInputElement>()
async function load(){
  loading.value=true; error.value=''
  try { const [d,h]=await Promise.all([props.repository.list(),props.repository.history()]); decks.value=d; history.value=h }
  catch(e){error.value=e instanceof Error?e.message:'Chargement impossible.'}
  finally{loading.value=false}
}
onMounted(load)
function choose(ds:FlashDeck[]){selected.value=ds;state.value='levels';error.value='';notice.value='';window.scrollTo(0,0)}
function catalog(){stopSpeech();++fileGeneration;++studentGeneration;loading.value=false;state.value='catalog';error.value='';notice.value='';selected.value=[];emit('busy',false)}
function start(l:FlashLevel){
  level.value=l; round.value=startRound(pool.value); seen.value={}; result.value=undefined; saved.value=false;error.value=''
  state.value='session'; emit('busy',true); nextQuestion();window.scrollTo(0,0)
}
function nextQuestion(){
  stopSpeech()
  const item=round.value?.queue[0]
  if(!item){void finish();return}
  answer.value='';flipped.value=false;checked.value=null
  question.value=makeQuestion(item,itemsFor(decks.value),level.value,[...priorSeen(history.value,item.key),...(seen.value[item.key]??[])])
  if(question.value.example) (seen.value[item.key]??=[]).push(question.value.example.id)
  if(level.value>=3 || (level.value===2 && question.value.choices.length<2)) void nextTick(()=>entry.value?.focus({preventScroll:true}))
}
function verify(value=answer.value){
  if(checked.value!==null || !question.value || !value.trim()) return
  answer.value=value; checked.value=matches(value,question.value.answers)
}
function advance(correct:boolean){
  if(!round.value)return
  round.value=recordAnswer(round.value,correct)
  nextQuestion()
}
function finishEarly(){
  if(checked.value!==null && round.value){
    round.value=recordAnswer(round.value,checked.value)
  }
  if(firstPassDone.value) void finish()
}
async function finish(){
  stopSpeech()
  if(!round.value||!firstPassDone.value||busy.value)return
  result.value={id:crypto.randomUUID(),deckKey:key.value,level:level.value,hintMode:level.value===4?hintMode.value:true,total:pool.value.length,firstCorrect:Object.keys(round.value.first).filter(k=>round.value!.first[k]),unresolved:[...round.value.unresolved],seen:JSON.parse(JSON.stringify(seen.value)),completedAt:new Date().toISOString()}
  state.value='result';await save()
}
async function save(){
  if(!result.value||busy.value||saved.value)return
  busy.value=true;error.value=''
  try {await props.repository.save(result.value);history.value=[result.value,...history.value.filter(a=>a.id!==result.value!.id)];saved.value=true;emit('busy',false)}
  catch(e){error.value=e instanceof Error?e.message:'Enregistrement impossible.'}
  finally{busy.value=false}
}
function quit(){
  if(busy.value)return
  if(state.value==='session'&&!window.confirm('Quitter la séance ? Les résultats de cette séance ne seront pas enregistrés.'))return
  if(state.value==='result'&&!saved.value&&!window.confirm('Quitter sans enregistrer le résultat ?'))return
  stopSpeech();state.value='levels';emit('busy',false);error.value=''
}
function speak(text:string,preview=false){
  if(!speechAvailable||(!preview&&!canSpeak.value)||!chosenVoice.value)return
  stopSpeech()
  const generation=++speechGeneration
  const utterance=new SpeechSynthesisUtterance(pronounceable(text))
  // La langue correspond exactement à la voix choisie (GB, US, etc.).
  // Jamais de repli implicite sur une voix française ou synthétique par défaut.
  utterance.voice=chosenVoice.value;utterance.lang=chosenVoice.value.lang
  utterance.rate=speechRate.value;utterance.pitch=1
  utterance.onend=()=>{if(generation===speechGeneration)speaking.value=false}
  utterance.onerror=()=>{if(generation===speechGeneration){
    speaking.value=false;speechError.value='Cette voix ne fonctionne pas sur cet appareil. Essaie une autre voix.'
  }}
  speaking.value=true
  try{window.speechSynthesis.speak(utterance)}catch{speaking.value=false;speechError.value='Lecture indisponible sur cet appareil.'}
}
function validateImport(){
  importPreview.value=undefined; error.value='';notice.value=''
  try{if(new Blob([importText.value]).size>5*1024*1024)throw new Error('Fichier trop volumineux (5 Mio maximum).');importPreview.value=validateFlashBundle(JSON.parse(importText.value))}
  catch(e){error.value=e instanceof Error?e.message:'Fichier invalide.'}
}
async function file(event:Event){
  const input=event.target as HTMLInputElement, f=input.files?.[0];input.value='';if(!f)return
  const stamp=++fileGeneration
  importText.value='';importPreview.value=undefined;notice.value='';error.value=''
  if(f.size>5*1024*1024){error.value='Fichier trop volumineux (5 Mio maximum).';return}
  try{const content=await f.text();if(stamp!==fileGeneration)return;importText.value=content;validateImport()}
  catch{if(stamp===fileGeneration)error.value='Lecture impossible.'}
}
async function publish(){
  if(!importPreview.value||busy.value)return
  busy.value=true;emit('busy',true);error.value=''
  try{await props.repository.publish(importPreview.value);notice.value=props.demo?'Paquets chargés temporairement dans la démonstration.':'Paquets publiés.';importPreview.value=undefined;importText.value='';await load()}
  catch(e){error.value=e instanceof Error?e.message:'Publication impossible.'}
  finally{busy.value=false;emit('busy',false)}
}
function openImport(){++fileGeneration;state.value='import';error.value='';notice.value='';importPreview.value=undefined;importText.value=''}
</script>
<template>
  <section class="flash-screen">
    <template v-if="state==='catalog'">
      <button class="text-button" @click="emit('home')">← Mes révisions</button>
      <div class="page-intro"><h1 tabindex="-1">Flashcards</h1><p>Révise tous les mots d'un paquet et recommence autant de fois que tu veux.</p></div>
      <div v-if="admin||demo" class="flash-answer-actions"><button class="secondary-button" @click="openImport">{{demo?'Tester un fichier JSON (démo)':'Importer des paquets JSON'}}</button><button v-if="admin" class="secondary-button" @click="openStudentProgress">Suivi des élèves</button></div>
      <p v-if="loading" role="status" class="empty-state">Chargement…</p>
      <div v-else-if="error" class="error-state" role="alert">{{error}} <button class="secondary-button" @click="load">Réessayer</button></div>
      <p v-else-if="!decks.length" class="empty-state">Aucun paquet publié pour le moment.</p>
      <template v-else>
        <section v-for="[group,ds] in groups" :key="group" class="flash-group">
          <div class="flash-group-head"><h2>{{group}}</h2><button v-if="ds.length>1" class="text-button" @click="choose(ds)">Tout réviser →</button></div>
          <div class="flash-deck-grid">
            <button v-for="d in ds" :key="deckKey(d)" class="flash-deck" @click="choose([d])">
              <div class="flash-deck-row"><strong>{{d.title}}</strong><span v-if="diamond(deckHistory(d),deckKey(d))" class="flash-badge">Diamant</span><span v-else-if="d.priority" class="flash-badge">À travailler</span></div>
              <span class="muted">{{d.cards.length}} cartes · {{d.cards.reduce((s,c)=>s+c.examples.length,0)}} phrases</span>
              <div class="flash-mini-levels"><span v-for="l in levels" :key="l" :title="levelLabels[l-1]">N{{l}} <b>{{bestScore(deckHistory(d),deckKey(d),l)===null?'–':bestScore(deckHistory(d),deckKey(d),l)+'%'}}</b></span></div>
            </button>
          </div>
        </section>
        <button v-if="decks.length>1" class="secondary-button" @click="choose(decks)">Réviser tous les paquets</button>
      </template>
    </template>
    <template v-else-if="state==='levels'">
      <button class="text-button" @click="catalog">← Tous les paquets</button>
      <div class="page-intro"><h1 tabindex="-1">{{title}}</h1><p>{{pool.length}} cartes · Tous les mots sont révisés à chaque séance.</p></div>
      <details v-if="speechAvailable" class="flash-hint flash-audio-settings">
        <summary>Prononciation facultative — {{canSpeak?'activée':'désactivée'}}</summary>
        <p v-if="!voices.length" class="muted">Aucune voix anglaise disponible sur cet appareil.</p>
        <template v-else>
          <label for="flash-voice">Voix anglaise</label>
          <select id="flash-voice" v-model="voiceId"><option value="">Choisir une voix</option><option v-for="voice in voices" :key="voice.voiceURI" :value="voice.voiceURI">{{voice.name}} · {{voice.lang}} · {{voice.localService?'sur l’appareil':'en ligne'}}</option></select>
          <label for="flash-speech-rate">Débit</label>
          <select id="flash-speech-rate" v-model.number="speechRate"><option :value="0.85">Lent</option><option :value="1">Naturel</option></select>
          <label class="flash-audio-toggle"><input v-model="audioEnabled" type="checkbox" :disabled="!chosenVoice"/> Activer le son pendant les exercices</label>
          <p v-if="chosenVoice&&!chosenVoice.localService" class="muted">Cette voix peut utiliser le service en ligne du navigateur pour lire le texte.</p>
          <button v-if="chosenVoice" class="secondary-button" @click="speaking?stopSpeech():speak('Although the shoes were worn out, he decided to repair them.',true)">{{speaking?'Arrêter':'Tester la voix'}}</button>
          <p v-if="speechError" role="status" class="muted">{{speechError}}</p>
        </template>
      </details>
      <details class="flash-hint"><summary>Comment fonctionnent les paliers ?</summary><p>Le score compte uniquement les bonnes réponses au premier essai. Bronze : 60 %, Argent : 80 %, Or : 90 %, Platine : 100 %. Diamant : 100 % aux niveaux 3 et 4B à deux dates différentes pour chacun.</p></details>
      <div v-if="diamond(selectionHistory,key)" class="success-state">💎 Palier Diamant — deux réussites parfaites à des jours différents aux niveaux 3 et 4 sans indice.</div>
      <div class="flash-levels">
        <article v-for="l in levels" :key="l" class="quiz-card">
          <div class="flash-deck-row"><span class="difficulty">Niveau {{l}}</span><span v-if="bestScore(selectionHistory,key,l)!==null" class="flash-badge">{{medal(bestScore(selectionHistory,key,l)!)}}</span></div>
          <h2>{{levelLabels[l-1]}}</h2>
          <p>{{['Retourne la carte et évalue-toi.','Reconnais les traductions dans les deux sens.','Retrouve et orthographie chaque expression.','Complète des phrases variées avec le vocabulaire du cours.'][l-1]}}</p>
          <p class="muted">Meilleur score : {{bestScore(selectionHistory,key,l)===null?'–':bestScore(selectionHistory,key,l)+' %'}}</p>
          <div v-if="l===4" class="flash-hints"><label><input v-model="hintMode" type="radio" :value="true"/> 4A · Avec indice français</label><label><input v-model="hintMode" type="radio" :value="false"/> 4B · Sans indice</label><small>Record 4B : {{bestScore(selectionHistory,key,4,false)===null?'–':bestScore(selectionHistory,key,4,false)+' %'}}</small></div>
          <button class="primary-button" @click="start(l)">Commencer</button>
        </article>
      </div>
    </template>
    <template v-else-if="state==='session'&&question&&round">
      <div class="flash-session">
        <button class="text-button" @click="quit">← Quitter la séance</button>
        <div class="quiz-heading"><span class="muted">Niveau {{level}} · {{levelLabels[level-1]}} · {{question.item.deck.title}}</span><h1 tabindex="-1">{{title}}</h1></div>
        <div class="quiz-progress"><div class="progress-label"><strong>{{firstCount}} / {{pool.length}} cartes vues</strong><span>{{round.unresolved.length}} à revoir</span></div><progress :value="firstCount" :max="pool.length"/></div>
        <p v-if="firstPassDone" class="flash-repeat-notice" role="status">Premier tour terminé ! Revois tes erreurs ou termine la séance.</p>
        <div class="question-card flash-question">
          <p v-if="speechError" class="muted" role="status">{{speechError}}</p>
          <p class="muted">{{level===4?'Complète la phrase':question.direction==='en-fr'?'Anglais → Français':'Français → Anglais'}}</p>
          <template v-if="level===1">
            <button class="flash-flip" @click="flipped=!flipped"><span class="flash-word">{{flipped?question.answers.join(' / '):question.prompt}}</span><span class="muted">{{flipped?'Retour au recto':'Toucher pour retourner'}}</span></button>
            <button v-if="canSpeak&&(question.direction==='en-fr'&&!flipped||question.direction==='fr-en'&&flipped)" class="text-button" @click="speaking?stopSpeech():speak(question.direction==='en-fr'?question.prompt:question.answers[0])">{{speaking?'Arrêter la lecture':'Écouter en anglais'}}</button>
            <p v-if="flipped&&question.item.card.note" class="muted">{{question.item.card.note}}</p>
            <div v-if="flipped" class="flash-answer-actions"><button class="secondary-button" @click="advance(false)">À revoir</button><button class="primary-button" @click="advance(true)">Je savais</button></div>
          </template>
          <template v-else>
            <h2 class="flash-prompt">{{question.prompt}}</h2>
            <p v-if="level===4&&hintMode" class="flash-hint">Indice : {{question.hint}}</p><p v-else-if="level===4" class="muted">Utilise un mot ou une expression du paquet. Plusieurs réponses peuvent être possibles.</p>
            <template v-if="level===2&&question.choices.length>=2">
              <button v-for="choice in question.choices" :key="choice" class="flash-choice" :class="{ 'flash-correct':checked!==null && matches(choice,question.answers),'flash-wrong':checked===false && choice===answer }" :disabled="checked!==null" @click="verify(choice)">{{choice}}</button>
            </template>
            <form v-else class="flash-input-form" @submit.prevent="verify()">
              <label for="flash-answer">Ta réponse</label>
              <input id="flash-answer" ref="entry" v-model="answer" :disabled="checked!==null" autocomplete="off" autocapitalize="off" :spellcheck="false" :lang="question.direction==='fr-en'?'en':'fr'" placeholder="Écris ici…"/>
              <button v-if="checked===null" class="primary-button" :disabled="!answer.trim()" type="submit">Valider</button>
              <button v-if="checked===null" class="text-button" type="button" @click="checked=false">Je ne sais pas</button>
            </form>
            <div v-if="checked!==null" class="flash-feedback" role="status" :class="checked?'flash-correct':'flash-wrong'">
              <strong>{{checked?'Bonne réponse !':nearlyCorrect(answer,question.answers)?'Presque ! Vérifie l’orthographe.':'À revoir'}}</strong><p>Réponse(s) du cours attendue(s) : {{question.answers.join(' / ')}}</p>
              <p v-if="question.example">{{question.example.text.replace('_____',question.answers[0])}}</p>
              <p v-if="question.item.card.note">{{question.item.card.note}}</p>
              <button v-if="canSpeak" class="text-button" @click="speaking?stopSpeech():speak(question.example?question.example.text.replace('_____',question.answers[0]):question.direction==='en-fr'?question.prompt:question.answers[0])">{{speaking?'Arrêter la lecture':'Écouter en anglais'}}</button>
              <button class="primary-button" @click="advance(checked===true)">Continuer →</button>
            </div>
          </template>
        </div>
        <button v-if="firstPassDone" class="secondary-button" @click="finishEarly">Terminer et voir mon score</button>
      </div>
    </template>
    <template v-else-if="state==='result'&&result">
      <div class="result-summary"><p class="muted">{{title}} · Niveau {{level}}</p><h1 tabindex="-1">Séance terminée</h1>
        <div class="score">{{percentage(result)}}<span> %</span></div><p>{{result.firstCorrect.length}} / {{result.total}} au premier essai · {{medal(percentage(result))}}</p>
        <p class="result-message">{{result.unresolved.length?result.unresolved.length+' cartes restent à consolider.':'Tous les mots ont été réussis !'}}</p><details v-if="result.firstCorrect.length<result.total" class="flash-hint"><summary>Mots à consolider au premier essai</summary><p>{{pool.filter(i=>!result!.firstCorrect.includes(i.key)).map(i=>i.card.en[0]).join(' · ')}}</p></details>
        <p v-if="busy" role="status">Enregistrement…</p><p v-if="saved" class="correct" role="status">Résultat enregistré.</p>
        <div v-if="error" class="error-state" role="alert">{{error}} <button class="secondary-button" @click="save">Réessayer</button></div>
        <div class="result-actions"><button class="primary-button" :disabled="busy||!saved" @click="start(level)">Recommencer</button><button class="secondary-button" :disabled="busy" @click="quit">Revenir aux niveaux</button></div>
      </div>
    </template>
    <template v-else-if="state==='student-progress'">
      <button class="text-button" @click="catalog">← Tous les paquets</button>
      <div class="page-intro"><h1 tabindex="-1">Suivi flashcards</h1><p>Scores d'entraînement au premier essai, non certifiés.</p></div>
      <div class="progress-panel"><label for="flash-student">Élève</label><select id="flash-student" v-model="studentId" @change="loadStudent"><option value="">Choisir un élève</option><option v-for="s in students" :key="s.userId" :value="s.userId">{{s.displayName}}</option></select></div>
      <p v-if="loading" class="empty-state" role="status">Chargement…</p><p v-if="error" class="error-state" role="alert">{{error}}</p>
      <template v-if="studentId&&!loading&&!error">
        <p v-if="!studentHistory.length" class="empty-state">Aucune séance enregistrée.</p>
        <div v-else class="progress-panel"><h2>Meilleurs scores par paquet</h2>
          <div v-for="d in decks" :key="deckKey(d)" class="flash-deck"><strong>{{d.title}}</strong><div class="flash-mini-levels"><span v-for="l in levels" :key="l">N{{l}} <b>{{bestScore(projectHistory(studentHistory,[d]),deckKey(d),l)===null?'–':bestScore(projectHistory(studentHistory,[d]),deckKey(d),l)+'%'}}</b></span></div></div>
        </div>
        <div v-if="studentHistory.length" class="progress-panel"><h2>Dernières séances</h2><details v-for="a in latestStudentAttempts" :key="a.id" class="correction-card"><summary>{{attemptTitle(a)}} · N{{a.level}} · {{percentage(a)}} %</summary><p class="muted">{{new Date(a.completedAt).toLocaleString('fr-FR')}} · {{a.firstCorrect.length}}/{{a.total}} au premier essai<span v-if="a.level===4"> · {{a.hintMode?'avec indice':'sans indice'}}</span></p><p v-if="missedWords(a).length">À revoir au premier essai : {{missedWords(a).join(' · ')}}</p></details></div>
      </template>
    </template>
    <template v-else-if="state==='import'">
      <button class="text-button" :disabled="busy" @click="catalog">← Tous les paquets</button>
      <div class="page-intro"><h1 tabindex="-1">Importer des flashcards</h1><p>{{demo?'Teste les paquets dans le navigateur, sans publication ni conservation après rechargement.':'Publie un ou plusieurs paquets de cartes et de phrases pour les comptes connectés.'}}</p></div>
      <div class="admin-card"><label for="flash-file">Fichier JSON (5 Mio maximum)</label><input id="flash-file" type="file" accept=".json,application/json" :disabled="busy" @change="file"/>
        <label for="flash-json">Ou coller le JSON</label><textarea id="flash-json" v-model="importText" rows="6" :disabled="busy" @input="++fileGeneration;importPreview=undefined;error='';notice=''"/>
        <button class="secondary-button" :disabled="busy||!importText.trim()" @click="validateImport">Vérifier</button>
      </div>
      <p v-if="notice" class="success-state" role="status">{{notice}}</p><p v-if="error" class="error-state" role="alert">{{error}}</p>
      <div v-if="importPreview" class="admin-card"><h2>{{importPreview.decks.length}} paquets prêts</h2><details v-for="d in importPreview.decks" :key="d.id"><summary>{{d.title}} — {{d.cards.length}} cartes</summary><p v-for="c in d.cards" :key="c.id">{{c.en.join(' / ')}} : {{c.fr.join(' / ')}} ({{c.examples.length}} phrases)</p></details>
        <button class="primary-button" :disabled="busy" @click="publish">{{busy?'Chargement…':demo?'Charger dans la démo':'Publier les paquets'}}</button>
      </div>
    </template>
  </section>
</template>
