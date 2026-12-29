/* Le build fournit REVISION et ASSET_PATHS. Ce worker ne met en cache que
   les artefacts statiques explicitement recensés lors de la compilation.
   Ni API, ni authentification, ni réponses élèves ne sont mises en cache. */
const scopeUrl = new URL(self.registration.scope)
const cachePrefix = 'reviseo-shell:' + scopeUrl.pathname + ':'
const cacheName = cachePrefix + REVISION
const allowedUrls = new Set(ASSET_PATHS.map(path => new URL(path, scopeUrl).href))
const entryUrl = new URL('index.html', scopeUrl)

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName)
    await cache.addAll(Array.from(allowedUrls, url => new Request(url, { cache: 'reload' })))
    // Ne pas activer de force : une tentative en cours ne doit pas être
    // interrompue au profit d'une mise à jour.
  })())
})

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const names = await caches.keys()
    await Promise.all(
      names.filter(name => name.startsWith(cachePrefix) && name !== cacheName)
        .map(name => caches.delete(name)),
    )
    await self.clients.claim()
  })())
})

self.addEventListener('fetch', event => {
  const request = event.request
  if (request.method !== 'GET') return
  const url = new URL(request.url)
  if (url.origin !== scopeUrl.origin) return

  // Navigation : réseau d'abord. La seule solution hors ligne est l'entrée
  // statique déjà précachée. Ne jamais sauvegarder les réponses réseau.
  const isEntry = url.pathname === scopeUrl.pathname || url.pathname === entryUrl.pathname
  if (request.mode === 'navigate' && isEntry && !url.search) {
    event.respondWith((async () => {
      try {
        return await fetch(request)
      } catch {
        const cache = await caches.open(cacheName)
        return (await cache.match(entryUrl.href)) ||
          new Response('Connexion nécessaire.', { status: 503, headers: { 'Content-Type': 'text/plain; charset=utf-8' } })
      }
    })())
    return
  }

  // Cache-first uniquement sur les URL précises du build.
  // Une requête inconnue (y compris locale ou avec paramètres) n'est pas interceptée.
  if (!allowedUrls.has(url.href)) return
  event.respondWith((async () => {
    const cache = await caches.open(cacheName)
    return (await cache.match(request)) || fetch(request)
  })())
})
