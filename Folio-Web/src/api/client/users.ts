import { request } from '../http'
import { ApiPath } from '../path'
import type { AuthUser, LibraryPermission } from '../types'

export function listUsers() {
  return request<AuthUser[]>(ApiPath.users.list)
}

export function createUser(body: {
  username: string
  password: string
  role: string
  libraries?: LibraryPermission[]
}) {
  return request<AuthUser>(ApiPath.users.list, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function updateUser(
  id: number,
  body: {
    username?: string
    newPassword?: string
    role?: string
    disabled?: boolean
    libraries?: LibraryPermission[]
  },
) {
  return request<AuthUser>(ApiPath.users.one(id), {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  })
}

export function deleteUser(id: number) {
  return request<{ ok: boolean }>(ApiPath.users.one(id), {
    method: 'DELETE',
  })
}
