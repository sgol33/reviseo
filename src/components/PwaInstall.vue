<script setup lang="ts">
import { onMounted, onBeforeUnmount, ref } from 'vue'

interface InstallPromptEvent extends Event {
  prompt(): Promise<void>
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>
}

const promptEvent = ref<InstallPromptEvent | null>(null)
const iosInstructions = ref(false)
const showHelp = ref(false)
const installed = ref(false)

function handlePrompt(event: Event) {
  event.preventDefault()
  promptEvent.value = event as InstallPromptEvent
}
function handleInstalled() {
  installed.value = true
  promptEvent.value = null
  showHelp.value = false
}

onMounted(() => {
  if (!window.isSecureContext || !['https:', 'http:'].includes(location.protocol)) return
  installed.value = window.matchMedia('(display-mode: standalone)').matches ||
    Boolean((navigator as Navigator & { standalone?: boolean }).standalone)
  const isIos = /iPhone|iPad|iPod/.test(navigator.userAgent) ||
    (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)
  iosInstructions.value = isIos
  window.addEventListener('beforeinstallprompt', handlePrompt)
  window.addEventListener('appinstalled', handleInstalled)
})
onBeforeUnmount(() => {
  window.removeEventListener('beforeinstallprompt', handlePrompt)
  window.removeEventListener('appinstalled', handleInstalled)
})

async function install() {
  const event = promptEvent.value
  if (!event) {
    showHelp.value = !showHelp.value
    return
  }
  try {
    await event.prompt()
    const { outcome } = await event.userChoice
    if (outcome === 'accepted') installed.value = true
  } catch {
    // Le navigateur peut refuser un prompt devenu indisponible.
  } finally {
    promptEvent.value = null
  }
}
</script>

<template>
  <div v-if="!installed && (promptEvent || iosInstructions)" class="install-area">
    <button
      type="button"
      class="secondary-button install-button"
      :aria-expanded="iosInstructions && !promptEvent ? showHelp : undefined"
      @click="install"
    >Installer</button>
    <div v-if="showHelp" class="install-help" role="status">
      Dans le menu Partager de Safari, choisis « Sur l’écran d’accueil », puis Ajouter.
      <button type="button" class="text-button" @click="showHelp = false">Fermer</button>
    </div>
  </div>
</template>

<style scoped>
.install-area { position: relative; }
.install-button { min-height: 38px; padding: 8px 12px; font-size: .85rem; }
.install-help {
  position: absolute; z-index: 5; top: calc(100% + 10px); right: 0;
  width: min(280px, calc(100vw - 32px)); padding: 14px;
  background: #fff; border: 1px solid var(--line); border-radius: 12px;
  box-shadow: 0 6px 20px #183a211a; line-height: 1.5; font-size: .9rem;
}
.install-help .text-button { display: block; min-height: 36px; }
</style>
