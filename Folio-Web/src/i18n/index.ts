import { createI18n } from 'vue-i18n'
import { browserUiLocale, effectiveUiLocale, UI_LOCALE_FALLBACK, type UiLocaleCode } from '../lib/uiLocale'
import { setAcceptLanguage } from './acceptLanguage'
import { bundledPacks } from './packs'

const initialLocale = browserUiLocale()

export const i18n = createI18n({
  legacy: false,
  locale: initialLocale,
  fallbackLocale: UI_LOCALE_FALLBACK,
  messages: bundledPacks as never,
  missingWarn: false,
  fallbackWarn: false,
})
setAcceptLanguage(initialLocale)

let activePreference: string | null | undefined = undefined
/** Only the latest applyUiLocalePreference call may change the active locale. */
let applyGeneration = 0

function activate(locale: string) {
  i18n.global.locale.value = locale as typeof i18n.global.locale.value
  setAcceptLanguage(locale)
}

/**
 * Apply account preference (null = follow system) using bundled packs.
 * Concurrent calls are sequenced by generation so a slower older request cannot
 * overwrite a newer selection.
 */
export async function applyUiLocalePreference(preference: string | null | undefined): Promise<UiLocaleCode> {
  const generation = ++applyGeneration
  activePreference = preference
  const locale = effectiveUiLocale(preference)
  if (generation !== applyGeneration) {
    return String(i18n.global.locale.value) as UiLocaleCode
  }
  activate(locale)
  return locale
}

export function preferredOrBrowserLocale(): UiLocaleCode {
  return effectiveUiLocale(activePreference ?? null)
}

/** Plain-TS helper; avoids vue-i18n deep generic instantiation in call sites. */
export function t(key: string, named?: Record<string, unknown>): string {
  const g = i18n.global as unknown as {
    t: (k: string, n?: Record<string, unknown>) => unknown
  }
  return String(named ? g.t(key, named) : g.t(key))
}

const messageKey = /^[a-z][a-zA-Z0-9]*(\.[a-zA-Z0-9]+)+$/

/** Translate API/scrape codes; pass through legacy Chinese or free text. */
export function localizeMessage(raw: string | null | undefined): string {
  const value = raw?.trim() ?? ''
  if (!value) return ''
  if (messageKey.test(value)) return t(value)
  return value
}

export { browserUiLocale }
