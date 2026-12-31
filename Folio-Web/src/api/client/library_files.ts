import { notifyUnauthorized, request } from '../http'
import { ApiPath } from '../path'
import type {
  EmbeddedSubtitle,
  FileView,
  ExternalSubtitleList,
  ManualMatchResult,
  MatchCandidate,
  MediaSegments,
  OpenSubtitlesDownload,
  OpenSubtitlesSearch,
  PageResult,
  ReviewFileRow,
} from '../types'

export function getFile(id: number) {
  return request<FileView>(ApiPath.libraryFiles.one(id))
}

export function getMediaSegments(fileId: number) {
  return request<MediaSegments>(ApiPath.libraryFiles.segments(fileId))
}

export function listSubtitles(fileId: number) {
  return request<ExternalSubtitleList>(ApiPath.libraryFiles.subtitles(fileId))
}

export function searchSubtitles(fileId: number, language: string) {
  const query = new URLSearchParams({ language })
  return request<OpenSubtitlesSearch>(`${ApiPath.libraryFiles.subtitleSearch(fileId)}?${query}`)
}

export function downloadSubtitle(fileId: number, osFileId: number, language?: string | null) {
  return request<OpenSubtitlesDownload>(ApiPath.libraryFiles.subtitleDownload(fileId), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ fileId: osFileId, language: language || undefined }),
  })
}

export function listEmbeddedSubtitles(fileId: number) {
  return request<EmbeddedSubtitle[]>(ApiPath.libraryFiles.embeddedSubtitles(fileId))
}

export async function fetchEmbeddedSubtitle(fileId: number, index: number): Promise<string> {
  const res = await fetch(`${ApiPath.libraryFiles.embeddedSubtitleContent(fileId)}?index=${index}`, {
    credentials: 'include',
  })
  if (res.status === 401) notifyUnauthorized()
  if (!res.ok) {
    let message = 'error.embeddedSubtitleFailed'
    try {
      const body = (await res.json()) as { msg?: string }
      if (body.msg) message = body.msg
    } catch {
      // Non-JSON error body is fine.
    }
    throw new Error(message)
  }
  return res.text()
}

export async function fetchSubtitleBytes(fileId: number, name: string): Promise<Uint8Array> {
  const query = new URLSearchParams({ name })
  const res = await fetch(`${ApiPath.libraryFiles.subtitleContent(fileId)}?${query}`, {
    credentials: 'include',
  })
  if (res.status === 401) notifyUnauthorized()
  if (!res.ok) throw new Error('error.subtitleLoadFailed')
  return new Uint8Array(await res.arrayBuffer())
}

export function listReviewFiles(params: { page?: number; size?: number } = {}) {
  const query = new URLSearchParams()
  query.set('status', 'needs_review')
  query.set('page', String(params.page ?? 0))
  query.set('size', String(params.size ?? 50))
  return request<PageResult<ReviewFileRow>>(`${ApiPath.libraryFiles.list}?${query}`)
}

export function searchMatchCandidates(
  fileId: number,
  params: { q?: string; kind?: string; year?: number } = {},
) {
  const query = new URLSearchParams()
  if (params.q) query.set('q', params.q)
  if (params.kind) query.set('kind', params.kind)
  if (params.year != null) query.set('year', String(params.year))
  const qs = query.toString()
  return request<MatchCandidate[]>(
    `${ApiPath.libraryFiles.candidates(fileId)}${qs ? `?${qs}` : ''}`,
  )
}

export function refreshFileMedia(fileId: number) {
  return request<ReviewFileRow>(ApiPath.libraryFiles.probe(fileId), {
    method: 'POST',
  })
}

export function confirmManualMatch(
  fileId: number,
  body: {
    kind: string
    tmdbId: number
    year?: number
    season?: number
    episode?: number
    scope?: 'file' | 'work'
    fileIds?: number[]
  },
) {
  return request<ManualMatchResult>(ApiPath.libraryFiles.match(fileId), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}
