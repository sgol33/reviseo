import type { SupabaseClient } from '@supabase/supabase-js'
import type { StudentSummary, StudentProgress, StudentAttemptDetail } from '../engine/progress.ts'

function readError(error: { message?: string; code?: string } | null, fallback: string): Error {
  if (error?.code === '42501' || error?.message?.includes('ADMIN_REQUIRED')) {
    return new Error('Droits administrateur requis. Reconnecte-toi si nécessaire.')
  }
  return new Error(fallback)
}

export async function listStudents(client: SupabaseClient): Promise<StudentSummary[]> {
  const { data,error } = await client.rpc('list_students')
  if (error || !Array.isArray(data) || data.some(p =>
    !p || typeof p.userId !== 'string' || typeof p.displayName !== 'string')) {
    throw readError(error,'Impossible de charger la liste des élèves.')
  }
  return data as StudentSummary[]
}

export async function getStudentProgress(client: SupabaseClient, studentId: string): Promise<StudentProgress> {
  const { data,error } = await client.rpc('get_student_progress',{p_student_id: studentId})
  if (error || !data || data.studentId !== studentId ||
    !Array.isArray(data.attempts) || !Array.isArray(data.chapters) || !Array.isArray(data.skills) ||
    !Number.isInteger(data.attemptCount) || !Number.isInteger(data.quizCount) ||
    !Number.isInteger(data.correct) || !Number.isInteger(data.total)) {
    throw readError(error,'Impossible de charger la progression de cet élève.')
  }
  return data as StudentProgress
}

export async function getStudentAttempt(client: SupabaseClient, studentId: string, attemptId: string): Promise<StudentAttemptDetail> {
  const { data,error } = await client.rpc('get_student_attempt',{p_student_id: studentId,p_attempt_id: attemptId})
  if (error || !data || data.studentId !== studentId || data.result?.attemptId !== attemptId ||
    !Array.isArray(data.questions) || !Array.isArray(data.result.answers) ||
    data.questions.length !== data.result.total || data.result.answers.length !== data.result.total ||
    data.questions.some((q: {id: string}) => !data.result.answers.some((a: {questionId: string}) => a.questionId === q.id))) {
    throw readError(error,'Impossible de charger le détail de cette tentative.')
  }
  return data as StudentAttemptDetail
}
