/** Après Vite : construit un service worker révisé à partir du contenu du
 * build. Pas de dépendance supplémentaire ni de liste de noms hashés manuelle.
 */
import { readdir, readFile, writeFile } from 'node:fs/promises'
import { createHash } from 'node:crypto'
import { fileURLToPath } from 'node:url'
import { resolve } from 'node:path'

const project = fileURLToPath(new URL('../', import.meta.url))
const dist = resolve(project, 'dist')

async function collect(folder, prefix) {
  const files = []
  for (const entry of await readdir(folder, { withFileTypes: true })) {
    const relative = prefix + entry.name
    if (entry.isDirectory()) files.push(...await collect(resolve(folder, entry.name), relative + '/'))
    else if (entry.isFile()) files.push(relative)
  }
  return files
}

// Seuls les actifs publics générés et les icônes nécessaires à l'installation.
// Aucun fichier de contenu privé ne doit être placé dans public/ ou distribué
// par Vite ; les futurs quiz connectés seront lus via l'API Supabase.
const assets = [
  'index.html',
  'manifest.webmanifest',
  ...await collect(resolve(dist, 'assets'), 'assets/'),
  ...await collect(resolve(dist, 'icons'), 'icons/'),
].sort()

const template = await readFile(resolve(project, 'src/pwa/service-worker.js'), 'utf8')
const hash = createHash('sha256').update(template)
for (const path of assets) hash.update(path).update(await readFile(resolve(dist, path)))
const revision = hash.digest('hex').slice(0, 20)

const generated = [
  '// Généré automatiquement. Ne pas modifier.',
  'const REVISION = ' + JSON.stringify(revision) + ';',
  'const ASSET_PATHS = ' + JSON.stringify(assets) + ';',
  template,
].join('\n')
await writeFile(resolve(dist, 'sw.js'), generated, 'utf8')
console.log('PWA : ' + assets.length + ' fichiers statiques précachés (révision ' + revision + ').')
