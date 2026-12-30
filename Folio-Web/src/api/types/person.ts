export interface PersonWorkCredit {
  mediaType: string
  tmdbId: string
  title: string
  originalTitle: string | null
  year: number | null
  releaseDate: string | null
  posterUrl: string | null
  character: string | null
  job: string | null
  department: string | null
  workId: number | null
  hasLocalMedia: boolean
  adult?: boolean | null
}

export interface PersonDetail {
  provider: string
  externalId: string
  name: string
  biography: string | null
  birthday: string | null
  deathday: string | null
  placeOfBirth: string | null
  profileUrl: string | null
  knownForDepartment: string | null
  alsoKnownAs: string[]
  credits: PersonWorkCredit[]
  localCount: number
  detailFetchedAt: string | null
}
