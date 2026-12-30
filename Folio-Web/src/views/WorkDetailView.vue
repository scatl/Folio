<script setup lang="ts">
import { computed, nextTick, onMounted, onUnmounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRoute, useRouter } from 'vue-router'
import { confirmManualMatch, getCollection, getSeason, getWork, getWorkByExternal, getWorkPlayback, getWorkWanted, getWorkWatch, putWorkWanted, putWorkWatch, refreshWork } from '../api/client'
import { subscribeScrapeEvents } from '../api/events'
import type { ArtworkView, CollectionPart, CreditView, MatchCandidate, PersonView, PlaybackProgress, RatingView, ReviewFileRow, ScrapeJobRow, WorkView } from '../api/types'
import ArtworkRail from '../components/ArtworkRail.vue'
import CompanyRail from '../components/CompanyRail.vue'
import ManualMatchDialog from '../components/ManualMatchDialog.vue'
import PlaylistPickerDialog from '../components/PlaylistPickerDialog.vue'
import VideoInfoDialog from '../components/VideoInfoDialog.vue'
import PeopleRail from '../components/PeopleRail.vue'
import type { PersonItem } from '../components/PeopleRail.vue'
import PosterMedia from '../components/PosterMedia.vue'
import WorkDetailSkeleton from '../components/WorkDetailSkeleton.vue'
import { currentUser } from '../auth/session'
import { useArtworkTint } from '../lib/artworkColor'
import { displayImageUrl } from '../lib/imageSource'
import { noteWatch, noteWatchlist } from '../lib/watchMarks'
import { localizeMessage } from '../i18n'

const { t, locale } = useI18n()
const route = useRoute()
const router = useRouter()
const isAdmin = computed(() => currentUser.value?.role === 'ADMIN')
const canRematch = computed(
  () =>
    isAdmin.value ||
    (currentUser.value?.libraries ?? []).some((item) => item.access === 'WRITE'),
)

const loading = ref(true)
const refreshing = ref(false)
const error = ref<string | null>(null)
const actionError = ref<string | null>(null)
const updateNotice = ref(false)
const work = ref<WorkView | null>(null)
const collectionParts = ref<CollectionPart[]>([])
const rematchOpen = ref(false)
const playlistOpen = ref(false)
const videoInfoOpen = ref(false)
const moreOpen = ref(false)
const moreWrap = ref<HTMLElement | null>(null)
let unsubscribeEvents: (() => void) | null = null
let reloadTimer: number | null = null
let updateNoticeTimer: number | null = null
let pendingWorkId: number | null = null
let announceUpdate = false

const libraryFiles = computed(() => work.value?.libraryFiles ?? [])
const resumeFileId = ref<number | null>(null)
const seriesProgress = ref<PlaybackProgress | null>(null)
const openingPlay = ref(false)
const fileChoices = ref<ReviewFileRow[] | null>(null)
const moviePlayable = computed(() => work.value?.kind !== 'series' && libraryFiles.value.length > 0)
const seriesPlayable = computed(
  () => work.value?.kind === 'series' && work.value.seasons.some((season) => season.localEpisodeCount > 0),
)
const resumeTargetId = computed(() => {
  const id = resumeFileId.value
  if (id == null) return null
  return libraryFiles.value.some((file) => file.id === id) ? id : null
})
const seriesHint = computed(() => {
  const progress = seriesProgress.value
  if (!progress || work.value?.kind !== 'series') return ''
  const label =
    progress.seasonNumber != null && progress.episodeNumber != null
      ? `S${progress.seasonNumber}E${progress.episodeNumber}`
      : ''
  if (progress.resumePositionMs != null && progress.resumePositionMs > 0) {
    return [label, t('player.resumeAt', { time: formatClock(progress.resumePositionMs) })].filter(Boolean).join(' · ')
  }
  if (label) return `${label} · ${t('player.nextEpisode')}`
  return t('common.resumePlay')
})

const hasTmdb = computed(() =>
  !!work.value?.externalIds.some((item) => item.provider.trim().toLowerCase() === 'tmdb'),
)

const canRefreshMetadata = computed(
  () => hasTmdb.value && libraryFiles.value.length === 0 && !refreshing.value,
)

const watchState = ref<string | null>(null)
const marking = ref(false)
const wanted = ref(false)
const wanting = ref(false)

const showMoreMenu = computed(() => {
  if (!work.value) return false
  if (!isExternalEntry.value) return true
  const rematch = canRematch.value && libraryFiles.value.length > 0
  const refreshMeta = hasTmdb.value && libraryFiles.value.length === 0
  const video = work.value.kind !== 'series' && libraryFiles.value.length > 0
  return rematch || refreshMeta || video
})

const markLabel = computed(() => {
  const series = work.value?.kind === 'series'
  if (watchState.value === 'watched') return series ? t('work.markSeriesUnwatched') : t('common.markUnwatched')
  return series ? t('work.markSeriesWatched') : t('common.markWatched')
})

const isExternalEntry = computed(() => route.name === 'work-external')

function pickLocalized(field: 'overview' | 'tagline' | 'title'): string {
  const locale = currentUser.value?.scrapeLanguage
  if (!work.value || !locale) return ''
  return work.value.translations.find((t) => t.locale.toLowerCase() === locale.toLowerCase() && t[field])?.[field] ?? ''
}

const title = computed(() => {
  if (!work.value) return ''
  return pickLocalized('title') || work.value.originalTitle
})

const overview = computed(() => pickLocalized('overview'))

const tagline = computed(() => pickLocalized('tagline'))

const posterUrl = computed(() => {
  const raw = work.value?.posterUrl ?? null
  return displayImageUrl(raw, 'poster') ?? raw
})

const logoFailed = ref(false)
const logoUrl = computed(() => {
  const raw = work.value?.artworks.find((a) => a.kind === 'logo' && a.remoteUrl)?.remoteUrl ?? null
  if (!raw) return null
  return displayImageUrl(raw, 'logo') ?? raw
})
watch(logoUrl, () => {
  logoFailed.value = false
})

const backdropUrl = computed(() => {
  const raw = work.value?.backdropUrl ?? null
  return displayImageUrl(raw, 'backdrop') ?? raw
})

const tintSource = computed(() => backdropUrl.value ?? posterUrl.value)
const { pageStyle } = useArtworkTint(tintSource)

const imdbUrl = computed(() => {
  const id = work.value?.externalIds.find((item) => item.provider === 'imdb')?.externalId
  return id ? `https://www.imdb.com/title/${id}` : null
})

const heroRatings = computed(() => {
  const rows = work.value?.ratings ?? []
  const rank = (provider: string) => {
    if (provider === 'imdb') return 0
    if (provider === 'rottentomatoes') return 1
    if (provider === 'rt_audience') return 2
    if (provider === 'metacritic') return 3
    if (provider === 'tmdb') return 4
    return 5
  }
  return [...rows].sort((a, b) => rank(a.provider) - rank(b.provider) || a.provider.localeCompare(b.provider))
})

const facts = computed(() => {
  const w = work.value
  if (!w) return []
  const rows: { label: string; value: string; href?: string }[] = []
  const push = (label: string, value: string | null | undefined, href?: string) => {
    if (value == null || value === '') return
    rows.push(href ? { label, value, href } : { label, value })
  }

  push('ID', String(w.id))
  push(t('common.genre'), w.kind === 'series' ? t('common.seriesKind') : t('common.movie'))
  push(t('work.source'), w.sourceProvider ? w.sourceProvider.toUpperCase() : null)
  push(t('work.originalTitle'), w.originalTitle)
  push(t('work.originalLanguage'), languageLabel(w.originalLanguage))
  push(t('common.year'), w.year != null ? String(w.year) : null)
  push(t('work.premiere'), w.premiereDate)
  push(t('work.lastAir'), w.lastAirDate)
  push(t('common.runtime'), w.runtimeMinutes != null ? t('common.minutes', { n: w.runtimeMinutes }) : null)
  push(t('work.status'), localizeMessage(w.status))
  push(t('work.showType'), localizeMessage(w.showType))
  push(t('work.inProduction'), formatBool(w.inProduction))
  push(t('work.adult'), formatBool(w.adult))
  push(t('work.seasonCount'), w.numberOfSeasons != null ? String(w.numberOfSeasons) : null)
  push(t('work.episodeCount'), w.numberOfEpisodes != null ? String(w.numberOfEpisodes) : null)
  push(t('wall.popularity'), w.popularity != null ? Number(w.popularity).toFixed(3) : null)
  push(t('work.budget'), formatMoney(w.budget))
  push(t('work.revenue'), formatMoney(w.revenue))
  push(t('common.series'), w.collectionName)
  push(t('work.collectionId'), w.collectionExternalId)
  push(t('work.awards'), w.awards)
  push(t('work.homepage'), w.homepage, w.homepage ?? undefined)
  return rows
})

const factTip = ref<{ text: string; x: number; y: number } | null>(null)
const factTipEl = ref<HTMLElement | null>(null)

function placeFactTip(event: MouseEvent) {
  const el = event.currentTarget as HTMLElement | null
  if (!el) return
  moveFactTip(el, event.clientX, event.clientY)
}

function moveFactTip(el: HTMLElement, clientX: number, clientY: number, retry = true) {
  const node = el.querySelector('a') ?? el
  const text = (el.textContent ?? '').trim()
  if (!text || node.scrollWidth <= node.clientWidth + 1) {
    factTip.value = null
    return
  }
  const gap = 14
  let x = clientX + gap
  let y = clientY + gap
  const tip = factTipEl.value
  if (tip && factTip.value) {
    const width = tip.offsetWidth
    const height = tip.offsetHeight
    if (x + width > window.innerWidth - 8) x = Math.max(8, clientX - width - gap)
    if (y + height > window.innerHeight - 8) y = Math.max(8, clientY - height - gap)
  }
  factTip.value = { text, x, y }
  if (!tip && retry) {
    void nextTick(() => {
      if (factTip.value?.text === text) moveFactTip(el, clientX, clientY, false)
    })
  }
}

function hideFactTip() {
  factTip.value = null
}

const castItems = computed<PersonItem[]>(() =>
  (work.value?.credits ?? [])
    .filter((c) => isCast(c))
    .slice()
    .sort((a, b) => a.order - b.order)
    .map((c) => ({
      key: `cast-${c.externalId}-${c.order}-${c.character}`,
      name: c.name,
      subtitle: c.character || '—',
      imageUrl: c.profileUrl,
      provider: c.provider,
      externalId: c.externalId,
    })),
)

const crewItems = computed<PersonItem[]>(() =>
  (work.value?.credits ?? [])
    .filter((c) => !isCast(c))
    .slice()
    .sort((a, b) => a.order - b.order || a.name.localeCompare(b.name))
    .map((c) => ({
      key: `crew-${c.externalId}-${c.order}-${c.job}`,
      name: c.name,
      subtitle: c.job || c.department || '—',
      imageUrl: c.profileUrl,
      provider: c.provider,
      externalId: c.externalId,
    })),
)

const peopleItems = computed<PersonItem[]>(() =>
  (work.value?.people ?? []).map((person) => ({
    key: `people-${person.provider}-${person.externalId}`,
    name: person.name,
    subtitle: `${person.provider.toUpperCase()} · ${person.externalId}`,
    imageUrl: personImage(person),
    provider: person.provider,
    externalId: person.externalId,
  })),
)

const artworksByKind = computed(() => {
  const map = new Map<string, ArtworkView[]>()
  for (const art of work.value?.artworks ?? []) {
    const list = map.get(art.kind) ?? []
    list.push(art)
    map.set(art.kind, list)
  }
  return [...map.entries()].map(([kind, items]) => ({ kind, items }))
})

const companyRoleLabel = computed(() => ({
  production: t('work.roleProduction'),
  network: t('work.roleNetwork'),
  distributor: t('work.roleDistributor'),
}))

function isCast(credit: CreditView) {
  return Boolean(credit.character) || credit.department === 'Acting' || credit.job === 'Actor'
}

function formatBool(value: boolean | null | undefined) {
  if (value == null) return null
  return value ? t('common.yes') : t('common.no')
}

function formatMoney(value: number | null | undefined) {
  if (value == null) return null
  return new Intl.NumberFormat(locale.value, {
    style: 'currency',
    currency: 'USD',
    maximumFractionDigits: 0,
  }).format(value)
}

function artworkKindLabel(kind: string) {
  const map: Record<string, string> = {
    poster: t('common.poster'),
    backdrop: t('common.backdrop'),
    still: t('common.still'),
    logo: 'Logo',
    collection_poster: t('work.collectionPoster'),
    collection_backdrop: t('work.collectionBackdrop'),
  }
  return map[kind] ?? kind
}

function videoUrl(site: string | null, key: string | null) {
  if (!key) return null
  const s = (site ?? '').toLowerCase()
  if (s.includes('youtube')) return `https://www.youtube.com/watch?v=${key}`
  if (s.includes('vimeo')) return `https://vimeo.com/${key}`
  return null
}

function ratingKind(provider: string) {
  if (provider === 'rottentomatoes') return t('work.critic')
  if (provider === 'rt_audience') return t('common.audience')
  return ''
}

function ratingHint(provider: string) {
  if (provider === 'rottentomatoes') return t('work.rtCritic')
  if (provider === 'rt_audience') return t('work.rtAudience')
  return ''
}

function formatRating(row: RatingView) {
  if (row.provider === 'rottentomatoes' || row.provider === 'rt_audience') {
    return `${Math.round(Number(row.value))}%`
  }
  if (row.provider === 'metacritic' || Number(row.scale) === 100) {
    return String(Math.round(Number(row.value)))
  }
  return Number(row.value).toFixed(1)
}

function externalId(provider: string) {
  return work.value?.externalIds.find((item) => item.provider === provider)?.externalId ?? null
}

function ratingHref(provider: string) {
  const current = work.value
  if (!current) return null
  if (provider === 'imdb') return imdbUrl.value
  if (provider === 'tmdb') {
    const id = externalId('tmdb')
    if (!id) return null
    return current.kind === 'series'
      ? `https://www.themoviedb.org/tv/${id}`
      : `https://www.themoviedb.org/movie/${id}`
  }
  if (provider === 'tvdb') {
    const id = externalId('tvdb')
    return id ? `https://www.thetvdb.com/?tab=series&id=${id}` : null
  }
  if (provider === 'rottentomatoes' || provider === 'rt_audience') {
    const stored = externalId('rottentomatoes')
    if (stored?.startsWith('http://') || stored?.startsWith('https://')) return stored
    const query = current.originalTitle || title.value
    if (!query) return null
    return `https://www.rottentomatoes.com/search?search=${encodeURIComponent(query)}`
  }
  return null
}

function providerTitle(provider: string) {
  const labels: Record<string, string> = {
    tmdb: 'TMDB',
    tvdb: 'TVDB',
    imdb: 'IMDb',
    rottentomatoes: t('common.rottenTomatoes'),
    rt_audience: t('common.audience'),
    metacritic: 'Metacritic',
    wikidata: 'Wikidata',
    facebook: 'Facebook',
    instagram: 'Instagram',
    twitter: 'X',
    tvrage: 'TVRage',
    freebase: 'Freebase',
  }
  return labels[provider] ?? provider.toUpperCase()
}

function providerLogo(provider: string) {
  const files: Record<string, string> = {
    tmdb: 'tmdb.svg',
    tvdb: 'tvdb.png',
    imdb: 'imdb.svg',
    rottentomatoes: 'rt.svg',
    rt_audience: 'rt-audience.svg',
    metacritic: 'metacritic.svg',
    wikidata: 'wikidata.svg',
    facebook: 'facebook.svg',
    instagram: 'instagram.svg',
    twitter: 'twitter.svg',
    freebase: 'freebase.svg',
  }
  const file = files[provider]
  return file ? `/providers/${file}` : null
}

function externalUrl(provider: string, id: string) {
  if (id.startsWith('http://') || id.startsWith('https://')) return id
  switch (provider) {
    case 'tmdb':
      return work.value?.kind === 'series'
        ? `https://www.themoviedb.org/tv/${id}`
        : `https://www.themoviedb.org/movie/${id}`
    case 'imdb':
      return `https://www.imdb.com/title/${id}`
    case 'tvdb':
      return `https://www.thetvdb.com/?tab=series&id=${id}`
    case 'wikidata':
      return `https://www.wikidata.org/wiki/${id}`
    case 'facebook':
      return `https://www.facebook.com/${id}`
    case 'instagram':
      return `https://www.instagram.com/${id}`
    case 'twitter':
      return `https://twitter.com/${id}`
    default:
      return null
  }
}

function personImage(person: PersonView) {
  return (
    person.profileUrl ||
    person.images.find((i) => i.kind === 'poster' || i.kind === 'still')?.remoteUrl ||
    person.images[0]?.remoteUrl ||
    null
  )
}

function seasonPoster(season: { posterUrl?: string | null; artworks: { kind: string; remoteUrl: string }[] }) {
  return (
    season.posterUrl ??
    season.artworks.find((a) => a.kind === 'poster')?.remoteUrl ??
    season.artworks.find((a) => a.kind === 'still')?.remoteUrl ??
    season.artworks[0]?.remoteUrl ??
    null
  )
}

function seasonHeading(season: { seasonNumber: number; name: string | null }) {
  const base = t('common.seasonN', { n: season.seasonNumber })
  const name = season.name?.trim()
  const generic =
    !name ||
    name === base ||
    /^season\s*\d+$/i.test(name) ||
    name.replace(/\s+/g, '') === `\u7b2c${season.seasonNumber}\u5b63`
  if (generic) return base
  return `${base} ${name}`
}

const contentRatingOrder = ['CN', 'HK', 'TW', 'MO', 'US', 'GB', 'JP', 'KR', 'DE', 'FR', 'CA', 'AU']

function regionKey(code: string) {
  const key = code.trim().toUpperCase().replace(/[\s._-]/g, '')
  if (key === 'HK' || key === 'HKG' || key === 'HONGKONG') return 'HK'
  if (key === 'MO' || key === 'MAC' || key === 'MACAO' || key === 'MACAU') return 'MO'
  if (key === 'TW' || key === 'TWN' || key === 'TAIWAN') return 'TW'
  return key
}

function contentRatingName(code: string) {
  const key = regionKey(code)
  const messageKey = `work.region.${key}`
  const label = t(messageKey)
  return label === messageKey ? code.trim().toUpperCase() : label
}

function contentRatingFlag(code: string) {
  const region = regionKey(code)
  if (region === 'HK' || region === 'MO' || region === 'TW') return 'cn'
  const key = code.trim().toLowerCase()
  return key.length === 2 ? key : ''
}

function sortedContentRatings(rows: { countryCode: string; rating: string }[] | undefined) {
  return [...(rows ?? [])]
    .filter((row) => row.countryCode?.trim() && row.rating?.trim())
    .sort((a, b) => {
      const rank = (code: string) => {
        const index = contentRatingOrder.indexOf(regionKey(code))
        return index < 0 ? contentRatingOrder.length : index
      }
      const byRank = rank(a.countryCode) - rank(b.countryCode)
      if (byRank !== 0) return byRank
      return regionKey(a.countryCode).localeCompare(regionKey(b.countryCode))
    })
}

const failedFlags = ref(new Set<string>())

function hideFlag(code: string) {
  failedFlags.value = new Set(failedFlags.value).add(code)
}

const contentRatingCards = computed(() =>
  sortedContentRatings(work.value?.contentRatings).map((row) => {
    const code = row.countryCode.toUpperCase()
    const flag = contentRatingFlag(code)
    return {
      countryCode: code,
      country: contentRatingName(code),
      rating: row.rating.trim(),
      flag: flag ? `/assets/flags/${flag}.svg` : '',
    }
  }),
)

const ratingPreviewCount = 12
const ratingRailEl = ref<HTMLElement | null>(null)
const ratingCanLeft = ref(false)
const ratingCanRight = ref(false)
const ratingsOpen = ref(false)
let ratingResizeObserver: ResizeObserver | null = null

const ratingPreview = computed(() => contentRatingCards.value.slice(0, ratingPreviewCount))
const ratingHasMore = computed(() => contentRatingCards.value.length > ratingPreviewCount)
const ratingShowArrows = computed(() => ratingCanLeft.value || ratingCanRight.value)

function ratingOverflow(el: HTMLElement) {
  const byScroll = el.scrollWidth - el.clientWidth
  if (byScroll > 2) return byScroll
  const style = getComputedStyle(el)
  const gap = Number.parseFloat(style.columnGap || style.gap || '0') || 0
  let total = 0
  const children = Array.from(el.children) as HTMLElement[]
  children.forEach((child, index) => {
    total += child.getBoundingClientRect().width
    if (index > 0) total += gap
  })
  return total - el.clientWidth
}

function updateRatingScroll() {
  const el = ratingRailEl.value
  if (!el) {
    ratingCanLeft.value = false
    ratingCanRight.value = false
    return
  }
  const max = Math.max(0, ratingOverflow(el))
  ratingCanLeft.value = el.scrollLeft > 2
  ratingCanRight.value = max > 2 && el.scrollLeft < max - 2
}

function bindRatingObserver() {
  const el = ratingRailEl.value
  if (!el || typeof ResizeObserver === 'undefined') return
  ratingResizeObserver?.disconnect()
  ratingResizeObserver = new ResizeObserver(() => updateRatingScroll())
  ratingResizeObserver.observe(el)
  if (el.parentElement) ratingResizeObserver.observe(el.parentElement)
}

function refreshRatingScroll() {
  bindRatingObserver()
  updateRatingScroll()
  requestAnimationFrame(() => {
    updateRatingScroll()
    window.setTimeout(updateRatingScroll, 120)
    window.setTimeout(updateRatingScroll, 400)
  })
}

function scrollRatings(dir: -1 | 1) {
  const el = ratingRailEl.value
  if (!el) return
  const step = Math.max(el.clientWidth * 0.75, 220)
  const max = Math.max(0, ratingOverflow(el))
  const next = Math.min(max, Math.max(0, el.scrollLeft + dir * step))
  el.scrollTo({ left: next, behavior: 'smooth' })
  window.setTimeout(updateRatingScroll, 80)
  window.setTimeout(updateRatingScroll, 320)
}

function onRatingKey(event: KeyboardEvent) {
  if (event.key === 'Escape' && ratingsOpen.value) ratingsOpen.value = false
}

watch(ratingsOpen, (value) => {
  document.body.style.overflow = value ? 'hidden' : ''
})

watch(contentRatingCards, async () => {
  await nextTick()
  refreshRatingScroll()
})

onMounted(() => {
  window.addEventListener('keydown', onRatingKey)
  window.addEventListener('resize', updateRatingScroll)
  void nextTick(() => refreshRatingScroll())
})

onUnmounted(() => {
  window.removeEventListener('keydown', onRatingKey)
  window.removeEventListener('resize', updateRatingScroll)
  ratingResizeObserver?.disconnect()
  ratingResizeObserver = null
  if (ratingsOpen.value) document.body.style.overflow = ''
})

function countryKindLabel(kind: string) {
  if (kind === 'production') return t('common.production')
  if (kind === 'origin') return t('common.origin')
  return kind
}

function languageLabel(code: string | null | undefined) {
  const raw = code?.trim()
  if (!raw) return null
  const match = work.value?.spokenLanguages.find(
    (item) => item.code.trim().toLowerCase() === raw.toLowerCase() && item.name?.trim(),
  )
  const name = match?.name?.trim()
  if (name && name.toLowerCase() !== raw.toLowerCase()) return t('common.nameCode', { name, code: raw })
  return raw
}

function libraryQuery() {
  const raw = route.query.library
  const value = Array.isArray(raw) ? raw[0] : raw
  const id = Number(value)
  return Number.isInteger(id) && id > 0 ? { library: String(id) } : {}
}

function partTime(part: CollectionPart): number {
  if (part.releaseDate) {
    const ms = Date.parse(part.releaseDate)
    if (!Number.isNaN(ms)) return ms
  }
  if (part.year != null) return Date.UTC(part.year, 0, 1)
  return Number.POSITIVE_INFINITY
}

function sortParts(parts: CollectionPart[]): CollectionPart[] {
  return parts.slice().sort((a, b) => {
    const local = Number(b.hasLocalMedia) - Number(a.hasLocalMedia)
    if (local !== 0) return local
    return partTime(a) - partTime(b) || a.title.localeCompare(b.title)
  })
}

async function loadCollection(collectionId: string | null | undefined) {
  const id = collectionId?.trim()
  if (!id) {
    collectionParts.value = []
    return
  }
  try {
    const detail = await getCollection(id)
    collectionParts.value = sortParts(detail.parts)
  } catch {
    collectionParts.value = []
  }
}

function isCurrentPart(part: CollectionPart) {
  return part.workId != null && part.workId === work.value?.id
}

function openPart(part: CollectionPart) {
  if (isCurrentPart(part)) return
  if (part.workId != null) {
    void router.push({
      name: 'work',
      params: { id: String(part.workId) },
      query: libraryQuery(),
    })
    return
  }
  const externalId = part.tmdbId.trim()
  if (!externalId) return
  void router.push({
    name: 'work-external',
    query: {
      ...libraryQuery(),
      provider: 'tmdb',
      externalId,
      kind: 'movie',
    },
  })
}

function goToCollection() {
  const id = work.value?.collectionExternalId?.trim()
  if (!id) return
  void router.push({
    name: 'collection',
    params: { id },
    query: libraryQuery(),
  })
}

function goToSeason(seasonNumber: number) {
  if (!work.value) return
  void router.push({
    name: 'season',
    params: { id: String(work.value.id), seasonNumber: String(seasonNumber) },
    query: libraryQuery(),
  })
}

function queryParam(name: string): string {
  const raw = route.query[name]
  const value = Array.isArray(raw) ? raw[0] : raw
  return typeof value === 'string' ? value.trim() : ''
}

async function load(id: number) {
  if (!Number.isFinite(id)) {
    error.value = t('work.invalidId')
    loading.value = false
    return
  }
  loading.value = true
  error.value = null
  actionError.value = null
  work.value = null
  collectionParts.value = []
  resumeFileId.value = null
  seriesProgress.value = null
  fileChoices.value = null
  watchState.value = null
  wanted.value = false
  try {
    work.value = await getWork(id)
    void loadWatch(id)
    void loadPlayback(work.value)
    await loadCollection(work.value.collectionExternalId)
    if (announceUpdate) {
      announceUpdate = false
      showUpdateNotice()
    }
  } catch (e) {
    announceUpdate = false
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.detailLoadFailed')
  } finally {
    loading.value = false
  }
}

async function loadByExternal() {
  const provider = queryParam('provider') || 'tmdb'
  const externalId = queryParam('externalId')
  const kind = queryParam('kind')
  if (!externalId || !kind) {
    error.value = t('work.invalidParams')
    loading.value = false
    return
  }
  loading.value = true
  error.value = null
  actionError.value = null
  work.value = null
  collectionParts.value = []
  resumeFileId.value = null
  seriesProgress.value = null
  fileChoices.value = null
  try {
    const detail = await getWorkByExternal({ provider, externalId, kind })
    work.value = detail
    void loadPlayback(detail)
    await loadCollection(detail.collectionExternalId)
    void router.replace({
      name: 'work',
      params: { id: String(detail.id) },
      query: libraryQuery(),
    })
  } catch (e) {
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.detailLoadFailed')
  } finally {
    loading.value = false
  }
}

async function loadWatch(id: number) {
  try {
    const row = await getWorkWatch(id)
    if (work.value?.id === id) watchState.value = row.watchState
  } catch {
    if (work.value?.id === id) watchState.value = null
  }
  try {
    const row = await getWorkWanted(id)
    if (work.value?.id === id) wanted.value = row.wanted
  } catch {
    if (work.value?.id === id) wanted.value = false
  }
}

async function markWatched() {
  const current = work.value
  if (!current || marking.value) return
  marking.value = true
  actionError.value = null
  try {
    const row = await putWorkWatch(current.id, watchState.value !== 'watched')
    watchState.value = row.watchState
    noteWatch(current.id, row.watchState)
    void loadPlayback(current)
  } catch (e) {
    actionError.value = e instanceof Error ? localizeMessage(e.message) : t('error.markFailed')
  } finally {
    marking.value = false
  }
}

async function toggleWanted() {
  const current = work.value
  if (!current || wanting.value) return
  wanting.value = true
  actionError.value = null
  try {
    const row = await putWorkWanted(current.id, !wanted.value)
    if (work.value?.id === current.id) wanted.value = row.wanted
    noteWatchlist()
  } catch (e) {
    actionError.value = e instanceof Error ? localizeMessage(e.message) : t('work.watchlistFailed')
  } finally {
    wanting.value = false
  }
}

function formatClock(ms: number) {
  const total = Math.max(0, Math.floor(ms / 1000))
  const hours = Math.floor(total / 3600)
  const minutes = Math.floor((total % 3600) / 60)
  const seconds = total % 60
  if (hours > 0) return `${hours}:${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
  return `${minutes}:${String(seconds).padStart(2, '0')}`
}

async function loadPlayback(current: WorkView) {
  resumeFileId.value = null
  seriesProgress.value = null
  if (current.kind === 'series') {
    if (!current.seasons.some((season) => season.localEpisodeCount > 0)) return
    try {
      const progress = await getWorkPlayback(current.id)
      if (work.value?.id !== current.id) return
      seriesProgress.value = progress
    } catch {
      // 没有进度时从第一集播放
    }
    return
  }
  if (current.libraryFiles.length === 0) return
  try {
    const progress = await getWorkPlayback(current.id)
    if (work.value?.id !== current.id) return
    if (progress?.resumePositionMs != null && progress.resumePositionMs > 0) {
      resumeFileId.value = progress.libraryFileId
    }
  } catch {
    // 没有进度时只显示播放
  }
}

function openFile(fileId: number) {
  fileChoices.value = null
  void router.push({ name: 'play', params: { fileId: String(fileId) } })
}

async function openSeries() {
  const current = work.value
  if (!current || openingPlay.value) return
  const progress = seriesProgress.value
  if (progress?.libraryFileId) {
    openFile(progress.libraryFileId)
    return
  }
  const season = [...current.seasons]
    .filter((item) => item.localEpisodeCount > 0)
    .sort((a, b) => a.seasonNumber - b.seasonNumber)[0]
  if (!season) return
  openingPlay.value = true
  actionError.value = null
  try {
    const detail = await getSeason(current.id, season.seasonNumber)
    if (work.value?.id !== current.id) return
    const episode = detail.season.episodes.find((item) => item.files.length > 0)
    const files = episode?.files ?? []
    if (!files.length) {
      actionError.value = t('error.noPlayableEpisodes')
      return
    }
    if (files.length === 1) {
      openFile(files[0].id)
      return
    }
    fileChoices.value = files
  } catch (e) {
    actionError.value = e instanceof Error ? localizeMessage(e.message) : t('work.playFailed')
  } finally {
    openingPlay.value = false
  }
}

function openMovie() {
  const id = resumeTargetId.value ?? libraryFiles.value[0]?.id
  if (!id) return
  void router.push({
    name: 'play',
    params: { fileId: String(id) },
  })
}

async function refreshMetadata() {
  const current = work.value
  if (!current || !canRefreshMetadata.value) return
  closeMore()
  refreshing.value = true
  actionError.value = null
  try {
    work.value = await refreshWork(current.id)
    await loadCollection(work.value.collectionExternalId)
  } catch (e) {
    actionError.value = e instanceof Error ? localizeMessage(e.message) : t('work.refreshMetaFailed')
  } finally {
    refreshing.value = false
  }
}

function resolveRouteLoad() {
  closeMore()
  if (isExternalEntry.value) {
    void loadByExternal()
    return
  }
  const id = route.params.id
  if (typeof id === 'string' && id) void load(Number(id))
}

function goBack() {
  // 按钮语义是回海报墙；勿用 history.back，否则从季详情返回后会再回到季详情
  void router.push({ name: 'wall', query: libraryQuery() })
}

function toggleMore() {
  moreOpen.value = !moreOpen.value
}

function closeMore() {
  moreOpen.value = false
}

function onDocPointerDown(event: PointerEvent) {
  const el = moreWrap.value
  if (!el || !moreOpen.value) return
  if (event.target instanceof Node && !el.contains(event.target)) {
    closeMore()
  }
}

function openRematch() {
  if (!libraryFiles.value.length) return
  closeMore()
  rematchOpen.value = true
}

function openVideoInfo() {
  closeMore()
  videoInfoOpen.value = true
}

function onVideoInfoUpdated(next: ReviewFileRow[]) {
  if (!work.value) return
  const byId = new Map(next.map((file) => [file.id, file]))
  work.value = {
    ...work.value,
    libraryFiles: work.value.libraryFiles.map((file) => byId.get(file.id) ?? file),
  }
}

function closeRematch() {
  rematchOpen.value = false
}

function scheduleMatchRefresh() {
  if (reloadTimer != null) window.clearTimeout(reloadTimer)
  reloadTimer = window.setTimeout(() => {
    reloadTimer = null
    const shown = work.value
    if (!shown) return
    const target = pendingWorkId
    pendingWorkId = null
    if (target != null && target !== shown.id) {
      announceUpdate = true
      void router.replace({
        name: 'work',
        params: { id: String(target) },
        query: libraryQuery(),
      })
      return
    }
    void reloadWork(shown.id)
  }, 400)
}

function showUpdateNotice() {
  updateNotice.value = true
  if (updateNoticeTimer != null) window.clearTimeout(updateNoticeTimer)
  updateNoticeTimer = window.setTimeout(() => {
    updateNoticeTimer = null
    updateNotice.value = false
  }, 4000)
}

function onMatchFinished(job: ScrapeJobRow) {
  const current = work.value
  if (!current || job.matchStatus !== 'matched' || job.workId == null) return
  const onThisPage = job.workId === current.id || current.libraryFiles.some((file) => file.id === job.fileId)
  if (!onThisPage) return
  if (job.workId !== current.id) pendingWorkId = job.workId
  scheduleMatchRefresh()
}

async function reloadWork(id: number) {
  try {
    const detail = await getWork(id)
    if (work.value?.id !== id) return
    work.value = detail
    void loadWatch(id)
    void loadPlayback(detail)
    await loadCollection(detail.collectionExternalId)
    showUpdateNotice()
  } catch (e) {
    actionError.value = e instanceof Error ? localizeMessage(e.message) : t('work.refreshDetailFailed')
  }
}

function onConfirmMatch(
  candidate: MatchCandidate,
  options: { fileId: number; year?: number; season?: number; episode?: number; scope?: 'file' | 'work' },
) {
  rematchOpen.value = false
  void confirmManualMatch(options.fileId, {
    kind: candidate.kind,
    tmdbId: Number(candidate.externalId),
    year: options.year,
    season: options.season,
    episode: options.episode,
    scope: options.scope,
  }).catch((e) => {
    error.value = e instanceof Error ? localizeMessage(e.message) : t('error.matchFailed')
  })
}

watch(
  () => [route.name, route.params.id, route.query.provider, route.query.externalId, route.query.kind] as const,
  () => {
    // replace 到 /works/:id 时不要重复拉取
    if (route.name === 'work' && work.value != null && String(work.value.id) === String(route.params.id)) {
      return
    }
    resolveRouteLoad()
  },
)

onMounted(() => {
  document.addEventListener('pointerdown', onDocPointerDown)
  unsubscribeEvents = subscribeScrapeEvents({ onDone: onMatchFinished })
  resolveRouteLoad()
})

onUnmounted(() => {
  document.removeEventListener('pointerdown', onDocPointerDown)
  unsubscribeEvents?.()
  unsubscribeEvents = null
  if (reloadTimer != null) window.clearTimeout(reloadTimer)
  if (updateNoticeTimer != null) window.clearTimeout(updateNoticeTimer)
  pendingWorkId = null
  announceUpdate = false
})
</script>

<template>
  <WorkDetailSkeleton v-if="loading" />

  <div v-else-if="error" class="detail" :style="pageStyle">
    <div class="hero">
      <div class="hero-shade" />
      <div class="hero-inner">
        <button class="back" type="button" @click="goBack">{{ t('work.backToWall') }}</button>
        <div class="state error">{{ error }}</div>
      </div>
    </div>
  </div>

  <div v-else-if="work" class="detail" :style="pageStyle">
    <div
      class="hero"
      :style="backdropUrl ? { '--hero-image': `url('${backdropUrl}')` } : undefined"
    >
      <div class="hero-shade" />
      <div class="hero-inner">
        <button class="back" type="button" @click="goBack">{{ t('work.backToWall') }}</button>
        <p v-if="actionError" class="state error toolbar-error">{{ actionError }}</p>
        <p v-if="updateNotice" class="update-notice" role="status">{{ t('common.dataUpdated') }}</p>

        <div class="hero-body">
          <PosterMedia class="hero-poster" :src="posterUrl" :alt="title" loading="eager" />
          <div class="hero-copy">
            <div class="title-block">
              <img
                v-if="logoUrl && !logoFailed"
                class="hero-logo"
                :src="logoUrl"
                :alt="title"
                @error="logoFailed = true"
              />
              <div class="title-row">
                <h1 :class="{ 'is-replaced': logoUrl && !logoFailed }">{{ title }}</h1>
                <div v-if="work.genres.length" class="title-tags">
                  <span v-for="g in work.genres" :key="g.externalId">{{ localizeMessage(g.name) }}</span>
                </div>
              </div>
              <p v-if="work.originalTitle !== title" class="original">{{ work.originalTitle }}</p>
              <p v-if="tagline" class="tagline">{{ tagline }}</p>
            </div>
            <div class="hero-meta">
            <div class="chips">
              <span v-if="work.year">{{ work.year }}</span>
              <component
                :is="ratingHref(row.provider) ? 'a' : 'span'"
                v-for="row in heroRatings"
                :key="row.provider"
                class="chip-rating"
                :href="ratingHref(row.provider) ?? undefined"
                :target="ratingHref(row.provider) ? '_blank' : undefined"
                :rel="ratingHref(row.provider) ? 'noreferrer' : undefined"
                :title="ratingHint(row.provider) || undefined"
              >
                <img
                  v-if="row.logoUrl"
                  class="chip-logo"
                  :src="displayImageUrl(row.logoUrl, 'logo') || row.logoUrl"
                  :alt="ratingHint(row.provider) || providerTitle(row.provider)"
                />
                <template v-else>{{ providerTitle(row.provider) }}</template>
                {{ formatRating(row) }}
              </component>
              <span v-if="work.runtimeMinutes">{{ t('common.minutes', { n: work.runtimeMinutes }) }}</span>
              <span v-if="work.status">{{ localizeMessage(work.status) }}</span>
              <span v-if="work.numberOfSeasons">{{ t('work.seasonCountShort', { n: work.numberOfSeasons }) }}</span>
              <span v-if="work.numberOfEpisodes">{{ t('work.episodeCountShort', { n: work.numberOfEpisodes }) }}</span>
              <button
                v-if="work.collectionExternalId && work.collectionName"
                type="button"
                class="chip-link"
                @click="goToCollection"
              >
                {{ work.collectionName }}
              </button>
              <span v-else-if="work.collectionName">{{ work.collectionName }}</span>
            </div>
            <div v-if="moviePlayable || seriesPlayable || libraryFiles.length || showMoreMenu" class="play-actions">
              <button v-if="moviePlayable" type="button" class="play-primary" @click="openMovie">
                {{ resumeTargetId ? t('wall.continueWatching') : t('common.play') }}
              </button>
              <button v-if="seriesPlayable" type="button" class="play-primary" :disabled="openingPlay" @click="openSeries">
                {{ openingPlay ? t('common.opening') : seriesProgress ? t('wall.continueWatching') : t('common.play') }}
              </button>
              <div class="icon-actions">
              <template v-if="moviePlayable || seriesPlayable || libraryFiles.length">
                <button
                  type="button"
                  class="play-icon"
                  :class="{ 'is-on': watchState === 'watched' }"
                  :disabled="marking"
                  :title="markLabel"
                  :aria-label="markLabel"
                  @click="markWatched"
                >
                  <svg v-if="watchState === 'watched'" viewBox="0 0 24 24" aria-hidden="true">
                    <path
                      fill="currentColor"
                      d="M12 2a10 10 0 1 0 .01 20.01A10 10 0 0 0 12 2Zm-1.05 14.2-3.55-3.55 1.41-1.41 2.14 2.13 4.64-4.64 1.41 1.42-6.05 6.05Z"
                    />
                  </svg>
                  <svg v-else viewBox="0 0 24 24" fill="none" aria-hidden="true">
                    <circle cx="12" cy="12" r="8.25" stroke="currentColor" stroke-width="1.8" />
                    <path
                      d="M8.2 12.2 10.8 14.8 15.8 9.4"
                      stroke="currentColor"
                      stroke-width="1.8"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    />
                  </svg>
                </button>
                <button
                  type="button"
                  class="play-icon"
                  :class="{ 'is-on': wanted }"
                  :disabled="wanting"
                  :title="wanted ? t('wall.wanted') : t('wall.wantToWatch')"
                  :aria-label="wanted ? t('wall.wanted') : t('wall.wantToWatch')"
                  @click="toggleWanted"
                >
                  <svg viewBox="0 0 24 24" aria-hidden="true">
                    <path
                      :fill="wanted ? 'currentColor' : 'none'"
                      :stroke="wanted ? 'none' : 'currentColor'"
                      stroke-width="1.8"
                      stroke-linejoin="round"
                      d="M7 3.75h10A1.25 1.25 0 0 1 18.25 5v15.1L12 16.4 5.75 20.1V5A1.25 1.25 0 0 1 7 3.75Z"
                    />
                  </svg>
                </button>
              </template>
              <div v-if="showMoreMenu" ref="moreWrap" class="chip-more">
                <button
                  type="button"
                  class="play-icon"
                  :aria-label="t('common.more')"
                  :title="t('common.more')"
                  :aria-expanded="moreOpen"
                  aria-haspopup="menu"
                  @click="toggleMore"
                >
                  <svg viewBox="0 0 24 24" aria-hidden="true">
                    <circle cx="12" cy="5.5" r="1.6" fill="currentColor" />
                    <circle cx="12" cy="12" r="1.6" fill="currentColor" />
                    <circle cx="12" cy="18.5" r="1.6" fill="currentColor" />
                  </svg>
                </button>
                <Transition name="folio-pop">
                <div v-if="moreOpen" class="chip-menu" role="menu">
                  <button
                    v-if="!isExternalEntry && work"
                    type="button"
                    role="menuitem"
                    @click="playlistOpen = true; moreOpen = false"
                  >
                    {{ t('playlist.addTo') }}
                  </button>
                  <button
                    v-if="canRematch && libraryFiles.length"
                    type="button"
                    role="menuitem"
                    @click="openRematch()"
                  >
                    {{ t('work.rematch') }}
                  </button>
                  <button
                    v-if="canRefreshMetadata"
                    type="button"
                    role="menuitem"
                    :disabled="refreshing"
                    @click="refreshMetadata()"
                  >
                    {{ refreshing ? t('common.refreshing') : t('work.refreshMetadata') }}
                  </button>
                  <button
                    v-if="work.kind !== 'series' && libraryFiles.length"
                    type="button"
                    role="menuitem"
                    @click="openVideoInfo()"
                  >
                    {{ t('player.videoInfo') }}
                  </button>
                </div>
                </Transition>
              </div>
              </div>
            </div>
            <p v-if="seriesHint" class="play-hint">{{ seriesHint }}</p>
            </div>
          </div>
        </div>
      </div>
    </div>

    <div class="body">
      <section v-if="collectionParts.length || work.collectionExternalId" class="block">
        <div class="block-head">
          <h2>{{ work.collectionName || t('common.series') }}</h2>
          <button
            v-if="work.collectionExternalId"
            type="button"
            class="block-link"
            @click="goToCollection"
          >
            {{ t('work.viewCollection') }}
          </button>
        </div>
        <div v-if="collectionParts.length" class="mate-grid">
          <button
            v-for="(part, index) in collectionParts"
            :key="part.tmdbId || `${part.title}-${index}`"
            type="button"
            class="mate-card"
            :class="{ current: isCurrentPart(part) }"
            @click="openPart(part)"
          >
            <span class="mate-poster">
              <PosterMedia :src="part.posterUrl" :alt="part.title" />
              <span class="mate-badges">
                <span v-if="isCurrentPart(part)" class="mate-badge current">{{ t('common.current') }}</span>
                <span v-if="part.hasLocalMedia" class="mate-badge">{{ t('common.local') }}</span>
              </span>
            </span>
            <span class="mate-meta">
              <strong>{{ part.title }}</strong>
              <small v-if="part.year != null">{{ part.year }}</small>
            </span>
          </button>
        </div>
      </section>

      <section v-if="work.seasons.length" class="block">
        <h2>{{ t('work.seasonsHeading', { n: work.seasons.length }) }}</h2>
        <div class="season-grid">
          <button
            v-for="season in work.seasons"
            :key="season.id"
            type="button"
            class="season-card"
            @click="goToSeason(season.seasonNumber)"
          >
            <div class="season-card-poster">
              <PosterMedia
                :src="seasonPoster(season)"
                :alt="t('work.posterOf', { name: seasonHeading(season) })"
              />
            </div>
            <div class="season-card-meta">
              <strong>{{ seasonHeading(season) }}</strong>
              <span>{{ t('work.localEpisodes', { n: season.localEpisodeCount }) }}</span>
            </div>
          </button>
        </div>
      </section>

      <section v-if="overview" class="block">
        <h2>{{ t('work.overview') }}</h2>
        <p>{{ overview }}</p>
      </section>

      <PeopleRail :title="t('common.cast')" :items="castItems" />

      <section v-if="facts.length" class="block">
        <h2>{{ t('work.facts') }}</h2>
        <dl class="facts">
          <div v-for="row in facts" :key="row.label" class="fact">
            <dt>{{ row.label }}</dt>
            <dd @mouseenter="placeFactTip" @mousemove="placeFactTip" @mouseleave="hideFactTip">
              <a v-if="row.href" :href="row.href" target="_blank" rel="noreferrer">{{ row.value }}</a>
              <template v-else>{{ row.value }}</template>
            </dd>
          </div>
        </dl>
      </section>

      <section v-if="contentRatingCards.length" class="block">
        <div class="rating-head">
          <h2>{{ t('work.ratingsHeading', { n: contentRatingCards.length }) }}</h2>
          <div v-if="ratingShowArrows" class="rating-arrows">
            <button type="button" class="rating-arrow" :aria-label="t('common.swipeLeft')" :disabled="!ratingCanLeft" @click="scrollRatings(-1)">‹</button>
            <button type="button" class="rating-arrow" :aria-label="t('common.swipeRight')" :disabled="!ratingCanRight" @click="scrollRatings(1)">›</button>
          </div>
        </div>
        <div class="rating-rail-shell">
        <div ref="ratingRailEl" class="rating-rail" @scroll.passive="updateRatingScroll">
          <div v-for="row in ratingPreview" :key="row.countryCode" class="rating-card">
            <small>
              <img
                v-if="row.flag && !failedFlags.has(row.countryCode)"
                class="rating-flag"
                :src="row.flag"
                alt=""
                @error="hideFlag(row.countryCode)"
              />
              <span>{{ row.country }}</span>
            </small>
            <strong>{{ row.rating }}</strong>
          </div>
          <button v-if="ratingHasMore" type="button" class="rating-all" @click="ratingsOpen = true">
            <strong>{{ t('common.all') }}</strong>
            <small>{{ t('work.ratingCount', { n: contentRatingCards.length }) }}</small>
          </button>
        </div>
        </div>
        <Teleport to="body">
          <Transition name="folio-dialog">
          <div v-if="ratingsOpen" class="rating-modal" role="dialog" aria-modal="true" :aria-label="t('work.contentRating')">
            <div class="rating-modal-backdrop" @click="ratingsOpen = false" />
            <div class="rating-modal-panel">
              <header class="rating-modal-head">
                <div>
                  <h3>{{ t('work.contentRating') }}</h3>
                  <p>{{ t('work.ratingCount', { n: contentRatingCards.length }) }}</p>
                </div>
                <button type="button" class="rating-modal-close" :aria-label="t('common.close')" @click="ratingsOpen = false">×</button>
              </header>
              <div class="rating-modal-body">
                <div class="rating-modal-grid">
                  <div v-for="row in contentRatingCards" :key="`all-${row.countryCode}`" class="rating-card">
                    <small>
                      <img
                        v-if="row.flag && !failedFlags.has(row.countryCode)"
                        class="rating-flag"
                        :src="row.flag"
                        alt=""
                        @error="hideFlag(row.countryCode)"
                      />
                      <span>{{ row.country }}</span>
                    </small>
                    <strong>{{ row.rating }}</strong>
                  </div>
                </div>
              </div>
            </div>
          </div>
          </Transition>
        </Teleport>
      </section>

      <section v-if="work.keywords.length" class="block">
        <h2>{{ t('work.keywords') }}</h2>
        <div class="tags muted">
          <span v-for="k in work.keywords" :key="k.externalId">{{ k.name }}</span>
        </div>
      </section>

      <section v-if="work.ratings.length" class="block">
        <h2>{{ t('common.rating') }}</h2>
        <div class="external-grid">
          <component
            :is="ratingHref(r.provider) ? 'a' : 'div'"
            v-for="r in work.ratings"
            :key="r.provider"
            class="external-card"
            :href="ratingHref(r.provider) || undefined"
            :target="ratingHref(r.provider) ? '_blank' : undefined"
            :rel="ratingHref(r.provider) ? 'noreferrer' : undefined"
          >
            <span class="external-logo">
              <img
                v-if="providerLogo(r.provider)"
                :src="providerLogo(r.provider)!"
                :alt="providerTitle(r.provider)"
              />
              <span v-else>{{ providerTitle(r.provider).slice(0, 1) }}</span>
            </span>
            <span class="external-meta">
              <small>
                {{ providerTitle(r.provider) }}
                <template v-if="ratingKind(r.provider)"> · {{ ratingKind(r.provider) }}</template>
              </small>
              <strong>
                {{ formatRating(r) }}
                <template v-if="r.votes != null">{{ t('common.votesParen', { n: r.votes.toLocaleString(locale) }) }}</template>
              </strong>
            </span>
          </component>
        </div>
      </section>

      <section v-if="work.externalIds.length" class="block">
        <h2>{{ t('work.externalIds') }}</h2>
        <div class="external-grid">
          <component
            :is="externalUrl(ext.provider, ext.externalId) ? 'a' : 'div'"
            v-for="ext in work.externalIds"
            :key="`${ext.provider}-${ext.externalId}`"
            class="external-card"
            :href="externalUrl(ext.provider, ext.externalId) || undefined"
            :target="externalUrl(ext.provider, ext.externalId) ? '_blank' : undefined"
            :rel="externalUrl(ext.provider, ext.externalId) ? 'noreferrer' : undefined"
          >
            <span class="external-logo">
              <img
                v-if="providerLogo(ext.provider)"
                :src="providerLogo(ext.provider)!"
                :alt="providerTitle(ext.provider)"
              />
              <span v-else>{{ providerTitle(ext.provider).slice(0, 1) }}</span>
            </span>
            <span class="external-meta">
              <small>{{ providerTitle(ext.provider) }}</small>
              <strong>{{ ext.externalId }}</strong>
            </span>
          </component>
        </div>
      </section>

      <section v-if="work.countries.length" class="block">
        <h2>{{ t('work.countries') }}</h2>
        <div class="chip-rail">
          <div v-for="c in work.countries" :key="`${c.code}-${c.kind}`" class="meta-chip">
            <strong>{{ c.name || c.code }}</strong>
            <small>{{ [c.code, countryKindLabel(c.kind)].filter(Boolean).join(' · ') }}</small>
          </div>
        </div>
      </section>

      <section v-if="work.spokenLanguages.length" class="block">
        <h2>{{ t('work.spoken') }}</h2>
        <div class="chip-rail">
          <div v-for="lang in work.spokenLanguages" :key="lang.code" class="meta-chip">
            <strong>{{ lang.name || lang.code }}</strong>
            <small v-if="lang.code && lang.code !== (lang.name || '')">{{ lang.code }}</small>
          </div>
        </div>
      </section>

      <CompanyRail :items="work.companies" :role-label="companyRoleLabel" />

      <section v-if="work.videos.length" class="block">
        <h2>{{ t('player.relatedVideos') }}</h2>
        <ul class="plain-list">
          <li v-for="video in work.videos" :key="video.externalId">
            <strong>{{ video.name || video.type || t('common.video') }}</strong>
            <span class="dim">
              {{ video.site || '—' }}
              <template v-if="video.type"> · {{ video.type }}</template>
              <template v-if="video.language"> · {{ video.language }}</template>
              <template v-if="video.official != null"> · {{ video.official ? t('common.official') : t('common.unofficial') }}</template>
            </span>
            <a
              v-if="videoUrl(video.site, video.key)"
              :href="videoUrl(video.site, video.key)!"
              target="_blank"
              rel="noreferrer"
            >{{ t('common.open') }}</a>
            <span v-else-if="video.key" class="dim">{{ video.key }}</span>
          </li>
        </ul>
      </section>

      <section v-if="artworksByKind.length" class="block">
        <h2>{{ t('work.artworks', { n: work.artworks.length }) }}</h2>
        <ArtworkRail
          v-for="group in artworksByKind"
          :key="group.kind"
          :title="artworkKindLabel(group.kind)"
          :kind="group.kind"
          :items="group.items"
        />
      </section>

      <PeopleRail :title="t('common.crew')" :items="crewItems" />
      <PeopleRail :title="t('work.relatedPeople')" :items="peopleItems" />
    </div>

    <Transition name="folio-dialog">
      <VideoInfoDialog
        v-if="videoInfoOpen"
        :files="libraryFiles"
        @close="videoInfoOpen = false"
        @updated="onVideoInfoUpdated"
      />
    </Transition>

    <Teleport to="body">
      <Transition name="folio-dialog">
        <div
          v-if="fileChoices"
          class="file-pick"
          role="dialog"
          aria-modal="true"
          :aria-label="t('player.pickFile')"
          @click.self="fileChoices = null"
          @keydown.esc="fileChoices = null"
        >
          <div class="file-pick-card">
            <h2>{{ t('player.pickFile') }}</h2>
            <button v-for="file in fileChoices" :key="file.id" type="button" @click="openFile(file.id)">
              {{ file.fileName }}
            </button>
          </div>
        </div>
      </Transition>
    </Teleport>

    <Transition name="folio-dialog">
      <PlaylistPickerDialog
        v-if="playlistOpen && work"
        :work-id="work.id"
        @close="playlistOpen = false"
      />
    </Transition>

    <Transition name="folio-dialog">
      <ManualMatchDialog
        v-if="rematchOpen"
        :files="libraryFiles"
        :work-kind="work.kind"
        :title="t('work.rematch')"
        @close="closeRematch"
        @confirm="onConfirmMatch"
      />
    </Transition>
  </div>

  <Teleport to="body">
    <div
      v-if="factTip"
      ref="factTipEl"
      class="fact-tip"
      :style="{ left: `${factTip.x}px`, top: `${factTip.y}px` }"
    >{{ factTip.text }}</div>
  </Teleport>
</template>

<style scoped>
.play-actions {
  flex-direction: row;
  align-items: center;
  justify-content: flex-start;
  width: fit-content;
  max-width: 100%;
}

.play-actions > .play-primary {
  flex: 0 0 auto;
  width: auto;
}

.play-icon {
  box-sizing: border-box;
  width: 2.45rem;
  height: 2.45rem;
  flex: 0 0 2.45rem;
  aspect-ratio: 1;
  padding: 0;
  border-radius: 50%;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.45);
  color: var(--ink);
  display: inline-grid;
  place-items: center;
  cursor: pointer;
}

.play-icon svg {
  width: 1.25rem;
  height: 1.25rem;
  display: block;
}

.play-icon.is-on {
  border-color: rgba(212, 165, 116, 0.7);
  color: var(--copper);
}

.play-icon:hover:not(:disabled),
.play-icon[aria-expanded='true'] {
  border-color: rgba(212, 165, 116, 0.8);
}

.play-icon:disabled {
  opacity: 0.55;
  cursor: default;
}

.play-actions .chip-more {
  display: flex;
  align-items: center;
}
.detail {
  --detail-bg: var(--bg-deep);
  min-height: 100vh;
  overflow-x: clip;
  background-color: var(--detail-bg);
  animation: fade-in 0.45s cubic-bezier(0.22, 1, 0.36, 1) both;
}

.hero {
  position: relative;
  z-index: 2;
  min-height: min(72vh, 640px);
  background-color: var(--detail-bg);
  background-image: var(--hero-image);
  background-size: cover;
  background-position: center top;
}

@media (min-width: 900px) {
  .hero {
    min-height: min(78vh, 760px);
  }
}

.hero-shade {
  position: absolute;
  inset: 0;
  background:
    linear-gradient(
      180deg,
      rgba(8, 10, 14, 0.55) 0%,
      rgba(8, 10, 14, 0.22) 38%,
      color-mix(in srgb, var(--detail-bg) 18%, transparent) 62%,
      var(--detail-bg) 100%
    ),
    linear-gradient(90deg, rgba(10, 12, 16, 0.72) 0%, rgba(10, 12, 16, 0.25) 55%, rgba(10, 12, 16, 0.55) 100%);
}

.hero-inner {
  position: relative;
  z-index: 1;
  width: min(1100px, calc(100% - 2.5rem));
  margin: 0 auto;
  padding: 1.5rem 0 2.5rem;
  min-height: inherit;
  display: flex;
  flex-direction: column;
}

.back {
  align-self: flex-start;
  margin-bottom: 2rem;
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

.toolbar-error {
  margin: -1rem 0 1rem;
  padding: 0;
}

.update-notice {
  position: fixed;
  left: 50%;
  bottom: calc(1.25rem + var(--safe-bottom));
  z-index: 40;
  transform: translateX(-50%);
  margin: 0;
  padding: 0.75rem 1rem;
  border: 1px solid var(--line-strong);
  border-radius: 12px;
  background: var(--bg-soft);
  color: var(--ink);
  box-shadow: var(--shadow);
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
  align-items: stretch;
}

.hero-poster {
  width: var(--poster-width);
  height: var(--poster-height);
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  box-shadow: var(--shadow);
  overflow: hidden;
}

.hero-copy {
  min-height: var(--poster-height);
  display: flex;
  flex-direction: column;
  justify-content: flex-end;
}

.title-block,
.hero-meta {
  display: contents;
}

.hero-logo {
  display: none;
  max-width: min(16rem, 78%);
  height: 5rem;
  margin: 0 auto;
  object-fit: contain;
}

.icon-actions {
  display: contents;
}

.title-row {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 0.55rem 0.85rem;
}

.hero-copy h1 {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(2rem, 5vw, 3.4rem);
  line-height: 1.05;
  letter-spacing: -0.03em;
}

.title-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 0.35rem;
  max-width: 100%;
}

.title-tags span {
  padding: 0.22rem 0.65rem;
  border-radius: 999px;
  background: rgba(95, 179, 168, 0.14);
  border: 1px solid rgba(95, 179, 168, 0.32);
  color: var(--teal);
  font-size: 0.78rem;
  font-weight: 650;
  line-height: 1.3;
}

.original {
  margin: 0.45rem 0 0;
  color: var(--ink-faint);
  font-size: 0.95rem;
}

.tagline {
  margin: 0.75rem 0 0;
  color: var(--ink-muted);
  font-size: 1.05rem;
  max-width: 40rem;
  line-height: 1.5;
}

.chips {
  display: flex;
  flex-wrap: wrap;
  gap: 0.45rem;
  margin-top: 1.1rem;
}

.chips a.chip-rating {
  color: inherit;
  text-decoration: none;
}

.chips a.chip-rating:hover {
  border-color: rgba(212, 165, 116, 0.5);
  color: var(--ink);
}

.chips span,
.chips a.chip-rating,
.chips button.chip-link {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  padding: 0.2rem 0.7rem;
  min-height: 1.7rem;
  box-sizing: border-box;
  border-radius: 999px;
  border: 1px solid var(--line-strong);
  background: rgba(255, 255, 255, 0.04);
  font-size: 0.82rem;
  line-height: 1;
  color: var(--ink-muted);
}

.chips button.chip-link {
  cursor: pointer;
  color: var(--copper);
}

.chips button.chip-link:hover {
  border-color: rgba(212, 165, 116, 0.5);
  color: var(--ink);
}

.chip-rating {
  gap: 0.4rem;
}

.chip-logo {
  width: auto;
  height: 0.95rem;
  object-fit: contain;
  flex-shrink: 0;
}

.chip-more {
  position: relative;
}

.chip-menu {
  position: absolute;
  top: calc(100% + 0.4rem);
  left: 0;
  z-index: 20;
  min-width: 8.5rem;
  padding: 0.3rem;
  border-radius: 10px;
  border: 1px solid var(--line-strong);
  background: rgba(18, 21, 28, 0.96);
  box-shadow: 0 14px 32px rgba(0, 0, 0, 0.35);
}

.chip-menu button {
  width: 100%;
  border: 0;
  background: transparent;
  color: var(--ink);
  text-align: left;
  padding: 0.55rem 0.7rem;
  border-radius: 8px;
  font-size: 0.88rem;
  cursor: pointer;
}

.chip-menu button:hover {
  background: rgba(212, 165, 116, 0.14);
  color: var(--copper);
}

.body {
  width: min(1100px, calc(100% - 2.5rem));
  max-width: 100%;
  min-width: 0;
  margin: 0 auto;
  padding: 0.5rem 0 4rem;
  display: grid;
  gap: 2.25rem;
  overflow-x: clip;
}

/* Grid items default to min-width:auto and expand to rail content,
   which clips the row without enabling overflow scroll/arrows. */
.body > * {
  min-width: 0;
  max-width: 100%;
}

.block {
  min-width: 0;
  max-width: 100%;
}

.block-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 0.75rem;
  margin-bottom: 0.85rem;
}

.block-head h2 {
  margin: 0;
}

.block-link {
  border: 0;
  background: transparent;
  color: var(--teal);
  cursor: pointer;
  font-size: 0.85rem;
  padding: 0;
}

.block-link:hover {
  color: var(--ink);
}

.block h2 {
  margin: 0 0 0.85rem;
  font-family: var(--font-display);
  font-size: 0.95rem;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--copper);
}

.block-head + .mate-grid {
  margin-top: 0;
}

.block h3 {
  margin: 0 0 0.7rem;
  font-size: 0.9rem;
  color: var(--ink-muted);
  font-weight: 600;
}

.block > p {
  margin: 0;
  line-height: 1.75;
  color: var(--ink-muted);
  font-size: 1.02rem;
}

.facts {
  margin: 0;
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
  align-items: start;
  gap: 0.85rem 3rem;
}

.fact {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  min-width: 0;
  gap: 0.28rem;
  padding-bottom: 0.7rem;
  border-bottom: 1px solid var(--line);
}

.fact dt {
  font-size: 0.75rem;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  color: var(--ink-faint);
}

.fact dd {
  width: 100%;
  min-width: 0;
  margin: 0;
  color: var(--ink);
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}

.fact dd a {
  display: block;
  overflow: hidden;
  white-space: nowrap;
  text-overflow: ellipsis;
}

.fact-tip {
  position: fixed;
  z-index: 80;
  max-width: min(22rem, calc(100vw - 1rem));
  padding: 0.45rem 0.7rem;
  border-radius: 10px;
  background: var(--bg-panel);
  border: 1px solid var(--line-strong);
  box-shadow: var(--shadow);
  color: var(--ink);
  font-size: 0.9rem;
  line-height: 1.45;
  pointer-events: none;
  word-break: break-word;
}

.fact a,
.plain-list a,
.art-item {
  color: var(--teal);
}

.tags {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem;
}

.tags span {
  padding: 0.35rem 0.75rem;
  border-radius: 999px;
  background: rgba(95, 179, 168, 0.12);
  border: 1px solid rgba(95, 179, 168, 0.28);
  color: var(--teal);
  font-size: 0.85rem;
  font-weight: 600;
}

.tags.muted span {
  background: rgba(242, 239, 232, 0.04);
  border-color: var(--line-strong);
  color: var(--ink-muted);
  font-weight: 500;
}

.plain-list {
  list-style: none;
  margin: 0;
  padding: 0;
  display: grid;
  gap: 0.55rem;
}

.plain-list li {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem 0.75rem;
  align-items: baseline;
}

.dim {
  color: var(--ink-faint);
}

.chip-rail {
  display: flex;
  gap: 0.65rem;
  overflow-x: auto;
  padding-bottom: 0.15rem;
  scrollbar-width: none;
  -ms-overflow-style: none;
}

.chip-rail::-webkit-scrollbar {
  display: none;
  width: 0;
  height: 0;
}

.meta-chip {
  flex: 0 0 auto;
  min-width: 7.5rem;
  max-width: 12rem;
  padding: 0.45rem 0.8rem;
  border-radius: 12px;
  background: rgba(242, 239, 232, 0.04);
  border: 1px solid var(--line-strong);
  display: grid;
  gap: 0.15rem;
}

.meta-chip strong {
  color: var(--ink);
  font-size: 0.88rem;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.meta-chip small {
  color: var(--ink-faint);
  font-size: 0.75rem;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.block .rating-head h2 {
  margin: 0;
}

.rating-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem;
  margin-bottom: 0.85rem;
}

.rating-arrows {
  display: inline-flex;
  gap: 0.35rem;
  flex-shrink: 0;
}

.rating-arrow {
  width: 2rem;
  height: 2rem;
  border-radius: 999px;
  border: 1px solid var(--line-strong);
  background: rgba(255, 255, 255, 0.03);
  color: var(--ink);
  font-size: 1.25rem;
  line-height: 1;
  cursor: pointer;
  display: grid;
  place-items: center;
}

.rating-arrow:hover:not(:disabled) {
  border-color: rgba(212, 165, 116, 0.5);
  background: rgba(212, 165, 116, 0.12);
  color: var(--copper);
}

.rating-arrow:disabled {
  opacity: 0.28;
  cursor: default;
}

.rating-rail-shell {
  width: 100%;
  min-width: 0;
  max-width: 100%;
  overflow: hidden;
}

.rating-rail {
  display: flex;
  gap: 0.65rem;
  width: 100%;
  max-width: 100%;
  min-width: 0;
  overflow-x: auto;
  overflow-y: hidden;
  overscroll-behavior-x: contain;
  scrollbar-width: none;
  -ms-overflow-style: none;
}

.rating-rail::-webkit-scrollbar {
  display: none;
  width: 0;
  height: 0;
}

.rating-rail .rating-card,
.rating-all {
  flex: 0 0 8.75rem;
  width: 8.75rem;
}

.rating-all {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  justify-content: center;
  gap: 0.2rem;
  padding: 0.7rem 0.75rem;
  border-radius: 12px;
  border: 1px solid var(--line-strong);
  background: rgba(212, 165, 116, 0.08);
  color: var(--copper);
  cursor: pointer;
  font: inherit;
  text-align: left;
}

.rating-all strong {
  font-size: 0.95rem;
  font-weight: 700;
}

.rating-all small {
  color: var(--ink-faint);
  font-size: 0.75rem;
}

.rating-all:hover {
  border-color: rgba(212, 165, 116, 0.5);
  background: rgba(212, 165, 116, 0.14);
}

.rating-modal {
  position: fixed;
  inset: 0;
  z-index: 50;
  display: grid;
  place-items: center;
  padding: 1.25rem;
}

.rating-modal-backdrop {
  position: absolute;
  inset: 0;
  background: rgba(4, 6, 10, 0.45);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
}

.rating-modal-panel {
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  width: min(920px, 100%);
  max-height: min(82vh, 820px);
  overflow: hidden;
  border-radius: 18px;
  border: 1px solid var(--line-strong);
  background: linear-gradient(180deg, #141822 0%, var(--bg-deep) 100%);
  box-shadow: var(--shadow);
}

.rating-modal-head {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 1rem;
  flex-shrink: 0;
  padding: 1.25rem 1.25rem 0.85rem;
  border-bottom: 1px solid var(--line);
}

.rating-modal-head h3 {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.2rem;
}

.rating-modal-head p {
  margin: 0.3rem 0 0;
  color: var(--ink-faint);
  font-size: 0.85rem;
}

.rating-modal-close {
  width: 2.2rem;
  height: 2.2rem;
  border-radius: 999px;
  border: 1px solid var(--line-strong);
  background: rgba(10, 12, 16, 0.45);
  color: var(--ink);
  font-size: 1.35rem;
  line-height: 1;
  cursor: pointer;
}

.rating-modal-body {
  flex: 1 1 auto;
  min-height: 0;
  overflow: auto;
  padding: 1.15rem 1.25rem 1.5rem;
}

.rating-modal-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(8.75rem, 1fr));
  gap: 0.65rem;
}

.rating-card {
  display: flex;
  flex-direction: column;
  gap: 0.25rem;
  min-width: 0;
  padding: 0.7rem 0.75rem;
  border-radius: 12px;
  background: rgba(242, 239, 232, 0.04);
  border: 1px solid var(--line-strong);
}

.rating-card small {
  display: flex;
  align-items: center;
  gap: 0.35rem;
  min-width: 0;
  color: var(--ink-faint);
  font-size: 0.75rem;
}

.rating-card small span {
  min-width: 0;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.rating-flag {
  width: 1.15rem;
  height: 0.82rem;
  flex: 0 0 auto;
  object-fit: cover;
  border-radius: 2px;
}

.rating-card strong {
  font-size: 0.95rem;
  font-weight: 700;
  letter-spacing: -0.01em;
  line-height: 1.3;
}

.external-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
  gap: 0.75rem;
}

.external-card {
  display: grid;
  grid-template-columns: 28px 1fr;
  gap: 0.7rem;
  align-items: center;
  padding: 0.7rem 0.85rem;
  border-radius: 12px;
  background: rgba(242, 239, 232, 0.04);
  border: 1px solid var(--line-strong);
  text-decoration: none;
  color: inherit;
}

a.external-card:hover {
  border-color: rgba(212, 165, 116, 0.45);
}

.external-logo {
  width: 28px;
  height: 28px;
  display: grid;
  place-items: center;
}

.external-logo img {
  max-width: 22px;
  max-height: 18px;
  object-fit: contain;
}

.external-logo span {
  color: var(--ink);
  font-size: 0.9rem;
  font-weight: 600;
}

.external-meta {
  min-width: 0;
  display: grid;
  gap: 0.12rem;
}

.external-meta small {
  color: var(--ink-faint);
  font-size: 0.75rem;
}

.external-meta strong {
  color: var(--teal);
  font-size: 0.9rem;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.art-grid.tiny {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(96px, 1fr));
  gap: 0.75rem;
  margin: 0.75rem 0;
}

.mate-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(132px, 1fr));
  gap: 1rem 0.8rem;
}

.mate-card {
  display: grid;
  gap: 0.55rem;
  padding: 0;
  border: 0;
  background: transparent;
  color: inherit;
  cursor: pointer;
  text-align: left;
}

.mate-card.current {
  cursor: default;
}

.mate-poster {
  position: relative;
  display: block;
  width: 100%;
  aspect-ratio: 2 / 3;
  border-radius: 10px;
  border: 1px solid var(--line-strong);
  overflow: hidden;
  background: var(--bg-soft);
}

.mate-poster :deep(.poster-media) {
  width: 100%;
  height: 100%;
}

.mate-card.current .mate-poster {
  border-color: rgba(212, 165, 116, 0.7);
}

.mate-badges {
  position: absolute;
  left: 0.4rem;
  bottom: 0.4rem;
  z-index: 2;
  display: flex;
  gap: 0.3rem;
}

.mate-badge {
  padding: 0.12rem 0.4rem;
  border-radius: 999px;
  background: rgba(8, 10, 14, 0.72);
  border: 1px solid var(--line);
  color: var(--ink-muted);
  font-size: 0.68rem;
  font-weight: 600;
}

.mate-badge.current {
  color: var(--copper);
  border-color: rgba(212, 165, 116, 0.45);
}

.mate-meta {
  display: grid;
  gap: 0.15rem;
  min-width: 0;
}

.mate-meta strong,
.mate-meta small {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.mate-meta strong {
  font-size: 0.92rem;
}

.mate-meta small {
  color: var(--ink-faint);
  font-size: 0.78rem;
}

.season-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(132px, 1fr));
  gap: 1.1rem 0.9rem;
}

.season-card {
  display: grid;
  gap: 0.55rem;
  padding: 0;
  border: 0;
  background: transparent;
  color: inherit;
  cursor: pointer;
  text-align: left;
  transition: transform 0.2s ease;
}

.season-card:hover {
  transform: translateY(-3px);
}

.season-card-poster {
  width: 100%;
  aspect-ratio: 2 / 3;
  border-radius: 10px;
  border: 1px solid var(--line-strong);
  background: var(--bg-soft);
  box-shadow: 0 10px 24px rgba(0, 0, 0, 0.22);
  overflow: hidden;
}

.season-card-meta {
  display: grid;
  gap: 0.2rem;
  min-width: 0;
}

.season-card-meta strong {
  font-size: 0.95rem;
  line-height: 1.3;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.season-card-meta span {
  color: var(--ink-faint);
  font-size: 0.8rem;
}

.play-hint {
  margin: 0.55rem 0 0;
  color: var(--ink-muted);
  font-size: 0.82rem;
}

.file-pick {
  position: fixed;
  inset: 0;
  z-index: 80;
  display: grid;
  place-items: end center;
  padding: 1.25rem;
  background: rgba(4, 6, 10, 0.5);
  backdrop-filter: blur(18px);
  -webkit-backdrop-filter: blur(18px);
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
  font-weight: 600;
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

.file-pick-card button:hover {
  background: rgba(255, 255, 255, 0.05);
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
  .rating-modal {
    padding: 0;
    place-items: end stretch;
  }

  .rating-modal-panel {
    width: 100%;
    max-height: min(94dvh, 100%);
    border-radius: 18px 18px 0 0;
  }

  .rating-modal-body {
    padding-bottom: calc(1.25rem + var(--safe-bottom));
  }

  .hero-inner,
  .body {
    width: min(100% - 1.1rem, 1100px);
  }

  .hero-inner {
    padding: calc(0.9rem + var(--safe-top)) 0 1.5rem;
  }

  .body {
    padding-bottom: calc(2.5rem + var(--safe-bottom));
    gap: 1.6rem;
  }

  .facts {
    grid-template-columns: 1fr;
    column-gap: 1rem;
  }

  .fact {
    flex-direction: row;
    align-items: baseline;
    justify-content: space-between;
    gap: 1rem;
  }

  .fact dd,
  .fact dd a {
    width: auto;
    max-width: 100%;
    margin-left: auto;
    overflow: visible;
    white-space: normal;
    text-overflow: unset;
    text-align: right;
    word-break: break-word;
  }

  .mate-grid,
  .season-grid {
    grid-template-columns: repeat(auto-fill, minmax(min(90px, 100%), 1fr));
    gap: 0.85rem 0.6rem;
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
    max-width: calc(100% - 8.6rem);
    margin-bottom: 0;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .hero-body {
    display: flex;
    flex-direction: column;
    align-items: center;
    margin-top: 42vw;
    text-align: center;
  }

  .hero-poster {
    display: none;
  }

  .hero-logo {
    display: block;
  }

  .hero-copy {
    display: flex;
    flex-direction: column;
    align-items: center;
    min-height: 0;
    width: 100%;
  }

  .title-block,
  .hero-meta {
    display: flex;
    flex-direction: column;
    align-items: center;
    width: 100%;
    min-width: 0;
  }

  .hero-copy h1 {
    font-size: clamp(1.7rem, 8vw, 2.15rem);
    overflow-wrap: anywhere;
  }

  .hero-copy h1.is-replaced {
    display: none;
  }

  .title-row {
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 0.55rem;
  }

  .original,
  .tagline,
  .play-hint {
    text-align: center;
  }

  .tagline {
    margin-top: 0.4rem;
    color: var(--copper);
    font-style: italic;
  }

  .chips,
  .play-actions {
    justify-content: center;
  }

  .play-actions {
    width: 100%;
  }

  .icon-actions {
    display: flex;
    align-items: center;
    gap: 0.2rem;
    position: absolute;
    top: calc(0.9rem + var(--safe-top));
    right: 0;
    z-index: 3;
  }

  .icon-actions .play-icon {
    width: 2.2rem;
    height: 2.2rem;
    flex-basis: 2.2rem;
  }

  .chip-menu {
    left: auto;
    right: 0;
  }
}

@media (prefers-reduced-motion: reduce) {
  .detail {
    animation: none;
  }
}
</style>
