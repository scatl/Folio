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
