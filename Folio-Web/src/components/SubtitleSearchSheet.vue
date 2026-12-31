<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  downloadSubtitle,
  getOpenSubtitlesSession,
  loginOpenSubtitles,
  logoutOpenSubtitles,
  searchSubtitles,
} from '../api/client'
import type { OpenSubtitlesSearchHit, OpenSubtitlesSession } from '../api/types'
import FolioSelect from './FolioSelect.vue'
import { localizeMessage } from '../i18n'
import { UI_LOCALES } from '../lib/uiLocale'

const props = defineProps<{ fileId: number }>()
const emit = defineEmits<{ applied: [name: string] }>()
const { t, locale } = useI18n()

const language = ref(String(locale.value))
const languageOptions = computed(() => UI_LOCALES.map((item) => ({ id: item.code, label: item.label })))
const items = ref<OpenSubtitlesSearchHit[]>([])
const loading = ref(false)
const error = ref<string | null>(null)
const downloadingId = ref<number | null>(null)
const session = ref<OpenSubtitlesSession>({ loggedIn: false, username: null })
const needLogin = ref(false)
const username = ref('')
const password = ref('')
const loggingIn = ref(false)
let pending: { fileId: number; language: string | null } | null = null

function hitTitle(hit: OpenSubtitlesSearchHit) {
  return hit.releaseName?.trim() || hit.title?.trim() || hit.fileName?.trim() || String(hit.fileId)
}

function hitMeta(hit: OpenSubtitlesSearchHit) {
  return [hit.language, t('player.downloadsN', { n: hit.downloadCount })].filter(Boolean).join(' · ')
}

async function loadSession() {
  try {
    session.value = await getOpenSubtitlesSession()
  } catch {
    session.value = { loggedIn: false, username: null }
  }
}

async function search() {
  if (!props.fileId) return
  loading.value = true
  error.value = null
  needLogin.value = false
  try {
    const result = await searchSubtitles(props.fileId, language.value)
    items.value = result.items
  } catch (e) {
    items.value = []
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.openSubtitlesSearchFailed')
  } finally {
    loading.value = false
  }
}

async function applyDownload(osFileId: number, lang: string | null) {
  const result = await downloadSubtitle(props.fileId, osFileId, lang)
  if (result.loginRequired) {
    pending = { fileId: osFileId, language: lang }
    needLogin.value = true
    return false
  }
  if (result.name) {
    emit('applied', result.name)
    return true
  }
  return false
}

async function download(hit: OpenSubtitlesSearchHit) {
  downloadingId.value = hit.fileId
  error.value = null
  try {
    await applyDownload(hit.fileId, hit.language)
  } catch (e) {
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.openSubtitlesDownloadFailed')
  } finally {
    downloadingId.value = null
  }
}

async function login() {
  loggingIn.value = true
  error.value = null
  try {
    session.value = await loginOpenSubtitles(username.value.trim(), password.value)
    password.value = ''
    needLogin.value = false
    const next = pending
    pending = null
    if (next) {
      downloadingId.value = next.fileId
      await applyDownload(next.fileId, next.language)
    }
  } catch (e) {
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.openSubtitlesLoginFailed')
  } finally {
    loggingIn.value = false
    downloadingId.value = null
  }
}

async function logout() {
  try {
    session.value = await logoutOpenSubtitles()
  } catch {
    session.value = { loggedIn: false, username: null }
  }
}

onMounted(() => {
  void loadSession()
  void search()
})
watch(language, () => void search())
</script>

<template>
  <div class="os-search">
    <label class="os-field">
      <span>{{ t('player.searchLanguage') }}</span>
      <FolioSelect v-model="language" inline :options="languageOptions" />
    </label>
    <p v-if="loading" class="os-status">{{ t('player.searching') }}</p>
    <p v-else-if="error" class="os-status warn">{{ error }}</p>
    <p v-else-if="!items.length" class="os-status">{{ t('player.noSubtitleResults') }}</p>
    <div v-if="needLogin" class="os-login">
      <p class="os-hint">{{ t('player.openSubtitlesLoginHint') }}</p>
      <input v-model="username" type="text" autocomplete="username" :placeholder="t('login.username')" />
      <input
        v-model="password"
        type="password"
        autocomplete="current-password"
        :placeholder="t('login.password')"
        @keydown.enter="login"
      />
      <button type="button" class="os-submit" :disabled="loggingIn || !username.trim() || !password" @click="login">
        {{ loggingIn ? t('login.submitting') : t('player.openSubtitlesLogin') }}
      </button>
    </div>
    <button
      v-for="hit in items"
      v-show="!loading"
      :key="hit.fileId"
      type="button"
      class="os-hit"
      :disabled="downloadingId != null"
      @click="download(hit)"
    >
      <strong>{{ downloadingId === hit.fileId ? t('player.downloadingSubtitle') : hitTitle(hit) }}</strong>
      <small>{{ hitMeta(hit) }}</small>
    </button>
    <p class="os-credit">{{ t('player.openSubtitlesCredit') }}</p>
    <button v-if="session.loggedIn" type="button" class="os-logout" @click="logout">
      {{ t('player.openSubtitlesLogout') }}{{ session.username ? ` · ${session.username}` : '' }}
    </button>
  </div>
</template>

<style scoped>
.os-search {
  display: flex;
  min-height: 0;
  flex: 1 1 auto;
  flex-direction: column;
  overflow: auto;
}

.os-field {
  position: relative;
  z-index: 2;
  display: grid;
  gap: 0.35rem;
  margin: 0.35rem 1rem 0.55rem;
  color: rgba(255, 255, 255, 0.72);
  font-size: 0.78rem;
}

.os-login input {
  width: 100%;
  padding: 0.55rem 0.7rem;
  border: 1px solid rgba(255, 255, 255, 0.16);
  border-radius: 10px;
  background: rgba(255, 255, 255, 0.06);
  color: #fff;
  font: inherit;
}

.os-field :deep(.folio-select-btn) {
  height: 2.5rem;
  border-color: rgba(255, 255, 255, 0.16);
  background: rgba(10, 12, 16, 0.45);
  color: #fff;
}

.os-field :deep(.folio-select-menu.inline) {
  border-color: var(--line-strong);
  background: rgba(14, 17, 24, 0.98);
}

.os-field :deep(.folio-select-btn svg) {
  fill: rgba(255, 255, 255, 0.55);
}

.os-status,
.os-hint,
.os-credit {
  margin: 0;
  padding: 0.55rem 1rem;
  color: rgba(255, 255, 255, 0.62);
  font-size: 0.82rem;
}

.os-status.warn,
.os-hint {
  color: var(--copper);
}

.os-login {
  display: grid;
  gap: 0.55rem;
  padding: 0 1rem 0.7rem;
}

.os-hit {
  display: grid;
  gap: 0.18rem;
  width: 100%;
  margin: 0;
  padding: 0.72rem 1rem;
  border: 0;
  background: transparent;
  color: #fff;
  font: inherit;
  text-align: left;
  cursor: pointer;
}

.os-hit:hover:not(:disabled),
.os-hit:focus-visible {
  background: rgba(255, 255, 255, 0.08);
}

.os-hit:disabled {
  cursor: default;
  opacity: 0.72;
}

.os-hit strong,
.os-hit small {
  display: block;
  min-width: 0;
}

.os-hit strong {
  font-weight: 600;
  line-height: 1.35;
  overflow-wrap: anywhere;
}

.os-hit small {
  color: rgba(255, 255, 255, 0.62);
  font-size: 0.78rem;
  line-height: 1.35;
}

.os-submit,
.os-logout {
  margin: 0 1rem 0.4rem;
  padding: 0.65rem 0.9rem;
  border: 1px solid rgba(255, 255, 255, 0.18);
  border-radius: 10px;
  background: transparent;
  color: #fff;
  font: inherit;
  text-align: left;
  cursor: pointer;
}

.os-credit {
  color: rgba(255, 255, 255, 0.42);
  font-size: 0.72rem;
}
</style>
