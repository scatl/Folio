package com.scatl.folio.resources

import java.nio.file.Files
import java.nio.file.Path
import kotlin.io.path.isDirectory
import kotlin.io.path.isRegularFile
import kotlin.io.path.name
import kotlin.io.path.readText

internal data class CpuTimes(
    val idle: Long,
    val total: Long,
)

internal data class ProcStat(
    val pid: Long,
    val comm: String,
    val cpuTicks: Long,
    val threads: Int?,
    val startTicks: Long?,
)

internal data class LinuxProcessSample(
    val pid: Long,
    val name: String,
    val cpuTicks: Long,
    val memoryBytes: Long?,
    val threads: Int?,
    val startTicks: Long?,
)

internal class LinuxProcSampler(
    private val procRoot: Path = Path.of("/proc"),
    private val cgroupRoot: Path = Path.of("/sys/fs/cgroup"),
    private val clockTicksPerSecond: Long = 100,
) {
    fun available(): Boolean = procRoot.resolve("stat").isRegularFile()

    fun clockTicks(): Long = clockTicksPerSecond

    fun hostCpuTimes(): CpuTimes? {
        val line = readFirstLine(procRoot.resolve("stat")) ?: return null
        if (!line.startsWith("cpu ")) return null
        val parts = line.trim().split(Regex("\\s+")).drop(1).mapNotNull { it.toLongOrNull() }
        if (parts.size < 4) return null
        val idle = parts[3] + parts.getOrElse(4) { 0L }
        return CpuTimes(idle = idle, total = parts.sum())
    }

    fun hostMemory(): Pair<Long, Long>? {
        val text = readText(procRoot.resolve("meminfo")) ?: return null
        var totalKb: Long? = null
        var availableKb: Long? = null
        var freeKb: Long? = null
        var buffersKb = 0L
        var cachedKb = 0L
        for (raw in text.lineSequence()) {
            val line = raw.trim()
            when {
                line.startsWith("MemTotal:") -> totalKb = kbValue(line)
                line.startsWith("MemAvailable:") -> availableKb = kbValue(line)
                line.startsWith("MemFree:") -> freeKb = kbValue(line)
                line.startsWith("Buffers:") -> buffersKb = kbValue(line) ?: 0L
                line.startsWith("Cached:") -> cachedKb = kbValue(line) ?: 0L
            }
        }
        val total = totalKb ?: return null
        val available = availableKb ?: ((freeKb ?: 0L) + buffersKb + cachedKb)
        val used = (total - available).coerceAtLeast(0L)
        return used * 1024 to total * 1024
    }

    fun cgroupCpuUsageUsec(): Long? {
        val v2 = readText(cgroupRoot.resolve("cpu.stat"))
        if (v2 != null) {
            val usage = v2.lineSequence()
                .map { it.trim() }
                .firstOrNull { it.startsWith("usage_usec ") }
                ?.substringAfter(' ')
                ?.toLongOrNull()
            if (usage != null) return usage
        }
        val v1 = readText(cgroupRoot.resolve("cpuacct").resolve("cpuacct.usage"))
            ?: readText(cgroupRoot.resolve("cpu,cpuacct").resolve("cpuacct.usage"))
        val nanos = v1?.trim()?.toLongOrNull() ?: return null
        return nanos / 1_000
    }

    fun cgroupCpuCount(): Int? {
        val max = readText(cgroupRoot.resolve("cpu.max"))?.trim()
        if (max != null) {
            val parts = max.split(Regex("\\s+"))
            if (parts.size >= 2 && parts[0] != "max") {
                val quota = parts[0].toLongOrNull()
                val period = parts[1].toLongOrNull()
                if (quota != null && period != null && period > 0) {
                    return ((quota + period - 1) / period).toInt().coerceAtLeast(1)
                }
            }
        }
        val quota = readText(cgroupRoot.resolve("cpu").resolve("cpu.cfs_quota_us"))?.trim()?.toLongOrNull()
        val period = readText(cgroupRoot.resolve("cpu").resolve("cpu.cfs_period_us"))?.trim()?.toLongOrNull()
        if (quota != null && period != null && quota > 0 && period > 0) {
            return ((quota + period - 1) / period).toInt().coerceAtLeast(1)
        }
        return null
    }

    fun cgroupMemory(): Pair<Long, Long?>? {
        val current = readLong(cgroupRoot.resolve("memory.current"))
            ?: readLong(cgroupRoot.resolve("memory").resolve("memory.usage_in_bytes"))
            ?: return null
        val maxRaw = readText(cgroupRoot.resolve("memory.max"))?.trim()
            ?: readText(cgroupRoot.resolve("memory").resolve("memory.limit_in_bytes"))?.trim()
        val max = maxRaw?.takeIf { it != "max" }?.toLongOrNull()?.takeIf { it in 1 until Long.MAX_VALUE / 2 }
        return current to max
    }

    fun uptimeSeconds(): Double? {
        val first = readFirstLine(procRoot.resolve("uptime")) ?: return null
        return first.trim().split(Regex("\\s+")).firstOrNull()?.toDoubleOrNull()
    }

    fun loadAverage(): Double? {
        val first = readFirstLine(procRoot.resolve("loadavg")) ?: return null
        return first.trim().split(Regex("\\s+")).firstOrNull()?.toDoubleOrNull()
    }

    fun networkBytes(): Pair<Long, Long>? {
        val text = readText(procRoot.resolve("net").resolve("dev")) ?: return null
        return parseNetworkDev(text)
    }

    fun diskIoBytes(): Pair<Long, Long>? {
        val cgroup = readText(cgroupRoot.resolve("io.stat"))
        if (cgroup != null) {
            parseCgroupIo(cgroup)?.let { return it }
        }
        val diskstats = readText(procRoot.resolve("diskstats")) ?: return null
        return parseDiskstats(diskstats)
    }

    fun openFileCount(): Long? {
        val fd = procRoot.resolve("self").resolve("fd")
        if (!fd.isDirectory()) return null
        return try {
            Files.list(fd).use { it.count() }
        } catch (_: Exception) {
            null
        }
    }

    fun gpuAvailable(): Boolean = Files.isDirectory(Path.of("/dev/dri"))

    fun gpuBusyPercent(): Double? {
        val drm = Path.of("/sys/class/drm")
        if (!drm.isDirectory()) return null
        return try {
            Files.list(drm).use { stream ->
                stream.toList()
                    .mapNotNull { card ->
                        readText(card.resolve("device").resolve("gpu_busy_percent"))?.trim()?.toDoubleOrNull()
                            ?: readText(card.resolve("gt_busy_percent"))?.trim()?.toDoubleOrNull()
                    }
                    .maxOrNull()
            }
        } catch (_: Exception) {
            null
        }
    }

    fun processes(): List<LinuxProcessSample> {
        if (!procRoot.isDirectory()) return emptyList()
        return Files.list(procRoot).use { stream ->
            stream.toList()
                .mapNotNull { dir ->
                    val pid = dir.name.toLongOrNull() ?: return@mapNotNull null
                    if (!dir.isDirectory()) return@mapNotNull null
                    readProcess(pid, dir)
                }
        }
    }

    private fun readProcess(pid: Long, dir: Path): LinuxProcessSample? {
        val stat = parseStat(readText(dir.resolve("stat")) ?: return null) ?: return null
        val comm = readText(dir.resolve("comm"))?.trim().orEmpty().ifBlank { stat.comm }
        return LinuxProcessSample(
            pid = pid,
            name = comm,
            cpuTicks = stat.cpuTicks,
            memoryBytes = rssBytes(dir.resolve("status")),
            threads = stat.threads,
            startTicks = stat.startTicks,
        )
    }

    companion object {
        fun parseStat(line: String): ProcStat? {
            val start = line.indexOf('(')
            val end = line.lastIndexOf(')')
            if (start <= 0 || end <= start) return null
            val pid = line.substring(0, start).trim().toLongOrNull() ?: return null
            val comm = line.substring(start + 1, end)
            val rest = line.substring(end + 1).trim().split(Regex("\\s+"))
            val utime = rest.getOrNull(11)?.toLongOrNull() ?: return null
            val stime = rest.getOrNull(12)?.toLongOrNull() ?: return null
            return ProcStat(
                pid = pid,
                comm = comm,
                cpuTicks = utime + stime,
                threads = rest.getOrNull(17)?.toIntOrNull(),
                startTicks = rest.getOrNull(19)?.toLongOrNull(),
            )
        }

        private fun kbValue(line: String): Long? =
            line.substringAfter(':').trim().substringBefore(' ').toLongOrNull()

        fun parseNetworkDev(text: String): Pair<Long, Long>? {
            var rx = 0L
            var tx = 0L
            var found = false
            for (raw in text.lineSequence()) {
                val line = raw.trim()
                val colon = line.indexOf(':')
                if (colon <= 0) continue
                val name = line.substring(0, colon).trim()
                if (name == "lo") continue
                val parts = line.substring(colon + 1).trim().split(Regex("\\s+"))
                val receive = parts.getOrNull(0)?.toLongOrNull() ?: continue
                val transmit = parts.getOrNull(8)?.toLongOrNull() ?: continue
                rx += receive
                tx += transmit
                found = true
            }
            return if (found) rx to tx else null
        }

        fun parseCgroupIo(text: String): Pair<Long, Long>? {
            var read = 0L
            var write = 0L
            var found = false
            for (raw in text.lineSequence()) {
                val line = raw.trim()
                if (line.isEmpty()) continue
                val r = Regex("""rbytes=(\d+)""").find(line)?.groupValues?.get(1)?.toLongOrNull()
                val w = Regex("""wbytes=(\d+)""").find(line)?.groupValues?.get(1)?.toLongOrNull()
                if (r == null && w == null) continue
                read += r ?: 0L
                write += w ?: 0L
                found = true
            }
            return if (found) read to write else null
        }

        fun parseDiskstats(text: String): Pair<Long, Long>? {
            var read = 0L
            var write = 0L
            var found = false
            for (raw in text.lineSequence()) {
                val parts = raw.trim().split(Regex("\\s+"))
                if (parts.size < 10) continue
                val name = parts[2]
                if (name.startsWith("loop") || name.startsWith("ram") || name.startsWith("sr")) continue
                if (name.matches(Regex("""(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|xvd[a-z]+|mmcblk\d+)$"""))) {
                    val sectorsRead = parts[5].toLongOrNull() ?: continue
                    val sectorsWritten = parts[9].toLongOrNull() ?: continue
                    read += sectorsRead * 512
                    write += sectorsWritten * 512
                    found = true
                }
            }
            return if (found) read to write else null
        }
    }

    private fun rssBytes(status: Path): Long? {
        val text = readText(status) ?: return null
        val line = text.lineSequence().firstOrNull { it.startsWith("VmRSS:") } ?: return null
        val kb = kbValue(line) ?: return null
        return kb * 1024
    }

    private fun readLong(path: Path): Long? = readText(path)?.trim()?.toLongOrNull()

    private fun readFirstLine(path: Path): String? =
        readText(path)?.lineSequence()?.firstOrNull()

    private fun readText(path: Path): String? =
        try {
            if (path.isRegularFile()) path.readText() else null
        } catch (_: Exception) {
            null
        }
}
