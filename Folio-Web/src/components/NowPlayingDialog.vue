<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import type { NowPlayingItem } from '../api/types'
import { formatClock } from '../lib/playback'
import { I18nKeys } from '../i18n/keys.generated'
import PosterMedia from './PosterMedia.vue'

const { t } = useI18n()

defineProps<{
  items: NowPlayingItem[]
  error: string | null
  stoppingId: string | null
}>()

const emit = defineEmits<{
  close: []
  stop: [item: NowPlayingItem]
  open: [item: NowPlayingItem]
}>()

function actionLabel(item: NowPlayingItem) {
  if (item.delivery === 'direct' || item.action === 'direct') return t(I18nKeys.nowPlaying.direct)
  if (item.action === 'remux') return t(I18nKeys.resources.actionRemux)
  if (item.action === 'audio') return t(I18nKeys.resources.actionAudio)
  if (item.action === 'video') return t(I18nKeys.resources.actionVideo)
  return item.action
}

function bitrateLabel(item: NowPlayingItem) {
  if (item.bitrateBps == null || item.bitrateBps <= 0) return ''
  const mbps = item.bitrateBps / 1_000_000
  const text = mbps >= 10 ? mbps.toFixed(0) : mbps.toFixed(1)
  return t(I18nKeys.nowPlaying.bitrate, { n: text })
}

function watchingLine(item: NowPlayingItem) {
  const watching = t(I18nKeys.nowPlaying.watching, { name: item.username })
  const device = item.deviceName?.trim()
  return device ? `${watching} · ${device}` : watching
}

function metaLine(item: NowPlayingItem) {
  return [actionLabel(item), bitrateLabel(item), item.paused ? t(I18nKeys.nowPlaying.paused) : '', formatClock(item.positionMs)]
    .filter(Boolean)
    .join(' · ')
}
</script>

<template>
  <div class="now-scrim" @click.self="emit('close')">
    <section class="now-dialog" role="dialog" aria-modal="true" :aria-label="t(I18nKeys.nowPlaying.title)">
      <header>
        <h2>{{ t(I18nKeys.nowPlaying.title) }}</h2>
        <button type="button" class="now-close" @click="emit('close')">{{ t('common.close') }}</button>
      </header>
      <p v-if="error" class="now-error">{{ error }}</p>
      <p v-else-if="!items.length" class="now-empty">
        <strong>{{ t(I18nKeys.nowPlaying.empty) }}</strong>
        <span>{{ t(I18nKeys.nowPlaying.emptyHint) }}</span>
      </p>
      <ul v-else class="now-list">
        <li v-for="item in items" :key="item.id">
          <button type="button" class="now-main" :disabled="item.workId == null" @click="emit('open', item)">
            <span class="now-poster">
              <PosterMedia :src="item.posterUrl" :alt="item.title" :adult="item.adult" />
            </span>
            <span class="now-copy">
              <strong>{{ item.title }}</strong>
              <small v-if="item.subtitle">{{ item.subtitle }}</small>
              <small>{{ watchingLine(item) }}</small>
              <small>{{ metaLine(item) }}</small>
            </span>
          </button>
          <button
            type="button"
            class="now-stop"
            :disabled="stoppingId === item.id"
            @click="emit('stop', item)"
          >
            {{ t(I18nKeys.nowPlaying.stop) }}
          </button>
        </li>
      </ul>
    </section>
  </div>
</template>

<style scoped>
.now-scrim {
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

.now-dialog {
  width: min(32rem, 100%);
  max-height: min(36rem, calc(100vh - 2.5rem));
  overflow: auto;
  padding: 1rem 1rem 1.1rem;
  border: 1px solid var(--line-strong);
  border-radius: var(--radius);
  background: linear-gradient(180deg, rgba(26, 31, 42, 0.98), rgba(14, 17, 24, 0.98));
  box-shadow: var(--shadow);
  color: var(--ink);
}

header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
  margin-bottom: 0.85rem;
}

h2 {
  margin: 0;
  font-size: 1.15rem;
  font-weight: 600;
}

.now-close,
.now-stop {
  border: 0;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.08);
  color: inherit;
  padding: 0.35rem 0.75rem;
}

.now-stop {
  background: rgba(196, 92, 72, 0.22);
}

.now-error,
.now-empty {
  margin: 0;
  color: rgba(244, 239, 232, 0.72);
}

.now-empty {
  display: grid;
  gap: 0.35rem;
}

.now-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.7rem;
}

.now-list li {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 0.6rem;
  align-items: center;
}

.now-main {
  display: grid;
  grid-template-columns: 3.1rem minmax(0, 1fr);
  gap: 0.7rem;
  align-items: center;
  border: 0;
  padding: 0;
  background: transparent;
  color: inherit;
  text-align: left;
}

.now-main:disabled {
  cursor: default;
}

.now-poster {
  display: block;
  width: 3.1rem;
  aspect-ratio: 2 / 3;
  overflow: hidden;
  border-radius: 0.4rem;
  background: rgba(255, 255, 255, 0.06);
}

.now-copy {
  display: grid;
  gap: 0.12rem;
  min-width: 0;
}

.now-copy strong,
.now-copy small {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.now-copy small {
  color: rgba(244, 239, 232, 0.68);
  font-size: 0.78rem;
}
</style>
