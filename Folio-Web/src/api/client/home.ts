import { request } from '../http'
import { ApiPath } from '../path'
import type { HomeView } from '../types'

export function getHome() {
  return request<HomeView>(ApiPath.home.view)
}
