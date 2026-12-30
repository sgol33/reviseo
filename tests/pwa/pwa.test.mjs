import test from 'node:test'
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { runInNewContext } from 'node:vm'
import { fileURLToPath } from 'node:url'

const dist = new URL('../../dist/', import.meta.url)
const read = (file, encoding) => readFile(new URL(file, dist), encoding)
const workerCode = await read('sw.js', 'utf8')
const manifest = JSON.parse(await read('manifest.webmanifest', 'utf8'))

test('le manifeste est installable à un sous-chemin GitHub Pages', async () => {
  const base = new URL('https://example.github.io/reviseo/manifest.webmanifest')
  assert.equal(new URL(manifest.start_url, base).href, 'https://example.github.io/reviseo/')
  assert.equal(new URL(manifest.scope, base).href, 'https://example.github.io/reviseo/')
  assert.equal(manifest.display, 'standalone')
  assert.equal(manifest.lang, 'fr')
  assert.ok(manifest.icons.some(icon => icon.sizes === '192x192' && icon.purpose === 'any'))
  assert.ok(manifest.icons.some(icon => icon.sizes === '512x512' && icon.purpose === 'any'))
  assert.ok(manifest.icons.some(icon => icon.purpose === 'maskable'))
  for (const icon of manifest.icons) {
    const bytes = await read(icon.src)
    assert.equal(bytes.subarray(0, 8).toString('hex'), '89504e470d0a1a0a')
    const [width, height] = icon.sizes.split('x').map(Number)
    assert.equal(bytes.readUInt32BE(16), width)
    assert.equal(bytes.readUInt32BE(20), height)
  }
  const apple = await read('icons/apple-touch-icon.png')
  assert.equal(apple.readUInt32BE(16), 180)
  assert.equal(apple.readUInt32BE(20), 180)
  const html = await read('index.html', 'utf8')
  assert.match(html, /href="\.\/manifest\.webmanifest"/)
  assert.match(html, /href="\.\/icons\/apple-touch-icon\.png"/)
  assert.match(html, /src="\.\/assets\//)
})

function setupWorker(scope = 'https://example.github.io/reviseo/') {
  const listeners = new Map()
  const storage = new Map()
  const networkCalls = []
  let offline = false
  let claimed = false

  const keyOf = request => typeof request === 'string' ? request : request.url
  const caches = {
    async open(name) {
      if (!storage.has(name)) storage.set(name, new Map())
      const records = storage.get(name)
      return {
        async addAll(requests) {
          for (const request of requests) records.set(keyOf(request), new Response('cached shell:' + keyOf(request)))
        },
        async match(request) {
          return records.get(keyOf(request))?.clone()
        },
      }
    },
    async keys() { return Array.from(storage.keys()) },
    async delete(name) { return storage.delete(name) },
  }

  runInNewContext(workerCode, {
    URL, Request, Response, caches,
    self: {
      registration: { scope },
      clients: { async claim() { claimed = true } },
      addEventListener(type, handler) { listeners.set(type, handler) },
    },
    fetch: async request => {
      networkCalls.push(keyOf(request))
      if (offline) throw new Error('offline')
      return new Response('network:' + keyOf(request))
    },
  }, { filename: fileURLToPath(new URL('sw.js', dist)) })

  async function lifecycle(type) {
    let promise
    listeners.get(type)({ waitUntil(value) { promise = value } })
    await promise
  }

  function request(url, { method = 'GET', mode = 'same-origin' } = {}) {
    let response
    listeners.get('fetch')({
      request: { url, method, mode },
      respondWith(value) { response = value },
    })
    return response
  }
  return {
    storage, networkCalls, lifecycle, request,
    setOffline() { offline = true },
    isClaimed() { return claimed },
  }
}

test('installation : uniquement les fichiers publics déclarés et présents dans dist', async () => {
  const worker = setupWorker()
  await worker.lifecycle('install')
  assert.equal(worker.storage.size, 1)
  const records = [...worker.storage.values()][0]
  assert.ok(records.has('https://example.github.io/reviseo/index.html'))
  assert.ok(records.has('https://example.github.io/reviseo/manifest.webmanifest'))
  for (const url of records.keys()) {
    const path = new URL(url).pathname.replace('/reviseo/', '')
    assert.match(path, /^(index\.html|manifest\.webmanifest|assets\/[^?]+|icons\/[^?]+)$/)
    await read(path)
  }
  const html = await read('index.html', 'utf8')
  for (const match of html.matchAll(/(?:src|href)="\.\/([^"]+)"/g)) {
    assert.ok(records.has('https://example.github.io/reviseo/' + match[1]), 'Actif manquant : ' + match[1])
  }
})

test('activation : seuls les anciens caches du même périmètre sont supprimés', async () => {
  const worker = setupWorker()
  worker.storage.set('reviseo-shell:/reviseo/:old', new Map())
  worker.storage.set('reviseo-shell:/other/:old', new Map())
  worker.storage.set('other-site-cache', new Map())
  await worker.lifecycle('install')
  await worker.lifecycle('activate')
  assert.ok(worker.isClaimed())
  assert.equal(worker.storage.has('reviseo-shell:/reviseo/:old'), false)
  assert.equal(worker.storage.has('reviseo-shell:/other/:old'), true)
  assert.equal(worker.storage.has('other-site-cache'), true)
})

test('le service worker ignore les appels API, les requêtes privées et les POST', async () => {
  const worker = setupWorker()
  await worker.lifecycle('install')
  assert.equal(worker.request('https://project.supabase.co/rest/v1/quizzes'), undefined)
  assert.equal(worker.request('https://example.github.io/reviseo/results'), undefined)
  assert.equal(worker.request('https://example.github.io/reviseo/index.html?code=secret', { mode: 'navigate' }), undefined)
  assert.equal(worker.request('https://example.github.io/reviseo/index.html', { method: 'POST' }), undefined)
  assert.equal(worker.request('https://example.github.io/unautreprojet/'), undefined)
})

test('la navigation en ligne utilise le réseau et hors ligne le shell précaché', async () => {
  const worker = setupWorker()
  await worker.lifecycle('install')
  const url = 'https://example.github.io/reviseo/'
  assert.match(await (await worker.request(url, { mode: 'navigate' })).text(), /^network:/)
  worker.setOffline()
  assert.match(await (await worker.request(url, { mode: 'navigate' })).text(), /^cached shell:.*index\.html$/)
  assert.equal(worker.networkCalls.length, 2)
})

test('un actif précaché est servi sans nouvelle requête réseau', async () => {
  const worker = setupWorker()
  await worker.lifecycle('install')
  const url = 'https://example.github.io/reviseo/icons/icon-192.png'
  assert.match(await (await worker.request(url)).text(), /^cached shell:/)
  assert.equal(worker.networkCalls.length, 0)
  assert.equal(worker.request(url + '?private=1'), undefined)
})

test('les fontes KaTeX sont locales et précachées, sans CDN', async () => {
  const worker = setupWorker()
  await worker.lifecycle('install')
  const records = [...worker.storage.values()][0]
  const cssFiles = [...records.keys()].filter(url=>url.endsWith('.css'))
  let fontCount = 0
  for (const url of cssFiles) {
    const css = await read(new URL(url).pathname.replace('/reviseo/', ''), 'utf8')
    for (const match of css.matchAll(/url\((['"]?)([^)'"]+\.(?:woff2?|ttf))\1\)/g)) {
      const font = new URL(match[2],url).href
      assert.ok(records.has(font),'Fonte non précachée : '+font)
      fontCount++
    }
  }
  assert.ok(fontCount > 0,'Aucune fonte KaTeX détectée')
})
