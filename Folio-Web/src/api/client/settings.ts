import { request } from '../http'
import { ApiPath } from '../path'
import type { AppSettings, AppSettingsUpdate, TmdbImageSizes } from '../types'

export function getSettings() {
  return request<AppSettings>(ApiPath.settings.root)
}

export function getTmdbImageSizes() {
  return request<TmdbImageSizes>(ApiPath.settings.tmdbImageSizes)
}

export function completeSetup(body: {
  tmdbApiKey: string
  tmdbLanguage: string
  omdbApiKey?: string | null
  tvdbApiKey?: string | null
  tvdbPin?: string | null
}) {
  return request<AppSettings>(ApiPath.settings.setup, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function updateSettings(body: AppSettingsUpdate) {
  return request<AppSettings>(ApiPath.settings.root, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}
