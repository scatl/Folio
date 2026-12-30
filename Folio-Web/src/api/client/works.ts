import { request } from '../http'
import { ApiPath } from '../path'
import type {
  PageResult,
  SeasonDetailView,
  WorkCard,
  WorkFacets,
  WorkView,
  EpisodeDetailView,
} from '../types'

export interface ListWorksParams {
  kind?: string
  libraryId?: number
  q?: string
  page?: number
  size?: number
  sort?: string
  watch?: string
  genreId?: string
  yearFrom?: number
  yearTo?: number
  ratingProvider?: string
  ratingMin?: number
  country?: string
  language?: string
  runtime?: string
  keywordId?: string
  personId?: number
  companyId?: string
  collectionId?: string
  inCollection?: boolean
  showStatus?: string
  resolution?: string
  dynamicRange?: string
  videoCodec?: string
  audioCodec?: string
  subtitle?: string
  personQ?: string
}

function worksQuery(params: ListWorksParams) {
  const query = new URLSearchParams()
  for (const [key, value] of Object.entries(params)) {
    if (value == null || value === '' || value === false) continue
    query.set(key, String(value))
  }
  return query
}

export function listWorks(params: ListWorksParams = {}) {
  const query = worksQuery({ page: 0, size: 48, ...params })
  return request<PageResult<WorkCard>>(`${ApiPath.works.list}?${query}`)
}

export function listWorkFacets(params: { libraryId?: number; personQ?: string } = {}) {
  return request<WorkFacets>(`${ApiPath.works.facets}?${worksQuery(params)}`)
}

export function getWork(id: number) {
  return request<WorkView>(ApiPath.works.one(id))
}

export function getWorkByExternal(params: { provider: string; externalId: string; kind: string }) {
  const query = new URLSearchParams({
    provider: params.provider,
    externalId: params.externalId,
    kind: params.kind,
  })
  return request<WorkView>(`${ApiPath.works.detail}?${query}`)
}

export function refreshWork(id: number) {
  return request<WorkView>(ApiPath.works.refresh(id), { method: 'POST' })
}

export function getWorkCard(id: number) {
  return request<WorkCard>(ApiPath.works.card(id))
}

export function listCollectionSiblings(workId: number) {
  return request<WorkCard[]>(ApiPath.works.collection(workId))
}

export function getSeason(workId: number, seasonNumber: number) {
  return request<SeasonDetailView>(ApiPath.works.season(workId, seasonNumber))
}

export function getEpisode(workId: number, seasonNumber: number, episodeNumber: number) {
  return request<EpisodeDetailView>(ApiPath.works.episode(workId, seasonNumber, episodeNumber))
}
