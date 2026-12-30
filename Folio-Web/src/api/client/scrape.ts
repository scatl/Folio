import { request } from '../http'
import { ApiPath } from '../path'
import type { PageResult, ScrapeJobRow, ScrapeJobStats } from '../types'

export function listScrapeJobs(params: { status?: string; page?: number; size?: number } = {}) {
  const query = new URLSearchParams()
  if (params.status) query.set('status', params.status)
  query.set('page', String(params.page ?? 0))
  query.set('size', String(params.size ?? 50))
  return request<PageResult<ScrapeJobRow>>(`${ApiPath.scrapeJobs.list}?${query}`)
}

export function getScrapeJobStats() {
  return request<ScrapeJobStats>(ApiPath.scrapeJobs.stats)
}

export function deleteScrapeJob(id: number) {
  return request<{ id: number }>(ApiPath.scrapeJobs.job(id), {
    method: 'DELETE',
  })
}

export function retryScrapeJob(id: number) {
  return request<ScrapeJobRow>(ApiPath.scrapeJobs.retry(id), {
    method: 'POST',
  })
}
