import { folioDeviceHeaders } from '../auth/deviceIdentity'
import { getAcceptLanguage } from '../i18n/acceptLanguage'

interface ApiResponse<T> {
  code: number
  data: T | null
  msg: string
}

let unauthorizedHandler: (() => void) | null = null

export function setUnauthorizedHandler(handler: (() => void) | null) {
  unauthorizedHandler = handler
}

export function notifyUnauthorized() {
  unauthorizedHandler?.()
}

export async function apiHeaders(
  initHeaders?: HeadersInit,
  options?: { skipDevice?: boolean },
): Promise<Record<string, string>> {
  const deviceHeaders = options?.skipDevice ? {} : await folioDeviceHeaders()
  return {
    Accept: 'application/json',
    'Accept-Language': getAcceptLanguage(),
    ...deviceHeaders,
    ...(initHeaders as Record<string, string> | undefined),
  }
}

export async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const { headers: initHeaders, ...rest } = init ?? {}
  const res = await fetch(path, {
    credentials: 'include',
    ...rest,
    headers: await apiHeaders(initHeaders, { skipDevice: path.startsWith('/api/auth/login') }),
  })

  let body: ApiResponse<T> | null = null
  try {
    body = (await res.json()) as ApiResponse<T>
  } catch {
    // fall through
  }

  if (res.status === 401 && !path.startsWith('/api/auth/')) {
    notifyUnauthorized()
  }

  if (!res.ok) {
    throw new Error(body?.msg || `Request failed (${res.status})`)
  }
  if (!body || typeof body.code !== 'number') {
    throw new Error('error.invalidResponse')
  }
  if (body.code !== 0) {
    throw new Error(body.msg || `Request failed (${body.code})`)
  }
  if (body.data == null) {
    throw new Error(body.msg || 'error.emptyResponse')
  }
  return body.data
}

export async function requestNullable<T>(path: string, init?: RequestInit): Promise<T | null> {
  const { headers: initHeaders, ...rest } = init ?? {}
  const res = await fetch(path, {
    credentials: 'include',
    ...rest,
    headers: await apiHeaders(initHeaders),
  })

  let body: ApiResponse<T> | null = null
  try {
    body = (await res.json()) as ApiResponse<T>
  } catch {
    // fall through
  }

  if (res.status === 401 && !path.startsWith('/api/auth/')) {
    notifyUnauthorized()
  }

  if (!res.ok) {
    throw new Error(body?.msg || `Request failed (${res.status})`)
  }
  if (!body || typeof body.code !== 'number') {
    throw new Error('Invalid response format')
  }
  if (body.code !== 0) {
    throw new Error(body.msg || `Request failed (${body.code})`)
  }
  return body.data
}

export type { ApiResponse }
