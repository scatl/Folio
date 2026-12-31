import { request } from '../http'
import { ApiPath } from '../path'
import type { OpenSubtitlesSession } from '../types'

export function getOpenSubtitlesSession() {
  return request<OpenSubtitlesSession>(ApiPath.opensubtitles.session)
}

export function loginOpenSubtitles(username: string, password: string) {
  return request<OpenSubtitlesSession>(ApiPath.opensubtitles.login, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ username, password }),
  })
}

export function logoutOpenSubtitles() {
  return request<OpenSubtitlesSession>(ApiPath.opensubtitles.session, {
    method: 'DELETE',
  })
}
