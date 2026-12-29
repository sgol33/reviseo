import { createApp } from 'vue'
import App from './App.vue'
import './styles/main.css'
import { registerServiceWorker } from './pwa/register.ts'

createApp(App).mount('#app')
registerServiceWorker()
