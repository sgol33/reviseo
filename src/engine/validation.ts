import Ajv from 'ajv'
import schema from '../../content/schema/quiz.schema.json' with { type: 'json' }
import type { Quiz } from './types.ts'
import { assertQuizConsistency } from './quiz.ts'

const ajv = new Ajv({ allErrors: true })
const validate = ajv.compile<Quiz>(schema)

export function validateQuiz(value: unknown): Quiz {
  if (!validate(value)) {
    const details = validate.errors?.map(
      error => `${error.instancePath || '/'} : ${error.message}`,
    ).join('; ')
    throw new Error(`Format de quiz non valide. ${details ?? ''}`)
  }
  assertQuizConsistency(value)
  return value
}
