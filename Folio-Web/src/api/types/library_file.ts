import type { TranslationView } from './work_meta'

export interface WorkSummary {
  id: number
  kind: string
  originalTitle: string
  year: number | null
  sourceProvider: string
  translations: TranslationView[]
}

export interface FileView {
  id: number
  fileName: string
  locator: string
  status: string
  parsedTitle: string | null
  parsedYear: number | null
  parsedSeason: number | null
  parsedEpisode: number | null
  parsedImdbId: string | null
  confidence: number | null
  message: string | null
  workId: number | null
  episodeId: number | null
  work: WorkSummary | null
}

export interface MediaSegment {
  kind: string
  startMs: number
  endMs: number | null
}

export interface MediaSegments {
  segments: MediaSegment[]
}

export interface AudioTrackView {
  codec: string | null
  channels: number | null
  language: string | null
  bitrate: number | null
  sampleRate?: number | null
  channelLayout?: string | null
  profile?: string | null
}

export interface SubtitleTrackView {
  codec: string | null
  language: string | null
}

export interface EmbeddedSubtitle {
  index: number
  codec: string | null
  language: string | null
  title: string | null
}

export interface ExternalSubtitleList {
  folder: string[]
  downloaded: string[]
}

export interface ReviewFileRow {
  id: number
  fileName: string
  locator: string
  status: string
  parsedTitle: string | null
  parsedYear: number | null
  parsedSeason: number | null
  parsedEpisode: number | null
  confidence: number | null
  message: string | null
  fileSize?: number | null
  sourceModifiedAt?: string | null
  container?: string | null
  durationMs?: number | null
  videoCodec?: string | null
  videoWidth?: number | null
  videoHeight?: number | null
  videoFrameRate?: number | null
  videoBitrate?: number | null
  videoBitDepth?: number | null
  videoDynamicRange?: string | null
  videoProfile?: string | null
  videoPixelFormat?: string | null
  audioTracks?: AudioTrackView[]
  subtitleTracks?: SubtitleTrackView[]
}

export interface MatchCandidate {
  provider: string
  kind: string
  externalId: string
  title: string | null
  originalTitle: string | null
  year: number | null
  overview: string | null
  posterUrl: string | null
  score: number
}

export interface ManualMatchResult {
  fileId: number
  workId: number | null
  status: string
}
