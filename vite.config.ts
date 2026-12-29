import { defineConfig, loadEnv } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_')
  const url = env.VITE_SUPABASE_URL
  const key = env.VITE_SUPABASE_PUBLISHABLE_KEY
  if (url || key) {
    if (!url || !key || !key.startsWith('sb_publishable_')) {
      throw new Error('Configuration Supabase incomplète ou clé non publiable. Utiliser uniquement une clé sb_publishable_.')
    }
    let endpoint: URL
    try { endpoint = new URL(url) }
    catch { throw new Error('URL Supabase non valide.') }
    if (endpoint.protocol !== 'https:' || !endpoint.hostname.endsWith('.supabase.co') ||
        endpoint.username || endpoint.password || endpoint.search || endpoint.hash || endpoint.pathname !== '/') {
      throw new Error('URL Supabase non valide : utiliser l’URL HTTPS du projet.')
    }
  }
  return { plugins: [vue()], base: './' }
})
