export interface MediaLibraryFile {
  id: number
  fileName: string
  locator: string
  status: string
}

export type LibraryIcon = 'movie' | 'series' | 'folder' | 'star' | 'disc' | 'play'

export interface MediaLibrary {
  id: number
  name: string
  icon?: LibraryIcon | string
  rootPaths: string[]
  files: MediaLibraryFile[]
  createdAt: string
  workCount?: number
  hasMovies?: boolean
  hasSeries?: boolean
  /** READ 或 WRITE；管理员对所有库为 WRITE。 */
  access?: string
}

export interface BrowseEntry {
  name: string
  path: string
}

export interface BrowseResult {
  path: string
  parent: string | null
  directories: BrowseEntry[]
}

export interface CreateMediaLibraryBody {
  name?: string
  rootPaths: string[]
  icon?: LibraryIcon | string
}

export interface UpdateMediaLibraryBody {
  name?: string
  rootPaths?: string[]
  icon?: LibraryIcon | string
}
