<script setup lang="ts">
import { onBeforeUnmount, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { browseDirectories, restoreBackup, uploadBackup, verifyBackup } from '../api/client'
import { confirmDialog } from '../lib/confirm'
import type { BrowseResult } from '../api/types'

const props = defineProps<{ showCancel?: boolean }>()
const emit = defineEmits<{ done: [relogin: boolean]; cancel: []; layout: [] }>()
const { t } = useI18n()

const phase = ref<'file' | 'auth' | 'roots'>('file')
const token = ref('')
const username = ref('')
const password = ref('')
const roots = ref<{ from: string; to: string }[]>([])
const workCount = ref(0)
const fileCount = ref(0)
const busy = ref(false)
const error = ref<string | null>(null)
const fileInput = ref<HTMLInputElement | null>(null)
const pickerRoot = ref<{ from: string; to: string } | null>(null)
const browse = ref<BrowseResult | null>(null)
const browseLoading = ref(false)
const browseError = ref<string | null>(null)

watch([phase, error, roots], () => emit('layout'), { deep: true })

function onPickerKey(event: KeyboardEvent) {
  if (event.key === 'Escape') closePicker()
}

watch(pickerRoot, (value) => {
  if (value) window.addEventListener('keydown', onPickerKey)
  else window.removeEventListener('keydown', onPickerKey)
})

onBeforeUnmount(() => window.removeEventListener('keydown', onPickerKey))

function message(e: unknown) {
  return e instanceof Error ? e.message : t('settings.saveFailed')
}

function openFile() {
  if (busy.value) return
  fileInput.value?.click()
}

async function onFile(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file || busy.value) return
  busy.value = true
  error.value = null
  try {
    const uploaded = await uploadBackup(file)
    token.value = uploaded.token
    phase.value = 'auth'
  } catch (e) {
    error.value = message(e)
  } finally {
    busy.value = false
    input.value = ''
  }
}

async function verify() {
  if (busy.value || !username.value.trim() || !password.value) return
  busy.value = true
  error.value = null
  try {
    const preview = await verifyBackup(token.value, username.value.trim(), password.value)
    roots.value = preview.roots.map((from) => ({ from, to: from }))
    workCount.value = preview.workCount
    fileCount.value = preview.fileCount
    phase.value = 'roots'
  } catch (e) {
    error.value = message(e)
    token.value = ''
    phase.value = 'file'
  } finally {
    busy.value = false
  }
}

async function confirm() {
  if (busy.value) return
  const ok = await confirmDialog({
    title: t('setup.restoreConfirm'),
    message: t('setup.restoreConfirmMessage'),
    confirmLabel: t('setup.restoreConfirm'),
    danger: true,
  })
  if (!ok) return
  busy.value = true
  error.value = null
  try {
    const mapping: Record<string, string> = {}
    for (const root of roots.value) mapping[root.from] = root.to.trim()
    const result = await restoreBackup(token.value, mapping)
    emit('done', result.relogin)
  } catch (e) {
    error.value = message(e)
  } finally {
    busy.value = false
  }
}

function backToFile() {
  phase.value = 'file'
  token.value = ''
  error.value = null
}

async function loadBrowse(path?: string) {
  browseLoading.value = true
  browseError.value = null
  try {
    browse.value = await browseDirectories(path)
  } catch (e) {
    if (path) {
      await loadBrowse()
      return
    }
    browseError.value = message(e)
  } finally {
    browseLoading.value = false
  }
}

async function openPicker(root: { from: string; to: string }) {
  if (busy.value) return
  pickerRoot.value = root
  browse.value = null
  browseError.value = null
  await loadBrowse(root.to.trim() || undefined)
}

function closePicker() {
  pickerRoot.value = null
  browse.value = null
  browseError.value = null
}

function selectDir(path: string) {
  void loadBrowse(path)
}

function goParent() {
  const parent = browse.value?.parent
  if (parent === null || parent === undefined) return
  void loadBrowse(parent || undefined)
}

function useDirectory() {
  const path = browse.value?.path.trim()
  if (!path || !pickerRoot.value) return
  pickerRoot.value.to = path
  closePicker()
}
</script>

<template>
  <div class="backup-restore">
    <template v-if="phase === 'file'">
      <p class="lede">{{ t('setup.restoreLede') }}</p>
      <input
        ref="fileInput"
        class="file-input"
        type="file"
        accept=".zip,application/zip"
        tabindex="-1"
        aria-hidden="true"
        :disabled="busy"
        @change="onFile"
      />
      <p v-if="error" class="error">{{ error }}</p>
      <div class="actions">
        <button v-if="props.showCancel" class="ghost" type="button" :disabled="busy" @click="emit('cancel')">
          {{ t('common.back') }}
        </button>
        <button class="play-primary" type="button" :disabled="busy" @click="openFile">
          {{ busy ? t('common.loading') : t('setup.pickBackupFile') }}
        </button>
      </div>
    </template>

    <template v-else-if="phase === 'auth'">
      <p class="lede">{{ t('setup.backupAdminHint') }}</p>
      <label>
        <span>{{ t('setup.backupAdmin') }}</span>
        <input v-model="username" type="text" autocomplete="username" :disabled="busy" />
      </label>
      <label>
        <span>{{ t('setup.backupPassword') }}</span>
        <input v-model="password" type="password" autocomplete="current-password" :disabled="busy" />
      </label>
      <p v-if="error" class="error">{{ error }}</p>
      <div class="actions">
        <button class="ghost" type="button" :disabled="busy" @click="backToFile">{{ t('common.back') }}</button>
        <button class="play-primary" type="button" :disabled="busy || !username.trim() || !password" @click="verify">
          {{ t('common.next') }}
        </button>
      </div>
    </template>

    <template v-else>
      <p class="lede">{{ t('setup.rootsLede') }}</p>
      <p class="counts">{{ t('setup.workCount', { n: workCount }) }} · {{ t('setup.fileCount', { n: fileCount }) }}</p>
      <label v-for="root in roots" :key="root.from">
        <span>{{ t('setup.rootFrom') }} {{ root.from }}</span>
        <button type="button" class="path-field" :disabled="busy" @click="openPicker(root)">
          <span>{{ root.to || t('setup.pickDirectory') }}</span>
        </button>
      </label>
      <Teleport to="body">
        <Transition name="folio-dialog">
        <div v-if="pickerRoot" class="overlay" @click.self="closePicker">
          <div class="dialog" role="dialog" aria-modal="true" :aria-label="t('setup.pickDirectory')">
            <header class="dialog-head">
              <div>
                <h2>{{ t('setup.pickDirectory') }}</h2>
                <p class="hint">{{ t('setup.rootFrom') }} {{ pickerRoot.from }}</p>
              </div>
              <button type="button" class="ghost" @click="closePicker">{{ t('common.close') }}</button>
            </header>
            <div class="browser-head">
              <span>{{ browse?.path || t('library.pathPlaceholder') }}</span>
              <button
                type="button"
                class="ghost"
                :disabled="browseLoading || browse?.parent === null || browse?.parent === undefined"
                @click="goParent"
              >
                {{ t('common.up') }}
              </button>
            </div>
            <div class="browser">
              <p v-if="browseError" class="browser-msg">{{ browseError }}</p>
              <p v-else-if="browseLoading && !browse" class="browser-msg">{{ t('common.loading') }}</p>
              <ul v-else-if="browse?.directories.length" class="dir-list">
                <li v-for="entry in browse.directories" :key="entry.path">
                  <button type="button" :disabled="browseLoading" @click="selectDir(entry.path)">
                    <span class="dir-name">{{ entry.name }}</span>
                  </button>
                </li>
              </ul>
              <p v-else class="browser-msg">{{ t('library.noSubdirs') }}</p>
            </div>
            <button type="button" class="play-primary" :disabled="!browse?.path || browseLoading" @click="useDirectory">
              {{ t('setup.useDirectory') }}
            </button>
          </div>
        </div>
        </Transition>
      </Teleport>
      <p v-if="error" class="error">{{ error }}</p>
      <div class="actions">
        <button class="ghost" type="button" :disabled="busy" @click="backToFile">{{ t('common.back') }}</button>
        <button class="play-primary" type="button" :disabled="busy" @click="confirm">
          {{ busy ? t('setup.restoring') : t('setup.restoreConfirm') }}
        </button>
      </div>
    </template>
  </div>
</template>

<style scoped>
.lede {
  margin: 0 0 1rem;
  color: var(--ink-muted, #9aa3b2);
  line-height: 1.5;
}
.counts {
  margin: 0 0 1rem;
  color: var(--ink, #e8eaed);
}
label {
  display: flex;
  flex-direction: column;
  gap: 0.35rem;
  margin-bottom: 0.9rem;
}
label span {
  color: var(--ink-muted, #9aa3b2);
  font-size: 0.85rem;
}
input[type='text'],
input[type='password'] {
  width: 100%;
  height: 2.7rem;
  padding: 0 0.85rem;
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.86);
  color: var(--ink);
  outline: none;
}
input[type='text']:focus,
input[type='password']:focus {
  border-color: rgba(212, 165, 116, 0.55);
  box-shadow: 0 0 0 3px var(--copper-soft);
}
input[type='text']:disabled,
input[type='password']:disabled {
  opacity: 0.6;
}
.path-field {
  width: 100%;
  height: 2.7rem;
  padding: 0 0.85rem;
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.86);
  color: var(--ink);
  text-align: left;
  cursor: pointer;
}
.path-field span {
  display: block;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: var(--ink);
  font-size: 1rem;
}
.path-field:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.45);
}
.overlay {
  position: fixed;
  inset: 0;
  z-index: 60;
  display: grid;
  place-items: center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.5);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
}
.dialog {
  width: min(560px, 100%);
  max-height: min(720px, calc(100vh - 2.5rem));
  overflow: auto;
  border: 1px solid var(--line-strong);
  border-radius: 14px;
  background: linear-gradient(180deg, rgba(26, 31, 42, 0.98), rgba(14, 17, 24, 0.98));
  box-shadow: 0 24px 60px rgba(0, 0, 0, 0.45);
  padding: 1.25rem 1.35rem 1.4rem;
  display: grid;
  gap: 0.85rem;
}
.dialog-head {
  display: flex;
  justify-content: space-between;
  gap: 1rem;
  align-items: flex-start;
}
.dialog-head > div {
  min-width: 0;
}
.dialog-head h2 {
  margin: 0;
  font-size: 1.25rem;
}
.hint {
  margin: 0.35rem 0 0;
  color: var(--ink-muted);
  font-size: 0.85rem;
  line-height: 1.4;
  word-break: break-all;
}
.browser-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 0.75rem;
}
.browser-head span {
  flex: 1;
  min-width: 0;
  color: var(--teal, #5fb3a8);
  font-size: 0.84rem;
  line-height: 1.35;
  word-break: break-all;
}
.browser {
  border: 1px solid var(--line-strong);
  border-radius: 12px;
  background: rgba(10, 12, 16, 0.35);
  min-height: 8rem;
}
.browser-msg {
  margin: 0;
  padding: 1rem;
  color: var(--ink-muted);
}
.dir-list {
  list-style: none;
  margin: 0;
  padding: 0.65rem;
  display: grid;
  gap: 0.5rem;
  max-height: 280px;
  overflow: auto;
}
.dir-list button {
  width: 100%;
  text-align: left;
  border: 1px solid var(--line);
  background: rgba(18, 21, 28, 0.7);
  border-radius: 10px;
  padding: 0.7rem 0.75rem;
  cursor: pointer;
  display: grid;
  gap: 0.15rem;
  color: var(--ink);
}
.dir-list button:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.45);
}
.dir-name {
  font-weight: 650;
}
.file-input {
  position: absolute;
  width: 1px;
  height: 1px;
  padding: 0;
  margin: -1px;
  overflow: hidden;
  clip: rect(0, 0, 0, 0);
  white-space: nowrap;
  border: 0;
}
.backup-restore {
  position: relative;
}
.error {
  color: #d4a574;
  margin: 0 0 0.8rem;
}
.actions {
  display: flex;
  gap: 0.75rem;
  margin-top: 0.5rem;
}
.ghost {
  flex-shrink: 0;
  white-space: nowrap;
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.55rem 1.15rem;
  font-size: 0.95rem;
  font-weight: 700;
  cursor: pointer;
}
.ghost:hover:not(:disabled) {
  color: var(--ink);
  border-color: rgba(242, 239, 232, 0.28);
}
.dialog .ghost {
  padding: 0.35rem 0.8rem;
  font-size: 0.82rem;
  font-weight: 400;
  border-color: var(--line);
}
button:disabled {
  opacity: 0.55;
  cursor: default;
}
</style>
