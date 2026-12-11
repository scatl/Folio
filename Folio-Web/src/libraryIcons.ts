import type { LibraryIcon } from './api/types'

export const LIBRARY_ICONS: LibraryIcon[] = ['movie', 'series', 'folder', 'star', 'disc', 'play']

const LIBRARY_ICON_SET = new Set<string>(LIBRARY_ICONS)

export const LIBRARY_ICON_LABEL_KEYS: Record<LibraryIcon, string> = {
  movie: 'library.iconMovie',
  series: 'library.iconSeries',
  folder: 'library.iconFolder',
  star: 'library.iconStar',
  disc: 'library.iconDisc',
  play: 'library.iconPlay',
}

export function normalizeLibraryIcon(raw?: string | null): LibraryIcon {
  const value = raw?.trim().toLowerCase() ?? ''
  return LIBRARY_ICON_SET.has(value) ? (value as LibraryIcon) : 'movie'
}
