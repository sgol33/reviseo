import { validateQuiz } from './validation.ts'
import type { Quiz } from './types.ts'

export const MAX_IMPORT_BYTES = 1024 * 1024

/** Aucun contenu n'est conservé dans le stockage local ni envoyé avant validation. */
export function parseQuizImport(text: string): Quiz {
  if (new TextEncoder().encode(text).length > MAX_IMPORT_BYTES) {
    throw new Error('Le fichier dépasse la limite de 1 Mio.')
  }
  let value: unknown
  try { value = JSON.parse(text.replace(/^\uFEFF/, '')) }
  catch { throw new Error('Le fichier ne contient pas un JSON valide.') }
  return validateQuiz(value)
}
