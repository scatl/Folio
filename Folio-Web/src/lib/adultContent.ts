import { currentUser } from '../auth/session'

export type AdultContentMode = 'show' | 'blur' | 'hide'

export const ADULT_CONTENT_MODES: AdultContentMode[] = ['show', 'blur', 'hide']

export function normalizeAdultContent(raw: string | null | undefined): AdultContentMode {
  const value = raw?.trim().toLowerCase()
  if (value === 'blur' || value === 'hide' || value === 'show') return value
  return 'blur'
}

export function adultContentMode(): AdultContentMode {
  return normalizeAdultContent(currentUser.value?.adultContent)
}

export function shouldBlurAdult(adult: boolean | null | undefined): boolean {
  return adult === true && adultContentMode() === 'blur'
}
