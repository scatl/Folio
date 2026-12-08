export const SCRAPE_LANGUAGES = [
  { code: 'zh-CN', label: '简体中文' },
  { code: 'zh-TW', label: '繁體中文' },
  { code: 'en-US', label: 'English' },
  { code: 'ja-JP', label: '日本語' },
  { code: 'ko-KR', label: '한국어' },
] as const

export function scrapeLanguageLabel(code: string | null | undefined): string {
  if (!code) return ''
  return SCRAPE_LANGUAGES.find((item) => item.code.toLowerCase() === code.toLowerCase())?.label ?? code
}

export function artworkCode(locale: string | null | undefined): string | null {
  const code = locale?.trim().split('-')[0]?.toLowerCase()
  return code || null
}

export function localizedTitle(
  originalTitle: string,
  translations: { locale: string; title: string }[],
  scrapeLanguage: string | null | undefined,
): string {
  if (!scrapeLanguage) return originalTitle
  const hit = translations.find(
    (item) => item.locale.toLowerCase() === scrapeLanguage.toLowerCase() && item.title.trim(),
  )
  return hit?.title.trim() || originalTitle
}

export function pickArtworkUrl(
  artworks: { kind: string; remoteUrl: string; locale?: string | null }[],
  kind: string,
  scrapeLanguage: string | null | undefined,
): string | null {
  const code = artworkCode(scrapeLanguage)
  const ofKind = artworks.filter((item) => item.kind === kind && item.remoteUrl)
  return (
    ofKind.find((item) => code && item.locale?.toLowerCase() === code)?.remoteUrl ??
    ofKind.find((item) => !item.locale)?.remoteUrl ??
    ofKind[0]?.remoteUrl ??
    null
  )
}
