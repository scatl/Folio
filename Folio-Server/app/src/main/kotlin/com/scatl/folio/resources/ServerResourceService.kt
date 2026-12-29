package com.scatl.folio.resources

import com.scatl.folio.config.FolioProperties
import com.scatl.folio.library.LibraryReconcileService
import com.scatl.folio.library.ScrapeJobQueryService
import com.scatl.folio.playback.PlaybackSessionService
import com.scatl.folio.repository.MediaLibraryRepository
import com.scatl.folio.settings.FolioSettings
import com.sun.management.OperatingSystemMXBean
import com.zaxxer.hikari.HikariDataSource
import org.springframework.stereotype.Service
import java.lang.management.BufferPoolMXBean
import java.lang.management.ManagementFactory
import java.lang.management.MemoryMXBean
import java.nio.file.FileVisitResult
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.SimpleFileVisitor
import java.nio.file.attribute.BasicFileAttributes
import java.time.Instant
import javax.sql.DataSource
import kotlin.math.roundToInt

@Service
class ServerResourceService(
    private val properties: FolioProperties,
    private val settings: FolioSettings,
    private val playback: PlaybackSessionService,
    private val scrapeJobs: ScrapeJobQueryService,
    private val reconcile: LibraryReconcileService,
    private val libraries: MediaLibraryRepository,
    private val dataSource: DataSource,
) {
    private val linux = LinuxProcSampler()
    private val osBean = ManagementFactory.getOperatingSystemMXBean() as OperatingSystemMXBean
    private val memoryBean: MemoryMXBean = ManagementFactory.getMemoryMXBean()
    private val runtimeBean = ManagementFactory.getRuntimeMXBean()
    private val threadBean = ManagementFactory.getThreadMXBean()
    private val gcBeans = ManagementFactory.getGarbageCollectorMXBeans()
    private val bufferPools = ManagementFactory.getPlatformMXBeans(BufferPoolMXBean::class.java)

    private var previousHostCpu: CpuTimes? = null
    private var previousCgroupUsec: Long? = null
    private var previousProcessTicks: Map<Long, Long> = emptyMap()
    private var previousProcessCpuNanos: Map<Long, Long> = emptyMap()
    private var previousNetwork: Pair<Long, Long>? = null
    private var previousDiskIo: Pair<Long, Long>? = null
    private var previousSampleAtNanos: Long = 0
    private var folderCache: List<FolderUsageView> = emptyList()
    private var folderCacheAtMs: Long = 0

    @Synchronized
    fun snapshot(): ServerResourcesView {
        if (previousSampleAtNanos == 0L) {
            captureBaseline()
            Thread.sleep(220)
        }
        val now = System.nanoTime()
        val elapsedNanos = (now - previousSampleAtNanos).coerceAtLeast(1L)
        val linuxReady = linux.available()
        val cpuCount = effectiveCpuCount()
        val cgroupMemory = if (linuxReady) linux.cgroupMemory() else null
        val hostMemory = if (linuxReady) linux.hostMemory() else hostMemoryFromBean()
        val memory = resolveMemory(cgroupMemory, hostMemory)
        val cpuPercent = if (linuxReady) linuxCpuPercent(elapsedNanos, cpuCount) else beanCpuPercent()
        val processes = if (linuxReady) {
            linuxProcesses(elapsedNanos, cpuCount)
        } else {
            portableProcesses(elapsedNanos, cpuCount)
        }
        val network = ratePair(if (linuxReady) linux.networkBytes() else null, previousNetwork, elapsedNanos)
        previousNetwork = if (linuxReady) linux.networkBytes() ?: previousNetwork else previousNetwork
        val diskIo = ratePair(if (linuxReady) linux.diskIoBytes() else null, previousDiskIo, elapsedNanos)
        previousDiskIo = if (linuxReady) linux.diskIoBytes() ?: previousDiskIo else previousDiskIo
        previousSampleAtNanos = now
        return ServerResourcesView(
            sampledAt = Instant.now().toString(),
            scope = if (cgroupMemory != null || linux.cgroupCpuUsageUsec() != null) "container" else "host",
            cpuCount = cpuCount,
            cpuPercent = cpuPercent,
            loadAverage = linux.loadAverage() ?: osBean.systemLoadAverage.takeIf { it >= 0 },
            memoryUsedBytes = memory?.first,
            memoryTotalBytes = memory?.second,
            disks = disks(),
            diskReadBytesPerSec = diskIo?.first,
            diskWriteBytesPerSec = diskIo?.second,
            networkRxBytesPerSec = network?.first,
            networkTxBytesPerSec = network?.second,
            gpuAvailable = linux.gpuAvailable(),
            gpuBusyPercent = linux.gpuBusyPercent()?.let(::percent),
            folders = folders(),
            jvm = jvm(),
            database = database(),
            activity = activity(),
            processes = processes,
        )
    }

    private fun captureBaseline() {
        previousHostCpu = linux.hostCpuTimes()
        previousCgroupUsec = linux.cgroupCpuUsageUsec()
        previousProcessTicks = linux.processes().associate { it.pid to it.cpuTicks }
        previousProcessCpuNanos = portableCpuNanos()
        previousNetwork = linux.networkBytes()
        previousDiskIo = linux.diskIoBytes()
        previousSampleAtNanos = System.nanoTime()
    }

    private fun linuxCpuPercent(elapsedNanos: Long, cpuCount: Int): Double? {
        val cgroupNow = linux.cgroupCpuUsageUsec()
        val cgroupPrev = previousCgroupUsec
        previousCgroupUsec = cgroupNow
        if (cgroupNow != null && cgroupPrev != null) {
            val deltaUsec = (cgroupNow - cgroupPrev).coerceAtLeast(0L)
            val capacityUsec = elapsedNanos / 1_000.0 * cpuCount
            if (capacityUsec > 0) return percent(deltaUsec / capacityUsec * 100.0)
        }
        val hostNow = linux.hostCpuTimes()
        val hostPrev = previousHostCpu
        previousHostCpu = hostNow
        if (hostNow == null || hostPrev == null) return beanCpuPercent()
        val totalDelta = (hostNow.total - hostPrev.total).coerceAtLeast(0L)
        val idleDelta = (hostNow.idle - hostPrev.idle).coerceAtLeast(0L)
        if (totalDelta <= 0L) return 0.0
        return percent((1.0 - idleDelta.toDouble() / totalDelta.toDouble()) * 100.0)
    }

    private fun linuxProcesses(elapsedNanos: Long, cpuCount: Int): List<ProcessResourcesView> {
        val samples = linux.processes()
        val currentPid = ProcessHandle.current().pid()
        val uptime = linux.uptimeSeconds()
        val ticksPerSecond = linux.clockTicks().toDouble()
        val nextTicks = mutableMapOf<Long, Long>()
        val views = samples.mapNotNull { sample ->
            val role = roleOf(sample.pid, sample.name, currentPid) ?: return@mapNotNull null
            nextTicks[sample.pid] = sample.cpuTicks
            val previous = previousProcessTicks[sample.pid]
            val cpu = if (previous != null) {
                val deltaTicks = (sample.cpuTicks - previous).coerceAtLeast(0L)
                val elapsedSeconds = elapsedNanos / 1_000_000_000.0
                if (elapsedSeconds > 0 && ticksPerSecond > 0) {
                    percent(deltaTicks / ticksPerSecond / elapsedSeconds / cpuCount * 100.0)
                } else {
                    null
                }
            } else {
                null
            }
            val processUptime = if (uptime != null && sample.startTicks != null) {
                (uptime - sample.startTicks / ticksPerSecond).coerceAtLeast(0.0).toLong()
            } else {
                null
            }
            ProcessResourcesView(
                pid = sample.pid,
                name = sample.name,
                role = role,
                cpuPercent = cpu,
                memoryBytes = sample.memoryBytes,
                threads = sample.threads,
                uptimeSeconds = processUptime,
            )
        }
        previousProcessTicks = nextTicks
        return views.sortedWith(compareBy({ roleOrder(it.role) }, { it.pid }))
    }

    private fun portableProcesses(elapsedNanos: Long, cpuCount: Int): List<ProcessResourcesView> {
        val currentPid = ProcessHandle.current().pid()
        val nowNanos = portableCpuNanos()
        val views = ProcessHandle.allProcesses().toList().mapNotNull { handle ->
            val name = processName(handle) ?: return@mapNotNull null
            val role = roleOf(handle.pid(), name, currentPid) ?: return@mapNotNull null
            val cpuNow = nowNanos[handle.pid()]
            val cpuPrev = previousProcessCpuNanos[handle.pid()]
            val cpu = if (cpuNow != null && cpuPrev != null) {
                val delta = (cpuNow - cpuPrev).coerceAtLeast(0L)
                percent(delta.toDouble() / elapsedNanos.toDouble() / cpuCount * 100.0)
            } else {
                null
            }
            val started = handle.info().startInstant().orElse(null)
            val uptime = started?.let { Instant.now().epochSecond - it.epochSecond }?.coerceAtLeast(0)
            ProcessResourcesView(
                pid = handle.pid(),
                name = name,
                role = role,
                cpuPercent = cpu,
                memoryBytes = if (handle.pid() == currentPid) currentRss() else null,
                threads = if (handle.pid() == currentPid) threadBean.threadCount else null,
                uptimeSeconds = uptime,
            )
        }
        previousProcessCpuNanos = nowNanos
        return views.sortedWith(compareBy({ roleOrder(it.role) }, { it.pid }))
    }

    private fun portableCpuNanos(): Map<Long, Long> =
        ProcessHandle.allProcesses().toList().mapNotNull { handle ->
            val duration = handle.info().totalCpuDuration().orElse(null) ?: return@mapNotNull null
            handle.pid() to duration.toNanos()
        }.toMap()

    private fun jvm(): JvmResourcesView {
        val heap = memoryBean.heapMemoryUsage
        val nonHeap = memoryBean.nonHeapMemoryUsage
        val direct = bufferPools.firstOrNull { it.name == "direct" }?.memoryUsed
        val unixFiles = linux.openFileCount()
        return JvmResourcesView(
            heapUsedBytes = heap.used,
            heapMaxBytes = if (heap.max > 0) heap.max else heap.committed,
            nonHeapUsedBytes = nonHeap.used,
            directUsedBytes = direct,
            threadCount = threadBean.threadCount,
            openFiles = unixFiles,
            maxFiles = null,
            gcCount = gcBeans.sumOf { it.collectionCount.coerceAtLeast(0) },
            gcTimeMs = gcBeans.sumOf { it.collectionTime.coerceAtLeast(0) },
            uptimeSeconds = runtimeBean.uptime / 1000,
        )
    }

    private fun database(): DatabaseResourcesView {
        val hikari = runCatching { dataSource.unwrap(HikariDataSource::class.java) }.getOrNull()
        val pool = hikari?.hikariPoolMXBean
        return DatabaseResourcesView(
            poolActive = pool?.activeConnections,
            poolIdle = pool?.idleConnections,
            poolMax = hikari?.maximumPoolSize,
            threadsConnected = mariaThreadsConnected(),
        )
    }

    private fun mariaThreadsConnected(): Long? =
        runCatching {
            dataSource.connection.use { connection ->
                connection.createStatement().use { statement ->
                    statement.executeQuery("SHOW STATUS LIKE 'Threads_connected'").use { rows ->
                        if (rows.next()) rows.getString(2)?.toLongOrNull() else null
                    }
                }
            }
        }.getOrNull()

    private fun activity(): ActivityResourcesView {
        val current = settings.current()
        val sessions = playback.liveSessions()
        val scanningIds = reconcile.scanningLibraryIds()
        val names = if (scanningIds.isEmpty()) {
            emptyList()
        } else {
            libraries.findAllById(scanningIds).map { it.name }
        }
        return ActivityResourcesView(
            transcodeActive = sessions.count { it.alive },
            transcodeVideoActive = sessions.count { it.alive && it.action == "video" },
            transcodeVideoLimit = current.transcodeMaxVideo.coerceAtLeast(1),
            scrapeRunning = scrapeJobs.runningCount(),
            scrapeQueued = scrapeJobs.queuedCount(),
            scrapeConcurrency = current.workerConcurrency.coerceAtLeast(1),
            scanning = scanningIds.isNotEmpty(),
            scanningLibraries = names,
            sessions = sessions.map {
                TranscodeSessionView(
                    id = it.id,
                    fileId = it.fileId,
                    fileName = it.fileName,
                    action = it.action,
                    hardware = it.hardware,
                    pid = it.pid,
                    alive = it.alive,
                )
            },
        )
    }

    private fun disks(): List<DiskUsageView> {
        val candidates = linkedSetOf<Path>()
        listOf("/data", "/media").map(Path::of).filter { Files.exists(it) }.forEach(candidates::add)
        val transcode = properties.transcode.dir.trim()
        if (transcode.isNotEmpty()) {
            val path = Path.of(transcode)
            if (Files.exists(path)) candidates.add(path)
        }
        if (candidates.isEmpty()) {
            candidates.add(Path.of("").toAbsolutePath())
        }
        val seen = mutableSetOf<String>()
        return candidates.mapNotNull { path ->
            try {
                val store = Files.getFileStore(path)
                val key = store.name() + ":" + store.type()
                if (!seen.add(key)) return@mapNotNull null
                val total = store.totalSpace
                val usable = store.usableSpace
                DiskUsageView(
                    path = path.toAbsolutePath().toString(),
                    usedBytes = (total - usable).coerceAtLeast(0L),
                    totalBytes = total,
                )
            } catch (_: Exception) {
                null
            }
        }
    }

    private fun folders(): List<FolderUsageView> {
        val now = System.currentTimeMillis()
        if (folderCache.isNotEmpty() && now - folderCacheAtMs < 30_000) return folderCache
        val items = mutableListOf<FolderUsageView>()
        folder("transcode", playback.transcodeDirectory())?.let(items::add)
        folder("mysql", Path.of("/data/mysql"))?.let(items::add)
        folder("logs", Path.of("/data/logs"))?.let(items::add)
        folderCache = items
        folderCacheAtMs = now
        return items
    }

    private fun folder(id: String, path: Path): FolderUsageView? {
        if (!Files.isDirectory(path)) return null
        return FolderUsageView(id = id, path = path.toAbsolutePath().toString(), usedBytes = directorySize(path))
    }

    private fun directorySize(root: Path): Long {
        var total = 0L
        Files.walkFileTree(
            root,
            object : SimpleFileVisitor<Path>() {
                override fun visitFile(file: Path, attrs: BasicFileAttributes): FileVisitResult {
                    total += attrs.size()
                    return FileVisitResult.CONTINUE
                }

                override fun visitFileFailed(file: Path, exc: java.io.IOException): FileVisitResult =
                    FileVisitResult.CONTINUE
            },
        )
        return total
    }

    private fun resolveMemory(
        cgroup: Pair<Long, Long?>?,
        host: Pair<Long, Long>?,
    ): Pair<Long, Long>? {
        if (cgroup != null) {
            val used = cgroup.first
            val total = cgroup.second ?: host?.second ?: return used to used
            return used.coerceAtMost(total) to total
        }
        return host
    }

    private fun hostMemoryFromBean(): Pair<Long, Long>? {
        val total = osBean.totalMemorySize
        val free = osBean.freeMemorySize
        if (total <= 0L) return null
        return (total - free).coerceAtLeast(0L) to total
    }

    private fun beanCpuPercent(): Double? {
        val load = osBean.cpuLoad
        if (load < 0) return null
        return percent(load * 100.0)
    }

    private fun effectiveCpuCount(): Int {
        val limited = if (linux.available()) linux.cgroupCpuCount() else null
        return (limited ?: Runtime.getRuntime().availableProcessors()).coerceAtLeast(1)
    }

    private fun currentRss(): Long? {
        if (!linux.available()) return null
        return linux.processes().firstOrNull { it.pid == ProcessHandle.current().pid() }?.memoryBytes
    }

    private fun processName(handle: ProcessHandle): String? {
        val command = handle.info().command().orElse(null) ?: return null
        return Path.of(command).fileName?.toString()?.lowercase()
    }

    private fun roleOf(pid: Long, name: String, currentPid: Long): String? {
        if (pid == currentPid) return "folio"
        val normalized = name.lowercase().removeSuffix(".exe")
        return when (normalized) {
            "mysqld", "mariadbd" -> "database"
            "ffmpeg", "ffprobe" -> "transcode"
            else -> null
        }
    }

    private fun roleOrder(role: String): Int = when (role) {
        "folio" -> 0
        "database" -> 1
        "transcode" -> 2
        else -> 3
    }

    private fun ratePair(
        current: Pair<Long, Long>?,
        previous: Pair<Long, Long>?,
        elapsedNanos: Long,
    ): Pair<Long, Long>? {
        if (current == null || previous == null) return null
        val seconds = elapsedNanos / 1_000_000_000.0
        if (seconds <= 0) return null
        val first = ((current.first - previous.first).coerceAtLeast(0L) / seconds).toLong()
        val second = ((current.second - previous.second).coerceAtLeast(0L) / seconds).toLong()
        return first to second
    }

    private fun percent(value: Double): Double =
        ((value.coerceIn(0.0, 100.0) * 10.0).roundToInt() / 10.0)
}
