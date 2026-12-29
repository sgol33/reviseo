import type { SupabaseClient } from '@supabase/supabase-js'
import type { Quiz } from '../engine/types.ts'

export interface ImportResult { id: string; version: number; questionCount: number }

export async function publishQuiz(client: SupabaseClient, quiz: Quiz): Promise<ImportResult> {
  const { data, error } = await client.rpc('import_quiz', { p_quiz: quiz })
  if (error) {
    if (error.message.includes('ADMIN_REQUIRED') || error.code === '42501') throw new Error('Seul un administrateur peut publier un quiz.')
    if (error.message.startsWith('VERSION_CONFLICT:')) {
      throw new Error(`Le numéro de version est déjà utilisé ou incorrect. ${error.message.split(':')[1].trim()}. Vérifie le catalogue avant de réessayer.`)
    }
    if (error.message.includes('CHAPTER_CONFLICT')) throw new Error('Ce quiz existe dans un autre chapitre. Utilise un nouvel identifiant ou conserve son chapitre.')
    if (error.message.startsWith('INVALID_QUIZ:')) throw new Error(`Le serveur a refusé le quiz : ${error.message.slice(14).trim()}.`)
    throw new Error('Publication non confirmée. Vérifie le catalogue avant de réessayer.')
  }
  if (!data || data.id !== quiz.id || data.version !== quiz.version || data.questionCount !== quiz.questions.length) {
    throw new Error('Publication non confirmée. Vérifie le catalogue avant de réessayer.')
  }
  return data as ImportResult
}
