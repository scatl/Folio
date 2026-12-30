<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { confirmManualMatch, deleteScrapeJob, listScrapeJobs, retryScrapeJob } from '../api/client'
import { subscribeScrapeEvents } from '../api/events'
import type { MatchCandidate, ReviewFileRow, ScrapeJobRow } from '../api/types'
import EmptyState from '../components/EmptyState.vue'
import FolioCheck from '../components/FolioCheck.vue'
import LoadingState from '../components/LoadingState.vue'
import ManualMatchDialog from '../components/ManualMatchDialog.vue'
import { localizeMessage } from '../i18n'
import { confirmDialog } from '../lib/confirm'

const { t } = useI18n()
const router = useRouter()

const items = ref<ScrapeJobRow[]>([])
const page = ref(0)
const total = ref(0)
const totalPages = ref(0)
const loading = ref(true)
const loadingMore = ref(false)
const error = ref<string | null>(null)
const statusFilter = ref('')
const deletingId = ref<number | null>(null)
const retryingId = ref<number | null>(null)
const deletingGroupKey = ref<string | null>(null)
const matchJobs = ref<ScrapeJobRow[]>([])
const matchBatchSelected = ref(false)
const actionError = ref<string | null>(null)
const expandedGroups = ref<Record<string, boolean>>({})
const selectedByGroup = ref<Record<string, number[]>>({})

const bottomSentinel = ref<HTMLElement | null>(null)

let unsubscribeEvents: (() => void) | null = null
let bottomObserver: IntersectionObserver | null = null

interface JobGroup {
  key: string
  seriesFolder: string
  mediaLibraryId: number | null
  mediaLibraryName: string | null
  title: string
  jobs: ScrapeJobRow[]
}

const empty = computed(() => !loading.value && !error.value && items.value.length === 0)
const hasMore = computed(() => page.value + 1 < totalPages.value)
const statusText = computed(() => {
  if (loading.value) return t('tasks.loading')
  if (error.value) return error.value
  return t('tasks.count', { n: total.value })
})
/** 待确认 / 失败按剧文件夹折叠；排队中 / 执行中仍单条。全部页签也折叠可折叠项。 */
function isFoldableJob(job: ScrapeJobRow) {
  return job.matchStatus === 'needs_review' || job.matchStatus === 'failed'
}

/** 按文件直接上级目录折叠（Season 01 / Season 02 各一组），不合并到剧根目录。 */
function folderForJob(job: ScrapeJobRow) {
  return parentPath(job.locator)
}

function groupKeyFor(job: ScrapeJobRow) {
  const folder = folderForJob(job)
  return `${job.mediaLibraryId ?? 'none'}::${folder || job.fileId}`
}

function buildGroups(jobs: ScrapeJobRow[]): JobGroup[] {
  const map = new Map<string, JobGroup>()
  for (const job of jobs) {
    const folder = folderForJob(job)
    const key = groupKeyFor(job)
    const existing = map.get(key)
    if (existing) {
      existing.jobs.push(job)
      continue
    }
    const name = folderName(folder)
    const show = majorityTitle([job])
    map.set(key, {
      key,
      seriesFolder: folder,
      mediaLibraryId: job.mediaLibraryId,
      mediaLibraryName: job.mediaLibraryName,
      title: show && name && show !== name ? `${show} · ${name}` : name || show || job.fileName,
      jobs: [job],
    })
  }
  for (const group of map.values()) {
    const name = folderName(group.seriesFolder)
    const show = majorityTitle(group.jobs)
    group.title = show && name && show !== name ? `${show} · ${name}` : name || show || group.title
    group.jobs.sort((a, b) => {
      const sa = a.parsedSeason ?? 0
      const sb = b.parsedSeason ?? 0
      if (sa !== sb) return sa - sb
      return (a.parsedEpisode ?? 0) - (b.parsedEpisode ?? 0)
    })
  }
  return [...map.values()]
}

type ListEntry = { type: 'group'; group: JobGroup } | { type: 'job'; job: ScrapeJobRow }

const listEntries = computed<ListEntry[]>(() => {
  const filter = statusFilter.value
  if (filter === 'needs_review' || filter === 'failed') {
    return buildGroups(items.value).map((group) => ({ type: 'group', group }))
  }
  if (filter === 'queued' || filter === 'running') {
    return items.value.map((job) => ({ type: 'job', job }))
  }
  // 全部：可折叠任务按组插入首次出现位置，其余保持单条
  const foldable = items.value.filter(isFoldableJob)
  const groupsByKey = new Map(buildGroups(foldable).map((group) => [group.key, group]))
  const seen = new Set<string>()
  const entries: ListEntry[] = []
  for (const job of items.value) {
    if (!isFoldableJob(job)) {
      entries.push({ type: 'job', job })
      continue
    }
    const key = groupKeyFor(job)
    if (seen.has(key)) continue
    seen.add(key)
    const group = groupsByKey.get(key)
    if (group) entries.push({ type: 'group', group })
  }
  return entries
})

function groupMatchStatus(group: JobGroup) {
  if (group.jobs.some((job) => job.matchStatus === 'needs_review')) return 'needs_review'
  if (group.jobs.some((job) => job.matchStatus === 'failed')) return 'failed'
  return group.jobs[0]?.matchStatus || 'needs_review'
}

const matchFiles = computed<ReviewFileRow[]>(() =>
  matchJobs.value.map((job) => ({
    id: job.fileId,
    fileName: job.fileName,
    locator: job.locator,
    status: job.matchStatus,
    parsedTitle: job.parsedTitle,
    parsedYear: job.parsedYear,
    parsedSeason: job.parsedSeason,
    parsedEpisode: job.parsedEpisode,
    confidence: job.confidence,
    message: job.message,
  })),
)

function parentPath(locator: string) {
  const normalized = locator.replace(/\\/g, '/')
  const slash = normalized.lastIndexOf('/')
  return slash <= 0 ? '' : normalized.slice(0, slash)
}

function folderName(folder: string) {
  const normalized = folder.replace(/\\/g, '/')
  return normalized.substring(normalized.lastIndexOf('/') + 1) || folder
}

function majorityTitle(jobs: ScrapeJobRow[]) {
  const counts = new Map<string, number>()
  for (const job of jobs) {
    const title = job.parsedTitle?.trim()
    if (!title) continue
    counts.set(title, (counts.get(title) ?? 0) + 1)
  }
  let best = ''
  let bestCount = 0
  for (const [title, count] of counts) {
    if (count > bestCount) {
      best = title
      bestCount = count
    }
  }
  return best
}

function isExpanded(key: string) {
  return !!expandedGroups.value[key]
}

function toggleGroup(key: string) {
  expandedGroups.value = { ...expandedGroups.value, [key]: !expandedGroups.value[key] }
}

function selectableJobs(group: JobGroup) {
  return group.jobs.filter(
    (job) => canManualMatch(job) && job.parsedSeason != null && job.parsedEpisode != null,
  )
}

function selectedIds(groupKey: string) {
  return selectedByGroup.value[groupKey] ?? []
}

function isSelected(groupKey: string, fileId: number) {
  return selectedIds(groupKey).includes(fileId)
}

function toggleSelect(groupKey: string, fileId: number) {
  const current = new Set(selectedIds(groupKey))
  if (current.has(fileId)) current.delete(fileId)
  else current.add(fileId)
  selectedByGroup.value = { ...selectedByGroup.value, [groupKey]: [...current] }
}

function allSelected(group: JobGroup) {
  const selectable = selectableJobs(group)
  if (!selectable.length) return false
  const selected = new Set(selectedIds(group.key))
  return selectable.every((job) => selected.has(job.fileId))
}

function toggleSelectAll(group: JobGroup) {
  if (allSelected(group)) {
    selectedByGroup.value = { ...selectedByGroup.value, [group.key]: [] }
    return
  }
  selectedByGroup.value = {
    ...selectedByGroup.value,
    [group.key]: selectableJobs(group).map((job) => job.fileId),
  }
}

function groupMessage(group: JobGroup) {
  return shortMessage(group.jobs[0]?.lastError || group.jobs[0]?.message)
}

function jobStatusLabel(status: string) {
  switch (status) {
    case 'queued':
      return t('tasks.status.queued')
    case 'running':
      return t('tasks.status.running')
    case 'succeeded':
      return t('tasks.status.succeeded')
    case 'failed':
      return t('tasks.status.failed')
    default:
      return status
  }
}

function matchStatusLabel(status: string) {
  switch (status) {
    case 'pending':
      return t('tasks.match.pending')
    case 'matched':
      return t('tasks.match.matched')
    case 'needs_review':
      return t('tasks.match.needsReview')
    case 'failed':
      return t('tasks.match.failed')
    default:
      return status
  }
}

function canManualMatch(job: ScrapeJobRow) {
  return (
    job.matchStatus === 'needs_review' ||
    job.matchStatus === 'failed' ||
    job.matchStatus === 'matched'
  )
}

function canDelete(job: ScrapeJobRow) {
  return job.status !== 'running'
}

function canRetry(job: ScrapeJobRow) {
  return job.status === 'failed' || job.matchStatus === 'failed'
}

function shortMessage(message: string | null | undefined) {
  if (!message) return ''
  const compact = localizeMessage(message).replace(/\s+/g, ' ').trim()
  if (!compact) return ''
  return compact.length > 72 ? `${compact.slice(0, 72)}…` : compact
}

function hidesCompleted(job: ScrapeJobRow) {
  return job.status === 'succeeded' && (job.matchStatus === 'needs_review' || job.matchStatus === 'failed')
}

function progressText(job: ScrapeJobRow) {
  const progress = localizeMessage(job.progress)
  if (progress === t('tasks.match.needsReview') || job.progress === 'scrape.needsReview' ) {
    return ''
  }
  if (job.progress) {
    const completed =
      progress === t('tasks.status.succeeded') ||
      job.progress === 'scrape.completed' ||
      job.progress === '已完成'
    return hidesCompleted(job) && completed ? '' : progress
  }
  if (job.status === 'queued') return t('tasks.status.waiting')
  if (job.status === 'running') return t('tasks.status.runningEllipsis')
  if (job.status === 'succeeded') return hidesCompleted(job) ? '' : t('tasks.status.succeeded')
  if (job.status === 'failed') return t('tasks.status.failed')
  return ''
}

function isLive(job: ScrapeJobRow) {
  return job.status === 'queued' || job.status === 'running'
}

async function fetchPage(nextPage: number, append: boolean, silent = false) {
  if (append) {
    if (!hasMore.value || loading.value || loadingMore.value) return
    loadingMore.value = true
  } else if (!silent) {
    loading.value = true
    loadingMore.value = false
    error.value = null
  }
  let ok = false
  try {
    const data = await listScrapeJobs({
      status: statusFilter.value || undefined,
      page: nextPage,
      size: 50,
    })
    items.value = append ? [...items.value, ...data.items] : data.items
    page.value = data.page
    total.value = data.total
    totalPages.value = data.totalPages
    ok = true
  } catch (e) {
    if (!silent) {
      error.value = e instanceof Error ? e.message : t('error.loadFailed')
      if (!append) items.value = []
    }
  } finally {
    if (append) loadingMore.value = false
    else if (!silent) loading.value = false
  }
  if (ok) await fillIfShort()
}

function reload(silent = false) {
  void fetchPage(0, false, silent)
}

function loadMore() {
  if (!hasMore.value || loading.value || loadingMore.value) return
  void fetchPage(page.value + 1, true)
}

async function fillIfShort() {
  await nextTick()
  const el = bottomSentinel.value
  if (!el || !hasMore.value || loading.value || loadingMore.value) return
  const rect = el.getBoundingClientRect()
  if (rect.top <= window.innerHeight + 320) loadMore()
}

function onBottomVisible(entries: IntersectionObserverEntry[]) {
  if (entries.some((entry) => entry.isIntersecting)) loadMore()
}

function setStatus(value: string) {
  if (statusFilter.value === value) return
  statusFilter.value = value
  reload()
}

function openMatch(job: ScrapeJobRow) {
  actionError.value = null
  matchBatchSelected.value = false
  matchJobs.value = [job]
}

function openMatchSelected(group: JobGroup) {
  const ids = new Set(selectedIds(group.key))
  const selected = group.jobs.filter((job) => ids.has(job.fileId) && canManualMatch(job))
  if (!selected.length) return
  actionError.value = null
  matchBatchSelected.value = true
  matchJobs.value = selected
}

function closeMatch() {
  matchJobs.value = []
  matchBatchSelected.value = false
}

function onConfirmMatch(
  candidate: MatchCandidate,
  options: {
    fileId: number
    year?: number
    season?: number
    episode?: number
    scope?: 'file' | 'work'
    fileIds?: number[]
  },
) {
  const pending = matchJobs.value
  closeMatch()
  if (!pending.length) return
  actionError.value = null
  const targetIds = options.fileIds?.length ? options.fileIds : [options.fileId]
  void confirmManualMatch(options.fileId, {
    kind: candidate.kind,
    tmdbId: Number(candidate.externalId),
    year: options.year,
    season: options.season,
    episode: options.episode,
    scope: options.fileIds?.length ? undefined : options.scope,
    fileIds: options.fileIds,
  })
    .then(() => {
      for (const fileId of targetIds) {
        const current = items.value.find((item) => item.fileId === fileId)
        if (!current) continue
        if (current.matchStatus !== 'needs_review' && current.matchStatus !== 'failed') continue
        onJobEvent({
          ...current,
          status: 'running',
          matchStatus: 'pending',
          progress: 'tasks.manualMatching',
          message: 'tasks.manualMatching',
          lastError: null,
        })
      }
    })
    .catch((e) => {
      actionError.value = e instanceof Error ? e.message : t('error.matchFailed')
    })
}

async function removeGroup(group: JobGroup) {
  if (deletingGroupKey.value || deletingId.value || retryingId.value) return
  const deletable = group.jobs.filter((job) => canDelete(job))
  if (!deletable.length) return
  const ok = await confirmDialog({
    title: t('tasks.deleteGroupTitle'),
    message: t('tasks.deleteGroupMessage', { name: group.title, n: deletable.length }),
    confirmLabel: t('common.delete'),
    danger: true,
  })
  if (!ok) return
  deletingGroupKey.value = group.key
  actionError.value = null
  try {
    for (const job of deletable) {
      await deleteScrapeJob(job.id)
      items.value = items.value.filter((item) => item.id !== job.id)
      total.value = Math.max(0, total.value - 1)
    }
    selectedByGroup.value = { ...selectedByGroup.value, [group.key]: [] }
  } catch (e) {
    actionError.value = e instanceof Error ? e.message : t('error.deleteFailed')
  } finally {
    deletingGroupKey.value = null
  }
}

async function removeJob(job: ScrapeJobRow) {
  if (!canDelete(job) || deletingId.value || retryingId.value) return
  const ok = await confirmDialog({
    title: t('tasks.deleteTitle'),
    message: t('tasks.deleteMessage', { name: job.fileName }),
    confirmLabel: t('common.delete'),
    danger: true,
  })
  if (!ok) return
  deletingId.value = job.id
  actionError.value = null
  try {
    await deleteScrapeJob(job.id)
    items.value = items.value.filter((item) => item.id !== job.id)
    total.value = Math.max(0, total.value - 1)
  } catch (e) {
    actionError.value = e instanceof Error ? e.message : t('error.deleteFailed')
  } finally {
    deletingId.value = null
  }
}

async function retryJob(job: ScrapeJobRow) {
  if (!canRetry(job) || retryingId.value || deletingId.value) return
  retryingId.value = job.id
  actionError.value = null
  try {
    const updated = await retryScrapeJob(job.id)
    const index = items.value.findIndex((item) => item.id === job.id)
    if (index >= 0) {
      if (!matchesFilter(updated)) {
        items.value = items.value.filter((item) => item.id !== job.id)
        total.value = Math.max(0, total.value - 1)
      } else {
        items.value[index] = updated
      }
    }
  } catch (e) {
    actionError.value = e instanceof Error ? e.message : t('error.retryFailed')
  } finally {
    retryingId.value = null
  }
}

function openWork(workId: number) {
  void router.push({ name: 'work', params: { id: String(workId) } })
}

function back() {
  void router.push({ name: 'wall' })
}

function matchesFilter(job: ScrapeJobRow) {
  if (job.matchStatus === 'matched') return false
  switch (statusFilter.value) {
    case '':
      return true
    case 'queued':
      return job.status === 'queued'
    case 'running':
      return job.status === 'running' && job.matchStatus !== 'matched'
    case 'needs_review':
      return job.matchStatus === 'needs_review'
    case 'failed':
      return job.matchStatus !== 'needs_review' &&
        job.matchStatus !== 'matched' &&
        (job.status === 'failed' || job.matchStatus === 'failed')
    default:
      return true
  }
}

function onJobEvent(job: ScrapeJobRow) {
  const index = items.value.findIndex((item) => item.id === job.id)
  if (!matchesFilter(job)) {
    if (index >= 0) {
      items.value = items.value.filter((item) => item.id !== job.id)
      total.value = Math.max(0, total.value - 1)
    }
    return
  }
  if (index >= 0) {
    items.value[index] = job
    return
  }
  // 新任务插入顶部（仅当前第一页场景）
  if (page.value === 0) {
    items.value = [job, ...items.value]
    total.value += 1
  }
}

function onDeletedEvent(id: number) {
  const before = items.value.length
  items.value = items.value.filter((item) => item.id !== id)
  if (items.value.length < before) {
    total.value = Math.max(0, total.value - 1)
  }
  if (matchJobs.value.some((job) => job.id === id)) {
    matchJobs.value = matchJobs.value.filter((job) => job.id !== id)
  }
}

watch(bottomSentinel, (el, prev) => {
  if (!bottomObserver) return
  if (prev) bottomObserver.unobserve(prev)
  if (el) bottomObserver.observe(el)
})

onMounted(() => {
  bottomObserver = new IntersectionObserver(onBottomVisible, {
    root: null,
    rootMargin: '320px 0px',
  })
  if (bottomSentinel.value) bottomObserver.observe(bottomSentinel.value)
  reload()
  unsubscribeEvents = subscribeScrapeEvents({
    onJob: onJobEvent,
    onDeleted: onDeletedEvent,
  })
})

onBeforeUnmount(() => {
  bottomObserver?.disconnect()
  bottomObserver = null
  unsubscribeEvents?.()
  unsubscribeEvents = null
})
</script>

<template>
  <div class="tasks">
    <header class="masthead">
      <div class="brand-block">
        <button type="button" class="back" @click="back">{{ t('tasks.backToWall') }}</button>
        <h1>{{ t('tasks.title') }}</h1>
        <p class="lede">{{ t('tasks.lede') }}</p>
      </div>
      <div class="mast-actions">
        <p :class="['status', { err: !!error && !loading }]">{{ statusText }}</p>
        <button type="button" class="ghost" :disabled="loading" @click="reload()">{{ t('common.refresh') }}</button>
      </div>
    </header>

    <div class="filter-bar">
      <div class="filters" role="tablist" :aria-label="t('tasks.filterAria')">
        <button type="button" :class="{ active: statusFilter === '' }" @click="setStatus('')">{{ t('common.all') }}</button>
        <button type="button" :class="{ active: statusFilter === 'queued' }" @click="setStatus('queued')">
          {{ t('tasks.status.queued') }}
        </button>
        <button type="button" :class="{ active: statusFilter === 'running' }" @click="setStatus('running')">
          {{ t('tasks.status.running') }}
        </button>
        <button type="button" :class="{ active: statusFilter === 'needs_review' }" @click="setStatus('needs_review')">
          {{ t('tasks.match.needsReview') }}
        </button>
        <button type="button" :class="{ active: statusFilter === 'failed' }" @click="setStatus('failed')">
          {{ t('tasks.status.failed') }}
        </button>
      </div>
    </div>

    <p v-if="actionError" class="action-err">{{ actionError }}</p>

    <LoadingState v-if="loading" />

    <EmptyState
      v-else-if="empty"
      :title="t('tasks.emptyTitle')"
      :body="t('tasks.emptyBody')"
    />

    <section v-else class="job-list" :aria-label="t('tasks.listAria')">
      <template v-for="entry in listEntries" :key="entry.type === 'group' ? entry.group.key : entry.job.id">
        <article v-if="entry.type === 'group'" class="job group-card">
          <div class="group-head">
            <button
              type="button"
              class="group-toggle"
              :aria-expanded="isExpanded(entry.group.key)"
              @click="toggleGroup(entry.group.key)"
            >
              <span class="chevron" :class="{ open: isExpanded(entry.group.key) }" aria-hidden="true" />
              <span class="file-stack">
                <strong>{{ entry.group.title }}</strong>
                <span v-if="isExpanded(entry.group.key)" class="sub path" :title="entry.group.seriesFolder">
                  {{ entry.group.seriesFolder }}
                </span>
                <span class="sub">
                  {{ t('tasks.groupEpisodes', { n: entry.group.jobs.length }) }}
                  <template v-if="groupMessage(entry.group)"> · {{ groupMessage(entry.group) }}</template>
                </span>
              </span>
            </button>
            <div class="group-side">
              <span class="chip match" :data-match="groupMatchStatus(entry.group)">
                {{ matchStatusLabel(groupMatchStatus(entry.group)) }}
              </span>
              <span v-if="entry.group.mediaLibraryName" class="muted-cell">{{ entry.group.mediaLibraryName }}</span>
            </div>
          </div>
          <div class="group-panel" :class="{ open: isExpanded(entry.group.key) }">
            <div class="group-panel-inner">
              <div class="group-toolbar">
                <button type="button" class="link-btn" @click="toggleSelectAll(entry.group)">
                  {{ allSelected(entry.group) ? t('tasks.clearSelection') : t('tasks.selectAll') }}
                </button>
                <button
                  type="button"
                  class="link-btn"
                  :disabled="!selectedIds(entry.group.key).length"
                  @click="openMatchSelected(entry.group)"
                >
                  {{ t('tasks.matchSelected') }}
                </button>
                <button
                  type="button"
                  class="link-btn danger"
                  :disabled="!!deletingGroupKey || !!deletingId || !!retryingId"
                  @click="removeGroup(entry.group)"
                >
                  {{ deletingGroupKey === entry.group.key ? t('common.deleting') : t('common.delete') }}
                </button>
              </div>
              <div class="group-body">
                <article v-for="job in entry.group.jobs" :key="job.id" class="child-job">
                  <label class="check-row">
                    <FolioCheck
                      :model-value="isSelected(entry.group.key, job.fileId)"
                      :disabled="job.parsedSeason == null || job.parsedEpisode == null || !canManualMatch(job)"
                      @update:model-value="toggleSelect(entry.group.key, job.fileId)"
                    />
                    <span class="file-stack">
                      <strong class="path" :title="job.locator || job.fileName">{{ job.fileName }}</strong>
                    </span>
                  </label>
                  <div class="child-actions">
                    <button
                      v-if="canRetry(job)"
                      type="button"
                      class="link-btn"
                      :disabled="retryingId === job.id || deletingId === job.id"
                      @click="retryJob(job)"
                    >
                      {{ retryingId === job.id ? t('tasks.retrying') : t('common.retry') }}
                    </button>
                    <button v-if="canManualMatch(job)" type="button" class="link-btn" @click="openMatch(job)">
                      {{ t('tasks.manualMatch') }}
                    </button>
                    <button
                      type="button"
                      class="link-btn danger"
                      :disabled="!canDelete(job) || deletingId === job.id || retryingId === job.id"
                      @click="removeJob(job)"
                    >
                      {{ deletingId === job.id ? t('common.deleting') : t('common.delete') }}
                    </button>
                  </div>
                </article>
              </div>
            </div>
          </div>
        </article>
        <article v-else class="job">
          <div class="job-main">
            <div class="file-stack">
              <strong>{{ entry.job.parsedTitle || entry.job.fileName }}</strong>
              <span class="sub path" :title="entry.job.locator || entry.job.fileName">{{ entry.job.locator || entry.job.fileName }}</span>
              <span v-if="entry.job.parsedYear || entry.job.parsedSeason != null" class="sub">
                <template v-if="entry.job.parsedYear">{{ entry.job.parsedYear }}</template>
                <template v-if="entry.job.parsedSeason != null">
                  · S{{ String(entry.job.parsedSeason).padStart(2, '0') }}
                  <template v-if="entry.job.parsedEpisode != null">
                    E{{ String(entry.job.parsedEpisode).padStart(2, '0') }}
                  </template>
                </template>
              </span>
            </div>
            <div class="job-meta">
              <span v-if="!hidesCompleted(entry.job)" class="chip" :data-status="entry.job.status">{{ jobStatusLabel(entry.job.status) }}</span>
              <span class="chip match" :data-match="entry.job.matchStatus">{{ matchStatusLabel(entry.job.matchStatus) }}</span>
              <span v-if="progressText(entry.job)" class="progress-cell" :class="{ live: isLive(entry.job) }">
                <span v-if="isLive(entry.job)" class="progress-dot" aria-hidden="true" />
                <span>{{ progressText(entry.job) }}</span>
              </span>
              <span v-if="entry.job.mediaLibraryName" class="muted-cell">{{ entry.job.mediaLibraryName }}</span>
              <span class="muted-cell">{{ t('tasks.attempts', { done: entry.job.attempts, max: entry.job.maxAttempts }) }}</span>
              <span
                v-if="shortMessage(entry.job.lastError || entry.job.message)"
                class="msg-cell"
                :title="entry.job.lastError || entry.job.message || undefined"
              >
                {{ shortMessage(entry.job.lastError || entry.job.message) }}
              </span>
            </div>
          </div>
          <div class="actions">
            <button
              v-if="canRetry(entry.job)"
              type="button"
              class="link-btn"
              :disabled="retryingId === entry.job.id || deletingId === entry.job.id"
              @click="retryJob(entry.job)"
            >
              {{ retryingId === entry.job.id ? t('tasks.retrying') : t('common.retry') }}
            </button>
            <button v-if="canManualMatch(entry.job)" type="button" class="link-btn" @click="openMatch(entry.job)">
              {{ t('tasks.manualMatch') }}
            </button>
            <button v-if="entry.job.workId" type="button" class="link-btn" @click="openWork(entry.job.workId)">
              {{ t('tasks.viewWork') }}
            </button>
            <button
              type="button"
              class="link-btn danger"
              :disabled="!canDelete(entry.job) || deletingId === entry.job.id || retryingId === entry.job.id"
              @click="removeJob(entry.job)"
            >
              {{ deletingId === entry.job.id ? t('common.deleting') : t('common.delete') }}
            </button>
          </div>
        </article>
      </template>
    </section>

    <div v-if="hasMore" ref="bottomSentinel" class="sentinel" aria-hidden="true" />
    <p v-if="loadingMore" class="more-status">{{ t('common.loading') }}</p>

    <Transition name="folio-dialog">
      <ManualMatchDialog
        v-if="matchFiles.length"
        :files="matchFiles"
        :work-kind="matchBatchSelected ? 'series' : undefined"
        :batch-selected="matchBatchSelected"
        @close="closeMatch"
        @confirm="onConfirmMatch"
      />
    </Transition>
  </div>
</template>

<style scoped>
.tasks {
  width: min(1280px, calc(100% - 2.5rem));
  max-width: 100%;
  margin: 0 auto;
  padding: 2rem 0 4rem;
  overflow-x: clip;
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
  margin-bottom: 0.75rem;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.72);
  color: var(--ink);
  border-radius: 999px;
  padding: 0.55rem 0.95rem;
  cursor: pointer;
  font-weight: 650;
  font-size: 0.88rem;
  transition:
    border-color 0.2s ease,
    color 0.2s ease;
}

.back:hover {
  border-color: rgba(212, 165, 116, 0.5);
  color: var(--copper);
}

.brand-block h1 {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(2rem, 4vw, 2.75rem);
  letter-spacing: -0.03em;
}

.lede,
.status {
  margin: 0.5rem 0 0;
  color: var(--ink-muted);
}

.mast-actions {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 0.55rem;
}

.mast-actions .ghost {
  border: 1px solid var(--line);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.3rem 0.75rem;
  cursor: pointer;
  font-size: 0.82rem;
}

.mast-actions .ghost:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.status.err,
.action-err {
  color: var(--danger);
}

.action-err {
  margin: 0 0 0.85rem;
  font-size: 0.9rem;
}

.filter-bar {
  margin: 0 0 1.15rem;
  padding: 0;
}

.filters {
  display: flex;
  width: 100%;
  max-width: 100%;
  flex-wrap: wrap;
  gap: 0.35rem;
  padding: 0;
  border: 0;
  background: transparent;
}

.filters button {
  border: 0;
  background: transparent;
  color: var(--ink-muted);
  padding: 0.45rem 0.95rem;
  border-radius: 999px;
  cursor: pointer;
  font-weight: 600;
  font-size: 0.88rem;
}

.filters button.active {
  background: linear-gradient(135deg, rgba(212, 165, 116, 0.22), rgba(95, 179, 168, 0.18));
  color: var(--ink);
}

.panel {
  border: 1px solid var(--line);
  border-radius: var(--radius);
  background: rgba(18, 21, 28, 0.55);
  padding: 2rem 1.25rem;
}

.empty {
  text-align: center;
}

.empty h2 {
  margin: 0;
  font-family: var(--font-display);
}

.empty p,
.muted {
  margin: 0.55rem 0 0;
  color: var(--ink-muted);
}

.job-list {
  overflow: hidden;
  border: 1px solid var(--line);
  border-radius: var(--radius);
  background: rgba(18, 21, 28, 0.55);
}

.job {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 0.75rem 1rem;
  align-items: start;
  padding: 0.9rem 1rem;
  border-bottom: 1px solid var(--line);
}

.job:last-child {
  border-bottom: 0;
}

.group-card {
  grid-template-columns: 1fr;
  gap: 0;
  padding: 0;
}

.group-head {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 0.75rem 1rem;
  align-items: start;
  padding: 0.95rem 1rem;
}

.group-side {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: flex-end;
  gap: 0.4rem 0.65rem;
  margin-top: 0.1rem;
}

.group-toggle {
  display: flex;
  gap: 0.7rem;
  align-items: flex-start;
  border: 0;
  background: transparent;
  color: inherit;
  text-align: left;
  padding: 0;
  cursor: pointer;
  min-width: 0;
}

.group-toggle .chevron {
  flex: 0 0 auto;
  width: 0.55rem;
  height: 0.55rem;
  margin-top: 0.42rem;
  border-right: 2px solid var(--ink-muted);
  border-bottom: 2px solid var(--ink-muted);
  transform: rotate(-45deg);
  transition: transform 0.15s ease;
}

.group-toggle .chevron.open {
  margin-top: 0.28rem;
  transform: rotate(45deg);
}

.group-panel {
  display: grid;
  grid-template-rows: 0fr;
  transition: grid-template-rows 0.22s ease;
}

.group-panel.open {
  grid-template-rows: 1fr;
}

.group-panel-inner {
  overflow: hidden;
  min-height: 0;
  border-top: 1px solid transparent;
  opacity: 0;
  pointer-events: none;
  transition:
    opacity 0.18s ease,
    border-color 0.18s ease;
}

.group-panel.open .group-panel-inner {
  border-top-color: var(--line);
  opacity: 1;
  pointer-events: auto;
}

.group-toolbar {
  display: flex;
  flex-wrap: wrap;
  gap: 0.45rem;
  padding: 0.75rem 1rem;
  border-bottom: 1px solid var(--line);
}

@media (prefers-reduced-motion: reduce) {
  .group-panel,
  .group-panel-inner,
  .group-toggle .chevron {
    transition: none;
  }
}

.group-body {
  display: grid;
}

.child-job {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 0.65rem 1rem;
  align-items: center;
  padding: 0.8rem 1rem 0.8rem 1.15rem;
  border-bottom: 1px solid var(--line);
}

.child-job:last-child {
  border-bottom: 0;
}

.child-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 0.4rem;
}

.check-row {
  display: flex;
  gap: 0.75rem;
  align-items: center;
  min-width: 0;
  cursor: pointer;
}

.child-job .file-stack strong.path {
  font-size: 0.9rem;
  font-weight: 600;
  display: block;
  -webkit-line-clamp: unset;
  -webkit-box-orient: unset;
  overflow: visible;
  overflow-wrap: anywhere;
  white-space: normal;
}

.job-main {
  min-width: 0;
}

.job-meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.4rem 0.75rem;
  margin-top: 0.45rem;
  min-width: 0;
}

.file-stack {
  display: grid;
  gap: 0.2rem;
  min-width: 0;
}

.file-stack strong,
.file-stack .sub {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  overflow-wrap: anywhere;
  white-space: normal;
}

.file-stack .sub.path {
  display: block;
  -webkit-line-clamp: unset;
  -webkit-box-orient: unset;
  overflow: visible;
  overflow-wrap: anywhere;
  white-space: normal;
}

.sub,
.muted-cell,
.msg-cell {
  color: var(--ink-faint);
  font-size: 0.82rem;
}

.msg-cell {
  line-height: 1.4;
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
  overflow-wrap: anywhere;
}

.progress-cell {
  display: inline-flex;
  align-items: center;
  gap: 0.45rem;
  max-width: 100%;
  color: var(--ink-muted);
  font-size: 0.88rem;
  font-weight: 600;
}

.progress-cell.live {
  color: var(--copper);
}

.progress-dot {
  width: 0.45rem;
  height: 0.45rem;
  border-radius: 50%;
  background: var(--copper);
  box-shadow: 0 0 0 0 rgba(212, 165, 116, 0.45);
  animation: pulse-dot 1.4s ease-out infinite;
}

@keyframes pulse-dot {
  0% {
    box-shadow: 0 0 0 0 rgba(212, 165, 116, 0.45);
  }
  70% {
    box-shadow: 0 0 0 8px rgba(212, 165, 116, 0);
  }
  100% {
    box-shadow: 0 0 0 0 rgba(212, 165, 116, 0);
  }
}

@media (prefers-reduced-motion: reduce) {
  .progress-dot {
    animation: none;
  }
}

.chip {
  display: inline-flex;
  align-items: center;
  padding: 0.2rem 0.55rem;
  border-radius: 999px;
  font-size: 0.78rem;
  font-weight: 700;
  border: 1px solid var(--line-strong);
  color: var(--ink-muted);
  white-space: nowrap;
}

.chip[data-status='queued'] {
  color: var(--ink);
  border-color: rgba(95, 179, 168, 0.4);
}

.chip[data-status='running'] {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.chip[data-status='failed'],
.chip[data-match='failed'] {
  color: var(--danger);
  border-color: rgba(224, 122, 107, 0.45);
}

.chip[data-status='succeeded'],
.chip[data-match='matched'] {
  color: var(--teal);
  border-color: rgba(95, 179, 168, 0.4);
}

.chip[data-match='needs_review'] {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  align-content: flex-start;
  gap: 0.4rem;
  width: 11.5rem;
  max-width: 100%;
}

.link-btn {
  border: 1px solid var(--line);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.32rem 0.7rem;
  min-height: 2rem;
  cursor: pointer;
  font-size: 0.8rem;
  font-weight: 600;
  white-space: nowrap;
  line-height: 1.2;
}

.link-btn:hover:not(:disabled) {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.link-btn.danger:hover:not(:disabled) {
  color: var(--danger);
  border-color: rgba(224, 122, 107, 0.45);
}

.link-btn:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.sentinel {
  height: 1px;
}

.more-status {
  margin: 1rem 0 0;
  text-align: center;
  color: var(--ink-muted);
  font-size: 0.85rem;
}

@media (max-width: 720px) {
  .tasks {
    width: min(100% - 1.1rem, 1280px);
    padding: calc(1rem + var(--safe-top)) 0 calc(2.5rem + var(--safe-bottom));
  }

  .masthead {
    flex-direction: column;
    align-items: stretch;
  }

  .mast-actions {
    align-items: flex-start;
    flex-direction: row;
    flex-wrap: wrap;
  }

  .filters {
    border-radius: 16px;
    overflow-x: auto;
    flex-wrap: nowrap;
    scrollbar-width: none;
  }

  .filters::-webkit-scrollbar {
    display: none;
  }

  .filters button {
    flex: 0 0 auto;
  }

  .job {
    grid-template-columns: minmax(0, 1fr);
    padding: 0.85rem 0.8rem;
  }

  .group-card {
    padding: 0;
  }

  .group-head {
    grid-template-columns: minmax(0, 1fr);
    padding: 0.85rem 0.85rem;
  }

  .group-side {
    justify-content: flex-start;
  }

  .group-toolbar,
  .child-job {
    padding-left: 0.85rem;
    padding-right: 0.85rem;
  }

  .child-job {
    grid-template-columns: minmax(0, 1fr);
  }

  .child-actions {
    justify-content: flex-start;
    padding-left: 1.8rem;
  }

  .actions {
    width: auto;
    justify-content: flex-start;
  }
}
</style>
