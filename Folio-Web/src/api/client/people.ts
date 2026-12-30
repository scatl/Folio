import { request } from '../http'
import { ApiPath } from '../path'
import type { PersonDetail } from '../types'

export function getPerson(provider: string, externalId: string) {
  return request<PersonDetail>(ApiPath.people.one(provider, externalId))
}

export function refreshPerson(provider: string, externalId: string) {
  return request<PersonDetail>(ApiPath.people.refresh(provider, externalId), { method: 'POST' })
}
