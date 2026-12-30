import { apiHeaders, notifyUnauthorized, request } from '../http'
import { ApiPath } from '../path'

export interface BackupPreview {
  roots: string[]
  workCount: number
  fileCount: number
}

export function uploadBackup(file: File) {
  const body = new FormData()
  body.append('file', file)
  return request<{ token: string }>(ApiPath.backup.upload, { method: 'POST', body })
}

export function verifyBackup(token: string, username: string, password: string) {
  return request<BackupPreview>(ApiPath.backup.verify, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ token, username, password }),
  })
}

export function restoreBackup(token: string, roots: Record<string, string>) {
  return request<{ relogin: boolean }>(ApiPath.backup.restore, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ token, roots }),
  })
}

export async function downloadBackup() {
  const res = await fetch(ApiPath.backup.export, {
    credentials: 'include',
    headers: await apiHeaders(),
  })
  if (res.status === 401) notifyUnauthorized()
  if (!res.ok) {
    let message = 'error.backupInvalid'
    try {
      const body = (await res.json()) as { msg?: string }
      if (body.msg) message = body.msg
    } catch {
      // Non-JSON error body is fine.
    }
    throw new Error(message)
  }
  const blob = await res.blob()
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = 'folio-backup.zip'
  link.rel = 'noopener'
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(url)
}
