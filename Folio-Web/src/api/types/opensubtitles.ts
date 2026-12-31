export interface OpenSubtitlesSearchHit {
  fileId: number
  language: string | null
  title: string | null
  releaseName: string | null
  downloadCount: number
  hearingImpaired: boolean
  fileName: string | null
}

export interface OpenSubtitlesSearch {
  language: string
  items: OpenSubtitlesSearchHit[]
}

export interface OpenSubtitlesDownload {
  loginRequired: boolean
  name: string | null
}

export interface OpenSubtitlesSession {
  loggedIn: boolean
  username: string | null
}
