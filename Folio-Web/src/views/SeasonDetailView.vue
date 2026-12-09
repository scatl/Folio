<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRoute, useRouter } from 'vue-router'
import { getSeason, getWorkPlayback } from '../api/client'
import type { CreditView, PlaybackProgress, ReviewFileRow, VideoView } from '../api/types'
import type { SeasonDetailView as SeasonDetail } from '../api/types'
import ArtworkRail from '../components/ArtworkRail.vue'
import PeopleRail from '../components/PeopleRail.vue'
import type { PersonItem } from '../components/PeopleRail.vue'
import PosterMedia from '../components/PosterMedia.vue'
import WorkDetailSkeleton from '../components/WorkDetailSkeleton.vue'
import { useArtworkTint } from '../lib/artworkColor'
import { currentUser } from '../auth/session'
import { displayImageUrl } from '../lib/imageSource'
import { pickArtworkUrl } from '../lib/scrapeLanguage'
import { localizeMessage } from '../i18n'

const { t, locale } = useI18n()
const route = useRoute()
const router = useRouter()

const loading = ref(true)
const error = ref<string | null>(null)
const detail = ref<SeasonDetail | null>(null)
const seasonProgress = ref<PlaybackProgress | null>(null)
const fileChoices = ref<ReviewFileRow[] | null>(null)

const season = computed(() => detail.value?.season ?? null)

const posterUrl = computed(() => {
  const arts = season.value?.artworks ?? []
  const locale = currentUser.value?.scrapeLanguage
  return (
    pickArtworkUrl(arts, 'poster', locale) ??
    pickArtworkUrl(arts, 'still', locale) ??
    arts[0]?.remoteUrl ??
    null
  )
})

const backdropUrl = computed(() => {
  const episodes = season.value?.episodes ?? []
  const still = episodes.map((episode) => stillOfEpisode(episode.artworks)).find((url) => url)
  if (still) return displayImageUrl(still, 'still') ?? still
  return displayImageUrl(posterUrl.value, 'poster') ?? posterUrl.value
})

const { pageStyle } = useArtworkTint(backdropUrl)

const seasonTitle = computed(() => {
  if (!season.value) return ''
  const base = t('work.seasonN', { n: season.value.seasonNumber })
  const name = season.value.name?.trim()
  const generic =
    !name ||
    name === base ||
    /^season\s*\d+$/i.test(name) ||
    name.replace(/\s+/g, '') === `\u7b2c${season.value.seasonNumber}\u5b63`
  if (generic) return base
  return `${base} ${name}`
})

const secondTitle = computed(() => {
  const heading = seasonTitle.value
  const work = detail.value?.workTitle?.trim() ?? ''
  if (work && work !== heading) return work
  const original = detail.value?.originalTitle?.trim() ?? ''
  if (original && original !== heading) return original
  return ''
})

function stillOfEpisode(artworks: { kind: string; remoteUrl: string }[]) {
  return artworks.find((a) => a.kind === 'still')?.remoteUrl ?? artworks[0]?.remoteUrl ?? null
}

const totalRuntime = computed(() => {
  const minutes = (season.value?.episodes ?? []).reduce((sum, episode) => sum + (episode.runtimeMinutes ?? 0), 0)
  if (minutes <= 0) return null
  const hours = Math.floor(minutes / 60)
  const rest = minutes % 60
  if (hours <= 0) return t('season.minutesShort', { n: rest })
  if (rest === 0) return t('season.hours', { n: hours })
  return t('season.hoursMinutes', { hours, minutes: rest })
})

const averageScore = computed(() => {
  const scores = (season.value?.episodes ?? [])
    .map((episode) => Number(episode.voteAverage))
    .filter((score) => Number.isFinite(score) && score > 0)
  if (!scores.length) return null
  return (scores.reduce((sum, score) => sum + score, 0) / scores.length).toFixed(1)
})

const localComplete = computed(() => {
  const episodes = season.value?.episodes.length ?? 0
  if (episodes <= 0) return false
  return (season.value?.localEpisodeCount ?? 0) >= episodes
})

const posterArts = computed(() => (season.value?.artworks ?? []).filter((art) => art.kind === 'poster'))

function isCast(credit: CreditView) {
  return Boolean(credit.character) || credit.department === 'Acting' || credit.department === 'cast' || credit.job === 'actor'
}

function creditSubtitle(credit: CreditView) {
  const role = isCast(credit) ? credit.character || t('common.cast') : credit.job || credit.department || t('work.production')
  return credit.episodeCount != null ? t('season.creditEpisodes', { role, n: credit.episodeCount }) : role
}

function toPeople(credits: CreditView[], cast: boolean): PersonItem[] {
  return credits
    .filter((credit) => isCast(credit) === cast)
    .slice()
    .sort((a, b) => a.order - b.order || a.name.localeCompare(b.name))
    .map((credit) => ({
      key: `${cast ? 'cast' : 'crew'}-${credit.externalId}-${credit.order}-${credit.character}-${credit.job}`,
      name: credit.name,
      subtitle: creditSubtitle(credit),
      imageUrl: credit.profileUrl,
      provider: credit.provider,
      externalId: credit.externalId,
    }))
}

const castItems = computed(() => toPeople(detail.value?.credits ?? [], true))
const crewItems = computed(() => toPeople(detail.value?.credits ?? [], false))

function episodeScore(value: number | null) {
  const score = Number(value)
  if (!Number.isFinite(score) || score <= 0) return null
  return score.toFixed(1)
}

function videoUrl(video: VideoView) {
  if (!video.key) return null
  const site = (video.site ?? '').toLowerCase()
  if (site.includes('youtube')) return `https://www.youtube.com/watch?v=${video.key}`
  if (site.includes('vimeo')) return `https://vimeo.com/${video.key}`
  return null
}

function providerTitle(provider: string) {
  const labels: Record<string, string> = {
    tmdb: 'TMDB',
    tvdb: 'TVDB',
    imdb: 'IMDb',
    wikidata: 'Wikidata',
    tvrage: 'TVRage',
    freebase: 'Freebase',
  }
  return labels[provider] ?? provider.toUpperCase()
}

function externalHref(provider: string, id: string) {
  if (id.startsWith('http://') || id.startsWith('https://')) return id
  if (provider === 'tmdb' && detail.value?.seriesTmdbId && season.value) {
    return `https://www.themoviedb.org/tv/${detail.value.seriesTmdbId}/season/${season.value.seasonNumber}`
  }
  if (provider === 'wikidata') return `https://www.wikidata.org/wiki/${id}`
  if (provider === 'tvdb') return `https://www.thetvdb.com/dereferrer/season/${id}`
  return null
}

const seasonPlayable = computed(() => (season.value?.localEpisodeCount ?? 0) > 0)
const continuingSeason = computed(() => {
  const progress = seasonProgress.value
  const number = season.value?.seasonNumber
  return progress != null && number != null && progress.seasonNumber === number && progress.libraryFileId > 0
})
const playHint = computed(() => {
  const progress = seasonProgress.value
  if (!continuingSeason.value || !progress) return ''
  const label =
    progress.seasonNumber != null && progress.episodeNumber != null
      ? `S${progress.seasonNumber}E${progress.episodeNumber}`
      : ''
  if (progress.resumePositionMs != null && progress.resumePositionMs > 0) {
    return [label, t('player.resumeAt', { time: formatClock(progress.resumePositionMs) })].filter(Boolean).join(' · ')
  }
  return [label, t('player.nextEpisode')].filter(Boolean).join(' · ')
})

function formatClock(ms: number) {
  const total = Math.max(0, Math.floor(ms / 1000))
  const hours = Math.floor(total / 3600)
  const minutes = Math.floor((total % 3600) / 60)
  const seconds = total % 60
  if (hours > 0) return `${hours}:${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
  return `${minutes}:${String(seconds).padStart(2, '0')}`
}

function openFile(fileId: number) {
  fileChoices.value = null
  void router.push({ name: 'play', params: { fileId: String(fileId) } })
}

function openSeasonPlay() {
  const current = detail.value
  if (!current) return
  const progress = seasonProgress.value
  if (
    progress &&
    progress.seasonNumber === current.season.seasonNumber &&
    progress.libraryFileId > 0
  ) {
    openFile(progress.libraryFileId)
    return
  }
  const episode = current.season.episodes.find((item) => item.files.length > 0)
  const files = episode?.files ?? []
  if (files.length === 1) openFile(files[0].id)
  else if (files.length > 1) fileChoices.value = files
}

function openEpisode(episodeNumber: number) {
  if (!detail.value) return
  const raw = route.query.library
  const value = Array.isArray(raw) ? raw[0] : raw
  const libraryId = Number(value)
  const libraryQuery = Number.isInteger(libraryId) && libraryId > 0 ? { library: String(libraryId) } : {}
  void router.push({
    name: 'episode',
    params: {
      id: String(detail.value.workId),
      seasonNumber: String(detail.value.season.seasonNumber),
      episodeNumber: String(episodeNumber),
    },
    query: libraryQuery,
  })
}

async function load(workId: number, seasonNumber: number) {
  if (!Number.isFinite(workId) || !Number.isFinite(seasonNumber)) {
    error.value = t('error.invalidSeasonParams')
    loading.value = false
    return
  }
  loading.value = true
  error.value = null
  detail.value = null
  seasonProgress.value = null
  fileChoices.value = null
  try {
    detail.value = await getSeason(workId, seasonNumber)
    const progress = await getWorkPlayback(workId).catch(() => null)
    if (detail.value?.workId === workId && detail.value.season.seasonNumber === seasonNumber) {
      seasonProgress.value = progress
    }
  } catch (e) {
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.seasonLoadFailed')
  } finally {
    loading.value = false
  }
}

function goBack() {
  // 优先 history.back，避免 push 回作品页后多叠一层导致作品页再 back 又进季详情
  if (window.history.state?.back) {
    router.back()
    return
  }
  const raw = route.query.library
  const value = Array.isArray(raw) ? raw[0] : raw
  const libraryId = Number(value)
  const libraryQuery = Number.isInteger(libraryId) && libraryId > 0 ? { library: String(libraryId) } : {}
  if (detail.value) {
    void router.push({
      name: 'work',
      params: { id: String(detail.value.workId) },
      query: libraryQuery,
    })
    return
  }
  void router.push({ name: 'wall', query: libraryQuery })
}

watch(
  () => [route.params.id, route.params.seasonNumber] as const,
  ([id, seasonNumber]) => {
    void load(Number(id), Number(seasonNumber))
  },
)

onMounted(() => {
  void load(Number(route.params.id), Number(route.params.seasonNumber))
})
</script>

<template>
  <div class="detail" :style="pageStyle">
    <WorkDetailSkeleton v-if="loading" />

    <div v-else-if="error" class="hero">
      <div class="hero-shade" />
      <div class="hero-inner">
        <button class="back" type="button" @click="goBack">{{ t('common.backArrow') }}</button>
        <p class="state error">{{ error }}</p>
      </div>
    </div>

    <template v-else-if="detail && season">
      <div
        class="hero"
        :style="backdropUrl ? { '--hero-image': `url('${backdropUrl}')` } : undefined"
      >
        <div class="hero-shade" />
        <div class="hero-inner">
          <button class="back" type="button" @click="goBack">{{ t('season.backTo', { title: detail.workTitle }) }}</button>

          <div class="hero-body">
            <div class="hero-poster">
              <PosterMedia :src="posterUrl" :alt="seasonTitle" loading="eager" />
            </div>
            <div class="hero-copy">
              <h1>{{ seasonTitle }}</h1>
              <p v-if="secondTitle" class="season-show">{{ secondTitle }}</p>
              <div v-if="totalRuntime || averageScore || season.episodes.length" class="metrics">
                <div v-if="totalRuntime" class="metric">
                  <strong>{{ totalRuntime }}</strong>
                  <span>{{ t('season.runtime') }}</span>
                </div>
                <div v-if="averageScore" class="metric">
                  <strong>{{ averageScore }}</strong>
                  <span>{{ t('season.averageRating') }}</span>
                </div>
                <div v-if="season.episodes.length" class="metric">
                  <strong class="metric-local">
                    <span>{{ season.localEpisodeCount }}/{{ season.episodes.length }}</span>
                    <i class="local-mark" :class="localComplete ? 'is-complete' : 'is-partial'" aria-hidden="true">
                      <svg v-if="localComplete" viewBox="0 0 24 24">
                        <path d="M9.2 16.6 4.8 12.2l1.4-1.4 3 3 8.6-8.6 1.4 1.4z" fill="currentColor" />
                      </svg>
                      <svg v-else viewBox="0 0 24 24">
                        <path d="M11 5h2v9h-2zm0 11h2v2h-2z" fill="currentColor" />
                      </svg>
                    </i>
                  </strong>
                  <span>{{ t('season.localVsCatalog') }}</span>
                </div>
              </div>
              <div v-if="seasonPlayable" class="play-actions">
                <button type="button" class="play-primary" @click="openSeasonPlay">
                  {{ continuingSeason ? t('wall.continueWatching') : t('season.play') }}
                </button>
              </div>
              <p v-if="playHint" class="play-hint">{{ playHint }}</p>
            </div>
          </div>
          <p v-if="season.overview" class="overview">{{ season.overview }}</p>
        </div>
      </div>

      <div class="body">
        <section class="block">
          <h2>{{ t('season.episodesHeading', { n: season.episodes.length }) }}</h2>
          <ul v-if="season.episodes.length" class="episode-list">
            <li
              v-for="ep in season.episodes"
              :key="ep.id"
              class="episode"
              role="link"
              tabindex="0"
              @click="openEpisode(ep.episodeNumber)"
              @keydown.enter.prevent="openEpisode(ep.episodeNumber)"
            >
              <div class="ep-still">
                <PosterMedia
                  :src="stillOfEpisode(ep.artworks)"
                  :alt="ep.title || t('player.episodeN', { n: ep.episodeNumber })"
                  size-kind="still"
                />
                <span v-if="ep.files?.length" class="ep-badge">{{ t('common.local') }}</span>
              </div>
              <div class="ep-copy">
                <div class="ep-head">
                  <strong><span class="ep-no">{{ t('work.episodeIndex', { n: ep.episodeNumber }) }}</span>{{ ep.title || t('common.untitled') }}</strong>
                  <span v-if="episodeScore(ep.voteAverage)" class="ep-score">{{ episodeScore(ep.voteAverage) }}</span>
                </div>
                <small>
                  <template v-if="ep.airDate">{{ ep.airDate }}</template>
                  <template v-if="ep.runtimeMinutes">
                    <template v-if="ep.airDate"> · </template>{{ t('common.minutes', { n: ep.runtimeMinutes }) }}
                  </template>
                  <template v-if="ep.absoluteNumber != null"> · {{ t('season.absolute', { n: ep.absoluteNumber }) }}</template>
                  <template v-if="ep.voteCount != null && episodeScore(ep.voteAverage)">
                    · {{ t('work.voteCount', { n: ep.voteCount.toLocaleString(locale) }) }}
                  </template>
                </small>
                <p v-if="ep.overview">{{ ep.overview }}</p>
              </div>
            </li>
          </ul>
          <p v-else class="empty">{{ t('season.noEpisodes') }}</p>
        </section>

        <PeopleRail :title="t('common.cast')" :items="castItems" />
        <PeopleRail :title="t('common.crew')" :items="crewItems" />

        <section v-if="detail.videos?.length" class="block">
          <h2>{{ t('player.relatedVideos') }}</h2>
          <ul class="video-list">
            <li v-for="video in detail.videos" :key="video.externalId">
              <div>
                <strong>{{ video.name || video.type || t('common.video') }}</strong>
                <small>
                  {{ video.site || '—' }}
                  <template v-if="video.type"> · {{ video.type }}</template>
                  <template v-if="video.language"> · {{ video.language }}</template>
                  <template v-if="video.official != null"> · {{ video.official ? t('common.official') : t('common.unofficial') }}</template>
                </small>
              </div>
              <a
                v-if="videoUrl(video)"
                :href="videoUrl(video)!"
                target="_blank"
                rel="noreferrer"
              >{{ t('common.open') }}</a>
            </li>
          </ul>
        </section>

        <ArtworkRail v-if="posterArts.length > 1" :title="t('season.posters')" kind="poster" :items="posterArts" />

        <section v-if="detail.externalIds?.length" class="block">
          <h2>{{ t('work.externalIds') }}</h2>
          <div class="external-grid">
            <component
              :is="externalHref(ext.provider, ext.externalId) ? 'a' : 'div'"
              v-for="ext in detail.externalIds"
              :key="`${ext.provider}-${ext.externalId}`"
              class="external-card"
              :href="externalHref(ext.provider, ext.externalId) || undefined"
              :target="externalHref(ext.provider, ext.externalId) ? '_blank' : undefined"
              :rel="externalHref(ext.provider, ext.externalId) ? 'noreferrer' : undefined"
            >
              <small>{{ providerTitle(ext.provider) }}</small>
              <strong>{{ ext.externalId }}</strong>
            </component>
          </div>
        </section>
      </div>
    </template>

    <Teleport to="body">
      <div
        v-if="fileChoices"
        class="file-pick"
        role="dialog"
        aria-modal="true"
        :aria-label="t('player.pickFile')"
        @click.self="fileChoices = null"
      >
        <div class="file-pick-card">
          <h2>{{ t('player.pickFile') }}</h2>
          <button v-for="file in fileChoices" :key="file.id" type="button" @click="openFile(file.id)">
            {{ file.fileName }}
          </button>
        </div>
      </div>
    </Teleport>
  </div>
</template>

<style scoped>
.detail {
  --detail-bg: var(--bg-deep);
  min-height: 100vh;
  overflow-x: clip;
  background-color: var(--detail-bg);
  animation: fade-in 0.45s cubic-bezier(0.22, 1, 0.36, 1) both;
}

.hero {
  position: relative;
  min-height: min(68vh, 620px);
  background-color: var(--detail-bg);
  background-image: var(--hero-image);
  background-size: cover;
  background-position: center 20%;
}

.hero-shade {
  position: absolute;
  inset: 0;
  background:
    linear-gradient(
      180deg,
      rgba(8, 10, 14, 0.5) 0%,
      rgba(8, 10, 14, 0.16) 36%,
      color-mix(in srgb, var(--detail-bg) 18%, transparent) 62%,
      var(--detail-bg) 100%
    ),
    linear-gradient(90deg, rgba(8, 10, 14, 0.72) 0%, rgba(8, 10, 14, 0.2) 58%, rgba(8, 10, 14, 0.45) 100%);
}

.hero-inner {
  position: relative;
  z-index: 1;
  width: min(1100px, calc(100% - 2.5rem));
  margin: 0 auto;
  padding: 1.5rem 0 2rem;
  min-height: inherit;
  display: flex;
  flex-direction: column;
}

.back {
  align-self: flex-start;
  margin-bottom: 1.5rem;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.45);
  color: var(--ink);
  border-radius: 999px;
  padding: 0.55rem 1rem;
  cursor: pointer;
  font-weight: 600;
  font-size: 0.9rem;
  backdrop-filter: blur(8px);
  transition:
    border-color 0.2s ease,
    transform 0.2s ease;
}

.back:hover {
  border-color: rgba(212, 165, 116, 0.5);
  transform: translateX(-2px);
}

.state {
  margin: auto 0;
  padding: 3rem 0;
  color: var(--ink-muted);
}

.state.error {
  color: var(--danger);
}

.hero-body {
  --poster-width: 200px;
  --poster-height: calc(var(--poster-width) * 3 / 2);
  margin-top: auto;
  display: grid;
  grid-template-columns: var(--poster-width) minmax(0, 1fr);
  gap: 1.75rem;
  align-items: end;
}

.hero-poster {
  width: var(--poster-width);
  height: var(--poster-height);
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  box-shadow: var(--shadow);
  background: var(--bg-soft);
  overflow: hidden;
}

.hero-copy {
  min-height: var(--poster-height);
  display: flex;
  flex-direction: column;
  justify-content: flex-end;
}

.hero-copy h1 {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(2rem, 4.6vw, 3.3rem);
  line-height: 1.05;
  letter-spacing: -0.03em;
}

.season-show {
  display: none;
  margin: 0.4rem 0 0;
  color: var(--ink-muted);
  font-size: 0.95rem;
  line-height: 1.3;
  text-align: center;
}

.metrics {
  display: flex;
  flex-wrap: nowrap;
  gap: 0.5rem;
  width: min(100%, 28rem);
  margin-top: 0.95rem;
}

.metric {
  flex: 1 1 0;
  min-width: 0;
  padding: 0.62rem 0.45rem 0.55rem;
  border-radius: 12px;
  border: 1px solid var(--line);
  background: rgba(10, 12, 16, 0.42);
  text-align: center;
}

.metric strong {
  display: block;
  font-family: var(--font-display);
  font-size: 1.15rem;
  font-weight: 800;
  letter-spacing: -0.03em;
  line-height: 1.1;
}

.metric strong.metric-local {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 0.45rem;
  margin-bottom: 0.15rem;
}

.local-mark {
  width: 16px;
  height: 16px;
  border-radius: 50%;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex: none;
  color: var(--bg-deep);
}

.local-mark svg {
  width: 12px;
  height: 12px;
  display: block;
}

.local-mark.is-complete {
  background: var(--teal);
}

.local-mark.is-partial {
  background: var(--copper);
}

.metric > span {
  display: block;
  margin-top: 0.4rem;
  color: var(--ink-faint);
  font-size: 0.75rem;
}

.overview {
  max-width: 68ch;
  margin: 1.15rem 0 0;
  color: var(--ink-muted);
  line-height: 1.65;
  font-size: 0.98rem;
}

.body {
  width: min(1100px, calc(100% - 2.5rem));
  margin: 0 auto;
  padding: 0.5rem 0 3.5rem;
  display: grid;
  gap: 2.15rem;
}

.body > * {
  min-width: 0;
  max-width: 100%;
}

.block {
  min-width: 0;
}

.block h2 {
  margin: 0 0 0.85rem;
  font-family: var(--font-display);
  font-size: 0.95rem;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--copper);
}

.episode-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.75rem;
}

.episode {
  display: grid;
  grid-template-columns: minmax(168px, 220px) minmax(0, 1fr);
  gap: 0.85rem 1rem;
  align-items: center;
  padding: 0.75rem;
  border: 1px solid var(--line);
  border-radius: 14px;
  background: rgba(255, 255, 255, 0.025);
  cursor: pointer;
  transition:
    border-color 0.2s ease,
    background 0.2s ease,
    transform 0.2s ease;
}

.episode:hover {
  border-color: rgba(212, 165, 116, 0.45);
  background: rgba(212, 165, 116, 0.06);
  transform: translateY(-1px);
}

.episode strong {
  min-width: 0;
  color: var(--copper);
  font-weight: 600;
  line-height: 1.35;
}

.ep-no {
  font-weight: 600;
}

.ep-copy {
  display: grid;
  gap: 0.28rem;
  min-width: 0;
}

.ep-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 0.75rem;
}

.ep-score {
  flex: 0 0 auto;
  color: var(--copper);
  font-variant-numeric: tabular-nums;
  font-weight: 700;
}

.episode small {
  color: var(--ink-faint);
  font-size: 0.82rem;
}

.play-hint {
  margin: 0.55rem 0 0;
  color: var(--ink-muted);
  font-size: 0.82rem;
}

.ep-still {
  position: relative;
  width: 100%;
  aspect-ratio: 16 / 9;
  border-radius: 10px;
  border: 1px solid var(--line);
  background: var(--bg-soft);
  overflow: hidden;
}

.ep-badge {
  position: absolute;
  left: 0.4rem;
  bottom: 0.4rem;
  z-index: 2;
  padding: 0.1rem 0.45rem;
  border-radius: 999px;
  background: rgba(8, 10, 14, 0.78);
  border: 1px solid rgba(212, 165, 116, 0.55);
  color: var(--copper);
  font-size: 0.72rem;
  line-height: 1.3;
}

.episode p {
  margin: 0.15rem 0 0;
  color: var(--ink-muted);
  line-height: 1.5;
  font-size: 0.88rem;
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  overflow: hidden;
}

.video-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.55rem;
}

.video-list li {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
  padding: 0.75rem 0.85rem;
  border: 1px solid var(--line);
  border-radius: 12px;
}

.video-list strong,
.video-list small {
  display: block;
}

.video-list small {
  margin-top: 0.2rem;
  color: var(--ink-faint);
  font-size: 0.8rem;
}

.video-list a {
  flex: 0 0 auto;
  color: var(--copper);
}

.external-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(180px, 1fr));
  gap: 0.6rem;
}

.external-card {
  display: grid;
  gap: 0.15rem;
  padding: 0.7rem 0.8rem;
  border: 1px solid var(--line);
  border-radius: 12px;
  color: inherit;
  text-decoration: none;
}

a.external-card:hover {
  border-color: rgba(212, 165, 116, 0.5);
}

.external-card small {
  color: var(--ink-faint);
}

.external-card strong {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.file-pick {
  position: fixed;
  inset: 0;
  z-index: 80;
  display: grid;
  place-items: end center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.45);
  backdrop-filter: blur(18px);
}

.file-pick-card {
  width: min(480px, 100%);
  margin-bottom: 1.5rem;
  padding: 1rem 0.4rem 0.6rem;
  border: 1px solid var(--line-strong);
  border-radius: 16px;
  background: rgba(16, 19, 26, 0.96);
}

.file-pick-card h2 {
  margin: 0 0.8rem 0.6rem;
  font-size: 1rem;
}

.file-pick-card button {
  display: block;
  width: 100%;
  padding: 0.75rem 0.8rem;
  border: 0;
  background: transparent;
  color: var(--ink);
  text-align: left;
  cursor: pointer;
}

.empty {
  margin: 0;
  color: var(--ink-muted);
}

@keyframes fade-in {
  from {
    opacity: 0;
  }
  to {
    opacity: 1;
  }
}

@media (max-width: 720px) {
  .hero {
    min-height: 0;
  }

  .hero-inner,
  .body {
    width: min(100% - 1.1rem, 1100px);
  }

  .hero-inner {
    padding: calc(0.9rem + var(--safe-top)) 0 1.35rem;
  }

  .body {
    padding-bottom: calc(2.5rem + var(--safe-bottom));
  }

  .back {
    max-width: 100%;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .hero {
    min-height: 0;
    background-size: cover;
    background-position: center top;
  }

  .hero-body {
    --poster-width: 112px;
    grid-template-columns: var(--poster-width) minmax(0, 1fr);
    gap: 0.85rem;
    align-items: end;
  }

  .hero-copy h1 {
    overflow-wrap: anywhere;
    font-size: 1.7rem;
  }

  .metrics {
    gap: 0.4rem;
  }

  .metric {
    padding-inline: 0.3rem;
  }

  .episode {
    display: flex;
    align-items: stretch;
    grid-template-columns: none;
    gap: 0.65rem;
  }

  .ep-still {
    flex: 0 0 auto;
    width: auto;
    min-width: 7.5rem;
    height: auto;
    aspect-ratio: 16 / 9;
    max-width: 48%;
    align-self: stretch;
  }

  .ep-still :deep(.poster-media-img) {
    object-fit: contain;
    object-position: center;
  }

  .episode p {
    -webkit-line-clamp: 2;
  }
}

@media (max-width: 560px) {
  .hero {
    min-height: 0;
    background-image: none;
  }

  .hero::before {
    content: '';
    position: absolute;
    z-index: 0;
    top: 0;
    left: 0;
    right: 0;
    height: 70vw;
    background-image: var(--hero-image);
    background-size: cover;
    background-position: center 20%;
    background-repeat: no-repeat;
    pointer-events: none;
    -webkit-mask-image: linear-gradient(to bottom, #000 0%, #000 48%, transparent 100%);
    mask-image: linear-gradient(to bottom, #000 0%, #000 48%, transparent 100%);
  }

  .hero-shade {
    bottom: auto;
    height: 32vw;
    background: linear-gradient(to bottom, rgba(8, 10, 14, 0.4), transparent);
  }

  .back {
    max-width: 100%;
    margin-bottom: 0;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .hero-body {
    display: flex;
    flex-direction: column;
    align-items: center;
    width: 100%;
    margin-top: 42vw;
    text-align: center;
  }

  .hero-poster {
    width: 104px;
    height: 156px;
  }

  .hero-copy {
    align-items: center;
    width: 100%;
    min-height: 0;
  }

  .hero-copy h1 {
    font-size: 1.85rem;
    text-align: center;
  }

  .season-show {
    display: block;
  }

  .metrics {
    width: 100%;
  }

  .play-actions {
    justify-content: center;
    width: 100%;
  }

  .play-hint {
    text-align: center;
  }
}

@media (prefers-reduced-motion: reduce) {
  .detail {
    animation: none;
  }
}
</style>
