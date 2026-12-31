export interface AppSettings {
  tmdbApiKeyConfigured: boolean
  tmdbBaseUrl: string
  tmdbLanguage: string | null
  tmdbLanguageEditable: boolean
  tmdbRequestsPerSecond: number
  omdbApiKeyConfigured: boolean
  omdbBaseUrl: string
  omdbRequestsPerSecond: number
  tvdbEnabled: boolean
  tvdbApiKeyConfigured: boolean
  tvdbPinConfigured: boolean
  tvdbBaseUrl: string
  tvdbRequestsPerSecond: number
  opensubtitlesApiKeyConfigured: boolean
  httpTimeoutSeconds: number
  matchAutoThreshold: number
  workerDelayMs: number
  workerMaxAttempts: number
  workerConcurrency: number
  scanIntervalMinutes: number
  watchEnabled: boolean
  playbackIgnoreBelowSeconds: number
  playbackCompleteRemainingSeconds: number
  transcodeHw: string
  transcodeMaxVideo: number
  transcodeVideoEnabled: boolean
  remoteQuality: string
}

export interface TmdbImageSizes {
  source: 'tmdb' | 'fallback' | string
  poster: string[]
  backdrop: string[]
  still: string[]
  profile: string[]
  logo: string[]
}

export interface AppSettingsUpdate {
  tmdbApiKey?: string | null
  tmdbLanguage?: string | null
  tmdbBaseUrl: string
  tmdbRequestsPerSecond: number
  omdbApiKey?: string | null
  omdbBaseUrl: string
  omdbRequestsPerSecond: number
  tvdbEnabled: boolean
  tvdbApiKey?: string | null
  tvdbPin?: string | null
  opensubtitlesApiKey?: string | null
  tvdbBaseUrl: string
  tvdbRequestsPerSecond: number
  httpTimeoutSeconds: number
  matchAutoThreshold: number
  workerDelayMs: number
  workerMaxAttempts: number
  workerConcurrency: number
  scanIntervalMinutes: number
  watchEnabled: boolean
  playbackIgnoreBelowSeconds: number
  playbackCompleteRemainingSeconds: number
  transcodeHw: string
  transcodeMaxVideo: number
  transcodeVideoEnabled: boolean
  remoteQuality: string
}
