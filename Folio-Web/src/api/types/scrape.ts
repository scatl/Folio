export type JobStatus = 'queued' | 'running' | 'succeeded' | 'failed'

export interface ScrapeJobRow {
  id: number
  status: JobStatus | string
  attempts: number
  maxAttempts: number
  nextRunAt: string
  lastError: string | null
  progress: string | null
  createdAt: string
  updatedAt: string
  fileId: number
  fileName: string
  locator: string
  matchStatus: string
  parsedTitle: string | null
  parsedYear: number | null
  parsedSeason: number | null
  parsedEpisode: number | null
  confidence: number | null
  message: string | null
  workId: number | null
  mediaLibraryId: number | null
  mediaLibraryName: string | null
  seriesFolder?: string | null
}

export interface ScrapeJobStats {
  active: number
}
