import { reactive, ref } from 'vue'

export type ImageSourceMode = 'official' | 'custom'
export type ImageSizeKind = 'poster' | 'backdrop' | 'still' | 'profile' | 'logo'

const MODE_KEY = 'folio.imageSource'
const CUSTOM_KEY = 'folio.imageCustomBase'
const SIZE_KEY = 'folio.imageSizes'

/** 官方直连用复数域名；国内对 image.tmdb.org 常不通。 */
export const OFFICIAL_IMAGE_BASE = 'https://images.tmdb.org/t/p/original'
export const DEFAULT_CUSTOM_IMAGE_BASE = OFFICIAL_IMAGE_BASE

export const DEFAULT_IMAGE_SIZES: Record<ImageSizeKind, string> = {
  poster: 'w500',
  backdrop: 'w780',
  still: 'w300',
  profile: 'w185',
  logo: 'original',
}

/** Bump when preference changes so Vue bindings recompute. */
export const imageSourceVersion = ref(0)

export const localImageSizes = reactive<Record<ImageSizeKind, string>>({ ...DEFAULT_IMAGE_SIZES })

function readMode(): ImageSourceMode {
  const value = localStorage.getItem(MODE_KEY)
  if (value === 'custom' || value === 'official') return value
  // 旧版曾有 wsrv，统一回落到官方
  return 'official'
}

function loadSizesFromStorage() {
  try {
    const raw = localStorage.getItem(SIZE_KEY)
    if (!raw) return
    const parsed = JSON.parse(raw) as Partial<Record<ImageSizeKind, string>>
    for (const kind of Object.keys(DEFAULT_IMAGE_SIZES) as ImageSizeKind[]) {
      const next = parsed[kind]?.trim()
      if (next) localImageSizes[kind] = next
    }
  } catch {
    // ignore corrupt local data
  }
}

loadSizesFromStorage()

export function getImageSourceMode(): ImageSourceMode {
  return readMode()
}

export function getImageCustomBase(): string {
  const value = localStorage.getItem(CUSTOM_KEY)?.trim()
  return value || DEFAULT_CUSTOM_IMAGE_BASE
}

export function getImageSize(kind: ImageSizeKind): string {
  return localImageSizes[kind] || DEFAULT_IMAGE_SIZES[kind]
}

export function setImageSourcePreference(mode: ImageSourceMode, customBase?: string) {
  localStorage.setItem(MODE_KEY, mode)
  if (customBase != null) {
    localStorage.setItem(CUSTOM_KEY, customBase.trim())
  }
  imageSourceVersion.value += 1
}

export function setImageSizePreference(kind: ImageSizeKind, size: string) {
  const next = size.trim()
  if (!next) return
  localImageSizes[kind] = next
  localStorage.setItem(SIZE_KEY, JSON.stringify({ ...localImageSizes }))
  imageSourceVersion.value += 1
}

export function sizeKindFromArtwork(kind: string | null | undefined): ImageSizeKind {
  switch ((kind || '').toLowerCase()) {
    case 'backdrop':
    case 'collection_backdrop':
      return 'backdrop'
    case 'still':
      return 'still'
    case 'logo':
      return 'logo'
    case 'profile':
      return 'profile'
    default:
      return 'poster'
  }
}

function parseTmdb(url: string): { size: string; file: string } | null {
  const marker = '/t/p/'
  const idx = url.indexOf(marker)
  if (idx < 0) return null
  const after = url
    .slice(idx + marker.length)
    .split('?')[0]
    .split('&')[0]
  const slash = after.indexOf('/')
  if (slash < 0) return null
  const size = after.slice(0, slash)
  const file = after.slice(slash + 1)
  if (!size || !file || file.includes('/')) return null
  return { size, file }
}

function baseWithSize(base: string, size: string): string {
  let next = base.trim().replace(/\/$/, '')
  const marker = '/t/p/'
  const idx = next.lastIndexOf(marker)
  if (idx < 0) return next
  return next.slice(0, idx + marker.length) + size
}

/**
 * Rewrite API TMDB CDN URLs for display (client-side direct).
 * `kind` 决定套用哪档本地尺寸；缺省按海报。
 */
export function displayImageUrl(
  url: string | null | undefined,
  kind: ImageSizeKind = 'poster',
): string | null | undefined {
  void imageSourceVersion.value
  if (url == null) return url
  const trimmed = url.trim()
  if (!trimmed) return url
  const parsed = parseTmdb(trimmed)
  if (!parsed) return trimmed

  const size = getImageSize(kind)
  const mode = readMode()
  if (mode === 'custom') {
    return `${baseWithSize(getImageCustomBase(), size)}/${parsed.file}`
  }
  return `${baseWithSize(OFFICIAL_IMAGE_BASE, size)}/${parsed.file}`
}
