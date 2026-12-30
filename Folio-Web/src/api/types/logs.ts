export interface ServerLogFile {
  name: string
  label: string
  size: number
  compressed: boolean
  modifiedAt: string
}

export interface ServerLogList {
  directory: string | null
  available: boolean
  message: string | null
  files: ServerLogFile[]
}

export interface ServerLogContent {
  name: string
  label: string
  size: number
  compressed: boolean
  modifiedAt: string
  truncated: boolean
  lineCount: number
  totalLines: number
  text: string
}
