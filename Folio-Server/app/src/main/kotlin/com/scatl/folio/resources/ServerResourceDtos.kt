package com.scatl.folio.resources

data class ServerResourcesView(
    val sampledAt: String,
    val scope: String,
    val cpuCount: Int,
    val cpuPercent: Double?,
    val loadAverage: Double?,
    val memoryUsedBytes: Long?,
    val memoryTotalBytes: Long?,
    val disks: List<DiskUsageView>,
    val diskReadBytesPerSec: Long?,
    val diskWriteBytesPerSec: Long?,
    val networkRxBytesPerSec: Long?,
    val networkTxBytesPerSec: Long?,
    val gpuAvailable: Boolean,
    val gpuBusyPercent: Double?,
    val folders: List<FolderUsageView>,
    val jvm: JvmResourcesView,
    val database: DatabaseResourcesView,
    val activity: ActivityResourcesView,
    val processes: List<ProcessResourcesView>,
)

data class DiskUsageView(
    val path: String,
    val usedBytes: Long,
    val totalBytes: Long,
)

data class FolderUsageView(
    val id: String,
    val path: String,
    val usedBytes: Long,
)

data class JvmResourcesView(
    val heapUsedBytes: Long,
    val heapMaxBytes: Long,
    val nonHeapUsedBytes: Long,
    val directUsedBytes: Long?,
    val threadCount: Int,
    val openFiles: Long?,
    val maxFiles: Long?,
    val gcCount: Long,
    val gcTimeMs: Long,
    val uptimeSeconds: Long,
)

data class DatabaseResourcesView(
    val poolActive: Int?,
    val poolIdle: Int?,
    val poolMax: Int?,
    val threadsConnected: Long?,
)

data class ActivityResourcesView(
    val transcodeActive: Int,
    val transcodeVideoActive: Int,
    val transcodeVideoLimit: Int,
    val scrapeRunning: Long,
    val scrapeQueued: Long,
    val scrapeConcurrency: Int,
    val scanning: Boolean,
    val scanningLibraries: List<String>,
    val sessions: List<TranscodeSessionView>,
)

data class TranscodeSessionView(
    val id: String,
    val fileId: Long,
    val fileName: String,
    val action: String,
    val hardware: String,
    val pid: Long?,
    val alive: Boolean,
)

data class ProcessResourcesView(
    val pid: Long,
    val name: String,
    val role: String,
    val cpuPercent: Double?,
    val memoryBytes: Long?,
    val threads: Int?,
    val uptimeSeconds: Long?,
)
