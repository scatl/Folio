export type WorkKind = 'movie' | 'series'

export interface WorkCard {
  id: number
  kind: WorkKind | string
  originalTitle: string
  title: string
  year: number | null
  posterUrl: string | null
  backdropUrl: string | null
  rating: number | null
  voteCount: number | null
  genres: string[]
  popularity: number | null
  overview: string | null
  watchState?: 'unwatched' | 'watching' | 'watched' | string | null
  adult?: boolean | null
}

export interface FacetOption {
  id: string
  label: string
  count: number
}

export interface WorkFacets {
  genres: FacetOption[]
  countries: FacetOption[]
  languages: FacetOption[]
  keywords: FacetOption[]
  companies: FacetOption[]
  collections: FacetOption[]
  videoCodecs: string[]
  dynamicRanges: string[]
  audioCodecs: string[]
  yearMin: number | null
  yearMax: number | null
  people: FacetOption[]
}

export interface WorkWatch {
  workId: number
  watchState: string
}

export interface PageResult<T> {
  items: T[]
  page: number
  size: number
  total: number
  totalPages: number
}
