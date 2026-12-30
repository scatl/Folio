import type { ReviewFileRow } from './library_file'
import type {
  ArtworkView,
  CompanyView,
  ContentRatingView,
  CountryView,
  CreditView,
  ExternalIdView,
  LanguageView,
  NameView,
  PersonView,
  RatingView,
  TranslationView,
  VideoView,
} from './work_meta'
import type { WorkKind } from './work_card'

export interface EpisodeView {
  id: number
  episodeNumber: number
  absoluteNumber: number | null
  title: string | null
  overview: string | null
  airDate: string | null
  runtimeMinutes: number | null
  voteAverage: number | null
  voteCount: number | null
  artworks: ArtworkView[]
  files: ReviewFileRow[]
  stillUrl?: string | null
}

export interface SeasonView {
  id: number
  seasonNumber: number
  name: string | null
  episodeCount: number | null
  localEpisodeCount: number
  airDate: string | null
  overview: string | null
  artworks: ArtworkView[]
  episodes: EpisodeView[]
  posterUrl?: string | null
}

export interface SeasonDetailView {
  workId: number
  workKind: string
  workTitle: string
  originalTitle: string
  season: SeasonView
  seriesTmdbId?: string | null
  credits?: CreditView[]
  externalIds?: ExternalIdView[]
  videos?: VideoView[]
}

export interface EpisodeDetailView {
  workId: number
  workKind: string
  workTitle: string
  originalTitle: string
  seasonNumber: number
  seasonName: string | null
  episode: EpisodeView
  productionCode?: string | null
  credits?: CreditView[]
  externalIds?: ExternalIdView[]
  videos?: VideoView[]
}
export interface WorkView {
  id: number
  kind: WorkKind | string
  originalTitle: string
  originalLanguage: string | null
  year: number | null
  premiereDate: string | null
  runtimeMinutes: number | null
  status: string | null
  homepage: string | null
  popularity: number | null
  budget: number | null
  revenue: number | null
  adult: boolean | null
  showType: string | null
  inProduction: boolean | null
  lastAirDate: string | null
  numberOfSeasons: number | null
  numberOfEpisodes: number | null
  collectionExternalId: string | null
  collectionName: string | null
  awards: string | null
  sourceProvider: string
  translations: TranslationView[]
  externalIds: ExternalIdView[]
  ratings: RatingView[]
  artworks: ArtworkView[]
  posterUrl?: string | null
  backdropUrl?: string | null
  credits: CreditView[]
  people: PersonView[]
  genres: NameView[]
  companies: CompanyView[]
  countries: CountryView[]
  spokenLanguages: LanguageView[]
  keywords: NameView[]
  videos: VideoView[]
  seasons: SeasonView[]
  libraryFiles: ReviewFileRow[]
  contentRatings?: ContentRatingView[]
}
