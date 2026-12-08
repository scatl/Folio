<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { completeSetup } from '../api/client'
import { currentUser } from '../auth/session'
import FolioFlowLight from '../components/FolioFlowLight.vue'
import FolioSelect from '../components/FolioSelect.vue'
import { SCRAPE_LANGUAGES } from '../lib/scrapeLanguage'

const STEPS = [
  { id: 1, label: '影库语言' },
  { id: 2, label: 'API Key' },
] as const

const router = useRouter()
const isAdmin = computed(() => currentUser.value?.role === 'ADMIN')
const step = ref(1)
const language = ref('zh-CN')
const tmdbApiKey = ref('')
const omdbApiKey = ref('')
const tvdbApiKey = ref('')
const tvdbPin = ref('')
const submitting = ref(false)
const error = ref<string | null>(null)
const bodyEl = ref<HTMLElement | null>(null)
const panel1 = ref<HTMLElement | null>(null)
const panel2 = ref<HTMLElement | null>(null)
const flowActive = ref(true)

const languageOptions = SCRAPE_LANGUAGES.map((item) => ({ id: item.code, label: item.label }))
const canFinish = computed(() => tmdbApiKey.value.trim().length > 0 && !submitting.value)
const railDone = computed(() => step.value > 1)
const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
const HEIGHT_MS = 320

let heightAnimation: Animation | null = null
let flowResumeTimer = 0

onMounted(() => {
  document.title = 'Folio · 初始设置'
  nextTick(() => syncBodyHeight(false))
})

onUnmounted(() => {
  window.clearTimeout(flowResumeTimer)
  heightAnimation?.cancel()
  heightAnimation = null
})

watch(error, () => {
  nextTick(() => syncBodyHeight(true))
})

function activePanel() {
  return step.value === 1 ? panel1.value : panel2.value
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

function goNext() {
  if (step.value >= STEPS.length) return
  error.value = null
  setStep(step.value + 1)
}

function goBack() {
  if (step.value <= 1 || submitting.value) return
  error.value = null
  setStep(step.value - 1)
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
    error.value = e instanceof Error ? e.message : '保存失败'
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
        <p class="mark">Folio</p>
        <h1>初始设置</h1>
        <template v-if="isAdmin">
          <ol class="steps" aria-label="设置进度">
            <li :class="{ active: step === 1, done: step > 1 }">
              <span class="dot">1</span>
              <span class="label">影库语言</span>
            </li>
            <li class="rail" aria-hidden="true">
              <span class="rail-fill" :class="{ done: railDone }" />
            </li>
            <li :class="{ active: step === 2, done: step > 2 }">
              <span class="dot">2</span>
              <span class="label">API Key</span>
            </li>
          </ol>
        </template>
      </header>

      <section v-if="isAdmin" class="card">
        <div ref="bodyEl" class="body">
          <div ref="panel1" class="panel" :class="{ on: step === 1 }" :inert="step !== 1">
            <p class="lede">先选择影库标题、简介使用的语言。选定后不能再改。</p>
            <label>
              <span>影库语言</span>
              <FolioSelect v-model="language" :options="languageOptions" />
              <small class="hint">海报墙和详情页会按这个语言显示。</small>
            </label>
            <div class="actions">
              <button class="play-primary" type="button" @click="goNext">下一步</button>
            </div>
          </div>

          <form
            ref="panel2"
            class="panel"
            :class="{ on: step === 2 }"
            :inert="step !== 2"
            @submit.prevent="submit"
          >
            <p class="lede">填写接口密钥。TMDB 必填，其余可稍后在设置里补。</p>
            <label>
              <span>TMDB API Key</span>
              <input
                v-model="tmdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                required
                placeholder="可在 themoviedb.org 免费申请"
              />
            </label>
            <label>
              <span>OMDb API Key</span>
              <input
                v-model="omdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                placeholder="可选，只补充评分和奖项"
              />
            </label>
            <label>
              <span>TVDB API Key</span>
              <input
                v-model="tvdbApiKey"
                type="text"
                autocomplete="off"
                spellcheck="false"
                placeholder="可选，填写后补充资料，不参与匹配"
              />
            </label>
            <label>
              <span>TVDB PIN</span>
              <input
                v-model="tvdbPin"
                type="text"
                autocomplete="off"
                spellcheck="false"
                placeholder="没有可留空"
              />
            </label>
            <p v-if="error" class="error">{{ error }}</p>
            <div class="actions">
              <button class="ghost" type="button" :disabled="submitting" @click="goBack">上一步</button>
              <button class="play-primary" type="submit" :disabled="!canFinish">
                {{ submitting ? '正在校验…' : '完成' }}
              </button>
            </div>
          </form>
        </div>
      </section>

      <section v-else class="card">
        <p class="lede wait">管理员还没有完成初始设置，请稍后再试。</p>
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
  grid-template-columns: auto minmax(1.5rem, 1fr) auto;
  align-items: center;
  gap: 0.75rem;
  margin: 0;
  padding: 0;
  list-style: none;
}

.steps > li:not(.rail) {
  display: flex;
  align-items: center;
  gap: 0.55rem;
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
  font-size: 0.86rem;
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
}

@media (prefers-reduced-motion: reduce) {
  .steps > li:not(.rail),
  .rail-fill,
  .dot {
    transition: none;
  }
}
</style>
