import { UI_LOCALE_FALLBACK } from '../lib/uiLocale'

let acceptLanguage = UI_LOCALE_FALLBACK

export function getAcceptLanguage(): string {
  return acceptLanguage
}

export function setAcceptLanguage(locale: string) {
  acceptLanguage = locale || UI_LOCALE_FALLBACK
}
