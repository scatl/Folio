export interface WatchlistFlag {
  workId: number
  wanted: boolean
}

export interface WatchlistItem {
  workId: number
  workTitle: string
  kind: string
  year: number | null
  posterUrl: string | null
  subtitle: string
  adult?: boolean | null
}
