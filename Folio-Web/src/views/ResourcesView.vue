<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { getServerResources } from '../api/client'
import type { ProcessResources, ServerResources, TranscodeSession } from '../api/types'
import EmptyState from '../components/EmptyState.vue'
import LoadingState from '../components/LoadingState.vue'
import { localizeMessage, t } from '../i18n'
import { I18nKeys } from '../i18n/keys.generated'

const RING = 2 * Math.PI * 46

const router = useRouter()
const loading = ref(true)
const refreshing = ref(false)
const error = ref<string | null>(null)
const snapshot = ref<ServerResources | null>(null)
let timer: number | null = null
let inflight = false

const scopeLabel = computed(() =>
  snapshot.value?.scope === 'container'
    ? t(I18nKeys.resources.scopeContainer)
    : t(I18nKeys.resources.scopeHost),
)

function formatBytes(size: number | null | undefined) {
  if (size == null || size < 0) return t(I18nKeys.resources.unavailable)
  if (size >= 1024 ** 3) return `${(size / 1024 ** 3).toFixed(2)} GB`
  if (size >= 1024 ** 2) return `${(size / 1024 ** 2).toFixed(1)} MB`
  if (size >= 1024) return `${Math.round(size / 1024)} KB`
  return `${size} B`
}

function formatPercent(value: number | null | undefined) {
  if (value == null) return t(I18nKeys.resources.unavailable)
  return t(I18nKeys.resources.percent, { n: value.toFixed(1) })
}

function formatUptime(seconds: number | null | undefined) {
  if (seconds == null || seconds < 0) return t(I18nKeys.resources.unavailable)
  if (seconds < 60) return t(I18nKeys.resources.seconds, { n: Math.round(seconds) })
  if (seconds < 3600) return t(I18nKeys.resources.minutes, { n: Math.round(seconds / 60) })
  if (seconds < 86400) return t(I18nKeys.resources.hours, { n: (seconds / 3600).toFixed(1) })
  return t(I18nKeys.resources.days, { n: (seconds / 86400).toFixed(1) })
}

function usedOf(used: number | null | undefined, total: number | null | undefined) {
  if (used == null || total == null || total <= 0) return t(I18nKeys.resources.unavailable)
  return t(I18nKeys.resources.usedOf, { used: formatBytes(used), total: formatBytes(total) })
}

function ratio(used: number | null | undefined, total: number | null | undefined) {
  if (used == null || total == null || total <= 0) return 0
  return Math.max(0, Math.min(100, (used / total) * 100))
}

function ringOffset(percent: number | null | undefined) {
  const value = Math.max(0, Math.min(100, percent ?? 0))
  return RING * (1 - value / 100)
}

function tone(percent: number | null | undefined) {
  const value = percent ?? 0
  if (value >= 85) return 'hot'
  if (value >= 65) return 'warm'
  return 'ok'
}

function roleLabel(role: string) {
  if (role === 'folio') return t(I18nKeys.resources.roleFolio)
  if (role === 'database') return t(I18nKeys.resources.roleDatabase)
  if (role === 'transcode') return t(I18nKeys.resources.roleTranscode)
  return role
}

function formatRate(value: number | null | undefined) {
  if (value == null) return t(I18nKeys.resources.unavailable)
  return t(I18nKeys.resources.rate, { n: formatBytes(value) })
}

function folderLabel(id: string) {
  if (id === 'transcode') return t(I18nKeys.resources.folderTranscode)
  if (id === 'mysql') return t(I18nKeys.resources.folderMysql)
  if (id === 'logs') return t(I18nKeys.resources.folderLogs)
  return id
}

function normalizePath(path: string) {
  return path.replace(/\\/g, '/').replace(/\/+$/, '').toLowerCase()
}

function diskForFolder(folderPath: string, disks: ServerResources['disks']) {
  const folder = normalizePath(folderPath)
  return [...disks]
    .sort((a, b) => normalizePath(b.path).length - normalizePath(a.path).length)
    .find((disk) => {
      const root = normalizePath(disk.path)
      return folder === root || folder.startsWith(`${root}/`)
    })
}

function foldersOnDisk(current: ServerResources, diskPath: string) {
  return current.folders.filter((folder) => diskForFolder(folder.path, current.disks)?.path === diskPath)
}

function orphanFolders(current: ServerResources) {
  return current.folders.filter((folder) => !diskForFolder(folder.path, current.disks))
}

function actionLabel(action: string) {
  if (action === 'remux') return t(I18nKeys.resources.actionRemux)
  if (action === 'audio') return t(I18nKeys.resources.actionAudio)
  if (action === 'video') return t(I18nKeys.resources.actionVideo)
  return action
}

function encodeLabel(session: TranscodeSession) {
  if (session.action !== 'video') return t(I18nKeys.resources.unavailable)
  if (session.hardware === 'qsv') return t(I18nKeys.resources.encodeQsv)
  if (session.hardware === 'vaapi') return t(I18nKeys.resources.encodeVaapi)
  return t(I18nKeys.resources.encodeSoftware)
}

function scanLabel(current: ServerResources) {
  if (!current.activity.scanning) return t(I18nKeys.resources.scanIdle)
  return t(I18nKeys.resources.scanRunning, { names: current.activity.scanningLibraries.join(', ') })
}

function poolLabel(current: ServerResources) {
  const db = current.database
  if (db.poolActive == null || db.poolIdle == null || db.poolMax == null) {
    return t(I18nKeys.resources.unavailable)
  }
  return t(I18nKeys.resources.dbPoolValue, { active: db.poolActive, idle: db.poolIdle, max: db.poolMax })
}

function gcLabel(current: ServerResources) {
  return t(I18nKeys.resources.gcValue, {
    count: current.jvm.gcCount,
    time: t(I18nKeys.resources.milliseconds, { n: current.jvm.gcTimeMs }),
  })
}

function gpuLabel(current: ServerResources) {
  if (!current.gpuAvailable) return t(I18nKeys.resources.gpuMissing)
  return formatPercent(current.gpuBusyPercent)
}

function processTitle(process: ProcessResources) {
  return process.name
}

async function load(silent: boolean) {
  if (inflight) return
  inflight = true
  if (silent) refreshing.value = true
  else loading.value = true
  try {
    snapshot.value = await getServerResources()
    error.value = null
  } catch (e) {
    if (!snapshot.value) {
      error.value = e instanceof Error ? localizeMessage(e.message) : t(I18nKeys.resources.loadFailed)
    }
  } finally {
    loading.value = false
    refreshing.value = false
    inflight = false
  }
}

function back() {
  void router.push({ name: 'wall' })
}

onMounted(() => {
  void load(false)
  timer = window.setInterval(() => {
    void load(true)
  }, 2000)
})

onUnmounted(() => {
  if (timer != null) window.clearInterval(timer)
})
</script>

<template>
  <div class="resources">
    <header class="masthead">
      <div class="brand-block">
        <button type="button" class="back" @click="back">
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <path d="M15 6l-6 6 6 6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
          </svg>
          {{ t(I18nKeys.common.back) }}
        </button>
        <h1>{{ t(I18nKeys.resources.title) }}</h1>
        <p class="lede">{{ t(I18nKeys.resources.lede) }}</p>
      </div>
      <div class="mast-actions">
        <span v-if="snapshot" class="stamp" :class="{ live: refreshing }">
          <i aria-hidden="true" />
          {{ scopeLabel }} · {{ t(I18nKeys.resources.cores, { n: snapshot.cpuCount }) }}
        </span>
        <button type="button" class="ghost" :disabled="loading || refreshing" @click="load(true)">
          {{ t(I18nKeys.common.refresh) }}
        </button>
      </div>
    </header>

    <LoadingState v-if="loading && !snapshot" :label="t(I18nKeys.common.loading)" />
    <EmptyState v-else-if="error && !snapshot" :title="error" />
    <template v-else-if="snapshot">
      <section class="hero">
        <article class="gauge" :data-tone="tone(snapshot.cpuPercent)">
          <svg viewBox="0 0 120 120" aria-hidden="true">
            <circle class="track" cx="60" cy="60" r="46" />
            <circle
              class="value"
              cx="60"
              cy="60"
              r="46"
              :stroke-dasharray="RING"
              :stroke-dashoffset="ringOffset(snapshot.cpuPercent)"
            />
          </svg>
          <div class="gauge-copy">
            <span>{{ t(I18nKeys.resources.cpu) }}</span>
            <strong>{{ formatPercent(snapshot.cpuPercent) }}</strong>
            <small>{{ t(I18nKeys.resources.load) }} {{ snapshot.loadAverage == null ? t(I18nKeys.resources.unavailable) : snapshot.loadAverage.toFixed(2) }}</small>
          </div>
        </article>
        <article class="gauge" :data-tone="tone(ratio(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes))">
          <svg viewBox="0 0 120 120" aria-hidden="true">
            <circle class="track" cx="60" cy="60" r="46" />
            <circle
              class="value"
              cx="60"
              cy="60"
              r="46"
              :stroke-dasharray="RING"
              :stroke-dashoffset="ringOffset(ratio(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes))"
            />
          </svg>
          <div class="gauge-copy">
            <span>{{ t(I18nKeys.resources.memory) }}</span>
            <strong>{{ formatPercent(ratio(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes)) }}</strong>
            <small>{{ usedOf(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes) }}</small>
          </div>
        </article>
        <article class="gauge" :data-tone="tone(snapshot.gpuBusyPercent)">
          <svg viewBox="0 0 120 120" aria-hidden="true">
            <circle class="track" cx="60" cy="60" r="46" />
            <circle
              class="value"
              cx="60"
              cy="60"
              r="46"
              :stroke-dasharray="RING"
              :stroke-dashoffset="ringOffset(snapshot.gpuBusyPercent)"
            />
          </svg>
          <div class="gauge-copy">
            <span>{{ t(I18nKeys.resources.gpu) }}</span>
            <strong>{{ snapshot.gpuAvailable ? formatPercent(snapshot.gpuBusyPercent) : t(I18nKeys.resources.unavailable) }}</strong>
            <small>{{ gpuLabel(snapshot) }}</small>
          </div>
        </article>
      </section>

      <section class="chips">
        <article>
          <span>{{ t(I18nKeys.resources.diskRead) }}</span>
          <strong>{{ formatRate(snapshot.diskReadBytesPerSec) }}</strong>
        </article>
        <article>
          <span>{{ t(I18nKeys.resources.diskWrite) }}</span>
          <strong>{{ formatRate(snapshot.diskWriteBytesPerSec) }}</strong>
        </article>
        <article>
          <span>{{ t(I18nKeys.resources.networkRx) }}</span>
          <strong>{{ formatRate(snapshot.networkRxBytesPerSec) }}</strong>
        </article>
        <article>
          <span>{{ t(I18nKeys.resources.networkTx) }}</span>
          <strong>{{ formatRate(snapshot.networkTxBytesPerSec) }}</strong>
        </article>
      </section>

      <section class="panel">
        <h2>{{ t(I18nKeys.resources.disk) }}</h2>
        <div class="disk-list">
          <article v-for="disk in snapshot.disks" :key="disk.path" class="disk-block">
            <div class="disk-head">
              <span>{{ disk.path }}</span>
              <div class="disk-usage">
                <strong>{{ usedOf(disk.usedBytes, disk.totalBytes) }}</strong>
                <em>{{ formatPercent(ratio(disk.usedBytes, disk.totalBytes)) }}</em>
              </div>
            </div>
            <div class="bar" :data-tone="tone(ratio(disk.usedBytes, disk.totalBytes))">
              <i :style="{ width: `${ratio(disk.usedBytes, disk.totalBytes)}%` }" />
            </div>
            <div v-if="foldersOnDisk(snapshot, disk.path).length" class="folder-rows">
              <div v-for="folder in foldersOnDisk(snapshot, disk.path)" :key="folder.id" class="folder-row">
                <span>{{ folderLabel(folder.id) }}</span>
                <strong>{{ formatBytes(folder.usedBytes) }}</strong>
              </div>
            </div>
          </article>
          <article v-if="orphanFolders(snapshot).length" class="disk-block">
            <div class="folder-rows">
              <div v-for="folder in orphanFolders(snapshot)" :key="folder.id" class="folder-row">
                <span>{{ folderLabel(folder.id) }}</span>
                <strong>{{ formatBytes(folder.usedBytes) }}</strong>
              </div>
            </div>
          </article>
        </div>
      </section>

      <section class="panel">
        <h2>{{ t(I18nKeys.resources.activity) }}</h2>
        <div class="tiles">
          <article>
            <span>{{ t(I18nKeys.resources.transcode) }}</span>
            <strong>{{ t(I18nKeys.resources.transcodeSlots, { active: snapshot.activity.transcodeVideoActive, limit: snapshot.activity.transcodeVideoLimit }) }}</strong>
          </article>
          <article>
            <span>{{ t(I18nKeys.resources.scrape) }}</span>
            <strong>{{ t(I18nKeys.resources.scrapeSlots, { active: snapshot.activity.scrapeRunning, limit: snapshot.activity.scrapeConcurrency }) }}</strong>
            <small>{{ t(I18nKeys.resources.scrapeQueued, { n: snapshot.activity.scrapeQueued }) }}</small>
          </article>
          <article :class="{ live: snapshot.activity.scanning }">
            <span>{{ t(I18nKeys.resources.scan) }}</span>
            <strong>{{ scanLabel(snapshot) }}</strong>
          </article>
          <article :class="{ live: snapshot.activity.sessions.length > 0 }">
            <span>{{ t(I18nKeys.resources.sessions) }}</span>
            <strong>{{ snapshot.activity.sessions.length ? snapshot.activity.sessions.length : t(I18nKeys.resources.emptySessions) }}</strong>
          </article>
        </div>
        <div v-if="snapshot.activity.sessions.length" class="cards session-cards">
          <article v-for="session in snapshot.activity.sessions" :key="session.id" class="session">
            <strong>{{ session.fileName }}</strong>
            <div class="pills">
              <span class="pill">{{ actionLabel(session.action) }}</span>
              <span class="pill">{{ encodeLabel(session) }}</span>
              <span class="pill muted">{{ t(I18nKeys.resources.pid) }} {{ session.pid ?? t(I18nKeys.resources.unavailable) }}</span>
            </div>
          </article>
        </div>
      </section>

      <section class="panel">
        <h2>{{ t(I18nKeys.resources.jvm) }}</h2>
        <article class="bar-row heap">
          <header>
            <span>{{ t(I18nKeys.resources.heap) }}</span>
            <strong>{{ usedOf(snapshot.jvm.heapUsedBytes, snapshot.jvm.heapMaxBytes) }}</strong>
          </header>
          <div class="bar" :data-tone="tone(ratio(snapshot.jvm.heapUsedBytes, snapshot.jvm.heapMaxBytes))">
            <i :style="{ width: `${ratio(snapshot.jvm.heapUsedBytes, snapshot.jvm.heapMaxBytes)}%` }" />
          </div>
        </article>
        <dl class="facts">
          <div>
            <dt>{{ t(I18nKeys.resources.nonHeap) }}</dt>
            <dd>{{ formatBytes(snapshot.jvm.nonHeapUsedBytes) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.directMemory) }}</dt>
            <dd>{{ formatBytes(snapshot.jvm.directUsedBytes) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.threads) }}</dt>
            <dd>{{ snapshot.jvm.threadCount }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.openFiles) }}</dt>
            <dd>{{ snapshot.jvm.openFiles ?? t(I18nKeys.resources.unavailable) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.gc) }}</dt>
            <dd>{{ gcLabel(snapshot) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.dbPool) }}</dt>
            <dd>{{ poolLabel(snapshot) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.dbThreads) }}</dt>
            <dd>{{ snapshot.database.threadsConnected ?? t(I18nKeys.resources.unavailable) }}</dd>
          </div>
          <div>
            <dt>{{ t(I18nKeys.resources.uptime) }}</dt>
            <dd>{{ formatUptime(snapshot.jvm.uptimeSeconds) }}</dd>
          </div>
        </dl>
      </section>

      <section class="panel">
        <h2>{{ t(I18nKeys.resources.processes) }}</h2>
        <p v-if="!snapshot.processes.length" class="empty">{{ t(I18nKeys.resources.emptyProcesses) }}</p>
        <div v-else class="cards">
          <article v-for="process in snapshot.processes" :key="process.pid" class="process">
            <div class="process-head">
              <span class="pill" :data-role="process.role">{{ roleLabel(process.role) }}</span>
              <strong>{{ processTitle(process) }}</strong>
              <small>{{ t(I18nKeys.resources.pid) }} {{ process.pid }}</small>
            </div>
            <div class="bar" :data-tone="tone(process.cpuPercent)">
              <i :style="{ width: `${process.cpuPercent ?? 0}%` }" />
            </div>
            <div class="process-meta">
              <span>{{ t(I18nKeys.resources.cpu) }} {{ formatPercent(process.cpuPercent) }}</span>
              <span>{{ t(I18nKeys.resources.memory) }} {{ formatBytes(process.memoryBytes) }}</span>
              <span>{{ t(I18nKeys.resources.threads) }} {{ process.threads ?? t(I18nKeys.resources.unavailable) }}</span>
              <span>{{ t(I18nKeys.resources.uptime) }} {{ formatUptime(process.uptimeSeconds) }}</span>
            </div>
          </article>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.resources {
  width: min(1120px, calc(100% - 2.5rem));
  min-height: 100dvh;
  margin: 0 auto;
  padding: calc(1.25rem + var(--safe-top)) 0 calc(1.5rem + var(--safe-bottom));
}

.masthead {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  gap: 0.75rem 1rem;
  padding-bottom: 0.9rem;
  border-bottom: 1px solid var(--line);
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
  font-size: clamp(1.8rem, 3vw, 2.4rem);
  letter-spacing: -0.03em;
}

.lede {
  margin: 0.45rem 0 0;
  color: var(--ink-muted);
  max-width: 42rem;
}

.mast-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.75rem;
}

.stamp {
  display: inline-flex;
  align-items: center;
  gap: 0.45rem;
  color: var(--ink-muted);
  font-size: 0.88rem;
}

.stamp i {
  width: 0.5rem;
  height: 0.5rem;
  border-radius: 50%;
  background: var(--teal);
  box-shadow: 0 0 0 4px rgba(95, 179, 168, 0.16);
}

.stamp.live i {
  background: var(--copper);
  box-shadow: 0 0 0 4px rgba(212, 165, 116, 0.18);
}

.ghost {
  border: 1px solid var(--line-strong);
  background: transparent;
  color: var(--ink-muted);
  border-radius: 999px;
  padding: 0.4rem 0.95rem;
  cursor: pointer;
  font-weight: 650;
}

.ghost:hover:not(:disabled) {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.ghost:disabled {
  opacity: 0.45;
  cursor: default;
}

.hero,
.chips,
.tiles,
.cards,
.stack {
  display: grid;
  gap: 0.85rem;
}

.hero {
  grid-template-columns: repeat(3, minmax(0, 1fr));
  margin-top: 1.15rem;
}

.chips {
  grid-template-columns: repeat(4, minmax(0, 1fr));
  margin-top: 0.85rem;
}

.gauge,
.chips article,
.panel,
.tiles article,
.session,
.process {
  border: 1px solid var(--line);
  border-radius: 18px;
  background:
    linear-gradient(180deg, rgba(255, 255, 255, 0.03), transparent 42%),
    rgba(18, 21, 28, 0.72);
}

.gauge {
  display: grid;
  grid-template-columns: 7.4rem minmax(0, 1fr);
  align-items: center;
  gap: 0.4rem 0.7rem;
  padding: 0.85rem 1rem 0.85rem 0.55rem;
}

.gauge svg {
  width: 7.2rem;
  height: 7.2rem;
  transform: rotate(-90deg);
}

.gauge .track,
.gauge .value {
  fill: none;
  stroke-width: 8;
}

.gauge .track {
  stroke: rgba(242, 239, 232, 0.08);
}

.gauge .value {
  stroke: var(--teal);
  stroke-linecap: round;
  transition: stroke-dashoffset 0.45s ease;
}

.gauge[data-tone='warm'] .value {
  stroke: var(--copper);
}

.gauge[data-tone='hot'] .value {
  stroke: var(--danger);
}

.gauge-copy {
  display: grid;
  gap: 0.2rem;
  min-width: 0;
}

.gauge-copy span,
.chips article span,
.tiles article span,
.bar-row header span,
.facts dt {
  color: var(--ink-muted);
  font-size: 0.82rem;
}

.gauge-copy strong {
  font-family: var(--font-display);
  font-size: 1.7rem;
  letter-spacing: -0.04em;
  font-variant-numeric: tabular-nums;
}

.gauge-copy small,
.tiles article small,
.process-head small,
.process-meta {
  color: var(--ink-faint);
  font-size: 0.78rem;
}

.chips article,
.tiles article {
  padding: 0.9rem 1rem;
  display: grid;
  gap: 0.28rem;
}

.tiles article {
  min-height: 5.4rem;
  align-content: start;
}

.chips article strong,
.tiles article strong,
.facts dd,
.bar-row header strong {
  margin: 0;
  font-variant-numeric: tabular-nums;
}

.panel {
  margin-top: 0.85rem;
  padding: 1.05rem 1.1rem 1.15rem;
}

.panel h2 {
  margin: 0 0 0.9rem;
  font-size: 1.05rem;
}

.panel h3 {
  margin: 1.05rem 0 0.7rem;
  font-size: 0.86rem;
  color: var(--ink-muted);
  font-weight: 650;
}

.tiles {
  grid-template-columns: repeat(4, minmax(0, 1fr));
}

.session-cards {
  margin-top: 0.85rem;
}

.tiles article.live {
  border-color: rgba(212, 165, 116, 0.35);
  background:
    linear-gradient(135deg, rgba(212, 165, 116, 0.12), rgba(95, 179, 168, 0.08)),
    rgba(18, 21, 28, 0.72);
}

.disk-list {
  display: grid;
}

.disk-block {
  display: grid;
  gap: 0.5rem;
  padding: 0.85rem 0;
}

.disk-block:first-child {
  padding-top: 0.1rem;
}

.disk-block:last-child {
  padding-bottom: 0.1rem;
}

.disk-block + .disk-block {
  border-top: 1px solid var(--line);
}

.disk-head,
.folder-row {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 0.75rem;
}

.disk-head span,
.folder-row span {
  min-width: 0;
}

.disk-head span {
  color: var(--ink-muted);
  font-size: 0.88rem;
}

.disk-head strong,
.disk-head em,
.folder-row strong {
  flex: none;
  font-variant-numeric: tabular-nums;
  font-style: normal;
  white-space: nowrap;
}

.disk-head em {
  min-width: 3.4rem;
  color: var(--ink-muted);
  font-size: 0.82rem;
  text-align: right;
}

.disk-usage {
  display: flex;
  align-items: baseline;
  gap: 0.75rem;
  margin-left: auto;
}

.folder-rows {
  display: grid;
  margin-top: 0.2rem;
  padding: 0.2rem 0.8rem;
  border-radius: 12px;
  background: rgba(255, 255, 255, 0.03);
}

.folder-row {
  padding: 0.48rem 0;
  color: var(--ink-muted);
  font-size: 0.86rem;
}

.folder-row + .folder-row {
  border-top: 1px solid rgba(242, 239, 232, 0.06);
}

.folder-row strong {
  color: var(--ink);
}

.disk-block .bar {
  margin-top: 0;
}

.bar-row header,
.process-head,
.process-meta,
.pills {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.45rem 0.75rem;
}

.bar-row header {
  justify-content: space-between;
}

.bar {
  margin-top: 0.55rem;
  height: 0.48rem;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.1);
  overflow: hidden;
}

.bar i {
  display: block;
  height: 100%;
  border-radius: inherit;
  background: linear-gradient(90deg, var(--teal), #8fd0c6);
  transition: width 0.45s ease;
}

.bar[data-tone='warm'] i {
  background: linear-gradient(90deg, var(--copper), #e8c39a);
}

.bar[data-tone='hot'] i {
  background: linear-gradient(90deg, var(--danger), #f0a398);
}

.heap {
  margin-bottom: 1rem;
}

.facts {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 0.85rem 1rem;
  margin: 0;
}

.facts div {
  display: grid;
  gap: 0.22rem;
  padding: 0.7rem 0.8rem;
  border-radius: 12px;
  background: rgba(255, 255, 255, 0.025);
}

.cards {
  gap: 0.7rem;
}

.session,
.process {
  padding: 0.9rem 1rem;
}

.session strong,
.process-head strong {
  font-weight: 650;
}

.pill {
  display: inline-flex;
  align-items: center;
  border-radius: 999px;
  padding: 0.12rem 0.55rem;
  font-size: 0.74rem;
  font-weight: 700;
  color: var(--teal);
  background: rgba(95, 179, 168, 0.14);
}

.pill.muted,
.pill[data-role='database'] {
  color: var(--ink-muted);
  background: rgba(154, 149, 140, 0.14);
}

.pill[data-role='folio'] {
  color: var(--copper);
  background: rgba(212, 165, 116, 0.16);
}

.pill[data-role='transcode'] {
  color: var(--teal);
  background: rgba(95, 179, 168, 0.14);
}

.process-head {
  margin-bottom: 0.15rem;
}

.process-meta {
  margin-top: 0.65rem;
}

.empty {
  margin: 0;
  color: var(--ink-faint);
}

@media (max-width: 1100px) {
  .tiles {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 860px) {
  .disk-head {
    flex-wrap: wrap;
  }

  .hero,
  .chips,
  .tiles {
    grid-template-columns: 1fr;
  }

  .facts {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .gauge {
    grid-template-columns: 6.4rem minmax(0, 1fr);
  }
}
</style>
