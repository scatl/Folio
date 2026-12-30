import { request } from '../http'
import { ApiPath } from '../path'
import type { ServerConnections, ServerIdentity, ServerResources } from '../types'

export function getServerIdentity() {
  return request<ServerIdentity>(ApiPath.server.identity)
}

export function getServerConnections() {
  return request<ServerConnections>(ApiPath.server.connections)
}

export function getServerResources() {
  return request<ServerResources>(ApiPath.server.resources)
}

export function updateServerRemote(remoteUrl: string | null) {
  return request<ServerConnections>(ApiPath.server.remote, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ remoteUrl }),
  })
}
