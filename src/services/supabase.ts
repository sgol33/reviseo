import { createClient } from '@supabase/supabase-js'
import type { Profile } from '../engine/types.ts'

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string | undefined

// Le build refuse une configuration partielle ou une clé secrète.
export const supabase = url && key
  ? createClient(url, key, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false },
    })
  : null

export async function getProfile(userId: string): Promise<Profile> {
  if (!supabase) throw new Error('Supabase non configuré.')
  const { data, error } = await supabase.from('profiles')
    .select('user_id, role, display_name').eq('user_id', userId).maybeSingle()
  if (error || !data || !['student', 'teacher', 'admin'].includes(data.role)) {
    throw new Error('Ton profil n’est pas encore disponible. Contacte l’administrateur.')
  }
  return { userId: data.user_id, role: data.role, displayName: data.display_name }
}
