import { request } from '../http'
import { ApiPath } from '../path'
import type { PlaylistDetail, PlaylistQueueEntry, PlaylistSummary } from '../types'

export function listPlaylists(workId?: number) {
  const query = workId != null ? `?workId=${workId}&limit=100` : ''
  return request<PlaylistSummary[]>(`${ApiPath.playlists.list}${query}`)
}

export function createPlaylist(name: string, workId?: number) {
  return request<PlaylistSummary>(ApiPath.playlists.list, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ name, workId: workId ?? null }),
  })
}

export function getPlaylist(id: number) {
  return request<PlaylistDetail>(ApiPath.playlists.one(id))
}

export function renamePlaylist(id: number, name: string) {
  return request<PlaylistDetail>(ApiPath.playlists.one(id), {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ name }),
  })
}

export function deletePlaylist(id: number) {
  return request<{ id: number }>(ApiPath.playlists.one(id), { method: 'DELETE' })
}

export function getPlaylistQueue(id: number) {
  return request<PlaylistQueueEntry[]>(ApiPath.playlists.queue(id))
}

export function addPlaylistItem(id: number, workId: number) {
  return request<PlaylistSummary>(ApiPath.playlists.items(id), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ workId }),
  })
}

export function removePlaylistItem(id: number, workId: number) {
  return request<PlaylistDetail>(ApiPath.playlists.item(id, workId), { method: 'DELETE' })
}

export function reorderPlaylistItems(id: number, workIds: number[]) {
  return request<PlaylistDetail>(ApiPath.playlists.order(id), {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ workIds }),
  })
}
