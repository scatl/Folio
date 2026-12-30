import { apiHeaders, notifyUnauthorized, request } from '../http'
import { ApiPath } from '../path'
import type { ServerLogContent, ServerLogList } from '../types'

export function listServerLogs() {
  return request<ServerLogList>(ApiPath.logs.list)
}

export function getServerLog(name: string) {
  const query = new URLSearchParams({ name })
  return request<ServerLogContent>(`${ApiPath.logs.content}?${query}`)
}

/** 原始日志文件下载（触发浏览器保存）。 */
export async function downloadServerLog(name: string) {
  const query = new URLSearchParams({ name })
  const res = await fetch(`${ApiPath.logs.download}?${query}`, {
    credentials: 'include',
    headers: await apiHeaders(),
  })
  if (res.status === 401) notifyUnauthorized()
  if (!res.ok) {
    let message = 'logs.downloadFailed'
    try {
      const body = (await res.json()) as { msg?: string }
      if (body.msg) message = body.msg
    } catch {
      // Non-JSON error body is fine.
    }
    throw new Error(message)
  }
  const blob = await res.blob()
  const header = res.headers.get('Content-Disposition') || ''
  const matched = /filename="?([^";]+)"?/i.exec(header)
  const fileName = matched?.[1]?.trim() || name
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = fileName
  link.rel = 'noopener'
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(url)
}
