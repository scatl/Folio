export interface CollectionCard {
  id: string
  name: string
  posterUrl: string | null
  count: number
}

export interface CollectionPart {
  tmdbId: string
  title: string
  originalTitle: string | null
  overview: string | null
  year: number | null
  releaseDate: string | null
  posterUrl: string | null
  backdropUrl: string | null
  workId: number | null
  hasLocalMedia: boolean
  rating: number | null
  voteCount: number | null
  genres: string[]
  originalLanguage: string | null
  adult?: boolean | null
}

export interface CollectionDetail {
  id: string
  name: string
  overview: string | null
  posterUrl: string | null
  backdropUrl: string | null
  parts: CollectionPart[]
  localCount: number
}
