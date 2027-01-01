import type { SupabaseClient } from '@supabase/supabase-js'
import { listStudents } from './progress.ts'
import type { StudentSummary } from '../engine/progress.ts'
import { validateFlashBundle, type FlashAttempt, type FlashBundle, type FlashDeck } from '../engine/flashcards.ts'

export interface FlashRepository {
  list(): Promise<FlashDeck[]>
  history(): Promise<FlashAttempt[]>
  save(attempt: FlashAttempt): Promise<void>
  publish(bundle: FlashBundle): Promise<void>
  students?(): Promise<StudentSummary[]>
  studentHistory?(userId: string): Promise<FlashAttempt[]>
}
export function cloudFlashRepository(client: SupabaseClient, userId: string): FlashRepository {
  return {
    async list() {
      const latest = new Map<string,FlashDeck>()
      const batch = 100
      for(let offset=0;;offset+=batch){
        const {data,error} = await client.from('flash_decks').select('deck').order('id').order('version',{ascending:false}).range(offset,offset+batch-1)
        if (error || !data) throw new Error('Paquets indisponibles. Vérifie que la migration flashcards est installée.')
        for (const row of data) if (!latest.has(row.deck.id)) latest.set(row.deck.id,validateFlashBundle({schemaVersion:1,decks:[row.deck]}).decks[0])
        if(data.length<batch)break
      }
      return [...latest.values()].sort((a,b)=>a.period.localeCompare(b.period,'fr')||Number(!!b.priority)-Number(!!a.priority)||a.title.localeCompare(b.title,'fr'))
    },
    students(){return listStudents(client)},
    studentHistory(id){return cloudFlashRepository(client,id).history()},
    async history() {
      // La RLS limite les lectures; ce filtre préserve l'espace personnel même pour l'admin.
      const all: FlashAttempt[] = []
      const batch = 500
      for (let offset=0;;offset+=batch) {
        const {data,error} = await client.from('flash_attempts').select('id,deck_key,level,hint_mode,total,first_correct,unresolved,seen,completed_at').eq('user_id',userId).order('completed_at',{ascending:false}).order('id').range(offset,offset+batch-1)
        if (error || !data) throw new Error('Historique flashcards indisponible.')
        all.push(...data.map(a=>({id:a.id,deckKey:a.deck_key,level:a.level,hintMode:a.hint_mode,total:a.total,firstCorrect:a.first_correct,unresolved:a.unresolved,seen:a.seen,completedAt:a.completed_at})))
        if(data.length<batch) return all
      }
    },
    async save(a) {
      const {error} = await client.from('flash_attempts').insert({id:a.id,user_id:userId,deck_key:a.deckKey,level:a.level,hint_mode:a.hintMode,total:a.total,first_correct:a.firstCorrect,unresolved:a.unresolved,seen:a.seen})
      if (error?.code==='23505') {
        const {data}=await client.from('flash_attempts').select('id').eq('id',a.id).eq('user_id',userId).maybeSingle()
        if (data) return
      }
      if(error) throw new Error('Impossible d’enregistrer la séance. Réessaie.')
    },
    async publish(bundle) {
      validateFlashBundle(bundle)
      const {error}=await client.from('flash_decks').insert(bundle.decks.map(deck=>({id:deck.id,version:deck.version,deck})))
      if(error) throw new Error(error.code==='23505'?'Un paquet de cette version existe déjà. Incrémente sa version avant de le republier.':'Import impossible. Vérifie les droits et la migration Supabase.')
    },
  }
}
