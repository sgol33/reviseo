import Ajv, { type ErrorObject } from 'ajv'
import schema from '../../content/schema/quiz.schema.json' with { type: 'json' }
import type { Quiz } from './types.ts'
import { assertQuizConsistency } from './quiz.ts'

const ajv = new Ajv({ allErrors: true })
const validate = ajv.compile<Quiz>(schema)

function explain(error: ErrorObject): string {
  const p = error.params
  switch (error.keyword) {
    case 'required': return `champ obligatoire manquant : « ${p.missingProperty} »`
    case 'additionalProperties': return `champ non autorisé : « ${p.additionalProperty} »`
    case 'type': {
      const types: Record<string, string> = { object: 'un objet', array: 'un tableau', string: 'du texte', integer: 'un entier', number: 'un nombre', boolean: 'un booléen', null: 'null' }
      return `doit être ${types[p.type] ?? p.type}`
    }
    case 'enum': return `valeurs autorisées : ${JSON.stringify(p.allowedValues)}`
    case 'oneOf': return 'le type de question et ses champs doivent correspondre à un seul format'
    case 'if': return 'format incompatible avec la version de schéma'
    case 'const': return `valeur attendue : ${JSON.stringify(p.allowedValue)}`
    case 'minimum': return `doit être supérieur ou égal à ${p.limit}`
    case 'maximum': return `doit être inférieur ou égal à ${p.limit}`
    case 'minLength': return `au moins ${p.limit} caractère(s) requis`
    case 'maxLength': return `au maximum ${p.limit} caractères autorisés`
    case 'minItems': return `au moins ${p.limit} élément(s) requis`
    case 'maxItems': return `au maximum ${p.limit} éléments autorisés`
    case 'uniqueItems': return 'les éléments doivent être distincts'
    case 'pattern': return p.pattern === '\\S' ? 'le texte ne doit pas être vide' : 'identifiant invalide (minuscules, chiffres, tirets ou underscores)'
    default: return 'valeur non conforme au format attendu'
  }
}

export function validateQuiz(value: unknown): Quiz {
  if (!validate(value)) {
    const details = validate.errors?.map(
      error => `${error.instancePath || '/'} : ${explain(error)}`,
    ).join('; ')
    throw new Error(`Format de quiz non valide. ${details ?? ''}`)
  }
  assertQuizConsistency(value)
  return value
}
