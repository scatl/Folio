import { request } from '../http'
import { ApiPath } from '../path'
import type {
  BrowseResult,
  CollectionCard,
  CreateMediaLibraryBody,
  MediaLibrary,
  UpdateMediaLibraryBody,
  WorkCard,
} from '../types'

export function listLibraries() {
  return request<MediaLibrary[]>(ApiPath.libraries.list)
}

export function reorderLibraries(ids: number[]) {
  return request<{ status: string }>(ApiPath.libraries.order, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ids }),
  })
}

export function deleteLibrary(id: number) {
  return request<{ id: number; status: string }>(ApiPath.libraries.one(id), {
    method: 'DELETE',
  })
}

export function scanLibrary(id: number) {
  return request<{ id: number; status: string }>(ApiPath.libraries.scan(id), {
    method: 'POST',
  })
}

export function createLibrary(body: CreateMediaLibraryBody) {
  return request<MediaLibrary>(ApiPath.libraries.list, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function updateLibrary(id: number, body: UpdateMediaLibraryBody) {
  return request<MediaLibrary>(ApiPath.libraries.one(id), {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function browseDirectories(path?: string) {
  const query = new URLSearchParams()
  if (path) query.set('path', path)
  const qs = query.toString()
  return request<BrowseResult>(`${ApiPath.libraries.browse}${qs ? `?${qs}` : ''}`)
}

export function listLibraryCollections(libraryId: number) {
  return request<CollectionCard[]>(ApiPath.libraries.collections(libraryId))
}

export function listCollectionWorks(libraryId: number, collectionId: string) {
  const query = new URLSearchParams({ collectionId })
  return request<WorkCard[]>(`${ApiPath.libraries.collectionWorks(libraryId)}?${query}`)
}
