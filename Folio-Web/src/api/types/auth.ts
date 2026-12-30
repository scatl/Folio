export interface LibraryPermission {
  libraryId: number
  access: 'READ' | 'WRITE' | string
}

export interface UserImageSizes {
  poster: string
  backdrop: string
  still: string
  profile: string
  logo: string
}

export type AdultContentMode = 'show' | 'blur' | 'hide'

export interface AuthUser {
  id: number
  username: string
  role: string
  disabled: boolean
  libraries?: LibraryPermission[]
  scrapeLanguage?: string | null
  /** Null/undefined = follow system/browser. */
  uiLocale?: string | null
  /** show | blur | hide — default blur. */
  adultContent?: AdultContentMode | string | null
}

export interface AuthDevice {
  id: number
  deviceId: string
  name: string
  platform: string
  lastIp?: string | null
  lastUserAgent?: string | null
  lastSeenAt: string
  createdAt: string
  revoked: boolean
  current: boolean
}

export interface AuthLoginLog {
  id: number
  userId?: number | null
  username: string
  success: boolean
  failureReason?: string | null
  deviceId?: string | null
  deviceName?: string | null
  ip?: string | null
  userAgent?: string | null
  createdAt: string
}

export interface AuthLoginLogPage {
  items: AuthLoginLog[]
  page: number
  size: number
  total: number
  totalPages: number
}

export interface ServerIdentity {
  serverId: string
}

export interface LocalEndpoint {
  name: string
  address: string
  url: string
}

export interface ServerConnections {
  serverId: string
  local: LocalEndpoint[]
  remoteUrl: string | null
}
