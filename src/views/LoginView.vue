<script setup lang="ts">
import { ref } from 'vue'
defineProps<{ busy: boolean; error: string }>()
const emit = defineEmits<{ login: [email: string, password: string] }>()
const email = ref('')
const password = ref('')
function submit() {
  emit('login', email.value.trim(), password.value)
}
</script>

<template>
  <section class="auth-screen">
    <div class="auth-card">
      <h1 tabindex="-1">Connexion</h1>
      <p class="muted">Connecte-toi à ton espace de révision.</p>
      <form class="auth-form" @submit.prevent="submit">
        <label for="email">Adresse e-mail</label>
        <input id="email" v-model="email" type="email" autocomplete="username" required :disabled="busy" />
        <label for="password">Mot de passe</label>
        <input id="password" v-model="password" type="password" autocomplete="current-password" required :disabled="busy" />
        <p v-if="error" class="inline-error" role="alert">{{ error }}</p>
        <button type="submit" class="primary-button" :disabled="busy">{{ busy ? 'Connexion…' : 'Se connecter' }}</button>
      </form>
      <p class="auth-help muted">Pas encore de compte ? Contacte l’administrateur.</p>
    </div>
  </section>
</template>
