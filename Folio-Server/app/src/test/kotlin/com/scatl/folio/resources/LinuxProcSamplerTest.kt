package com.scatl.folio.resources

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.nio.file.Files
import java.nio.file.Path

class LinuxProcSamplerTest {
    @TempDir
    lateinit var root: Path

    @Test
    fun parseStatReadsCpuAndThreads() {
        val parsed = LinuxProcSampler.parseStat(
            "42 (java) S 1 42 42 0 -1 4194560 100 0 0 0 12 8 0 0 20 0 37 0 900 0 0",
        )
        assertNotNull(parsed)
        assertEquals(42, parsed!!.pid)
        assertEquals("java", parsed.comm)
        assertEquals(20, parsed.cpuTicks)
        assertEquals(37, parsed.threads)
        assertEquals(900, parsed.startTicks)
    }

    @Test
    fun parseStatAllowsSpacesInComm() {
        val parsed = LinuxProcSampler.parseStat(
            "7 (my proc) S 1 7 7 0 -1 0 0 0 0 0 3 4 0 0 20 0 2 0 50 0 0",
        )
        assertEquals("my proc", parsed?.comm)
        assertEquals(7, parsed?.cpuTicks)
    }

    @Test
    fun readsHostCpuMemoryAndProcess() {
        val proc = root.resolve("proc")
        Files.createDirectories(proc.resolve("42"))
        Files.writeString(
            proc.resolve("stat"),
            "cpu  10 0 10 80 0 0 0 0 0 0\ncpu0 10 0 10 80 0 0 0 0 0 0\n",
        )
        Files.writeString(
            proc.resolve("meminfo"),
            "MemTotal:       1000 kB\nMemAvailable:    250 kB\n",
        )
        Files.writeString(proc.resolve("uptime"), "120.5 10.0\n")
        Files.writeString(
            proc.resolve("42").resolve("stat"),
            "42 (ffmpeg) S 1 42 42 0 -1 0 0 0 0 0 30 10 0 0 20 0 4 0 200 0 0",
        )
        Files.writeString(proc.resolve("42").resolve("comm"), "ffmpeg\n")
        Files.writeString(proc.resolve("42").resolve("status"), "Name:\tffmpeg\nVmRSS:\t  2048 kB\n")

        val sampler = LinuxProcSampler(procRoot = proc, cgroupRoot = root.resolve("cgroup"))
        val cpu = sampler.hostCpuTimes()
        assertEquals(80, cpu?.idle)
        assertEquals(100, cpu?.total)
        assertEquals(750L * 1024 to 1000L * 1024, sampler.hostMemory())
        assertEquals(120.5, sampler.uptimeSeconds())
        val process = sampler.processes().single()
        assertEquals(42, process.pid)
        assertEquals("ffmpeg", process.name)
        assertEquals(40, process.cpuTicks)
        assertEquals(2048L * 1024, process.memoryBytes)
        assertEquals(4, process.threads)
    }

    @Test
    fun parseNetworkIgnoresLoopback() {
        val parsed = LinuxProcSampler.parseNetworkDev(
            """
            Inter-|   Receive                                                |  Transmit
             face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
                lo: 100 1 0 0 0 0 0 0 200 1 0 0 0 0 0 0
              eth0: 1000 1 0 0 0 0 0 0 4000 1 0 0 0 0 0 0
            """.trimIndent(),
        )
        assertEquals(1000L to 4000L, parsed)
    }

    @Test
    fun parseCgroupIoSumsDevices() {
        val parsed = LinuxProcSampler.parseCgroupIo(
            "8:0 rbytes=100 wbytes=40 rios=1 wios=1\n8:16 rbytes=20 wbytes=10 rios=1 wios=1\n",
        )
        assertEquals(120L to 50L, parsed)
    }
}
