import { request } from '../http'
import { ApiPath } from '../path'
import type { WatchlistFlag, WatchlistItem } from '../types'

export function getWatchlist() {
  return request<WatchlistItem[]>(ApiPath.watchlist.list)
}

export function getWorkWanted(workId: number) {
  return request<WatchlistFlag>(ApiPath.watchlist.work(workId))
}

export function putWorkWanted(workId: number, wanted: boolean) {
  return request<WatchlistFlag>(ApiPath.watchlist.work(workId), {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ wanted }),
  })
}
