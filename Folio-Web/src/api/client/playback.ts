import { request, requestNullable } from '../http'
import { ApiPath } from '../path'
import type { NowPlayingItem, PlaybackHeartbeat, PlaybackProgress, WorkWatch } from '../types'

export interface PlaybackOpen {
  sessionId: string | null
  delivery: 'direct' | 'hls' | string
  action: string
  url: string
  startMs: number
  appliedQuality: string
}

export interface PlaybackClientCaps {
  directContainers: string[]
  videoCodecs: string[]
  audioCodecs: string[]
  maxAudioChannels: number
  hdr: boolean
}

export function openPlaybackSession(
  fileId: number,
  body: PlaybackClientCaps & {
    quality?: string
    bandwidthBps?: number | null
    network?: string
    audioIndex?: number
    startMs?: number
  },
) {
  return request<PlaybackOpen>(ApiPath.playback.sessions(fileId), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function seekPlaybackSession(id: string, positionMs: number) {
  return request<PlaybackOpen>(ApiPath.playback.sessionSeek(id), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ positionMs }),
  })
}

export function closePlaybackSession(id: string) {
  return request<{ closed: boolean }>(ApiPath.playback.session(id), { method: 'DELETE' })
}

export function heartbeatPlaybackSession(id: string, body: { positionMs?: number; paused?: boolean }) {
  return request<PlaybackHeartbeat>(ApiPath.playback.sessionHeartbeat(id), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function listNowPlaying() {
  return request<NowPlayingItem[]>(ApiPath.playback.now)
}

export function stopNowPlaying(id: string) {
  return request<{ stopped: boolean }>(ApiPath.playback.nowOne(id), { method: 'DELETE' })
}

export function getFilePlayback(libraryFileId: number) {
  return requestNullable<PlaybackProgress>(
    `${ApiPath.playback.progress}?libraryFileId=${libraryFileId}`,
  )
}

export function getWorkPlayback(workId: number) {
  return requestNullable<PlaybackProgress>(ApiPath.playback.workProgress(workId))
}

export function getWorkWatch(workId: number) {
  return request<WorkWatch>(ApiPath.playback.workWatch(workId))
}

export function putWorkWatch(workId: number, watched: boolean) {
  return request<WorkWatch>(ApiPath.playback.workWatch(workId), {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ watched }),
  })
}

export function putPlaybackProgress(body: {
  libraryFileId: number
  positionMs: number
  durationMs?: number
}) {
  return request<PlaybackProgress>(ApiPath.playback.progress, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}
