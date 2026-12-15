import { ref } from 'vue'
import { getAuthMe, getUserImageSizes, login as loginRequest, logout as logoutRequest, updateAccount } from '../api/client'
import type { AuthUser } from '../api/types'
import { applyUiLocalePreference } from '../i18n'
import { applyUserImageSizes, resetUserImageSizes } from '../lib/imageSource'
import { clearDeviceNameCache, loadDeviceIdentity } from './deviceIdentity'

export const currentUser = ref<AuthUser | null>(null)

/** 登录/退出时递增，用来拆掉 KeepAlive 里旧用户的海报墙缓存。 */
export const sessionEpoch = ref(0)

let inflight: Promise<AuthUser | null> | null = null

async function syncImageSizes() {
  try {
    applyUserImageSizes(await getUserImageSizes())
  } catch {
    resetUserImageSizes()
  }
}

/** 进入图片设置页时重新读取账号尺寸。失败时保留当前值。 */
export function refreshUserImageSizes() {
  if (!currentUser.value) return
  void getUserImageSizes().then(applyUserImageSizes).catch(() => {})
}

export function clearSession() {
  currentUser.value = null
  inflight = null
  sessionEpoch.value += 1
  clearDeviceNameCache()
  resetUserImageSizes()
  void applyUiLocalePreference(null)
}

export async function reloadSession(): Promise<AuthUser | null> {
  currentUser.value = null
  inflight = null
  return loadSession()
}

export async function loadSession(): Promise<AuthUser | null> {
  if (currentUser.value) return currentUser.value
  if (!inflight) {
    inflight = getAuthMe()
      .then(async (user) => {
        currentUser.value = user
        if (user) await syncImageSizes()
        return user
      })
      .catch(() => {
        currentUser.value = null
        return null
      })
      .finally(() => {
        inflight = null
      })
  }
  return inflight
}

export async function signIn(username: string, password: string): Promise<AuthUser> {
  const user = await loginRequest(username, password, await loadDeviceIdentity())
  currentUser.value = user
  sessionEpoch.value += 1
  try {
    // First-run accounts have no uiLocale yet — follow browser/system language.
    await applyUiLocalePreference(user.uiLocale ?? null)
  } catch {
    // Login succeeds even if the locale pack is temporarily unreachable.
  }
  await syncImageSizes()
  return user
}

export async function signOut() {
  try {
    await logoutRequest()
  } catch {
    // 会话可能已失效，本地仍退出
  } finally {
    clearSession()
  }
}

export async function changeAccount(body: {
  currentPassword: string
  username?: string
  newPassword?: string
}): Promise<AuthUser> {
  const user = await updateAccount(body)
  currentUser.value = user
  return user
}
