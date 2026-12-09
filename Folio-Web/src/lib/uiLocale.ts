export const UI_LOCALES = [
  { code: 'zh-CN', label: '简体中文' },
  { code: 'zh-TW', label: '繁體中文' },
  { code: 'en-US', label: 'English' },
  { code: 'ja-JP', label: '日本語' },
  { code: 'ko-KR', label: '한국어' },
] as const

export const UI_LOCALE_FALLBACK = 'en-US'

export type UiLocaleCode = (typeof UI_LOCALES)[number]['code']

export function normalizeUiLocale(raw: string | null | undefined): UiLocaleCode | null {
  const value = raw?.trim()
  if (!value) return null
  const hit = UI_LOCALES.find((item) => item.code.toLowerCase() === value.toLowerCase())
  return hit?.code ?? null
}

/** Map browser/system tags onto a supported pack. */
export function resolveUiLocale(raw: string | null | undefined): UiLocaleCode {
  const exact = normalizeUiLocale(raw)
  if (exact) return exact
  const value = raw?.trim().toLowerCase().replace('_', '-') ?? ''
  if (!value) return UI_LOCALE_FALLBACK
  const primary = value.split('-')[0] ?? ''
  const region = value.split('-')[1] ?? ''
  if (primary === 'zh' && (region === 'tw' || region === 'hk' || region === 'mo' || region === 'hant')) {
    return 'zh-TW'
  }
  if (primary === 'zh') return 'zh-CN'
  if (primary === 'en') return 'en-US'
  if (primary === 'ja') return 'ja-JP'
  if (primary === 'ko') return 'ko-KR'
  return UI_LOCALE_FALLBACK
}

export function browserUiLocale(): UiLocaleCode {
  const candidates = [...(navigator.languages ?? []), navigator.language].filter(Boolean)
  for (const tag of candidates) {
    const exact = normalizeUiLocale(tag)
    if (exact) return exact
    const value = tag.trim().toLowerCase().replace('_', '-')
    if (!value) continue
    const primary = value.split('-')[0] ?? ''
    const region = value.split('-')[1] ?? ''
    if (primary === 'zh' && (region === 'tw' || region === 'hk' || region === 'mo' || region === 'hant')) {
      return 'zh-TW'
    }
    if (primary === 'zh') return 'zh-CN'
    if (primary === 'en') return 'en-US'
    if (primary === 'ja') return 'ja-JP'
    if (primary === 'ko') return 'ko-KR'
  }
  return UI_LOCALE_FALLBACK
}

export function uiLocaleLabel(code: string | null | undefined): string {
  if (!code) return ''
  return UI_LOCALES.find((item) => item.code.toLowerCase() === code.toLowerCase())?.label ?? code
}

/** Preference value: null = follow system. */
export function effectiveUiLocale(preference: string | null | undefined): UiLocaleCode {
  return normalizeUiLocale(preference) ?? browserUiLocale()
}
