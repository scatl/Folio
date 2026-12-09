import { createApp } from 'vue'
import { setUnauthorizedHandler } from './api/client'
import App from './App.vue'
import { clearSession, loadSession } from './auth/session'
import { applyUiLocalePreference, i18n } from './i18n'
import router from './router'
import './style.css'

setUnauthorizedHandler(() => {
  clearSession()
  if (router.currentRoute.value.name !== 'login') {
    void router.replace({ name: 'login', query: { redirect: router.currentRoute.value.fullPath } })
  }
})

async function start() {
  const user = await loadSession()
  await applyUiLocalePreference(user?.uiLocale ?? null)
  createApp(App).use(i18n).use(router).mount('#app')
}

void start()
