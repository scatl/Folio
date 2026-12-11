<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { browseDirectories, updateLibrary } from '../api/client'
import type { BrowseResult, LibraryIcon, MediaLibrary } from '../api/types'
import { LIBRARY_ICON_LABEL_KEYS, LIBRARY_ICONS, normalizeLibraryIcon } from '../libraryIcons'
import LibraryNavIcon from './LibraryNavIcon.vue'

const props = defineProps<{
  library: MediaLibrary
}>()

const { t } = useI18n()

const emit = defineEmits<{
  close: []
  updated: [library: MediaLibrary]
}>()

const name = ref(props.library.name)
const rootPaths = ref<string[]>([...(props.library.rootPaths ?? [])])
const icon = ref<LibraryIcon>(normalizeLibraryIcon(props.library.icon))
const submitting = ref(false)
const formError = ref<string | null>(null)

const browse = ref<BrowseResult | null>(null)
const browseLoading = ref(false)
const browseError = ref<string | null>(null)
const stageShell = ref<HTMLElement | null>(null)
const stageInner = ref<HTMLElement | null>(null)
const stageHeight = ref<number | null>(null)
const stageStyle = computed(() => (stageHeight.value == null ? undefined : { height: `${stageHeight.value}px` }))

const currentBrowsePath = computed(() => browse.value?.path?.trim() || '')
const canAdd = computed(
  () => !!currentBrowsePath.value && !rootPaths.value.includes(currentBrowsePath.value) && !submitting.value,
)
const canSubmit = computed(() => !!name.value.trim() && !submitting.value)

async function animateStage(apply: () => void) {
  const shell = stageShell.value
  const inner = stageInner.value
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  if (!shell || !inner || reduce || stageHeight.value == null) {
    apply()
    await nextTick()
    if (stageInner.value) stageHeight.value = stageInner.value.offsetHeight
    return
  }
  stageHeight.value = shell.getBoundingClientRect().height
  apply()
  await nextTick()
  void shell.offsetHeight
  stageHeight.value = stageInner.value?.offsetHeight ?? stageHeight.value
}

async function loadBrowse(path?: string) {
  browseLoading.value = true
  try {
    const next = await browseDirectories(path)
    await animateStage(() => {
      browse.value = next
      browseError.value = null
    })
  } catch (e) {
    const message = e instanceof Error ? e.message : t('library.browseFailed')
    await animateStage(() => {
      browseError.value = message
    })
  } finally {
    browseLoading.value = false
  }
}

function openDir(path: string) {
  void loadBrowse(path)
}

function addCurrentDir() {
  const path = currentBrowsePath.value
  if (!path || rootPaths.value.includes(path)) return
  rootPaths.value = [...rootPaths.value, path]
}

function removeDir(path: string) {
  rootPaths.value = rootPaths.value.filter((item) => item !== path)
}

function goParent() {
  if (!browse.value) return
  const parent = browse.value.parent
  void loadBrowse(parent === null ? undefined : parent || undefined)
}

async function submit() {
  if (!canSubmit.value) return
  submitting.value = true
  formError.value = null
  try {
    const library = await updateLibrary(props.library.id, {
      name: name.value.trim(),
      rootPaths: rootPaths.value,
      icon: icon.value,
    })
    emit('updated', library)
  } catch (e) {
    formError.value = e instanceof Error ? e.message : t('library.updateFailed')
  } finally {
    submitting.value = false
  }
}

function onOverlayClick(e: MouseEvent) {
  if (e.target === e.currentTarget && !submitting.value) emit('close')
}

function onKeydown(e: KeyboardEvent) {
  if (e.key === 'Escape' && !submitting.value) emit('close')
}

onMounted(() => {
  void loadBrowse()
  window.addEventListener('keydown', onKeydown)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKeydown)
})
</script>

<template>
  <div class="overlay" @click="onOverlayClick">
    <div class="dialog" role="dialog" aria-modal="true" aria-labelledby="edit-library-title">
      <header class="dialog-head">
        <div>
          <h2 id="edit-library-title">{{ t('library.editTitle') }}</h2>
          <p class="hint">{{ t('library.editHint') }}</p>
        </div>
        <button type="button" class="close" :disabled="submitting" @click="emit('close')">{{ t('common.close') }}</button>
      </header>

      <label class="field">
        <span>{{ t('library.nameRequired') }}</span>
        <input v-model="name" type="text" :placeholder="t('library.namePlaceholder')" maxlength="128" />
      </label>

      <div class="icon-field">
        <span>{{ t('library.iconAria') }}</span>
        <div class="icon-choices" role="radiogroup" :aria-label="t('library.iconAria')">
          <button
            v-for="option in LIBRARY_ICONS"
            :key="option"
            type="button"
            class="icon-choice"
            role="radio"
            :aria-checked="icon === option"
            :aria-label="t(LIBRARY_ICON_LABEL_KEYS[option])"
            :class="{ active: icon === option }"
            :disabled="submitting"
            @click="icon = option"
          >
            <span class="library-icon" aria-hidden="true">
              <LibraryNavIcon :icon="option" />
            </span>
          </button>
        </div>
      </div>

      <div class="roots">
        <span class="roots-label">{{ t('library.serverDirs') }}</span>
        <ul v-if="rootPaths.length" class="root-list">
          <li v-for="path in rootPaths" :key="path">
            <span class="root-path">{{ path }}</span>
            <button type="button" class="ghost danger" :disabled="submitting" @click="removeDir(path)">
              {{ t('library.removeDir') }}
            </button>
          </li>
        </ul>
        <p v-else class="muted roots-empty">{{ t('library.noDirs') }}</p>
      </div>

      <div class="browser-head">
        <span>{{ t('library.addDir') }}</span>
        <div class="browser-actions">
          <button
            type="button"
            class="ghost"
            :disabled="!canAdd"
            @click="addCurrentDir"
          >
            {{ t('library.addDir') }}
          </button>
          <button
            type="button"
            class="ghost"
            :disabled="browseLoading || browse?.parent === null || submitting"
            @click="goParent"
          >
            {{ t('common.up') }}
          </button>
        </div>
      </div>
      <div class="browser" :aria-label="t('library.browseAria')">
        <div class="browser-path" :class="{ empty: !currentBrowsePath }">
          <svg class="browser-path-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path
              d="M3 7.5A1.5 1.5 0 0 1 4.5 6H9l2 2h8.5A1.5 1.5 0 0 1 21 9.5v8A1.5 1.5 0 0 1 19.5 19h-15A1.5 1.5 0 0 1 3 17.5v-10Z"
              stroke="currentColor"
              stroke-width="1.7"
              stroke-linejoin="round"
            />
          </svg>
          <span>{{ currentBrowsePath || t('library.pathPlaceholder') }}</span>
        </div>
        <div ref="stageShell" class="browser-stage" :style="stageStyle">
          <div ref="stageInner" class="browser-body">
            <p v-if="browseError" class="err browser-msg">{{ browseError }}</p>
            <p v-else-if="browseLoading && !browse" class="muted browser-msg">{{ t('common.loading') }}</p>
            <ul v-else-if="browse?.directories.length" class="dir-list">
              <li v-for="entry in browse.directories" :key="entry.path">
                <button
                  type="button"
                  :class="{ active: rootPaths.includes(entry.path) }"
                  :disabled="submitting || browseLoading"
                  @click="openDir(entry.path)"
                >
                  <svg class="dir-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                    <path
                      d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"
                    />
                  </svg>
                  <span class="dir-text">
                    <span class="dir-name">{{ entry.name }}</span>
                    <span class="dir-path">{{ entry.path }}</span>
                  </span>
                  <svg class="dir-chevron" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                    <path
                      d="M9 6l6 6-6 6"
                      stroke="currentColor"
                      stroke-width="1.8"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    />
                  </svg>
                </button>
              </li>
            </ul>
            <p v-else-if="browse" class="muted browser-msg">{{ t('library.noSubdirs') }}</p>
          </div>
        </div>
      </div>

      <p v-if="formError" class="err">{{ formError }}</p>

      <button type="button" class="submit" :disabled="!canSubmit" @click="submit">
        {{ submitting ? t('library.saving') : t('library.saveChanges') }}
      </button>
    </div>
  </div>
</template>

<style scoped>
.overlay {
  position: fixed;
  inset: 0;
  z-index: 50;
  display: grid;
  place-items: center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.45);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
}

.dialog {
  width: min(560px, 100%);
  max-height: min(860px, calc(100vh - 2.5rem));
  overflow: auto;
  border: 1px solid var(--line-strong);
  border-radius: var(--radius);
  background: linear-gradient(180deg, rgba(26, 31, 42, 0.98), rgba(14, 17, 24, 0.98));
  box-shadow: var(--shadow);
  padding: 1.25rem 1.35rem 1.5rem;
}

.dialog-head {
  display: flex;
  justify-content: space-between;
  gap: 1rem;
  align-items: start;
  margin-bottom: 1.1rem;
}

.dialog-head h2 {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.45rem;
}

.hint {
  margin: 0.4rem 0 0;
  color: var(--ink-muted);
  font-size: 0.9rem;
  line-height: 1.45;
}

.close {
  border: 1px solid var(--line);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.35rem 0.8rem;
  cursor: pointer;
  flex-shrink: 0;
}

.close:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.field {
  display: grid;
  gap: 0.45rem;
  margin-bottom: 0.95rem;
}

.field > span {
  color: var(--ink-muted);
  font-size: 0.86rem;
}

.field input {
  height: 2.65rem;
  padding: 0 0.95rem;
  border-radius: 10px;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.55);
  outline: none;
}

.field input:focus {
  border-color: rgba(212, 165, 116, 0.55);
  box-shadow: 0 0 0 3px var(--copper-soft);
}

.icon-field {
  display: grid;
  gap: 0.45rem;
  margin: 0 0 0.95rem;
}

.icon-field > span {
  color: var(--ink-muted);
  font-size: 0.86rem;
}

.icon-choices {
  display: flex;
  flex-wrap: wrap;
  gap: 0.65rem;
}

.icon-choice {
  width: 2.75rem;
  height: 2.75rem;
  padding: 0;
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.45);
  color: var(--ink-muted);
  cursor: pointer;
  display: grid;
  place-items: center;
}

.icon-choice:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.4);
  color: var(--copper);
}

.icon-choice.active {
  border-color: rgba(212, 165, 116, 0.65);
  background: rgba(212, 165, 116, 0.14);
  color: var(--copper);
}

.icon-choice:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.icon-choice .library-icon {
  width: 1.35rem;
  height: 1.35rem;
  display: grid;
  place-items: center;
}

.icon-choice .library-icon svg {
  width: 100%;
  height: 100%;
}

.roots {
  margin-bottom: 1rem;
}

.roots-label {
  display: block;
  color: var(--ink-muted);
  font-size: 0.86rem;
  margin-bottom: 0.45rem;
}

.root-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.45rem;
}

.root-list li {
  display: flex;
  align-items: center;
  gap: 0.65rem;
  padding: 0.65rem 0.75rem;
  border: 1px solid var(--line);
  border-radius: 10px;
  background: rgba(18, 21, 28, 0.7);
}

.root-path {
  min-width: 0;
  flex: 1;
  color: var(--teal);
  font-size: 0.86rem;
  word-break: break-all;
}

.roots-empty {
  margin: 0;
  padding: 0.75rem 0.1rem;
}

.browser {
  margin: 0 0 1.1rem;
  border: 1px solid var(--line-strong);
  border-radius: 12px;
  background: rgba(10, 12, 16, 0.35);
  overflow: hidden;
}

.browser-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 0.75rem;
  margin-bottom: 0.65rem;
}

.browser-head > span {
  color: var(--ink-muted);
  font-size: 0.86rem;
}

.browser-actions {
  display: flex;
  gap: 0.4rem;
}

.ghost {
  border: 1px solid var(--line);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.35rem 0.75rem;
  cursor: pointer;
  font-size: 0.82rem;
  flex-shrink: 0;
}

.ghost.danger {
  color: var(--danger);
  border-color: rgba(224, 103, 103, 0.35);
}

.ghost:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.browser-path {
  display: flex;
  align-items: flex-start;
  gap: 0.5rem;
  padding: 0.75rem 0.9rem;
  border-bottom: 1px solid var(--line);
  color: var(--teal);
  font-size: 0.84rem;
  line-height: 1.35;
  word-break: break-all;
}

.browser-path.empty {
  color: var(--ink-faint);
}

.browser-path-icon {
  width: 1rem;
  height: 1rem;
  flex-shrink: 0;
  margin-top: 0.1rem;
}

.browser-stage {
  overflow: hidden;
  transition: height 0.34s cubic-bezier(0.22, 1, 0.36, 1);
}

.browser-body {
  min-height: 4.5rem;
}

.browser-msg {
  margin: 0;
  padding: 1rem;
}

.dir-list {
  list-style: none;
  margin: 0;
  padding: 0.65rem 0.65rem 0.75rem;
  display: grid;
  gap: 0.5rem;
  max-height: 220px;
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
  display: flex;
  align-items: center;
  gap: 0.65rem;
  color: var(--ink);
}

.dir-list button:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.45);
}

.dir-list button.active {
  border-color: rgba(212, 165, 116, 0.45);
  background: rgba(212, 165, 116, 0.14);
}

.dir-list button:disabled {
  opacity: 0.6;
  cursor: not-allowed;
}

.dir-icon {
  width: 1.25rem;
  height: 1.25rem;
  flex-shrink: 0;
  color: var(--ink-muted);
}

.dir-list button.active .dir-icon,
.dir-list button.active .dir-chevron {
  color: var(--copper);
}

.dir-text {
  min-width: 0;
  flex: 1;
  display: grid;
  gap: 0.12rem;
}

.dir-name {
  font-weight: 650;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.dir-path {
  color: var(--ink-faint);
  font-size: 0.78rem;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.dir-chevron {
  width: 1.25rem;
  height: 1.25rem;
  flex-shrink: 0;
  color: var(--ink-faint);
}

.submit {
  width: 100%;
  height: 2.8rem;
  border: 1px solid rgba(212, 165, 116, 0.4);
  border-radius: 999px;
  background: linear-gradient(135deg, rgba(212, 165, 116, 0.2), rgba(95, 179, 168, 0.14));
  color: var(--ink);
  font-weight: 650;
  cursor: pointer;
}

.submit:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.muted {
  color: var(--ink-faint);
  margin: 0;
}

.err {
  color: var(--danger);
  margin: 0 0 0.75rem;
  font-size: 0.9rem;
}

@media (prefers-reduced-motion: reduce) {
  .browser-stage {
    transition: none;
  }
}

@media (max-width: 720px) {
  .overlay {
    padding: 0;
    place-items: end stretch;
  }

  .dialog {
    width: 100%;
    max-height: min(94dvh, 100%);
    border-radius: 18px 18px 0 0;
    padding-bottom: calc(1.25rem + var(--safe-bottom));
  }
}
</style>
