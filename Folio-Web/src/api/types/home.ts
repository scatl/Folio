import type { ContinueWatchItem } from './playback'
import type { MediaLibrary } from './library'
import type { PlaylistSummary } from './playlist'
import type { PageResult, WorkCard } from './work_card'
import type { WatchlistItem } from './watchlist'

export interface HomeSetupView {
  tmdbConfigured: boolean
}

export interface HomeView {
  libraries: MediaLibrary[] | null
  recent: PageResult<WorkCard> | null
  continueWatching?: ContinueWatchItem[] | null
  watchlist?: WatchlistItem[] | null
  playlists?: PlaylistSummary[] | null
  setup: HomeSetupView | null
}
