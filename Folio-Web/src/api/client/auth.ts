import { apiHeaders, request, type ApiResponse } from '../http'
import { ApiPath } from '../path'
import type { AuthDevice, AuthLoginLogPage, AuthUser, UserImageSizes } from '../types'

export async function getAuthMe(): Promise<AuthUser | null> {
  try {
    const res = await fetch(ApiPath.auth.me, {
      credentials: 'include',
      headers: await apiHeaders(),
    })
    if (res.status === 401) return null
    let body: ApiResponse<AuthUser> | null = null
    try {
      body = (await res.json()) as ApiResponse<AuthUser>
    } catch {
      return null
    }
    if (!res.ok || !body || body.code !== 0 || !body.data) return null
    return body.data
  } catch {
    return null
  }
}

export async function getLoginPosters(): Promise<string[]> {
  try {
    const res = await fetch(ApiPath.auth.posters, {
      credentials: 'include',
      headers: { Accept: 'application/json' },
    })
    let body: ApiResponse<string[]> | null = null
    try {
      body = (await res.json()) as ApiResponse<string[]>
    } catch {
      return []
    }
    if (!res.ok || !body || body.code !== 0 || !Array.isArray(body.data)) return []
    return body.data.filter((url) => typeof url === 'string' && url.length > 0)
  } catch {
    return []
  }
}

export function login(
  username: string,
  password: string,
  device?: { deviceId: string; deviceName: string; platform: string },
) {
  return request<AuthUser>(ApiPath.auth.login, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      username,
      password,
      deviceId: device?.deviceId,
      deviceName: device?.deviceName,
      platform: device?.platform,
    }),
  })
}

export function listMyDevices() {
  return request<AuthDevice[]>(ApiPath.auth.devices)
}

export function revokeMyDevice(id: number) {
  return request<{ ok: boolean; current: boolean }>(ApiPath.auth.device(id), {
    method: 'DELETE',
  })
}

export function listMyLoginLogs(page = 0, size = 20, q?: string, success?: boolean) {
  const query = new URLSearchParams({ page: String(page), size: String(size) })
  if (q?.trim()) query.set('q', q.trim())
  if (success !== undefined) query.set('success', String(success))
  return request<AuthLoginLogPage>(`${ApiPath.auth.loginLogs}?${query}`)
}

export function listAllLoginLogs(page = 0, size = 20, q?: string, success?: boolean) {
  const query = new URLSearchParams({ page: String(page), size: String(size) })
  if (q?.trim()) query.set('q', q.trim())
  if (success !== undefined) query.set('success', String(success))
  return request<AuthLoginLogPage>(`${ApiPath.loginLogs.list}?${query}`)
}

export function logout() {
  return request<{ ok: boolean }>(ApiPath.auth.logout, {
    method: 'POST',
  })
}

export function getUserImageSizes() {
  return request<UserImageSizes>(ApiPath.auth.imageSizes, { cache: 'no-store' })
}

export function updateUserImageSizes(body: UserImageSizes) {
  return request<UserImageSizes>(ApiPath.auth.imageSizes, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function updateUiLocale(uiLocale: string | null) {
  return request<AuthUser>(ApiPath.auth.uiLocale, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ uiLocale }),
  })
}

export function updateAdultContent(adultContent: string) {
  return request<AuthUser>(ApiPath.auth.adultContent, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ adultContent }),
  })
}

export function updateAccount(body: {
  currentPassword: string
  username?: string
  newPassword?: string
}) {
  return request<AuthUser>(ApiPath.auth.account, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}
