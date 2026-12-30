export interface DiskUsage {
  path: string
  usedBytes: number
  totalBytes: number
}

export interface FolderUsage {
  id: string
  path: string
  usedBytes: number
}

export interface JvmResources {
  heapUsedBytes: number
  heapMaxBytes: number
  nonHeapUsedBytes: number
  directUsedBytes: number | null
  threadCount: number
  openFiles: number | null
  maxFiles: number | null
  gcCount: number
  gcTimeMs: number
  uptimeSeconds: number
}

export interface DatabaseResources {
  poolActive: number | null
  poolIdle: number | null
  poolMax: number | null
  threadsConnected: number | null
}

export interface TranscodeSession {
  id: string
  fileId: number
  fileName: string
  action: string
  hardware: string
  pid: number | null
  alive: boolean
}

export interface ActivityResources {
  transcodeActive: number
  transcodeVideoActive: number
  transcodeVideoLimit: number
  scrapeRunning: number
  scrapeQueued: number
  scrapeConcurrency: number
  scanning: boolean
  scanningLibraries: string[]
  sessions: TranscodeSession[]
}

export interface ProcessResources {
  pid: number
  name: string
  role: string
  cpuPercent: number | null
  memoryBytes: number | null
  threads: number | null
  uptimeSeconds: number | null
}

export interface ServerResources {
  sampledAt: string
  scope: string
  cpuCount: number
  cpuPercent: number | null
  loadAverage: number | null
  memoryUsedBytes: number | null
  memoryTotalBytes: number | null
  disks: DiskUsage[]
  diskReadBytesPerSec: number | null
  diskWriteBytesPerSec: number | null
  networkRxBytesPerSec: number | null
  networkTxBytesPerSec: number | null
  gpuAvailable: boolean
  gpuBusyPercent: number | null
  folders: FolderUsage[]
  jvm: JvmResources
  database: DatabaseResources
  activity: ActivityResources
  processes: ProcessResources[]
}
