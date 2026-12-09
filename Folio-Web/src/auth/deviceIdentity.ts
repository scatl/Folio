import { t } from '../i18n'
const STORAGE_KEY = 'folio.device_id'
const DEVICE_NAME_HEADER = 'X-Folio-Device-Name'

export type DeviceIdentity = {
  deviceId: string
  deviceName: string
  platform: 'web'
}

let cachedIdentity: DeviceIdentity | null = null
let identityInflight: Promise<DeviceIdentity> | null = null

/** 供 API 请求附带设备名（登录以外的 touch）。 */
export async function folioDeviceHeaders(): Promise<Record<string, string>> {
  const identity = cachedIdentity ?? (await loadDeviceIdentity())
  const headers: Record<string, string> = {}
  if (identity.deviceName) headers[DEVICE_NAME_HEADER] = identity.deviceName
  return headers
}

export function clearDeviceNameCache() {
  cachedIdentity = null
  identityInflight = null
}

/** 本地持久化的设备 ID（与登录上报一致），用于匹配注销推送。 */
export function currentDeviceId(): string {
  try {
    return localStorage.getItem(STORAGE_KEY)?.trim() ?? ''
  } catch {
    return ''
  }
}

export async function loadDeviceIdentity(): Promise<DeviceIdentity> {
  if (cachedIdentity) return cachedIdentity
  if (identityInflight) return identityInflight
  identityInflight = buildIdentity().finally(() => {
    identityInflight = null
  })
  return identityInflight
}

async function buildIdentity(): Promise<DeviceIdentity> {
  let deviceId = ''
  try {
    deviceId = localStorage.getItem(STORAGE_KEY)?.trim() ?? ''
  } catch {
    deviceId = ''
  }
  if (!deviceId) {
    deviceId = crypto.randomUUID?.() ?? `web-${Date.now().toString(16)}`
    try {
      localStorage.setItem(STORAGE_KEY, deviceId)
    } catch {
      // private mode
    }
  }

  const identity: DeviceIdentity = {
    deviceId,
    deviceName: browserLabel(),
    platform: 'web',
  }
  cachedIdentity = identity
  return identity
}

function browserLabel(): string {
  const ua = navigator.userAgent
  const browser = /Edg\//.test(ua)
    ? 'Edge'
    : /Chrome\//.test(ua)
      ? 'Chrome'
      : /Firefox\//.test(ua)
        ? 'Firefox'
        : /Safari\//.test(ua)
          ? 'Safari'
          : t('common.browser')
  return `${browser} · ${osFamily(ua)}`
}

function osFamily(ua: string): string {
  if (/Windows/i.test(ua)) return 'Windows'
  if (/Mac OS X/.test(ua)) return 'macOS'
  if (/Android/.test(ua)) return 'Android'
  if (/iPhone|iPad/.test(ua)) return 'iOS'
  if (/Linux/.test(ua)) return 'Linux'
  return t('common.unknownOs')
}
