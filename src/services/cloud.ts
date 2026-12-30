import type { SupabaseClient } from '@supabase/supabase-js'
import type { AttemptSummary, PublicQuiz, QuizResult, QuizSummary } from '../engine/types.ts'
import type { QuizRepository } from './repository.ts'

function submissionError(message: string): Error {
  if (message.includes('AUTH_REQUIRED')) return new Error('Reconnecte-toi pour enregistrer ta tentative.')
  if (message.includes('QUIZ_NOT_AVAILABLE')) return new Error('Ce quiz n’est plus disponible dans cette version. Reviens au catalogue.')
  if (message.includes('DRAW_REQUIRED') || message.includes('DRAW_EXPIRED')) return new Error('Ce tirage a été remplacé ou a expiré. Reviens au catalogue pour recommencer.')
  if (message.includes('ATTEMPT_ID_CONFLICT')) return new Error('Cette tentative existe déjà. Recommence le quiz.')
  if (message.includes('INVALID_ANSWERS')) return new Error('Les réponses sont invalides. Recommence le quiz.')
  return new Error('Impossible d’enregistrer la tentative. Vérifie ta connexion et réessaie.')
}

export function createCloudRepository(client: SupabaseClient): QuizRepository {
  return {
    async list() {
      const { data, error } = await client.rpc('get_catalog_v3')
      if (error || !Array.isArray(data)) throw new Error('Impossible de charger le catalogue. Réessaie.')
      return data as QuizSummary[]
    },
    async get(id, version, attemptId, drawCount) {
      const { data, error } = drawCount === undefined
        ? await client.rpc('get_quiz_v2', { p_quiz_id: id, p_version: version })
        : await client.rpc('start_quiz_draw', { p_attempt_id: attemptId, p_quiz_id: id, p_version: version })
      if (error || !data || data.id !== id || data.version !== version ||
          !Array.isArray(data.questions) || !data.questions.length ||
          (drawCount !== undefined && (data.questions.length !== drawCount || data.drawCount !== drawCount))) {
        throw new Error('Ce quiz est indisponible. Actualise le catalogue.')
      }
      return data as PublicQuiz
    },
    async submit(attemptId, quiz, answers) {
      const { data, error } = await client.rpc('submit_quiz', {
        p_attempt_id: attemptId, p_quiz_id: quiz.id, p_version: quiz.version, p_answers: answers,
      })
      if (error) throw submissionError(error.message)
      if (!data || data.attemptId !== attemptId || data.quizId !== quiz.id ||
          data.quizVersion !== quiz.version || data.total !== quiz.questions.length ||
          !Array.isArray(data.answers) || data.answers.length !== quiz.questions.length) {
        throw new Error('La correction reçue est incomplète. Réessaie.')
      }
      return data as QuizResult
    },
    async history(userId) {
      // Même un administrateur ne voit ici que ses propres tentatives.
      // L'isolation de tous les résultats est imposée en plus par la RLS.
      const { data, error } = await client.from('attempts')
        .select('id, quiz_id, quiz_version, quiz_title, score, total, completed_at')
        .eq('user_id', userId).order('completed_at', { ascending: false }).limit(50)
      if (error || !data) throw new Error('Impossible de charger ton historique. Réessaie.')
      return data.map(row => ({
        id: row.id, quizId: row.quiz_id, quizVersion: row.quiz_version,
        title: row.quiz_title, score: row.score, total: row.total, completedAt: row.completed_at,
      })) as AttemptSummary[]
    },
  }
}
