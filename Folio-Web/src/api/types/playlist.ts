export interface PlaylistSummary {
  id: number
  name: string
  itemCount: number
  posterUrl: string | null
  contains: boolean
}

export interface PlaylistItem {
  workId: number
  workTitle: string
  kind: string
  year: number | null
  posterUrl: string | null
  subtitle: string
  playFileId: number | null
  playFileName: string | null
  seasonNumber: number | null
  episodeNumber: number | null
  episodeTitle: string | null
}

export interface PlaylistDetail {
  id: number
  name: string
  items: PlaylistItem[]
}

export interface PlaylistQueueEntry {
  workId: number
  workTitle: string
  kind: string
  posterUrl: string | null
  fileId: number
  fileName: string
  seasonNumber: number | null
  episodeNumber: number | null
  episodeTitle: string | null
  label: string
}
