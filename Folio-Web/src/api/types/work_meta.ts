export interface TranslationView {
  locale: string
  title: string
  overview: string | null
  tagline: string | null
}

export interface ArtworkView {
  provider: string
  kind: string
  locale: string | null
  remoteUrl: string
}

export interface CreditView {
  provider: string
  externalId: string
  name: string
  profileUrl: string | null
  department: string | null
  job: string | null
  character: string | null
  order: number
  episodeCount?: number | null
}

export interface PersonView {
  provider: string
  externalId: string
  name: string
  profileUrl: string | null
  images: ArtworkView[]
}

export interface RatingView {
  provider: string
  value: number
  votes: number | null
  scale: number
  logoUrl: string | null
}

export interface ExternalIdView {
  provider: string
  externalId: string
  logoUrl: string | null
}

export interface NameView {
  externalId: string
  name: string
}

export interface CompanyView {
  externalId: string
  name: string
  originCountry: string | null
  logoUrl: string | null
  role: string
}

export interface CountryView {
  code: string
  name: string | null
  kind: string
}

export interface LanguageView {
  code: string
  name: string | null
}

export interface VideoView {
  externalId: string
  site: string | null
  type: string | null
  name: string | null
  key: string | null
  language: string | null
  official: boolean | null
}

export interface ContentRatingView {
  countryCode: string
  rating: string
}
