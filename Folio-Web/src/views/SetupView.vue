<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { completeSetup, updateUiLocale } from '../api/client'
import { currentUser, reloadSession, signOut } from '../auth/session'
import BackupRestore from '../components/BackupRestore.vue'
import FolioFlowLight from '../components/FolioFlowLight.vue'
import FolioSelect from '../components/FolioSelect.vue'
import { applyUiLocalePreference } from '../i18n'
import { I18nKeys } from '../i18n/keys.generated'
import { SCRAPE_LANGUAGES } from '../lib/scrapeLanguage'
import { UI_LOCALES, browserUiLocale, resolveUiLocale, type UiLocaleCode } from '../lib/uiLocale'

const FOLLOW_SYSTEM = ''

const { t, locale } = useI18n()
const router = useRouter()
const isAdmin = computed(() => currentUser.value?.role === 'ADMIN')
const step = ref(0)
/** First-run wizard defaults to follow system. */
const uiLanguage = ref(FOLLOW_SYSTEM)
const language = ref(browserUiLocale())
const tmdbApiKey = ref('')
const omdbApiKey = ref('')
const tvdbApiKey = ref('')
const tvdbPin = ref('')
const submitting = ref(false)
const error = ref<string | null>(null)
const bodyEl = ref<HTMLElement | null>(null)
const panel0 = ref<HTMLElement | null>(null)
const panel1 = ref<HTMLElement | null>(null)
const panelRestore = ref<HTMLElement | null>(null)
const panel2 = ref<HTMLElement | null>(null)
const panel3 = ref<HTMLElement | null>(null)
const flowActive = ref(true)

const uiLanguageOptions = computed(() => [
  { id: FOLLOW_SYSTEM, label: t(I18nKeys.common.followSystem) },
  ...UI_LOCALES.map((item) => ({ id: item.code, label: item.label })),
])
const languageOptions = SCRAPE_LANGUAGES.map((item) => ({ id: item.code, label: item.label }))
const canFinish = computed(() => tmdbApiKey.value.trim().length > 0 && !submitting.value)
const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
const HEIGHT_MS = 320

let heightAnimation: Animation | null = null
let flowResumeTimer = 0

onMounted(() => {
  document.title = String(t('setup.documentTitle'))
  nextTick(() => syncBodyHeight(false))
  void applyUiLocalePreference(null).then(() => {
    document.title = String(t('setup.documentTitle'))
    nextTick(() => syncBodyHeight(true))
  })
})

onUnmounted(() => {
  window.clearTimeout(flowResumeTimer)
  heightAnimation?.cancel()
  heightAnimation = null
})

watch([error, locale, isAdmin, step], () => {
  nextTick(() => syncBodyHeight(true))
  document.title = String(t('setup.documentTitle'))
})

function activePanel() {
  if (step.value === 0) return panel0.value
  if (step.value === 4) return panelRestore.value
  if (step.value === 1) return panel1.value
  if (step.value === 2) return panel2.value
  return panel3.value
}

function pauseFlow() {
  window.clearTimeout(flowResumeTimer)
  flowActive.value = false
  flowResumeTimer = window.setTimeout(() => {
    flowActive.value = true
  }, HEIGHT_MS + 40)
}

function syncBodyHeight(animate: boolean) {
  const el = bodyEl.value
  const panel = activePanel()
  if (!el || !panel) return
  const next = Math.ceil(panel.getBoundingClientRect().height)
  const from = Math.ceil(el.getBoundingClientRect().height) || next
  heightAnimation?.cancel()
  heightAnimation = null

  if (!animate || reduceMotion.matches || from === next) {
    el.style.height = `${next}px`
    return
  }

  pauseFlow()
  el.style.height = `${from}px`
  heightAnimation = el.animate([{ height: `${from}px` }, { height: `${next}px` }], {
    duration: HEIGHT_MS,
    easing: 'cubic-bezier(0.22, 1, 0.36, 1)',
    fill: 'forwards',
  })
  heightAnimation.onfinish = () => {
    el.style.height = `${next}px`
    heightAnimation?.cancel()
    heightAnimation = null
  }
}

function setStep(next: number) {
  step.value = next
  nextTick(() => syncBodyHeight(true))
}

let uiLanguageRequest = 0

function uiLocalePreference(raw: string): UiLocaleCode | null {
  const value = raw.trim()
  return value ? resolveUiLocale(value) : null
}

/** Scrape language default: fixed UI locale, or system when UI follows system. */
function defaultScrapeLanguage(uiPreference: UiLocaleCode | null): UiLocaleCode {
  return uiPreference ?? browserUiLocale()
}

async function onUiLanguageChange(raw: string) {
  const preference = uiLocalePreference(String(Array.isArray(raw) ? raw[0] : raw))
  const requestId = ++uiLanguageRequest
  uiLanguage.value = preference ?? FOLLOW_SYSTEM
  language.value = defaultScrapeLanguage(preference)
  error.value = null
  await applyUiLocalePreference(preference)
  if (requestId !== uiLanguageRequest) return
  try {
    const user = await updateUiLocale(preference)
    if (requestId !== uiLanguageRequest) return
    if (currentUser.value) {
      currentUser.value = { ...currentUser.value, uiLocale: user.uiLocale ?? preference }
    }
  } catch (e) {
    if (requestId !== uiLanguageRequest) return
    error.value = e instanceof Error ? e.message : t('settings.saveFailed')
  }
  if (requestId === uiLanguageRequest) {
    nextTick(() => syncBodyHeight(true))
  }
}

async function goNext() {
  if (step.value >= 3) return
  error.value = null
  if (step.value === 1) {
    // Persist preference even if the picker was never opened (default = follow system).
    const preference = uiLocalePreference(uiLanguage.value)
    // Keep scrape default aligned with UI follow-system / fixed choice.
    language.value = defaultScrapeLanguage(preference)
    const saved = currentUser.value?.uiLocale ?? null
    if (saved !== preference) {
      try {
        await applyUiLocalePreference(preference)
        const user = await updateUiLocale(preference)
        if (currentUser.value) {
          currentUser.value = { ...currentUser.value, uiLocale: user.uiLocale ?? preference }
        }
      } catch (e) {
        error.value = e instanceof Error ? e.message : t('settings.saveFailed')
        return
      }
    }
  }
  setStep(step.value + 1)
}

function goBack() {
  if (submitting.value) return
  if (step.value <= 0) return
  error.value = null
  setStep(step.value === 1 ? 0 : step.value - 1)
}

async function onRestored(relogin: boolean) {
  if (relogin) {
    await signOut()
    await router.replace({ name: 'login' })
    return
  }
  const session = await reloadSession()
  if (!session?.scrapeLanguage) {
    step.value = 0
    nextTick(() => syncBodyHeight(false))
    error.value = t('settings.saveFailed')
    return
  }
  await router.replace({ name: 'wall' })
}

async function submit() {
  if (!canFinish.value) return
  submitting.value = true
  error.value = null
  try {
    const saved = await completeSetup({
      tmdbApiKey: tmdbApiKey.value.trim(),
      tmdbLanguage: language.value,
      omdbApiKey: omdbApiKey.value.trim() || null,
      tvdbApiKey: tvdbApiKey.value.trim() || null,
      tvdbPin: tvdbPin.value.trim() || null,
    })
    if (currentUser.value) {
      currentUser.value = { ...currentUser.value, scrapeLanguage: saved.tmdbLanguage }
    }
    await router.replace({ name: 'wall' })
  } catch (e) {
    error.value = e instanceof Error ? e.message : t('settings.saveFailed')
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <main class="setup">
    <div class="stage" aria-hidden="true">
      <FolioFlowLight :active="flowActive" />
    </div>

    <div class="shell">
      <header class="head">
        <p class="mark">{{ t('common.appName') }}</p>
        <h1>{{ t('setup.title') }}</h1>
        <template v-if="isAdmin && step > 0 && step < 4">
          <ol class="steps" aria-label="setup">
            <li :class="{ active: step === 1, done: step > 1 }">
              <span class="dot">1</span>
              <span class="label">{{ t('setup.stepUiLanguage') }}</span>
            </li>
            <li class="rail" aria-hidden="true">
              <span class="rail-fill" :class="{ done: step > 1 }" />
            </li>
            <li :class="{ active: step === 2, done: step > 2 }">
              <span class="dot">2</span>
              <span class="label">{{ t('setup.stepScrapeLanguage') }}</span>
            </li>
            <li class="rail" aria-hidden="true">
              <span class="rail-fill" :class="{ done: step > 2 }" />
            </li>
            <li :class="{ active: step === 3, done: step > 3 }">
              <span class="dot">3</span>
              <span class="label">{{ t('setup.stepApiKeys') }}</span>
            </li>
          </ol>
        </template>
      </header>

      <section v-if="isAdmin" class="card">
        <div ref="bodyEl" class="body">
          <div ref="panel0" class="panel" :class="{ on: step === 0 }" :inert="step !== 0">
            <p class="lede">{{ t('setup.choiceLede') }}</p>
            <div class="actions">
              <button class="play-primary" type="button" @click="setStep(4)">{{ t('setup.restoreChoice') }}</button>
              <button class="ghost" type="button" @click="setStep(1)">{{ t('setup.freshChoice') }}</button>
            </div>
          </div>

          <div ref="panelRestore" class="panel" :class="{ on: step === 4 }" :inert="step !== 4">
            <BackupRestore show-cancel @cancel="setStep(0)" @done="onRestored" @layout="() => nextTick(() => syncBodyHeight(true))" />
          </div>

          <div ref="panel1" class="panel" :class="{ on: step === 1 }" :inert="step !== 1">
            <p class="lede">{{ t('setup.uiLanguageLede') }}</p>
            <label>
              <span>{{ t('setup.uiLanguageLabel') }}</span>
              <FolioSelect
                :model-value="uiLanguage"
                :options="uiLanguageOptions"
                @update:model-value="(value) => onUiLanguageChange(String(Array.isArray(value) ? (value[0] ?? '') : value))"
              />
              <small class="hint">{{ t('setup.uiLanguageHint') }}</small>
            </label>
            <p v-if="error && step === 1" class="error">{{ error }}</p>
            <div class="actions">
              <button class="play-primary" type="button" @click="goNext">{{ t('common.next') }}</button>
            </div>
          </div>

          <div ref="panel2" class="panel" :class="{ on: step === 2 }" :inert="step !== 2">
            <p class="lede">{{ t('setup.scrapeLanguageLede') }}</p>
            <label>
              <span>{{ t('setup.scrapeLanguageLabel') }}</span>
              <FolioSelect v-model="language" :options="languageOptions" />
              <small class="hint">{{ t('setup.scrapeLanguageHint') }}</small>
            </label>
            <div class="actions">
              <button class="ghost" type="button" @click="goBack">{{ t('common.back') }}</button>
              <button class="play-primary" type="button" @click="goNext">{{ t('common.next') }}</button>
            </div>
          </div>

          <form
            ref="panel3"
            class="panel"
            :class="{ on: step === 3 }"
            :inert="step !== 3"
            @submit.prevent="submit"
          >
            <p class="lede">{{ t('setup.apiKeysLede') }}</p>
            <label>
              <span>{{ t('setup.tmdbKey') }}</span>
              <input
                v-model="tmdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                required
                :placeholder="t('setup.tmdbKeyHint')"
              />
            </label>
            <label>
              <span>{{ t('setup.omdbKey') }}</span>
              <input
                v-model="omdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                :placeholder="t('setup.omdbKeyHint')"
              />
            </label>
            <label>
              <span>{{ t('setup.tvdbKey') }}</span>
              <input
                v-model="tvdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                :placeholder="t('setup.tvdbKeyHint')"
              />
            </label>
            <label>
              <span>{{ t('setup.tvdbPin') }}</span>
              <input
                v-model="tvdbPin"
                type="text"
                autocomplete="off"
                spellcheck="false"
                :placeholder="t('setup.tvdbPinHint')"
              />
            </label>
            <p v-if="error && step === 3" class="error">{{ error }}</p>
            <div class="actions">
              <button class="ghost" type="button" :disabled="submitting" @click="goBack">
                {{ t('common.back') }}
              </button>
              <button class="play-primary" type="submit" :disabled="!canFinish">
                {{ submitting ? t('setup.validating') : t('setup.finish') }}
              </button>
            </div>
          </form>
        </div>
      </section>

      <section v-else class="card">
        <p class="lede wait">{{ t('setup.waitingAdmin') }}</p>
      </section>
    </div>
  </main>
</template>

<style scoped>
.setup {
  min-height: 100dvh;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: flex-start;
  padding: 2rem 1.25rem 3rem;
  position: relative;
  overflow-x: hidden;
  overflow-y: auto;
}

.stage {
  position: fixed;
  inset: 0;
  pointer-events: none;
  overflow: hidden;
  background: #080a0e;
}

.shell {
  position: relative;
  z-index: 1;
  width: min(32rem, 100%);
  display: grid;
  gap: 1rem;
  align-content: start;
}

.head {
  padding: 0 0.2rem;
}

.mark {
  margin: 0 0 0.4rem;
  color: var(--copper);
  letter-spacing: 0.18em;
  font-size: 0.78rem;
  font-weight: 700;
}

h1 {
  margin: 0 0 1rem;
  font-family: var(--font-display);
  font-size: 2rem;
}

.steps {
  display: grid;
  grid-template-columns: auto minmax(1.2rem, 1fr) auto minmax(1.2rem, 1fr) auto;
  align-items: center;
  gap: 0.55rem;
  margin: 0;
  padding: 0;
  list-style: none;
}

.steps > li:not(.rail) {
  display: flex;
  align-items: center;
  gap: 0.45rem;
  min-width: 0;
  color: var(--ink-faint);
  transition: color 0.28s ease;
}

.steps > li.active,
.steps > li.done {
  color: var(--ink);
}

.rail {
  position: relative;
  height: 1px;
  border-radius: 999px;
  background: rgba(242, 239, 232, 0.14);
  overflow: hidden;
}

.rail-fill {
  display: block;
  height: 100%;
  width: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, rgba(95, 179, 168, 0.75), rgba(212, 165, 116, 0.55));
  transform: scaleX(0);
  transform-origin: left center;
  transition: transform 0.32s cubic-bezier(0.22, 1, 0.36, 1);
}

.rail-fill.done {
  transform: scaleX(1);
}

.dot {
  display: grid;
  place-items: center;
  width: 1.55rem;
  height: 1.55rem;
  flex: none;
  border-radius: 999px;
  border: 1px solid var(--line-strong);
  background: transparent;
  color: inherit;
  font-size: 0.78rem;
  font-weight: 700;
  transition:
    border-color 0.28s ease,
    background 0.28s ease,
    color 0.28s ease;
}

.steps > li.active .dot {
  border-color: rgba(212, 165, 116, 0.7);
  background: rgba(212, 165, 116, 0.18);
  color: var(--copper);
}

.steps > li.done .dot {
  border-color: rgba(95, 179, 168, 0.55);
  background: rgba(95, 179, 168, 0.16);
  color: var(--teal);
}

.label {
  font-size: 0.78rem;
  font-weight: 650;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.card {
  padding: 1.45rem 1.45rem 1.35rem;
  border-radius: 28px;
  border: 1px solid rgba(242, 239, 232, 0.12);
  background: rgba(12, 15, 20, 0.94);
  box-shadow: 0 18px 40px rgba(0, 0, 0, 0.35);
}

.body {
  position: relative;
  overflow: hidden;
}

.lede {
  margin: 0 0 1.1rem;
  color: var(--ink-muted);
  line-height: 1.55;
}

.lede.wait {
  margin: 0;
}

.panel {
  display: grid;
  gap: 0.9rem;
  position: absolute;
  inset-inline: 0;
  top: 0;
  width: 100%;
  visibility: hidden;
  pointer-events: none;
}

.panel.on {
  visibility: visible;
  pointer-events: auto;
}

label {
  display: grid;
  gap: 0.35rem;
}

label span {
  color: var(--ink-muted);
  font-size: 0.85rem;
}

input {
  width: 100%;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.45);
  color: var(--ink);
  border-radius: 0.7rem;
  padding: 0.7rem 0.8rem;
  outline: none;
}

input:focus {
  border-color: var(--copper);
  box-shadow: none;
}

:deep(.folio-select-btn:focus-visible) {
  border-color: var(--copper);
  box-shadow: none;
}

.hint {
  color: var(--ink-faint);
  font-size: 0.78rem;
  line-height: 1.45;
}

.error {
  margin: 0;
  color: #e7a394;
}

.actions {
  display: flex;
  flex-wrap: wrap;
  gap: 0.7rem;
  margin-top: 0.35rem;
}

.ghost {
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.65rem 1.1rem;
  cursor: pointer;
}

.ghost:hover:not(:disabled) {
  color: var(--ink);
  border-color: rgba(242, 239, 232, 0.28);
}

button:disabled {
  opacity: 0.55;
  cursor: default;
}

@media (max-width: 640px) {
  .setup {
    padding: calc(1.1rem + var(--safe-top)) 1.25rem calc(1.4rem + var(--safe-bottom));
  }

  .card {
    padding: 1.25rem 1.1rem 1.15rem;
  }

  .steps {
    gap: 0.35rem;
    align-items: start;
  }

  .steps > li:not(.rail) {
    flex-direction: column;
    gap: 0.35rem;
    text-align: center;
  }

  .rail {
    margin-top: 0.75rem;
  }

  .label {
    display: block;
    max-width: 4.8rem;
    font-size: 0.7rem;
    white-space: normal;
    line-height: 1.25;
  }
}

@media (prefers-reduced-motion: reduce) {
  .steps > li:not(.rail),
  .rail-fill,
  .dot {
    transition: none;
  }
}
</style>
