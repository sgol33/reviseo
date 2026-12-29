/**
 * Génère un aperçu autonome du prototype local en utilisant les artefacts Vite.
 * Il ne s'agit pas d'une PWA et il n'est pas destiné au déploiement.
 * Cette commande suppose que le build actuel est composé d'un JS et d'un CSS
 * sans imports dynamiques ni ressources externes.
 */
import { readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { dirname, resolve } from 'node:path'

const dist = fileURLToPath(new URL('../dist/', import.meta.url))
const input = resolve(dist, 'index.html')
let html = await readFile(input, 'utf8')
const scriptTag = html.match(/<script\b[^>]*\bsrc="([^"]+)"[^>]*><\/script>/i)
const styleTag = html.match(/<link\b[^>]*\brel="stylesheet"[^>]*\bhref="([^"]+)"[^>]*>/i)
if (!scriptTag || !styleTag) {
  throw new Error('Le build doit contenir un script et une feuille de style.')
}
const js = await readFile(resolve(dirname(input), scriptTag[1]), 'utf8')
const css = await readFile(resolve(dirname(input), styleTag[1]), 'utf8')
if (/\bimport\s*\(/.test(js) || /<link\b[^>]*rel="modulepreload"/i.test(html)) {
  throw new Error('Le build utilise plusieurs modules ; utiliser npm run preview.')
}
html = html.replace(scriptTag[0], () => '<script type="module">\n' + js.replace(/<\/script/gi, '<\\/script') + '\n</script>')
html = html.replace(styleTag[0], () => '<style>\n' + css.replace(/<\/style/gi, '<\\/style') + '\n</style>')
const output = resolve(dist, 'preview.html')
await writeFile(output, html, 'utf8')
console.log('Aperçu autonome : ' + output)
