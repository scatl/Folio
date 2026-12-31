export interface ContinueWatchItem {
  workId: number
  workTitle: string
  kind: string
  posterUrl: string | null
  libraryFileId: number
  fileName?: string | null
  positionMs: number
  durationMs: number | null
  completed: boolean
  resumePositionMs: number | null
  progressRatio: number
  seasonNumber: number | null
  episodeNumber: number | null
  episodeTitle: string | null
  subtitle: string
  adult?: boolean | null
}

export interface NowPlayingItem {
  id: string
  username: string
  fileId: number
  workId: number | null
  title: string
  subtitle: string
  posterUrl: string | null
  adult?: boolean | null
  delivery: string
  action: string
  quality: string
  bitrateBps: number | null
  positionMs: number
  durationMs: number | null
  paused: boolean
  startedAt: string
  deviceName?: string | null
}

export interface PlaybackHeartbeat {
  active: boolean
  reason?: string | null
}

export interface PlaybackProgress {
  libraryFileId: number
  workId: number | null
  episodeId: number | null
  fileName?: string | null
  positionMs: number
  durationMs: number | null
  completed: boolean
  resumePositionMs: number | null
  updatedAt: string
  seasonNumber?: number | null
  episodeNumber?: number | null
  episodeTitle?: string | null
}
