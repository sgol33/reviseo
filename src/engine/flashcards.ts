export type FlashLevel = 1 | 2 | 3 | 4
export interface Cloze { id: string; text: string; answers: string[]; hint?: string }
export interface FlashCard { id: string; en: string[]; fr: string[]; examples: Cloze[]; note?: string }
export interface FlashDeck { id: string; version: number; period: string; title: string; subject: string; educationLevel: string; priority?: boolean; cards: FlashCard[] }
export interface FlashBundle { schemaVersion: 1; decks: FlashDeck[] }
export interface FlashAttempt {
  id: string; deckKey: string; level: FlashLevel; completedAt: string; total: number;
  firstCorrect: string[]; unresolved: string[]; seen: Record<string, string[]>;
  hintMode: boolean;
}
export interface FlashItem { key: string; card: FlashCard; deck: FlashDeck }
export interface FlashQuestion { item: FlashItem; direction: 'en-fr' | 'fr-en'; prompt: string; answers: string[]; choices: string[]; example?: Cloze; hint?: string }
export const levelLabels = ['Flashcards', 'QCM', 'Écrire en anglais', 'Phrases à trous'] as const
const idPattern = /^[a-z0-9][a-z0-9_-]{0,79}$/
export const normalizeAnswer = (s: string) => s.normalize('NFKC').toLowerCase().replace(/[‘’]/g, "'").replace(/[‐‑–]/g, '-').trim().replace(/\s+/g,' ')
export const matches = (answer: string, accepted: string[]) => !!normalizeAnswer(answer) && accepted.some(a => normalizeAnswer(a) === normalizeAnswer(answer))
export const deckKey = (deck: FlashDeck) => `${deck.id}@${deck.version}`
export function selectionKey(decks: FlashDeck[]) { return decks.map(deckKey).sort().join('+') }
export function itemsFor(decks: FlashDeck[]): FlashItem[] {
  return decks.flatMap(deck => deck.cards.map(card => ({ deck, card, key: `${deckKey(deck)}:${card.id}` })))
}
const validText = (x: unknown, max = 500): x is string => typeof x === 'string' && x.trim().length > 0 && x.length <= max
const validStrings = (x: unknown): x is string[] => Array.isArray(x) && x.length >= 1 && x.length <= 30 && x.every(s => validText(s, 250)) && new Set(x.map(normalizeAnswer)).size === x.length
const isObject = (x: unknown): x is Record<string, unknown> => !!x && typeof x === 'object' && !Array.isArray(x)
const validId = (x: unknown): x is string => typeof x === 'string' && idPattern.test(x)
export function validateFlashBundle(value: unknown): FlashBundle {
  if (!isObject(value) || value.schemaVersion !== 1 || !Array.isArray(value.decks) || !value.decks.length || value.decks.length > 50) throw new Error('Format flashcards invalide (schemaVersion 1, 1 à 50 paquets).')
  const keys = new Set<string>()
  for (const deck of value.decks) {
    if (!isObject(deck) || !validId(deck.id) || !Number.isInteger(deck.version) || Number(deck.version) < 1 ||
      !validText(deck.title, 150) || !validText(deck.period, 80) || !validText(deck.subject, 80) || !validText(deck.educationLevel,80) ||
      (deck.priority !== undefined && typeof deck.priority !== 'boolean') || !Array.isArray(deck.cards) || !deck.cards.length || deck.cards.length > 250) throw new Error('Paquet invalide : identifiant, version, période, matière, titre ou cartes.')
    if (keys.has(String(deck.id))) throw new Error('Identifiant de paquet en double : '+deck.id)
    keys.add(String(deck.id))
    const cards = new Set<string>()
    for (const card of deck.cards) {
      if (!isObject(card) || !validId(card.id) || cards.has(card.id) || !validStrings(card.en) || !validStrings(card.fr) ||
        (card.note !== undefined && !validText(card.note)) || !Array.isArray(card.examples) || !card.examples.length || card.examples.length > 50)
        throw new Error('Carte invalide ou en double dans '+deck.id+': '+(isObject(card) ? card.id : ''))
      cards.add(card.id)
      const examples = new Set<string>(), texts = new Set<string>()
      for (const example of card.examples) {
        if (!isObject(example) || !validId(example.id) || examples.has(example.id) || !validText(example.text) ||
          example.text.split('_____').length !== 2 || texts.has(normalizeAnswer(example.text)) || !validStrings(example.answers) ||
          (example.hint !== undefined && !validText(example.hint,250))) throw new Error('Phrase invalide ou en double : '+deck.id+' / '+card.id)
        examples.add(example.id); texts.add(normalizeAnswer(example.text))
      }
    }
  }
  return value as unknown as FlashBundle
}
export function shuffle<T>(values: readonly T[], rng = Math.random): T[] {
  const result = [...values]
  for (let i=result.length-1;i>0;i--) { const j=Math.floor(rng()*(i+1)); [result[i],result[j]]=[result[j],result[i]] }
  return result
}
export function chooseExample(card: FlashCard, seen: string[], rng = Math.random): Cloze {
  const unused = card.examples.filter(e=>!seen.includes(e.id))
  if (unused.length) return shuffle(unused,rng)[0]
  // Lorsqu'un cycle est épuisé, la phrase la moins récemment vue est prioritaire.
  const oldest = [...card.examples].sort((a,b)=>seen.lastIndexOf(a.id)-seen.lastIndexOf(b.id))
  return oldest[0]
}
export function priorSeen(history: FlashAttempt[], key: string): string[] {
  return [...history].sort((a,b)=>a.completedAt.localeCompare(b.completedAt)).flatMap(a=>a.seen[key]??[])
}
export function makeQuestion(item: FlashItem, pool: FlashItem[], level: FlashLevel, seen: string[], rng = Math.random): FlashQuestion {
  const direction = level >= 3 || rng()<0.5 ? 'fr-en' : 'en-fr'
  const source = direction === 'fr-en' ? 'fr' : 'en'
  const target = direction === 'fr-en' ? 'en' : 'fr'
  const answers = item.card[target]
  const q: FlashQuestion = { item, direction, prompt: shuffle(item.card[source],rng)[0], answers, choices: [] }
  if (level===4) {
    const example = chooseExample(item.card,seen,rng)
    return { ...q, prompt: example.text, answers: example.answers, example, hint: example.hint ?? item.card.fr[0] }
  }
  if (level===2) {
    const unique = new Set(answers.map(normalizeAnswer))
    const wrong: string[] = []
    for (const candidate of [...shuffle(pool.filter(x=>x.deck.id===item.deck.id),rng),...shuffle(pool.filter(x=>x.deck.id!==item.deck.id),rng)]) {
      if (candidate.key===item.key || candidate.card[target].some(a=>unique.has(normalizeAnswer(a))) ||
        candidate.card[source].some(a=>matches(a,item.card[source]))) continue
      wrong.push(candidate.card[target][0]); candidate.card[target].forEach(a=>unique.add(normalizeAnswer(a)))
      if (wrong.length===3) break
    }
    q.choices = shuffle([shuffle(answers,rng)[0],...wrong],rng)
  }
  return q
}
export interface FlashRound { queue: FlashItem[]; first: Record<string, boolean>; unresolved: string[] }
export function startRound(items: FlashItem[], rng = Math.random): FlashRound { return { queue: shuffle(items,rng), first: {}, unresolved: [] } }
export function recordAnswer(round: FlashRound, correct: boolean): FlashRound {
  const [item,...rest] = round.queue
  if (!item) return round
  const first = {...round.first}
  if (!Object.hasOwn(first,item.key)) first[item.key] = correct
  const unresolved = round.unresolved.filter(k=>k!==item.key)
  if (!correct) unresolved.push(item.key)
  return { first, unresolved, queue: correct ? rest : [...rest,item] }
}
export function percentage(attempt: FlashAttempt) { return Math.floor(100*attempt.firstCorrect.length/attempt.total) }
export function medal(p: number) { return p===100?'Platine':p>=90?'Or':p>=80?'Argent':p>=60?'Bronze':'En apprentissage' }
export function bestScore(history: FlashAttempt[], key: string, level: FlashLevel, hintMode?: boolean): number | null {
  const attempts = history.filter(a=>a.deckKey===key && a.level===level && (hintMode===undefined || a.hintMode===hintMode))
  return attempts.length ? Math.max(...attempts.map(percentage)) : null
}
export function localDay(iso: string) { return new Intl.DateTimeFormat('fr-CA',{timeZone:'Europe/Paris',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date(iso)) }
export function diamond(history: FlashAttempt[], key: string): boolean {
  return ([3,4] as const).every(level => new Set(history.filter(a=>a.deckKey===key && a.level===level && percentage(a)===100 && (level!==4 || !a.hintMode)).map(a=>localDay(a.completedAt))).size>=2)
}

/** Scores de chapitre y compris ceux obtenus lors d'une révision de plusieurs paquets. */
export function projectHistory(history: FlashAttempt[], decks: FlashDeck[]): FlashAttempt[] {
  const keys=decks.map(deckKey), key=selectionKey(decks)
  const total=itemsFor(decks).length
  const allowed=new Set(itemsFor(decks).map(i=>i.key))
  return history.filter(a=>keys.every(k=>a.deckKey.split('+').includes(k))).map(a=>({
    ...a,deckKey:key,total,firstCorrect:a.firstCorrect.filter(k=>allowed.has(k)),unresolved:a.unresolved.filter(k=>allowed.has(k)),
  }))
}
export function nearlyCorrect(answer: string, accepted: string[]): boolean {
  const a=normalizeAnswer(answer)
  if(a.length<3||matches(answer,accepted))return false
  return accepted.some(value=>{
    const b=normalizeAnswer(value)
    if(Math.abs(a.length-b.length)>1)return false
    const [short,long]=a.length<=b.length?[a,b]:[b,a]
    if(short.length===long.length){
      const diff=[...short].map((c,i)=>c!==long[i]?i:-1).filter(i=>i>=0)
      return diff.length===1 || (diff.length===2&&diff[1]===diff[0]+1&&short[diff[0]]===long[diff[1]]&&short[diff[1]]===long[diff[0]])
    }
    for(let i=0;i<long.length;i++)if(long.slice(0,i)+long.slice(i+1)===short)return true
    return false
  })
}
