import katex from 'katex'
import type { Quiz } from '../engine/types.ts'

export type MathPart =
  | { kind: 'text'; text: string }
  | { kind: 'math'; html: string; display: boolean }
  | { kind: 'error'; text: string }

/** Les deux délimiteurs LaTeX explicites ne changent pas le sens du texte ancien
 * (notamment les symboles $). Seul KaTeX génère le HTML. */
function renderFormula(source: string, original: string, display: boolean): MathPart {
  if (!source.trim() || source.length > 2000) return { kind: 'error', text: original }
  try {
    let rejected = false
    const html = katex.renderToString(source, {
      displayMode: display,
      output: 'htmlAndMathml',
      throwOnError: true,
      strict: 'error',
      trust: () => { rejected = true; return false },
      maxExpand: 200,
      maxSize: 20,
    })
    return rejected ? { kind: 'error', text: original } : { kind: 'math', html, display }
  } catch {
    return { kind: 'error', text: original }
  }
}

export function renderMathText(text: string): MathPart[] {
  const parts: MathPart[] = []
  // Une ouverture/fermeture non appariée reste visible et signalée, sans
  // engloutir le texte qui suit ni empêcher la correction d'un ancien quiz.
  const delimiters = /\\([()[\]])/g
  let offset = 0
  let match: RegExpExecArray | null
  let opening: { index: number; display: boolean } | null = null
  const plain = (end: number) => {
    if (end > offset) parts.push({ kind: 'text', text: text.slice(offset,end) })
  }
  while ((match = delimiters.exec(text)) !== null) {
    // Une suite paire d'antislashs représente un délimiteur littéral.
    let slashes = 1
    while (text[match.index-slashes] === '\\') slashes++
    if (slashes % 2 === 0) continue
    const token = match[1]
    if (token === '(' || token === '[') {
      if (opening) {
        parts.push({ kind: 'error', text: text.slice(opening.index,match.index) })
      } else {
        plain(match.index)
      }
      opening = { index: match.index, display: token === '[' }
      offset = match.index
    } else if (opening && token === (opening.display ? ']' : ')')) {
      const end = match.index+2
      parts.push(renderFormula(text.slice(opening.index+2,match.index),text.slice(opening.index,end),opening.display))
      opening = null
      offset = end
    } else if (!opening) {
      plain(match.index)
      parts.push({ kind: 'error', text: match[0] })
      offset = match.index+2
    }
  }
  if (opening) parts.push({kind:'error',text:text.slice(opening.index)})
  else plain(text.length)
  return parts
}

/** Contrôle de présentation pendant l'import : le schéma et le serveur ne
 * dépendent pas de KaTeX. Les anciens contenus restent lisibles. */
export function mathWarnings(quiz: Quiz): string[] {
  const warnings: string[] = []
  const check = (text: string | undefined, label: string) => {
    if (text && renderMathText(text).some(p => p.kind === 'error')) warnings.push(label)
  }
  check(quiz.title,'Titre')
  check(quiz.description,'Description')
  for (const [index,q] of quiz.questions.entries()) {
    const label = `Question ${index+1}`
    check(q.prompt,`${label} : énoncé`)
    if (q.type === 'single_choice' || q.type === 'multiple_choice') {
      for (const [i,o] of q.options.entries()) check(o.text,`${label} : choix ${i+1}`)
    }
    check(q.explanation,`${label} : correction`)
  }
  return warnings
}
