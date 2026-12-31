<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  createUser,
  downloadBackup,
  deleteUser,
  getSettings,
  getTmdbImageSizes,
  updateUserImageSizes,
  listAllLoginLogs,
  listLibraries,
  listMyDevices,
  listMyLoginLogs,
  listUsers,
  revokeMyDevice,
  updateSettings,
  updateAdultContent,
  updateUiLocale,
  updateUser,
} from '../api/client'
import type { AppSettings, AuthDevice, AuthLoginLog, AuthUser, MediaLibrary, TmdbImageSizes, UserImageSizes } from '../api/types'
import { changeAccount, currentUser, loadSession, reloadSession, refreshUserImageSizes, sessionEpoch, signOut } from '../auth/session'
import BackupRestore from '../components/BackupRestore.vue'
import FolioRadio from '../components/FolioRadio.vue'
import FolioSelect from '../components/FolioSelect.vue'
import { applyUiLocalePreference } from '../i18n'
import { ADULT_CONTENT_MODES, normalizeAdultContent, type AdultContentMode } from '../lib/adultContent'
import { confirmDialog } from '../lib/confirm'
import { SCRAPE_LANGUAGES, scrapeLanguageLabel } from '../lib/scrapeLanguage'
import { UI_LOCALES, uiLocaleLabel } from '../lib/uiLocale'
import { useI18n } from 'vue-i18n'
import {
  DEFAULT_CUSTOM_IMAGE_BASE,
  getImageCustomBase,
  getImageSourceMode,
  applyUserImageSizes,
  localImageSizes,
  setImageSourcePreference,
  type ImageSizeKind,
  type ImageSourceMode,
} from '../lib/imageSource'

const MASK = '********'
const { t } = useI18n()
const router = useRouter()
const route = useRoute()
const fromLibrary = computed(() => route.query.from === 'library')

const loading = ref(true)
const saving = ref(false)
const error = ref<string | null>(null)
const toast = ref<string | null>(null)
let toastTimer: number | null = null

function showToast(message: string) {
  toast.value = message
  if (toastTimer != null) window.clearTimeout(toastTimer)
  toastTimer = window.setTimeout(() => {
    toast.value = null
    toastTimer = null
  }, 2800)
}
const snapshot = ref<AppSettings | null>(null)
const isAdmin = computed(() => currentUser.value?.role === 'ADMIN')
const backupBusy = ref(false)
const section = ref<'appearance' | 'account' | 'images' | 'source' | 'playback' | 'match' | 'worker' | 'advanced' | 'backup'>(
  isAdmin.value ? 'source' : 'appearance',
)

const imageSourceMode = ref<ImageSourceMode>(getImageSourceMode())
const imageCustomBase = ref(getImageCustomBase())

function persistImageSource() {
  setImageSourcePreference(imageSourceMode.value, imageCustomBase.value)
  showToast(t('settings.imageSourceUpdated'))
}

function onImageSourceMode(mode: ImageSourceMode) {
  imageSourceMode.value = mode
  persistImageSource()
}

const users = ref<AuthUser[]>([])
const usersLoading = ref(false)
const adminUsers = computed(() => users.value.filter((user) => user.role === 'ADMIN'))
const memberUsers = computed(() => users.value.filter((user) => user.role !== 'ADMIN'))
const allLibraries = ref<MediaLibrary[]>([])
const editorOpen = ref(false)
const editorMode = ref<'create' | 'edit' | 'libraries'>('edit')
const editorUser = ref<AuthUser | null>(null)
const editorUsername = ref('')
const editorPassword = ref('')
const editorCurrentPassword = ref('')
const editorRole = ref<'ADMIN' | 'USER'>('USER')
const editorError = ref<string | null>(null)
/** libraryId -> '' | 'READ' | 'WRITE' */
const editorLibraryAccess = ref<Record<number, '' | 'READ' | 'WRITE'>>({})

const tmdbApiKey = ref('')
const tmdbInput = ref<HTMLInputElement | null>(null)
const omdbApiKey = ref('')
const tvdbApiKey = ref('')
const tvdbPin = ref('')
const opensubtitlesApiKey = ref('')

const form = reactive({
  tmdbLanguage: 'zh-CN',
  tmdbBaseUrl: '',
  tmdbRequestsPerSecond: 30,
  omdbBaseUrl: '',
  omdbRequestsPerSecond: 30,
  tvdbBaseUrl: '',
  tvdbRequestsPerSecond: 30,
  httpTimeoutSeconds: 10,
  matchAutoThreshold: 0.72,
  workerDelayMs: 2000,
  workerMaxAttempts: 3,
  workerConcurrency: 8,
  scanIntervalMinutes: 10,
  watchEnabled: true,
  playbackIgnoreBelowSeconds: 10,
  playbackCompleteRemainingSeconds: 30,
  transcodeHw: 'auto',
  transcodeMaxVideo: 1,
  transcodeVideoEnabled: true,
  remoteQuality: 'auto',
})

const languageDialogOpen = ref(false)
const uiLocaleDialogOpen = ref(false)
const uiLocaleSaving = ref(false)
const adultContentDialogOpen = ref(false)
const adultContentSaving = ref(false)
const remoteQualityDialogOpen = ref(false)
const boolChoiceDialog = ref<'transcodeVideo' | 'watchLibraries' | null>(null)
const remoteQualityOptions = computed(() => [
  { id: 'original', label: t('player.qualityOriginal') },
  { id: 'auto', label: t('player.qualityAuto') },
  { id: '2160p-20', label: t('player.quality2160') },
  { id: '1080p-8', label: t('player.quality1080') },
  { id: '720p-4', label: t('player.quality720') },
  { id: '480p-1.5', label: t('player.quality480') },
])
const remoteQualityDisplay = computed(
  () => remoteQualityOptions.value.find((item) => item.id === form.remoteQuality)?.label ?? t('player.qualityAuto'),
)
const languageEditable = computed(() => !!snapshot.value?.tmdbLanguageEditable)
const languageHint = computed(() =>
  languageEditable.value
    ? t('settings.scrapeLanguageEditableHint')
    : t('settings.scrapeLanguageLockedHint'),
)
const uiLocalePreference = computed(() => currentUser.value?.uiLocale ?? null)
const uiLocaleDisplay = computed(() =>
  uiLocalePreference.value
    ? uiLocaleLabel(uiLocalePreference.value)
    : t('common.followSystem'),
)
const adultContentPreference = computed(() => normalizeAdultContent(currentUser.value?.adultContent))
const adultContentLabels = computed<Record<AdultContentMode, string>>(() => ({
  show: t('settings.adultContentShow'),
  blur: t('settings.adultContentBlur'),
  hide: t('settings.adultContentHide'),
}))
const adultContentDisplay = computed(() => adultContentLabels.value[adultContentPreference.value])

function openLanguageDialog() {
  if (!languageEditable.value) return
  languageDialogOpen.value = true
}

function pickLanguage(code: string) {
  form.tmdbLanguage = code
  languageDialogOpen.value = false
}

function openUiLocaleDialog() {
  uiLocaleDialogOpen.value = true
}

async function pickUiLocale(code: string | null) {
  if (uiLocaleSaving.value) return
  uiLocaleSaving.value = true
  try {
    const user = await updateUiLocale(code)
    if (currentUser.value) {
      currentUser.value = { ...currentUser.value, uiLocale: user.uiLocale ?? null }
    }
    await applyUiLocalePreference(user.uiLocale ?? null)
    uiLocaleDialogOpen.value = false
    showToast(t('settings.saved'))
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('settings.saveFailed'))
  } finally {
    uiLocaleSaving.value = false
  }
}

function openAdultContentDialog() {
  adultContentDialogOpen.value = true
}

function openRemoteQualityDialog() {
  remoteQualityDialogOpen.value = true
}

function pickRemoteQuality(id: string) {
  form.remoteQuality = id
  remoteQualityDialogOpen.value = false
}

const boolChoiceTitle = computed(() =>
  boolChoiceDialog.value === 'watchLibraries' ? t('settings.watchLibrariesShort') : t('settings.transcodeVideoEnabled'),
)
const boolChoiceHint = computed(() =>
  boolChoiceDialog.value === 'watchLibraries' ? t('settings.watchLibrariesOffHint') : t('settings.transcodeVideoEnabledHint'),
)
const boolChoiceValue = computed(() =>
  boolChoiceDialog.value === 'watchLibraries' ? form.watchEnabled : form.transcodeVideoEnabled,
)

function pickBoolChoice(enabled: boolean) {
  if (boolChoiceDialog.value === 'watchLibraries') form.watchEnabled = enabled
  else form.transcodeVideoEnabled = enabled
  boolChoiceDialog.value = null
}

async function pickAdultContent(mode: AdultContentMode) {
  if (adultContentSaving.value) return
  if (mode === adultContentPreference.value) {
    adultContentDialogOpen.value = false
    return
  }
  adultContentSaving.value = true
  try {
    const user = await updateAdultContent(mode)
    if (currentUser.value) {
      currentUser.value = {
        ...currentUser.value,
        adultContent: normalizeAdultContent(user.adultContent),
      }
    }
    sessionEpoch.value += 1
    adultContentDialogOpen.value = false
    showToast(t('settings.saved'))
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('settings.saveFailed'))
  } finally {
    adultContentSaving.value = false
  }
}

const imageSizeFields: { kind: ImageSizeKind; label: string }[] = [
  { kind: 'poster', label: t('settings.posterSize') },
  { kind: 'backdrop', label: t('settings.backdropSize') },
  { kind: 'still', label: t('settings.stillSize') },
  { kind: 'profile', label: t('settings.profileSize') },
  { kind: 'logo', label: t('settings.logoSize') },
]
const imageSizeOptions = ref<TmdbImageSizes | null>(null)
const imageSizeLoading = ref(false)
const sizeDialog = ref<{ kind: ImageSizeKind; label: string } | null>(null)

const FALLBACK_IMAGE_SIZES: TmdbImageSizes = {
  source: 'fallback',
  poster: ['w92', 'w154', 'w185', 'w342', 'w500', 'w780', 'original'],
  backdrop: ['w300', 'w780', 'w1280', 'original'],
  still: ['w92', 'w185', 'w300', 'original'],
  profile: ['w45', 'w185', 'h632', 'original'],
  logo: ['w45', 'w92', 'w154', 'w185', 'w300', 'w500', 'original'],
}

function sizeOptionsFor(kind: ImageSizeKind, current: string): string[] {
  const base = imageSizeOptions.value?.[kind] ?? FALLBACK_IMAGE_SIZES[kind]
  if (!current || base.includes(current)) return base
  return [current, ...base]
}

function isOrphanSize(kind: ImageSizeKind, current: string): boolean {
  const base = imageSizeOptions.value?.[kind] ?? FALLBACK_IMAGE_SIZES[kind]
  return !!current && !base.includes(current)
}

async function ensureImageSizeOptions() {
  if (imageSizeOptions.value || imageSizeLoading.value) return
  imageSizeLoading.value = true
  try {
    imageSizeOptions.value = await getTmdbImageSizes()
  } catch {
    imageSizeOptions.value = FALLBACK_IMAGE_SIZES
  } finally {
    imageSizeLoading.value = false
  }
}

function openSizeDialog(field: (typeof imageSizeFields)[number]) {
  sizeDialog.value = field
  void ensureImageSizeOptions()
}

async function pickImageSize(size: string) {
  const field = sizeDialog.value
  if (!field) return
  const next: UserImageSizes = { ...localImageSizes, [field.kind]: size }
  try {
    applyUserImageSizes(await updateUserImageSizes(next))
    sizeDialog.value = null
    showToast(t('settings.imageSizesUpdated'))
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('settings.saveFailed'))
  }
}

async function exportBackup() {
  if (backupBusy.value) return
  backupBusy.value = true
  try {
    await downloadBackup()
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('settings.saveFailed'))
  } finally {
    backupBusy.value = false
  }
}

async function onBackupRestored(relogin: boolean) {
  if (relogin) {
    await signOut()
    await router.replace({ name: 'login' })
    return
  }
  await reloadSession()
  showToast(t('settings.saved'))
}

function onSizeDialogKey(e: KeyboardEvent) {
  if (e.key !== 'Escape') return
  if (sizeDialog.value) sizeDialog.value = null
  if (languageDialogOpen.value) languageDialogOpen.value = false
  if (remoteQualityDialogOpen.value) remoteQualityDialogOpen.value = false
  if (boolChoiceDialog.value) boolChoiceDialog.value = null
}

watch(section, (value) => {
  if (value === 'images') {
    refreshUserImageSizes()
    void ensureImageSizeOptions()
  }
})

const nav = computed(() => {
  const all = [
    { id: 'appearance' as const, label: t('settings.appearance') },
    { id: 'account' as const, label: t('account.security') },
    { id: 'images' as const, label: t('settings.images') },
    { id: 'source' as const, label: t('settings.source') },
    { id: 'playback' as const, label: t('settings.playback') },
    { id: 'match' as const, label: t('settings.match') },
    { id: 'worker' as const, label: t('settings.worker') },
    { id: 'advanced' as const, label: t('settings.advanced') },
    { id: 'backup' as const, label: t('settings.backup') },
  ]
  return isAdmin.value
    ? all
    : all.filter((item) => item.id === 'appearance' || item.id === 'account' || item.id === 'images')
})
const accountPanel = ref<'users' | 'devices' | 'login-logs'>('users')
const devices = ref<AuthDevice[]>([])
const devicesLoading = ref(false)
const devicesError = ref<string | null>(null)
const loginLogs = ref<AuthLoginLog[]>([])
const loginLogsLoading = ref(false)
const loginLogsError = ref<string | null>(null)
const loginLogsPage = ref(0)
const loginLogsTotalPages = ref(1)
const loginLogsQuery = ref('')
/** '' = 全部，'true' / 'false' = 成功 / 失败 */
const loginLogsSuccess = ref<'' | 'true' | 'false'>('')
const loginLogsFilterOpen = ref(false)
let loginLogsQueryTimer: number | null = null
let loginLogsFetchGen = 0

function loginLogsSuccessParam(): boolean | undefined {
  if (loginLogsSuccess.value === 'true') return true
  if (loginLogsSuccess.value === 'false') return false
  return undefined
}

const loginLogsFilterActive = computed(() => loginLogsSuccess.value !== '')

function loginLogsSuccessLabel() {
  if (loginLogsSuccess.value === 'true') return t('common.success')
  if (loginLogsSuccess.value === 'false') return t('common.failure')
  return t('common.all')
}

function applyLoginLogsSuccess(value: '' | 'true' | 'false') {
  loginLogsSuccess.value = value
  loginLogsFilterOpen.value = false
  flushLoginLogsQuery()
}

function flushLoginLogsQuery() {
  if (loginLogsQueryTimer != null) {
    window.clearTimeout(loginLogsQueryTimer)
    loginLogsQueryTimer = null
  }
  void loadLoginLogs(0, false)
}

watch(loginLogsQuery, () => {
  if (accountPanel.value !== 'login-logs') return
  if (loginLogsQueryTimer != null) window.clearTimeout(loginLogsQueryTimer)
  loginLogsQueryTimer = window.setTimeout(() => {
    loginLogsQueryTimer = null
    void loadLoginLogs(0, false)
  }, 320)
})
const activeAdminCount = computed(
  () => users.value.filter((user) => user.role === 'ADMIN' && !user.disabled).length,
)

function platformLabel(platform: string) {
  const value = platform.trim().toLowerCase()
  if (value === 'web') return 'Web'
  if (value === 'android' || value.startsWith('android ')) {
    const version = value.slice('android'.length).trim()
    return version ? `Android ${version}` : 'Android'
  }
  if (value === 'ios' || value.startsWith('ios ')) {
    const version = value.slice('ios'.length).trim()
    return version ? `iOS ${version}` : 'iOS'
  }
  return t('account.unknownPlatform')
}

function formatLastSeen(raw: string) {
  const time = new Date(raw)
  if (Number.isNaN(time.getTime())) return t('account.unknown')
  const delta = Date.now() - time.getTime()
  const minutes = Math.floor(delta / 60_000)
  if (minutes < 1) return t('account.activeJustNow')
  if (minutes < 60) return t('account.activeMinutes', { n: minutes })
  const hours = Math.floor(minutes / 60)
  if (hours < 24) return t('account.activeHours', { n: hours })
  const days = Math.floor(hours / 24)
  if (days < 7) return t('account.activeDays', { n: days })
  const two = (n: number) => String(n).padStart(2, '0')
  return `${time.getFullYear()}-${two(time.getMonth() + 1)}-${two(time.getDate())} ${two(time.getHours())}:${two(time.getMinutes())}`
}

function formatLogTime(raw: string) {
  const time = new Date(raw)
  if (Number.isNaN(time.getTime())) return raw
  const two = (n: number) => String(n).padStart(2, '0')
  return `${time.getFullYear()}-${two(time.getMonth() + 1)}-${two(time.getDate())} ${two(time.getHours())}:${two(time.getMinutes())}:${two(time.getSeconds())}`
}

async function loadDevices() {
  devicesLoading.value = true
  devicesError.value = null
  try {
    devices.value = (await listMyDevices()).filter((item) => !item.revoked)
  } catch (e) {
    devicesError.value = e instanceof Error ? e.message : t('account.devicesLoadFailed')
  } finally {
    devicesLoading.value = false
  }
}

async function revokeDevice(device: AuthDevice) {
  const ok = await confirmDialog({
    title: device.current ? t('account.revokeCurrentTitle') : t('account.revokeNamedTitle', { name: device.name }),
    message: device.current ? t('account.revokeCurrentMessage') : t('account.revokeOtherMessage'),
    confirmLabel: t('account.revoke'),
    danger: true,
  })
  if (!ok) return
  try {
    const result = await revokeMyDevice(device.id)
    if (result.current) {
      await signOut()
      await router.push({ name: 'login' })
      return
    }
    showToast(t('account.deviceRevoked'))
    await loadDevices()
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('account.revokeFailed'))
  }
}

async function loadLoginLogs(page = 0, append = false) {
  const gen = append ? loginLogsFetchGen : ++loginLogsFetchGen
  loginLogsLoading.value = true
  loginLogsError.value = null
  try {
    const success = loginLogsSuccessParam()
    const q = loginLogsQuery.value
    const result = isAdmin.value
      ? await listAllLoginLogs(page, 20, q, success)
      : await listMyLoginLogs(page, 20, q, success)
    if (gen !== loginLogsFetchGen) return
    loginLogs.value = append ? [...loginLogs.value, ...result.items] : result.items
    loginLogsPage.value = result.page
    loginLogsTotalPages.value = result.totalPages
  } catch (e) {
    if (gen !== loginLogsFetchGen) return
    loginLogsError.value = e instanceof Error ? e.message : t('account.loginLogsLoadFailed')
  } finally {
    if (gen === loginLogsFetchGen) loginLogsLoading.value = false
  }
}

async function openAccountPanel(panel: 'users' | 'devices' | 'login-logs') {
  accountPanel.value = panel
  if (panel === 'devices') await loadDevices()
  if (panel === 'login-logs') await loadLoginLogs(0, false)
}

const statusText = computed(() => {
  if (loading.value) return t('settings.loading')
  if (error.value) return error.value
  return null
})

function apply(data: AppSettings) {
  snapshot.value = data
  form.tmdbLanguage = data.tmdbLanguage || 'zh-CN'
  form.tmdbBaseUrl = data.tmdbBaseUrl
  form.tmdbRequestsPerSecond = data.tmdbRequestsPerSecond
  form.omdbBaseUrl = data.omdbBaseUrl
  form.omdbRequestsPerSecond = data.omdbRequestsPerSecond
  form.tvdbBaseUrl = data.tvdbBaseUrl
  form.tvdbRequestsPerSecond = data.tvdbRequestsPerSecond
  form.httpTimeoutSeconds = data.httpTimeoutSeconds
  form.matchAutoThreshold = data.matchAutoThreshold
  form.workerDelayMs = data.workerDelayMs
  form.workerMaxAttempts = data.workerMaxAttempts
  form.workerConcurrency = data.workerConcurrency
  form.scanIntervalMinutes = data.scanIntervalMinutes
  form.watchEnabled = data.watchEnabled
  form.playbackIgnoreBelowSeconds = data.playbackIgnoreBelowSeconds ?? 10
  form.playbackCompleteRemainingSeconds = data.playbackCompleteRemainingSeconds ?? 30
  form.transcodeHw = data.transcodeHw || 'auto'
  form.transcodeMaxVideo = data.transcodeMaxVideo ?? 1
  form.transcodeVideoEnabled = data.transcodeVideoEnabled !== false
  form.remoteQuality = data.remoteQuality || 'auto'
  tmdbApiKey.value = data.tmdbApiKeyConfigured ? MASK : ''
  omdbApiKey.value = data.omdbApiKeyConfigured ? MASK : ''
  tvdbApiKey.value = data.tvdbApiKeyConfigured ? MASK : ''
  tvdbPin.value = data.tvdbPinConfigured ? MASK : ''
  opensubtitlesApiKey.value = data.opensubtitlesApiKeyConfigured ? MASK : ''
}

function secretPayload(typed: string, configured: boolean): string | null {
  const value = typed.trim()
  if (value === MASK) return null
  if (!value) return configured ? '' : null
  return value
}

function selectMask(event: Event) {
  const input = event.target as HTMLInputElement
  if (input.value === MASK) input.select()
}

async function load() {
  loading.value = true
  error.value = null
  try {
    apply(await getSettings())
    if (snapshot.value && !snapshot.value.tmdbApiKeyConfigured) {
      section.value = 'source'
      await nextTick()
      tmdbInput.value?.focus()
    }
  } catch (e) {
    error.value = e instanceof Error ? e.message : t('settings.loadFailed')
  } finally {
    loading.value = false
  }
}

function isLastAdmin(user: AuthUser) {
  return user.role === 'ADMIN' && !user.disabled && activeAdminCount.value <= 1
}

function userInitial(username: string) {
  const trimmed = username.trim()
  return trimmed ? trimmed.slice(0, 1).toUpperCase() : '?'
}

function userMeta(user: AuthUser): { label: string; tone: string }[] {
  const flags: { label: string; tone: string }[] = []
  if (user.role !== 'ADMIN') {
    flags.push({
      label: user.libraries?.length ? t('account.libraryCount', { n: user.libraries.length }) : t('account.noLibraries'),
      tone: 'soft',
    })
  }
  if (user.disabled) flags.push({ label: t('common.disabled'), tone: 'danger' })
  if (user.id === currentUser.value?.id) flags.push({ label: t('common.current'), tone: 'accent' })
  return flags
}

function canDisable(user: AuthUser) {
  return isAdmin.value && user.id !== currentUser.value?.id && !isLastAdmin(user)
}

function canDelete(user: AuthUser) {
  return isAdmin.value && user.id !== currentUser.value?.id && !isLastAdmin(user)
}

async function loadUsers() {
  usersLoading.value = true
  try {
    if (isAdmin.value) {
      users.value = await listUsers()
    } else if (currentUser.value) {
      users.value = [currentUser.value]
    }
  } catch (e) {
    error.value = e instanceof Error ? e.message : t('account.usersLoadFailed')
  } finally {
    usersLoading.value = false
  }
}

function blankLibraryAccess(): Record<number, '' | 'READ' | 'WRITE'> {
  const next: Record<number, '' | 'READ' | 'WRITE'> = {}
  for (const library of allLibraries.value) next[library.id] = ''
  return next
}

function fillLibraryAccess(user: AuthUser | null) {
  const next = blankLibraryAccess()
  for (const item of user?.libraries ?? []) {
    if (item.access === 'READ' || item.access === 'WRITE') next[item.libraryId] = item.access
  }
  editorLibraryAccess.value = next
}

function selectedLibraries() {
  return Object.entries(editorLibraryAccess.value)
    .filter(([, access]) => access === 'READ' || access === 'WRITE')
    .map(([libraryId, access]) => ({ libraryId: Number(libraryId), access: access as 'READ' | 'WRITE' }))
}

async function ensureLibrariesLoaded() {
  if (allLibraries.value.length > 0 || !isAdmin.value) return
  try {
    allLibraries.value = await listLibraries()
  } catch {
    allLibraries.value = []
  }
}

function openCreate() {
  void ensureLibrariesLoaded().then(() => {
    editorMode.value = 'create'
    editorUser.value = null
    editorUsername.value = ''
    editorPassword.value = ''
    editorCurrentPassword.value = ''
    editorRole.value = 'USER'
    fillLibraryAccess(null)
    editorError.value = null
    editorOpen.value = true
  })
}

function openEdit(user: AuthUser) {
  editorMode.value = 'edit'
  editorUser.value = user
  editorUsername.value = user.username
  editorPassword.value = ''
  editorCurrentPassword.value = ''
  editorError.value = null
  editorOpen.value = true
}

function openLibraries(user: AuthUser) {
  void ensureLibrariesLoaded().then(() => {
    editorMode.value = 'libraries'
    editorUser.value = user
    fillLibraryAccess(user)
    editorError.value = null
    editorOpen.value = true
  })
}

async function submitEditor() {
  if (editorMode.value === 'libraries') {
    const editing = editorUser.value
    if (!editing) return
    saving.value = true
    editorError.value = null
    try {
      await updateUser(editing.id, { libraries: selectedLibraries() })
      editorOpen.value = false
      showToast(t('account.librariesSaved'))
      await loadUsers()
    } catch (e) {
      editorError.value = e instanceof Error ? e.message : t('settings.saveFailed')
    } finally {
      saving.value = false
    }
    return
  }
  const username = editorUsername.value.trim()
  const password = editorPassword.value
  if (username.length < 2) {
    editorError.value = t('account.usernameMin')
    return
  }
  if (editorMode.value === 'create' && password.length < 4) {
    editorError.value = t('account.passwordMin')
    return
  }
  if (password && password.length < 4) {
    editorError.value = t('account.passwordMin')
    return
  }
  const editing = editorUser.value
  const self = editing != null && editing.id === currentUser.value?.id
  if (editorMode.value === 'edit' && !isAdmin.value && !editorCurrentPassword.value) {
    editorError.value = t('account.currentPasswordRequired')
    return
  }
  if (editorMode.value === 'edit' && editing && username === editing.username && !password) {
    editorError.value = t('account.nothingToChange')
    return
  }
  saving.value = true
  editorError.value = null
  error.value = null
  try {
    if (editorMode.value === 'create') {
      await createUser({
        username,
        password,
        role: editorRole.value,
        libraries: editorRole.value === 'USER' ? selectedLibraries() : [],
      })
      editorOpen.value = false
      showToast(t('account.userCreated'))
      await loadUsers()
      return
    }
    if (!editing) return
    if (!isAdmin.value) {
      await changeAccount({
        currentPassword: editorCurrentPassword.value,
        username: username === editing.username ? undefined : username,
        newPassword: password || undefined,
      })
      editorOpen.value = false
      await signOut()
      await router.replace({ name: 'login' })
      return
    }
    const next = await updateUser(editing.id, {
      username: username === editing.username ? undefined : username,
      newPassword: password || undefined,
    })
    editorOpen.value = false
    if (self && (username !== editing.username || password)) {
      await signOut()
      await router.replace({ name: 'login' })
      return
    }
    if (self) currentUser.value = next
    showToast(t('settings.saved'))
    await loadUsers()
  } catch (e) {
    editorError.value = e instanceof Error ? e.message : t('settings.saveFailed')
  } finally {
    saving.value = false
  }
}

async function toggleDisabled(user: AuthUser) {
  const next = !user.disabled
  const ok = await confirmDialog({
    title: next ? t('account.disableUser') : t('account.enableUser'),
    message: next ? t('account.disableConfirm', { name: user.username }) : t('account.enableConfirm', { name: user.username }),
    confirmLabel: next ? t('common.disable') : t('common.enable'),
    danger: next,
  })
  if (!ok) return
  error.value = null
  try {
    await updateUser(user.id, { disabled: next })
    showToast(next ? t('common.disabled') : t('common.enable'))
    await loadUsers()
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('error.requestFailed'))
  }
}

async function removeUser(user: AuthUser) {
  const ok = await confirmDialog({
    title: t('account.deleteUser'),
    message: t('account.deleteConfirm', { name: user.username }),
    confirmLabel: t('common.delete'),
    danger: true,
  })
  if (!ok) return
  error.value = null
  try {
    await deleteUser(user.id)
    showToast(t('common.delete'))
    await loadUsers()
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('error.deleteFailed'))
  }
}

async function save() {
  if (!isAdmin.value || section.value === 'backup') return
  saving.value = true
  error.value = null
  try {
    const updated = await updateSettings({
      tmdbApiKey: secretPayload(tmdbApiKey.value, !!snapshot.value?.tmdbApiKeyConfigured),
      tmdbLanguage: languageEditable.value ? form.tmdbLanguage : null,
      tmdbBaseUrl: form.tmdbBaseUrl,
      tmdbRequestsPerSecond: Number(form.tmdbRequestsPerSecond),
      omdbApiKey: secretPayload(omdbApiKey.value, !!snapshot.value?.omdbApiKeyConfigured),
      omdbBaseUrl: form.omdbBaseUrl,
      omdbRequestsPerSecond: Number(form.omdbRequestsPerSecond),
      tvdbEnabled: tvdbApiKey.value.trim().length > 0,
      tvdbApiKey: secretPayload(tvdbApiKey.value, !!snapshot.value?.tvdbApiKeyConfigured),
      tvdbPin: secretPayload(tvdbPin.value, !!snapshot.value?.tvdbPinConfigured),
      opensubtitlesApiKey: secretPayload(opensubtitlesApiKey.value, !!snapshot.value?.opensubtitlesApiKeyConfigured),
      tvdbBaseUrl: form.tvdbBaseUrl,
      tvdbRequestsPerSecond: Number(form.tvdbRequestsPerSecond),
      httpTimeoutSeconds: Number(form.httpTimeoutSeconds),
      matchAutoThreshold: Number(form.matchAutoThreshold),
      workerDelayMs: Number(form.workerDelayMs),
      workerMaxAttempts: Number(form.workerMaxAttempts),
      workerConcurrency: Number(form.workerConcurrency),
      scanIntervalMinutes: Number(form.scanIntervalMinutes),
      watchEnabled: form.watchEnabled,
      playbackIgnoreBelowSeconds: Number(form.playbackIgnoreBelowSeconds),
      playbackCompleteRemainingSeconds: Number(form.playbackCompleteRemainingSeconds),
      transcodeHw: form.transcodeHw,
      transcodeMaxVideo: Number(form.transcodeMaxVideo),
      transcodeVideoEnabled: form.transcodeVideoEnabled,
      remoteQuality: form.remoteQuality,
    })
    apply(updated)
    if (currentUser.value && updated.tmdbLanguage) {
      currentUser.value = { ...currentUser.value, scrapeLanguage: updated.tmdbLanguage }
    }
    showToast(t('settings.saved'))
  } catch (e) {
    showToast(e instanceof Error ? e.message : t('settings.saveFailed'))
  } finally {
    saving.value = false
  }
}

function back() {
  void router.push({ name: 'wall' })
}

onUnmounted(() => {
  if (toastTimer != null) window.clearTimeout(toastTimer)
  if (loginLogsQueryTimer != null) window.clearTimeout(loginLogsQueryTimer)
  window.removeEventListener('keydown', onSizeDialogKey)
})

onMounted(async () => {
  window.addEventListener('keydown', onSizeDialogKey)
  await loadSession()
  if (!isAdmin.value) {
    section.value = 'appearance'
    loading.value = false
  } else if (fromLibrary.value) {
    section.value = 'source'
    void load()
  } else {
    void load()
  }
  void loadUsers()
  if (section.value === 'images') void ensureImageSizeOptions()
})
</script>

<template>
  <div class="settings">
    <header class="masthead">
      <div class="brand-block">
        <button type="button" class="back" @click="back">
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path d="M15 6l-6 6 6 6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
          </svg>
          {{ t('common.back') }}
        </button>
        <h1>{{ t('settings.title') }}</h1>
        <p v-if="fromLibrary && snapshot && !snapshot.tmdbApiKeyConfigured" class="lede">
          {{ t('settings.needTmdbFromLibrary') }}
        </p>
        <p v-else-if="snapshot && !snapshot.tmdbApiKeyConfigured" class="lede">
          {{ t('settings.needTmdb') }}
        </p>
      </div>
      <div class="mast-actions">
        <p v-if="statusText" :class="['status', { err: !!error }]">{{ statusText }}</p>
        <button
          v-else-if="isAdmin && section !== 'backup'"
          type="submit"
          form="settings-form"
          class="primary"
          :disabled="saving || loading"
        >
          {{ saving ? t('common.saving') : t('common.save') }}
        </button>
      </div>
    </header>

    <form id="settings-form" class="shell" @submit.prevent="save">
      <nav class="nav" :aria-label="t('settings.navAria')">
        <button
          v-for="item in nav"
          :key="item.id"
          type="button"
          :class="{ active: section === item.id }"
          @click="section = item.id"
        >
          {{ item.label }}
        </button>
      </nav>

      <div class="pane">
        <section v-show="section === 'appearance'">
          <label class="size-field">
            <span>{{ t('settings.uiLanguage') }}</span>
            <button type="button" class="size-input" @click="openUiLocaleDialog">
              <span class="size-input-value language-value">{{ uiLocaleDisplay }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
          </label>
          <label class="size-field">
            <span>{{ t('settings.adultContent') }}</span>
            <button type="button" class="size-input" @click="openAdultContentDialog">
              <span class="size-input-value language-value">{{ adultContentDisplay }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <small class="hint">{{ t('settings.adultContentHint') }}</small>
          </label>
        </section>

        <section v-show="section === 'account'">
          <div class="tabs" role="tablist" :aria-label="t('account.securityAria')">
            <button
              type="button"
              role="tab"
              :aria-selected="accountPanel === 'users'"
              :class="{ active: accountPanel === 'users' }"
              @click="openAccountPanel('users')"
            >
              {{ t('account.users') }}
            </button>
            <button
              type="button"
              role="tab"
              :aria-selected="accountPanel === 'devices'"
              :class="{ active: accountPanel === 'devices' }"
              @click="openAccountPanel('devices')"
            >
              {{ t('account.devices') }}
            </button>
            <button
              type="button"
              role="tab"
              :aria-selected="accountPanel === 'login-logs'"
              :class="{ active: accountPanel === 'login-logs' }"
              @click="openAccountPanel('login-logs')"
            >
              {{ t('account.loginLogs') }}
            </button>
          </div>

          <div v-show="accountPanel === 'users'">
            <div v-if="isAdmin" class="section-head">
              <button type="button" class="primary" @click="openCreate">{{ t('account.newUser') }}</button>
            </div>
            <p v-if="usersLoading" class="lede">{{ t('account.loadingUsers') }}</p>
            <p v-else-if="!users.length" class="lede">{{ t('account.noUsers') }}</p>
            <template v-else>
              <template v-if="isAdmin">
                <h3 v-if="adminUsers.length" class="user-group-title">{{ t('account.admins') }}</h3>
                <ul v-if="adminUsers.length" class="user-list">
                  <li
                    v-for="user in adminUsers"
                    :key="user.id"
                    :class="{ muted: user.disabled, self: user.id === currentUser?.id }"
                  >
                    <div class="user-identity">
                      <span class="user-avatar" aria-hidden="true">{{ userInitial(user.username) }}</span>
                      <div class="user-copy">
                        <strong>{{ user.username }}</strong>
                        <div v-if="userMeta(user).length" class="user-meta">
                          <span
                            v-for="flag in userMeta(user)"
                            :key="flag.label"
                            :class="['user-flag', flag.tone]"
                          >
                            {{ flag.label }}
                          </span>
                        </div>
                      </div>
                    </div>
                    <div class="user-actions">
                      <button v-if="user.id === currentUser?.id" type="button" class="ghost" @click="openEdit(user)">{{ t('account.changePassword') }}</button>
                      <button v-if="canDisable(user)" type="button" class="ghost" @click="toggleDisabled(user)">
                        {{ user.disabled ? t('common.enable') : t('common.disable') }}
                      </button>
                      <button v-if="canDelete(user)" type="button" class="ghost danger" @click="removeUser(user)">{{ t('common.delete') }}</button>
                    </div>
                  </li>
                </ul>
                <h3 v-if="memberUsers.length" class="user-group-title">{{ t('account.members') }}</h3>
                <ul v-if="memberUsers.length" class="user-list">
                  <li
                    v-for="user in memberUsers"
                    :key="user.id"
                    :class="{ muted: user.disabled, self: user.id === currentUser?.id }"
                  >
                    <div class="user-identity">
                      <span class="user-avatar" aria-hidden="true">{{ userInitial(user.username) }}</span>
                      <div class="user-copy">
                        <strong>{{ user.username }}</strong>
                        <div v-if="userMeta(user).length" class="user-meta">
                          <span
                            v-for="flag in userMeta(user)"
                            :key="flag.label"
                            :class="['user-flag', flag.tone]"
                          >
                            {{ flag.label }}
                          </span>
                        </div>
                      </div>
                    </div>
                    <div class="user-actions">
                      <button v-if="user.id === currentUser?.id" type="button" class="ghost" @click="openEdit(user)">{{ t('account.changePassword') }}</button>
                      <button type="button" class="ghost" @click="openLibraries(user)">{{ t('account.librariesTitle') }}</button>
                      <button v-if="canDisable(user)" type="button" class="ghost" @click="toggleDisabled(user)">
                        {{ user.disabled ? t('common.enable') : t('common.disable') }}
                      </button>
                      <button v-if="canDelete(user)" type="button" class="ghost danger" @click="removeUser(user)">{{ t('common.delete') }}</button>
                    </div>
                  </li>
                </ul>
              </template>
              <ul v-else class="user-list">
                <li
                  v-for="user in users"
                  :key="user.id"
                  :class="{ muted: user.disabled, self: user.id === currentUser?.id }"
                >
                  <div class="user-identity">
                    <span class="user-avatar" aria-hidden="true">{{ userInitial(user.username) }}</span>
                    <div class="user-copy">
                      <strong>{{ user.username }}</strong>
                      <div v-if="userMeta(user).length" class="user-meta">
                        <span
                          v-for="flag in userMeta(user)"
                          :key="flag.label"
                          :class="['user-flag', flag.tone]"
                        >
                          {{ flag.label }}
                        </span>
                      </div>
                    </div>
                  </div>
                  <div class="user-actions">
                    <button v-if="user.id === currentUser?.id" type="button" class="ghost" @click="openEdit(user)">{{ t('account.changePassword') }}</button>
                  </div>
                </li>
              </ul>
            </template>
          </div>

          <div v-show="accountPanel === 'devices'">
            <p v-if="devicesLoading" class="lede">{{ t('account.loadingDevices') }}</p>
            <p v-else-if="devicesError" class="lede err">{{ devicesError }}</p>
            <p v-else-if="!devices.length" class="lede">{{ t('account.noDevices') }}</p>
            <ul v-else class="user-list">
              <li v-for="device in devices" :key="device.id" :class="{ self: device.current }">
                <div class="user-identity">
                  <div class="user-copy">
                    <strong>{{ device.name }}</strong>
                    <div class="user-meta">
                      <span v-if="device.current" class="user-flag accent">{{ t('account.currentDevice') }}</span>
                      <span class="user-flag">{{ platformLabel(device.platform) }}</span>
                      <span class="user-flag">{{ formatLastSeen(device.lastSeenAt) }}</span>
                      <span v-if="device.deviceId" class="user-flag">ID {{ device.deviceId }}</span>
                      <span v-if="device.lastIp" class="user-flag">IP {{ device.lastIp }}</span>
                    </div>
                  </div>
                </div>
                <div class="user-actions">
                  <button type="button" class="ghost danger" @click="revokeDevice(device)">{{ t('account.revoke') }}</button>
                </div>
              </li>
            </ul>
          </div>

          <div v-show="accountPanel === 'login-logs'">
            <div class="log-toolbar">
              <label class="log-search">
                <span class="sr-only">{{ t('account.searchLoginLogs') }}</span>
                <input
                  v-model="loginLogsQuery"
                  type="search"
                  :placeholder="t('account.searchLoginLogsPlaceholder')"
                  @keydown.enter.prevent="flushLoginLogsQuery"
                />
              </label>
              <div class="log-filter">
                <button
                  type="button"
                  class="ghost"
                  :class="{ active: loginLogsFilterActive || loginLogsFilterOpen }"
                  :aria-expanded="loginLogsFilterOpen"
                  aria-haspopup="listbox"
                  @click="loginLogsFilterOpen = !loginLogsFilterOpen"
                >
                  {{ t('account.filter') }}{{ loginLogsFilterActive ? ` · ${loginLogsSuccessLabel()}` : '' }}
                </button>
                <Transition name="folio-pop">
                <div v-if="loginLogsFilterOpen" class="log-filter-menu" role="listbox" :aria-label="t('account.loginStatus')">
                  <button type="button" role="option" :aria-selected="loginLogsSuccess === ''" @click="applyLoginLogsSuccess('')">{{ t('common.all') }}</button>
                  <button type="button" role="option" :aria-selected="loginLogsSuccess === 'true'" @click="applyLoginLogsSuccess('true')">{{ t('common.success') }}</button>
                  <button type="button" role="option" :aria-selected="loginLogsSuccess === 'false'" @click="applyLoginLogsSuccess('false')">{{ t('common.failure') }}</button>
                </div>
                </Transition>
              </div>
            </div>
            <p v-if="loginLogsLoading && !loginLogs.length" class="lede">{{ t('account.loadingLoginLogs') }}</p>
            <p v-else-if="loginLogsError && !loginLogs.length" class="lede err">{{ loginLogsError }}</p>
            <p v-else-if="!loginLogs.length" class="lede">{{ t('account.noLoginLogs') }}</p>
            <ul v-else class="user-list">
              <li v-for="log in loginLogs" :key="log.id">
                <div class="user-identity">
                  <div class="user-copy">
                    <strong :class="log.success ? 'ok' : 'bad'">
                      {{ log.success ? t('common.success') : t('common.failure') }}<template v-if="!log.success && log.failureReason"> · {{ log.failureReason }}</template>
                    </strong>
                    <div class="user-meta">
                      <span class="user-flag">{{ formatLogTime(log.createdAt) }}</span>
                      <span v-if="isAdmin" class="user-flag">{{ log.username }}</span>
                      <span v-if="log.deviceName" class="user-flag">{{ log.deviceName }}</span>
                      <span v-if="log.ip" class="user-flag">IP {{ log.ip }}</span>
                    </div>
                  </div>
                </div>
              </li>
            </ul>
            <div v-if="loginLogsPage + 1 < loginLogsTotalPages" class="actions">
              <button type="button" class="ghost" :disabled="loginLogsLoading" @click="loadLoginLogs(loginLogsPage + 1, true)">
                {{ loginLogsLoading ? t('common.loading') : t('settings.loadMore') }}
              </button>
            </div>
          </div>
        </section>

        <section v-show="section === 'images'">
          <h2>{{ t('settings.imageSourceLegend') }}</h2>
          <p class="lede">
            {{ t('settings.imageSourceLede') }}
          </p>
          <fieldset class="image-source">
            <legend class="sr-only">{{ t('settings.imageSourceLegend') }}</legend>
            <label class="choice">
              <FolioRadio
                name="image-source"
                value="official"
                :model-value="imageSourceMode"
                @update:model-value="onImageSourceMode($event as ImageSourceMode)"
              />
              <span>{{ t('settings.imageOfficial') }}</span>
            </label>
            <label class="choice">
              <FolioRadio
                name="image-source"
                value="custom"
                :model-value="imageSourceMode"
                @update:model-value="onImageSourceMode($event as ImageSourceMode)"
              />
              <span>{{ t('settings.imageCustom') }}</span>
            </label>
          </fieldset>
          <label v-show="imageSourceMode === 'custom'">
            <span>{{ t('settings.customImagePrefix') }}</span>
            <input
              v-model="imageCustomBase"
              spellcheck="false"
              :placeholder="DEFAULT_CUSTOM_IMAGE_BASE"
              @change="persistImageSource"
            />
            <small class="hint">{{ t('settings.customImageHint') }}</small>
          </label>

          <h3 class="image-sizes-title">{{ t('settings.imageSizesTitle') }}</h3>
          <p class="lede image-sizes-lede">{{ t('settings.imageSizesHint') }}</p>
          <label v-for="field in imageSizeFields" :key="field.kind" class="size-field">
            <span>{{ field.label }}</span>
            <button type="button" class="size-input" @click="openSizeDialog(field)">
              <span class="size-input-value">{{ localImageSizes[field.kind] }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <small v-if="isOrphanSize(field.kind, localImageSizes[field.kind])" class="hint warn">
              {{ t('settings.staleSizeHint') }}
            </small>
          </label>
        </section>

        <section v-show="section === 'source'">
          <h2>{{ t('settings.source') }}</h2>
          <p v-if="fromLibrary && snapshot && !snapshot.tmdbApiKeyConfigured" class="lede">
            {{ t('settings.needTmdbFromLibrary') }}
          </p>
          <p v-else class="lede">{{ t('settings.sourceLedeFull') }}</p>
          <label>
            <span>{{ t('settings.tmdbKey') }}</span>
            <input
              ref="tmdbInput"
              v-model="tmdbApiKey"
              type="text"
              autocomplete="off"
              spellcheck="false"
              :placeholder="snapshot?.tmdbApiKeyConfigured ? '' : t('settings.tmdbKeyHint')"
              @focus="selectMask"
            />
          </label>
          <label class="size-field">
            <span>{{ t('settings.scrapeLanguage') }}</span>
            <button
              v-if="languageEditable"
              type="button"
              class="size-input"
              @click="openLanguageDialog"
            >
              <span class="size-input-value language-value">{{ scrapeLanguageLabel(form.tmdbLanguage) }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <input v-else :value="scrapeLanguageLabel(snapshot?.tmdbLanguage)" readonly />
            <small class="hint">{{ languageHint }}</small>
          </label>
          <label>
            <span>{{ t('settings.omdbKey') }}</span>
            <input
              v-model="omdbApiKey"
              type="text"
              autocomplete="off"
              spellcheck="false"
              :placeholder="snapshot?.omdbApiKeyConfigured ? '' : t('settings.omdbKeyHint')"
              @focus="selectMask"
            />
          </label>
          <label>
            <span>{{ t('settings.tvdbKey') }}</span>
            <input
              v-model="tvdbApiKey"
              type="text"
              autocomplete="off"
              spellcheck="false"
              :placeholder="snapshot?.tvdbApiKeyConfigured ? '' : t('settings.tvdbKeyHint')"
              @focus="selectMask"
            />
          </label>
          <label>
            <span>{{ t('settings.tvdbPin') }}</span>
            <input
              v-model="tvdbPin"
              type="text"
              autocomplete="off"
              spellcheck="false"
              :placeholder="snapshot?.tvdbPinConfigured ? '' : t('settings.tvdbPinHint')"
              @focus="selectMask"
            />
          </label>
          <label>
            <span>{{ t('settings.opensubtitlesKey') }}</span>
            <input
              v-model="opensubtitlesApiKey"
              type="text"
              autocomplete="off"
              spellcheck="false"
              :placeholder="snapshot?.opensubtitlesApiKeyConfigured ? '' : t('settings.opensubtitlesKeyHint')"
              @focus="selectMask"
            />
          </label>
        </section>

        <section v-show="section === 'playback'">
          <h2>{{ t('settings.playback') }}</h2>
          <label>
            <span>{{ t('settings.introSkipSeconds') }}</span>
            <input v-model.number="form.playbackIgnoreBelowSeconds" type="number" min="0" max="3600" step="1" />
            <small class="hint">{{ t('settings.introSkipHint') }}</small>
          </label>
          <label>
            <span>{{ t('settings.outroCompleteSeconds') }}</span>
            <input v-model.number="form.playbackCompleteRemainingSeconds" type="number" min="0" max="3600" step="1" />
            <small class="hint">{{ t('settings.outroCompleteHint') }}</small>
          </label>
          <label>
            <span>{{ t('settings.transcodeHw') }}</span>
            <FolioSelect
              :model-value="form.transcodeHw"
              :options="[
                { id: 'auto', label: t('settings.transcodeHwAuto') },
                { id: 'none', label: t('settings.transcodeHwNone') },
                { id: 'qsv', label: t('settings.transcodeHwQsv') },
                { id: 'vaapi', label: t('settings.transcodeHwVaapi') },
              ]"
              @update:model-value="form.transcodeHw = String($event)"
            />
            <small class="hint">{{ t('settings.transcodeHwHint') }}</small>
          </label>
          <label>
            <span>{{ t('settings.transcodeMaxVideo') }}</span>
            <input v-model.number="form.transcodeMaxVideo" type="number" min="1" max="8" step="1" />
          </label>
          <label class="size-field">
            <span>{{ t('settings.transcodeVideoEnabled') }}</span>
            <button type="button" class="size-input" @click="boolChoiceDialog = 'transcodeVideo'">
              <span class="size-input-value language-value">{{ form.transcodeVideoEnabled ? t('common.enable') : t('common.off') }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <small class="hint">{{ t('settings.transcodeVideoEnabledHint') }}</small>
          </label>
          <label class="size-field">
            <span>{{ t('settings.remoteQuality') }}</span>
            <button type="button" class="size-input" @click="openRemoteQualityDialog">
              <span class="size-input-value language-value">{{ remoteQualityDisplay }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <small class="hint">{{ t('settings.remoteQualityHint') }}</small>
          </label>
        </section>

        <section v-show="section === 'match'">
          <h2>{{ t('settings.match') }}</h2>
          <label>
            <span>{{ t('settings.matchThreshold') }}</span>
            <input v-model.number="form.matchAutoThreshold" type="number" min="0.1" max="1" step="0.01" />
          </label>
          <label>
            <span>{{ t('settings.scanInterval') }}</span>
            <input v-model.number="form.scanIntervalMinutes" type="number" min="1" max="1440" step="1" />
          </label>
          <label class="size-field">
            <span>{{ t('settings.watchLibrariesShort') }}</span>
            <button type="button" class="size-input" @click="boolChoiceDialog = 'watchLibraries'">
              <span class="size-input-value language-value">{{ form.watchEnabled ? t('common.enable') : t('common.off') }}</span>
              <span class="size-input-chevron" aria-hidden="true">›</span>
            </button>
            <small class="hint">{{ t('settings.watchLibrariesOffHint') }}</small>
          </label>
        </section>

        <section v-show="section === 'worker'">
          <h2>{{ t('settings.worker') }}</h2>
          <label>
            <span>{{ t('settings.workerConcurrency') }}</span>
            <input v-model.number="form.workerConcurrency" type="number" min="1" max="64" step="1" />
          </label>
          <label>
            <span>{{ t('settings.pollIntervalMs') }}</span>
            <input v-model.number="form.workerDelayMs" type="number" min="200" max="60000" step="100" />
          </label>
          <label>
            <span>{{ t('settings.maxAttempts') }}</span>
            <input v-model.number="form.workerMaxAttempts" type="number" min="1" max="10" step="1" />
          </label>
        </section>

        <section v-show="section === 'advanced'">
          <h2>{{ t('settings.advanced') }}</h2>
          <label>
            <span>{{ t('settings.tmdbUrl') }}</span>
            <input v-model="form.tmdbBaseUrl" spellcheck="false" />
          </label>
          <label>
            <span>{{ t('settings.tmdbRps') }}</span>
            <input v-model.number="form.tmdbRequestsPerSecond" type="number" min="0.1" step="0.1" />
          </label>
          <label>
            <span>{{ t('settings.omdbUrl') }}</span>
            <input v-model="form.omdbBaseUrl" spellcheck="false" />
          </label>
          <label>
            <span>{{ t('settings.omdbRps') }}</span>
            <input v-model.number="form.omdbRequestsPerSecond" type="number" min="0.1" step="0.1" />
          </label>
          <label>
            <span>{{ t('settings.tvdbUrl') }}</span>
            <input v-model="form.tvdbBaseUrl" spellcheck="false" />
          </label>
          <label>
            <span>{{ t('settings.tvdbRps') }}</span>
            <input v-model.number="form.tvdbRequestsPerSecond" type="number" min="0.1" step="0.1" />
          </label>
          <label>
            <span>{{ t('settings.apiTimeout') }}</span>
            <input v-model.number="form.httpTimeoutSeconds" type="number" min="1" max="120" step="1" />
          </label>
        </section>

        <section v-show="section === 'backup'">
          <h2>{{ t('settings.backup') }}</h2>
          <p class="lede">{{ t('settings.backupLede') }}</p>
          <div class="backup-actions">
            <button class="primary" type="button" :disabled="backupBusy" @click="exportBackup">
              {{ t('settings.exportBackup') }}
            </button>
          </div>
          <h2 class="backup-import">{{ t('settings.importBackup') }}</h2>
          <BackupRestore @done="onBackupRestored" />
        </section>
      </div>
    </form>
    <Transition name="folio-dialog">
    <div v-if="editorOpen" class="editor-overlay" @click.self="editorOpen = false">
      <form class="editor" @submit.prevent="submitEditor">
        <h2>
          {{
            editorMode === 'create'
              ? t('account.newUser')
              : editorMode === 'libraries'
                ? t('account.librariesFor', { name: editorUser?.username ?? '' })
                : t('account.changeAccount')
          }}
        </h2>
        <template v-if="editorMode !== 'libraries'">
          <label>
            <span>{{ t('account.username') }}</span>
            <input v-model="editorUsername" autocomplete="username" spellcheck="false" />
          </label>
          <label v-if="editorMode === 'edit' && !isAdmin">
            <span>{{ t('account.currentPassword') }}</span>
            <input v-model="editorCurrentPassword" type="password" autocomplete="current-password" />
          </label>
          <label>
            <span>{{ editorMode === 'create' ? t('account.password') : t('account.newPasswordOptional') }}</span>
            <input v-model="editorPassword" type="password" autocomplete="new-password" />
          </label>
          <label v-if="editorMode === 'create'">
            <span>{{ t('account.role') }}</span>
            <select v-model="editorRole">
              <option value="USER">{{ t('account.members') }}</option>
              <option value="ADMIN">{{ t('account.admins') }}</option>
            </select>
          </label>
        </template>
        <div
          v-if="(editorMode === 'create' && editorRole === 'USER') || editorMode === 'libraries'"
          class="library-perms"
        >
          <p class="library-perms-title">{{ t('account.librariesTitle') }}</p>
          <p v-if="allLibraries.length === 0" class="lede">{{ t('account.noLibrariesAssign') }}</p>
          <ul v-else class="library-perm-list">
            <li v-for="library in allLibraries" :key="library.id">
              <span class="library-perm-name">{{ library.name }}</span>
              <select v-model="editorLibraryAccess[library.id]">
                <option value="">{{ t('account.permissionNone') }}</option>
                <option value="READ">{{ t('account.permissionRead') }}</option>
                <option value="WRITE">{{ t('account.permissionWrite') }}</option>
              </select>
            </li>
          </ul>
        </div>
        <p v-if="editorError" class="editor-error">{{ editorError }}</p>
        <div class="editor-actions">
          <button type="button" class="ghost" @click="editorOpen = false">{{ t('common.cancel') }}</button>
          <button type="submit" class="primary" :disabled="saving">{{ saving ? t('common.saving') : t('common.save') }}</button>
        </div>
      </form>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="sizeDialog"
      class="size-overlay"
      @click.self="sizeDialog = null"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="sizeDialog.label">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ sizeDialog.label }}</h2>
            <p class="size-dialog-hint">
              {{ imageSizeLoading ? t('settings.loadingImageSizes') : t('settings.imageSizesDisplayOnly') }}
            </p>
          </div>
          <button type="button" class="ghost" @click="sizeDialog = null">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li v-for="size in sizeOptionsFor(sizeDialog.kind, localImageSizes[sizeDialog.kind])" :key="size">
            <button
              type="button"
              class="size-option"
              :class="{ active: localImageSizes[sizeDialog.kind] === size }"
              @click="pickImageSize(size)"
            >
              <span>{{ size }}</span>
              <span v-if="localImageSizes[sizeDialog.kind] === size" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="languageDialogOpen"
      class="size-overlay"
      @click.self="languageDialogOpen = false"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="t('settings.scrapeLanguage')">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ t('settings.scrapeLanguage') }}</h2>
            <p class="size-dialog-hint">{{ languageHint }}</p>
          </div>
          <button type="button" class="ghost" @click="languageDialogOpen = false">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li v-for="item in SCRAPE_LANGUAGES" :key="item.code">
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: form.tmdbLanguage === item.code }"
              @click="pickLanguage(item.code)"
            >
              <span>{{ item.label }}</span>
              <span v-if="form.tmdbLanguage === item.code" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="uiLocaleDialogOpen"
      class="size-overlay"
      @click.self="uiLocaleDialogOpen = false"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="t('settings.uiLanguage')">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ t('settings.uiLanguage') }}</h2>
          </div>
          <button type="button" class="ghost" @click="uiLocaleDialogOpen = false">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li>
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: !uiLocalePreference }"
              :disabled="uiLocaleSaving"
              @click="pickUiLocale(null)"
            >
              <span>{{ t('common.followSystem') }}</span>
              <span v-if="!uiLocalePreference" class="size-check">✓</span>
            </button>
          </li>
          <li v-for="item in UI_LOCALES" :key="item.code">
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: uiLocalePreference === item.code }"
              :disabled="uiLocaleSaving"
              @click="pickUiLocale(item.code)"
            >
              <span>{{ item.label }}</span>
              <span v-if="uiLocalePreference === item.code" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="adultContentDialogOpen"
      class="size-overlay"
      @click.self="adultContentDialogOpen = false"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="t('settings.adultContent')">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ t('settings.adultContent') }}</h2>
          </div>
          <button type="button" class="ghost" @click="adultContentDialogOpen = false">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li v-for="mode in ADULT_CONTENT_MODES" :key="mode">
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: adultContentPreference === mode }"
              :disabled="adultContentSaving"
              @click="pickAdultContent(mode)"
            >
              <span>{{ adultContentLabels[mode as AdultContentMode] }}</span>
              <span v-if="adultContentPreference === mode" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="remoteQualityDialogOpen"
      class="size-overlay"
      @click.self="remoteQualityDialogOpen = false"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="t('settings.remoteQuality')">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ t('settings.remoteQuality') }}</h2>
            <p class="size-dialog-hint">{{ t('settings.remoteQualityHint') }}</p>
          </div>
          <button type="button" class="ghost" @click="remoteQualityDialogOpen = false">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li v-for="item in remoteQualityOptions" :key="item.id">
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: form.remoteQuality === item.id }"
              @click="pickRemoteQuality(item.id)"
            >
              <span>{{ item.label }}</span>
              <span v-if="form.remoteQuality === item.id" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <Transition name="folio-dialog">
    <div
      v-if="boolChoiceDialog"
      class="size-overlay"
      @click.self="boolChoiceDialog = null"
    >
      <div class="size-dialog" role="dialog" aria-modal="true" :aria-label="boolChoiceTitle">
        <header class="size-dialog-head">
          <div class="size-dialog-titles">
            <h2>{{ boolChoiceTitle }}</h2>
            <p class="size-dialog-hint">{{ boolChoiceHint }}</p>
          </div>
          <button type="button" class="ghost" @click="boolChoiceDialog = null">{{ t('common.close') }}</button>
        </header>
        <div class="size-dialog-rule" />
        <ul class="size-options">
          <li>
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: boolChoiceValue }"
              @click="pickBoolChoice(true)"
            >
              <span>{{ t('common.enable') }}</span>
              <span v-if="boolChoiceValue" class="size-check">✓</span>
            </button>
          </li>
          <li>
            <button
              type="button"
              class="size-option language-option"
              :class="{ active: !boolChoiceValue }"
              @click="pickBoolChoice(false)"
            >
              <span>{{ t('common.off') }}</span>
              <span v-if="!boolChoiceValue" class="size-check">✓</span>
            </button>
          </li>
        </ul>
      </div>
    </div>
    </Transition>
    <p v-if="toast" class="toast" role="status">{{ toast }}</p>
  </div>
</template>

<style scoped>
.settings {
  width: min(1080px, calc(100% - 2.5rem));
  max-width: 100%;
  margin: 0 auto;
  padding: calc(2rem + var(--safe-top)) 0 calc(4rem + var(--safe-bottom));
}

.masthead {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  gap: 1rem;
  padding-bottom: 1.25rem;
  border-bottom: 1px solid var(--line);
  margin-bottom: 1.25rem;
}

.back {
  display: inline-flex;
  align-items: center;
  gap: 0.15rem;
  margin-bottom: 0.7rem;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.72);
  color: var(--ink);
  border-radius: 999px;
  padding: 0.45rem 0.85rem 0.45rem 0.55rem;
  cursor: pointer;
  font-weight: 650;
  font-size: 0.88rem;
}

.back svg {
  width: 1.05rem;
  height: 1.05rem;
}

.back:hover {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.5);
}

.brand-block h1 {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(2rem, 4vw, 2.75rem);
  letter-spacing: -0.03em;
}

.sr-only {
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

.image-source {
  border: 0;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.65rem;
}

.image-source .choice {
  display: flex;
  align-items: center;
  gap: 0.65rem;
  margin: 0;
  cursor: pointer;
  font-size: 0.95rem;
  color: var(--ink);
  user-select: none;
}

.image-source .choice:focus-within {
  color: var(--copper);
}

.image-sizes-title {
  margin: 0.35rem 0 0;
  font-size: 1.05rem;
  font-weight: 650;
  color: var(--ink);
}

.image-sizes-lede {
  margin: 0.35rem 0 0.9rem;
}

.lede,
.status {
  margin: 0.5rem 0 0;
  color: var(--ink-muted);
}

.status.err {
  color: var(--danger);
}

.mast-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.75rem;
}

.shell {
  display: grid;
  grid-template-columns: 11.5rem minmax(0, 1fr);
  gap: 1.25rem;
  align-items: start;
}

.nav {
  display: grid;
  gap: 0.3rem;
  padding: 0.45rem;
  border: 1px solid var(--line);
  border-radius: var(--radius);
  background: rgba(18, 21, 28, 0.55);
  position: sticky;
  top: calc(0.75rem + var(--safe-top));
}

.nav button {
  text-align: left;
  border: 0;
  background: transparent;
  color: var(--ink-muted);
  padding: 0.7rem 0.85rem;
  border-radius: 10px;
  cursor: pointer;
  font-weight: 650;
}

.nav button:hover {
  color: var(--ink);
  background: rgba(242, 239, 232, 0.05);
}

.nav button.active {
  color: var(--ink);
  background: linear-gradient(135deg, rgba(212, 165, 116, 0.22), rgba(95, 179, 168, 0.16));
}

.pane {
  display: grid;
  gap: 1rem;
  min-width: 0;
}

section {
  display: grid;
  gap: 0.85rem;
  padding: 1.15rem 1.2rem;
  border: 1px solid var(--line);
  border-radius: var(--radius);
  background: rgba(18, 21, 28, 0.55);
}

h2 {
  margin: 0;
  font-size: 1.05rem;
}

label {
  display: grid;
  gap: 0.35rem;
}

label span {
  font-size: 0.82rem;
  color: var(--ink-muted);
}

label .hint {
  font-size: 0.78rem;
  color: var(--ink-faint);
  line-height: 1.4;
}

.field-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 0.55rem;
  align-items: center;
}

.size-field {
  margin: 0;
}

.size-input {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
  width: 100%;
  height: 2.7rem;
  padding: 0 0.85rem;
  border: 1px solid var(--line-strong);
  border-radius: 12px;
  background: rgba(18, 21, 28, 0.86);
  color: var(--ink);
  text-align: left;
  cursor: pointer;
  font: inherit;
}

.size-input:hover {
  border-color: rgba(212, 165, 116, 0.45);
}

.size-input:focus-visible {
  outline: none;
  border-color: var(--copper);
}

.size-input-value {
  font-family: var(--font-mono, ui-monospace, monospace);
  font-size: 0.95rem;
}

.size-input-value.language-value {
  font-family: inherit;
}

.size-input-chevron {
  color: var(--ink-faint);
  font-size: 1.15rem;
  line-height: 1;
}

label .hint.warn {
  color: var(--danger);
}

.size-overlay {
  position: fixed;
  inset: 0;
  z-index: 40;
  display: grid;
  place-items: center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.5);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
}

.size-dialog {
  width: min(20rem, 100%);
  max-height: min(70vh, 32rem);
  overflow: auto;
  border: 1px solid var(--line-strong);
  border-radius: 16px;
  background: rgba(18, 21, 28, 0.96);
  padding: 1rem 0.875rem 0.75rem;
  box-shadow: 0 18px 40px rgba(0, 0, 0, 0.35);
}

.size-dialog-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 0.75rem;
}

.size-dialog-titles {
  min-width: 0;
  flex: 1;
}

.size-dialog-head h2 {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.35rem;
  letter-spacing: -0.02em;
  color: var(--ink);
}

.size-dialog-hint {
  margin: 0.35rem 0 0;
  color: var(--ink-faint);
  font-size: 0.78rem;
  line-height: 1.4;
  font-weight: 400;
}

.size-dialog-rule {
  height: 1px;
  margin: 0.75rem 0 0.5rem;
  background: var(--line);
}

.size-options {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 2px;
}

.size-option {
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.5rem;
  border: 0;
  background: transparent;
  color: var(--ink);
  border-radius: 10px;
  padding: 0.7rem 0.75rem;
  cursor: pointer;
  font-family: var(--font-mono, ui-monospace, monospace);
  font-size: 0.9375rem;
  line-height: 1.25;
  font-weight: 400;
}

.size-option:hover {
  background: rgba(255, 255, 255, 0.04);
}

.size-option.active {
  background: var(--copper-soft, rgba(212, 165, 116, 0.18));
  color: var(--copper);
  font-weight: 600;
}

.language-option {
  font-family: inherit;
}

.size-check {
  flex: none;
  width: 1.125rem;
  color: var(--copper);
  font-size: 1rem;
  line-height: 1;
  font-weight: 700;
}

.field-row .ghost {
  height: 2.7rem;
  padding: 0 0.95rem;
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
  white-space: nowrap;
}

.field-row .ghost:hover:not(:disabled) {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.field-row .ghost:disabled {
  opacity: 0.45;
  cursor: default;
}

input,
select {
  height: 2.7rem;
  padding: 0 0.85rem;
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.86);
  color: var(--ink);
  outline: none;
}

select {
  appearance: none;
  padding-right: 2.1rem;
  background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='16' height='16' viewBox='0 0 24 24' fill='none'%3E%3Cpath d='M6 9l6 6 6-6' stroke='%239B968C' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E");
  background-repeat: no-repeat;
  background-position: right 0.75rem center;
}

input:focus,
select:focus {
  border-color: rgba(212, 165, 116, 0.55);
  box-shadow: 0 0 0 3px var(--copper-soft);
}

.ghost,
.primary {
  border-radius: 999px;
  cursor: pointer;
  font-weight: 650;
}

.ghost {
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
  padding: 0.45rem 0.95rem;
}

.ghost:hover:not(:disabled) {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.ghost:disabled {
  opacity: 0.45;
  cursor: default;
}

.actions {
  display: flex;
  justify-content: flex-end;
  margin-top: 0.85rem;
}

.backup-actions {
  display: flex;
  justify-content: flex-start;
}

.backup-import {
  margin-top: 1.15rem;
}

.primary {
  border: 0;
  padding: 0.55rem 1.2rem;
  color: #1a140e;
  background: var(--copper);
}

.primary:disabled {
  opacity: 0.6;
  cursor: wait;
}

@media (max-width: 820px) {
  .settings {
    width: 100%;
    padding-left: 1rem;
    padding-right: 1rem;
  }

  .shell {
    grid-template-columns: 1fr;
  }

  .nav {
    position: static;
    grid-auto-flow: column;
    grid-auto-columns: max-content;
    overflow-x: auto;
    gap: 0.2rem;
  }

  .nav button {
    white-space: nowrap;
  }
}

.user-group-title {
  margin: 1.1rem 0 0.55rem;
  font-size: 0.78rem;
  font-weight: 650;
  letter-spacing: 0.04em;
  color: var(--ink-faint, #8b8790);
}

.user-group-title:first-of-type {
  margin-top: 0.35rem;
}

.section-head {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 0.75rem;
  margin-bottom: 0.85rem;
}

.section-head:has(h2) {
  justify-content: space-between;
}

.section-head .primary {
  height: 2.4rem;
  border-radius: 999px;
}

.tabs {
  display: flex;
  gap: 0.35rem;
  margin: 0 0 0.85rem;
  overflow-x: auto;
  scrollbar-width: none;
}

.tabs::-webkit-scrollbar {
  display: none;
}

.tabs button {
  flex: 0 0 auto;
  border: 0;
  background: transparent;
  color: var(--ink-muted);
  padding: 0.45rem 0.95rem;
  border-radius: 999px;
  cursor: pointer;
  font-weight: 600;
  font-size: 0.88rem;
}

.tabs button.active {
  color: var(--ink);
  background: linear-gradient(135deg, rgba(212, 165, 116, 0.22), rgba(95, 179, 168, 0.18));
}

.user-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.55rem;
}

.user-list li {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 0.85rem 1rem;
  padding: 0.85rem 1rem;
  border: 1px solid var(--line);
  border-radius: 14px;
  background: rgba(18, 21, 28, 0.42);
}

.user-list li.self {
  border-color: rgba(212, 165, 116, 0.28);
  background: linear-gradient(135deg, rgba(212, 165, 116, 0.1), rgba(18, 21, 28, 0.4));
}

.user-list li.muted {
  opacity: 0.72;
}

.user-identity {
  display: flex;
  align-items: center;
  gap: 0.75rem;
  min-width: 0;
  flex: 1 1 12rem;
}

.user-avatar {
  flex: 0 0 auto;
  width: 2.4rem;
  height: 2.4rem;
  display: grid;
  place-items: center;
  border-radius: 999px;
  background: rgba(212, 165, 116, 0.16);
  color: var(--copper);
  font-weight: 700;
  font-size: 0.95rem;
  letter-spacing: 0.02em;
}

.user-list li.self .user-avatar {
  background: rgba(212, 165, 116, 0.28);
  color: #f2efe8;
}

.user-copy {
  min-width: 0;
  display: grid;
  gap: 0.35rem;
}

.user-copy strong {
  font-size: 1rem;
  font-weight: 650;
  letter-spacing: -0.01em;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.user-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 0.35rem;
}

.user-flag {
  font-size: 0.72rem;
  line-height: 1.2;
  color: var(--ink-muted);
  border: 1px solid var(--line);
  border-radius: 999px;
  padding: 0.18rem 0.5rem;
}

.user-flag.accent {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.4);
  background: rgba(212, 165, 116, 0.1);
}

.user-flag.danger {
  color: var(--danger, #e07a6a);
  border-color: rgba(224, 122, 106, 0.4);
  background: rgba(224, 122, 106, 0.1);
}

.user-copy .ok {
  color: var(--teal, #5fb3a8);
}

.user-copy .bad {
  color: var(--danger, #e07a6a);
}

.lede.err {
  color: var(--danger, #e07a6a);
}

.lede.muted {
  color: var(--ink-faint, #8b8790);
  font-size: 0.85rem;
}

.filter-row {
  display: flex;
  flex-wrap: wrap;
  gap: 0.75rem 1rem;
  margin: 0.75rem 0 1rem;
}

.inline-filter {
  display: grid;
  gap: 0.35rem;
  margin: 0;
  min-width: 10rem;
  max-width: 18rem;
  flex: 1 1 10rem;
}

.log-toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.65rem 0.75rem;
  margin: 0.15rem 0 1rem;
}

.log-search {
  flex: 1 1 14rem;
  margin: 0;
  min-width: 0;
}

.log-search input {
  width: 100%;
}

.log-filter {
  position: relative;
  flex: 0 0 auto;
}

.log-filter > .ghost.active {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.log-filter-menu {
  position: absolute;
  right: 0;
  top: calc(100% + 0.4rem);
  z-index: 8;
  min-width: 8.5rem;
  display: grid;
  gap: 0.2rem;
  padding: 0.35rem;
  border: 1px solid var(--line-strong);
  border-radius: 12px;
  background: rgba(18, 21, 28, 0.96);
  box-shadow: 0 12px 28px rgba(0, 0, 0, 0.35);
}

.log-filter-menu button {
  border: 0;
  border-radius: 8px;
  background: transparent;
  color: var(--ink-muted);
  text-align: left;
  padding: 0.45rem 0.65rem;
  font: inherit;
  cursor: pointer;
}

.log-filter-menu button[aria-selected='true'],
.log-filter-menu button:hover {
  color: var(--ink);
  background: rgba(212, 165, 116, 0.14);
}

.user-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 0.4rem;
}

.user-actions .ghost {
  height: 2.15rem;
  padding: 0 0.8rem;
  border: 1px solid var(--line-strong);
  border-radius: 999px;
  background: transparent;
  color: var(--ink-muted);
  font-size: 0.85rem;
}

.user-actions .ghost:hover {
  color: var(--ink);
  border-color: rgba(212, 165, 116, 0.45);
}

.user-actions .ghost.danger {
  color: var(--danger, #e07a6a);
  border-color: rgba(224, 122, 106, 0.45);
}

.user-actions .ghost.danger:hover {
  background: rgba(224, 122, 106, 0.1);
}

.editor-overlay {
  position: fixed;
  inset: 0;
  z-index: 30;
  display: grid;
  place-items: center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.45);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
}

.editor {
  width: min(420px, 100%);
  display: grid;
  gap: 0.85rem;
  padding: 1.2rem;
  border: 1px solid var(--line);
  border-radius: var(--radius);
  background: var(--bg-panel, #161a22);
}

.editor-error {
  margin: 0;
  color: var(--danger, #e07a6a);
  font-size: 0.85rem;
}

.editor-actions {
  display: flex;
  justify-content: flex-end;
  align-items: center;
  gap: 0.65rem;
}

.editor-actions .ghost,
.editor-actions .primary {
  box-sizing: border-box;
  height: 2.5rem;
  min-width: 5.25rem;
  padding: 0 1.15rem;
  font-size: 0.95rem;
  line-height: 1;
}

.editor-actions .ghost {
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
}

.library-perms {
  display: grid;
  gap: 0.55rem;
}

.library-perms-title {
  margin: 0;
  color: var(--ink-muted);
  font-size: 0.88rem;
}

.library-perm-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.45rem;
  max-height: 14rem;
  overflow: auto;
}

.library-perm-list li {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
}

.library-perm-name {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.library-perm-list select {
  width: 6.5rem;
  flex: 0 0 auto;
}

.toast {
  position: fixed;
  left: 50%;
  bottom: calc(1.25rem + var(--safe-bottom));
  z-index: 40;
  transform: translateX(-50%);
  max-width: min(32rem, calc(100% - 2rem));
  margin: 0;
  padding: 0.75rem 1rem;
  border-radius: 12px;
  background: var(--bg-soft);
  color: var(--ink);
  box-shadow: var(--shadow);
}
</style>
