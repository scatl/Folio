import { request } from '../http'
import { ApiPath } from '../path'
import type { CollectionDetail } from '../types'

export function getCollection(id: string) {
  return request<CollectionDetail>(ApiPath.collections.one(id))
}
