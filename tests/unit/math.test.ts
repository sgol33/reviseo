import test from 'node:test'
import assert from 'node:assert/strict'
import { renderMathText, mathWarnings } from '../../src/presentation/math.ts'
import { parseQuizImport } from '../../src/engine/import.ts'
import example from '../fixtures/latex-quiz.json' with { type: 'json' }

test('texte ancien, prix et HTML non interprété restent inchangés', () => {
  const text = 'Un livre coûte 12 $. <img src=x onerror=alert(1)>'
  assert.deepEqual(renderMathText(text), [{kind:'text',text}])
})

test('formules en ligne et centrées : HTML et MathML accessibles', () => {
  const pieces = renderMathText(String.raw`Pour \(x^2\), calculer \[\frac{1}{2}\] puis répondre.`)
  assert.deepEqual(pieces.map(p=>p.kind),['text','math','text','math','text'])
  const inline=pieces[1], display=pieces[3]
  assert.ok(inline?.kind === 'math' && !inline.display && inline.html.includes('<msup>'))
  assert.ok(display?.kind === 'math' && display.display && display.html.includes('<mfrac>'))
  assert.match(display.html,/katex-mathml/)
  assert.match(display.html,/display="block"/)
})

test('les délimiteurs échappés ne sont pas interprétés', () => {
  const text = String.raw`Exemple littéral \\(x\\)`
  assert.deepEqual(renderMathText(text), [{kind:'text',text}])
})

test('syntaxe incomplète ou invalide : repli littéral sûr', () => {
  for (const text of [String.raw`\(\frac{1}\)`, String.raw`\[x`,String.raw`\)`,String.raw`\(\)`]) {
    assert.ok(renderMathText(text).some(p=>p.kind==='error'))
  }
  const recovered=renderMathText(String.raw`\(non fermé, \(x\)`)
  assert.equal(recovered[0]?.kind,'error')
  assert.equal(recovered[1]?.kind,'math')
})

test('commandes potentiellement dangereuses ou expansion infinie bloquées', () => {
  const attempts = [
    String.raw`\(\href{https://example.com}{X}\)`,
    String.raw`\(\includegraphics{https://example.com/a.png}\)`,
    String.raw`\(\htmlClass{foo}{X}\)`,
    String.raw`\(\def\x{\x}\x\)`,
    '\\('+'x'.repeat(2001)+'\\)',
  ]
  for (const text of attempts) assert.deepEqual(renderMathText(text),[{kind:'error',text}])
  const part=renderMathText(String.raw`\(\text{<img src=x onerror=alert(1)>}\)`)[0]
  assert.ok(part?.kind==='math')
  assert.doesNotMatch(part.html,/<img\b/i)
  assert.match(part.html,/&lt;img/)
})

test('le format JSON v2 reste compatible, toutes les formules de l’exemple sont valides', () => {
  const quiz = parseQuizImport(JSON.stringify(example))
  assert.deepEqual(mathWarnings(quiz),[])
  quiz.title = String.raw`\(\unknown\)`
  quiz.questions[0]!.explanation = String.raw`\[\frac{a}{b}`
  assert.deepEqual(mathWarnings(quiz), ['Titre','Question 1 : correction'])
})
