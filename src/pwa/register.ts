/** Service worker de production ; ni le site de développement ni file://
 * ne doivent enregistrer le worker.
 */
export function registerServiceWorker(): void {
  if (
    !import.meta.env.PROD ||
    !window.isSecureContext ||
    !['http:', 'https:'].includes(window.location.protocol) ||
    !('serviceWorker' in navigator)
  ) return

  const register = () => {
    const workerUrl = new URL('./sw.js', document.baseURI)
    const scope = new URL('./', document.baseURI)
    void navigator.serviceWorker.register(workerUrl, {
      scope: scope.href,
      updateViaCache: 'none',
    }).catch(error => {
      // Un refus d'installation ne bloque pas les quiz dans le navigateur.
      console.warn('Installation PWA non disponible :', error)
    })
  }
  if (document.readyState === 'complete') register()
  else window.addEventListener('load', register, { once: true })
}
