package com.scatl.folio.playback

import com.scatl.folio.auth.LibraryAccessService
import com.scatl.folio.config.FolioProperties
import com.scatl.folio.library.MediaProbeService
import com.scatl.folio.repository.LibraryFileRepository
import com.scatl.folio.settings.FolioSettings
import jakarta.annotation.PostConstruct
import jakarta.annotation.PreDestroy
import org.slf4j.LoggerFactory
import org.springframework.http.HttpStatus
import org.springframework.scheduling.annotation.Scheduled
import org.springframework.stereotype.Service
import org.springframework.web.server.ResponseStatusException
import java.nio.file.Files
import java.nio.file.Path
import java.time.Instant
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import kotlin.io.path.exists
import kotlin.io.path.readText

@Service
class PlaybackSessionService(
    private val access: LibraryAccessService,
    private val files: LibraryFileRepository,
    private val probe: MediaProbeService,
    private val settings: FolioSettings,
    private val properties: FolioProperties,
    private val progress: PlaybackProgressService,
) {
    private val log = LoggerFactory.getLogger(javaClass)
    private val sessions = ConcurrentHashMap<String, LiveSession>()
    private val ended = ConcurrentHashMap<String, EndedSession>()
    private val ffmpegInfo by lazy { probeFfmpeg() }

    fun config(): PlaybackConfigView {
        val current = settings.current()
        return PlaybackConfigView(current.remoteQuality, current.transcodeVideoEnabled)
    }

    fun transcodeDirectory(): Path = root()

    fun liveSessions(): List<PlaybackLiveSessionView> =
        sessions.values.filter { it.delivery == PlaybackDelivery.HLS }.map { session ->
            val process = session.process
            PlaybackLiveSessionView(
                id = session.id,
                fileId = session.fileId,
                fileName = Path.of(session.input).fileName?.toString() ?: session.input,
                action = session.action.name.lowercase(),
                hardware = hardwareOf(process),
                pid = process?.pid(),
                alive = process?.isAlive == true,
            )
        }.sortedWith(compareBy({ it.fileName }, { it.id }))

    fun watchSessions(): List<PlaybackWatchSession> =
        sessions.values.map { session ->
            PlaybackWatchSession(
                id = session.id,
                userId = session.userId,
                fileId = session.fileId,
                fileName = Path.of(session.input).fileName?.toString() ?: session.input,
                delivery = session.delivery.name.lowercase(),
                action = session.action.name.lowercase(),
                quality = session.choice.appliedQuality,
                bitrateBps = session.bitrateBps,
                hardware = if (session.delivery == PlaybackDelivery.HLS) hardwareOf(session.process) else null,
                positionMs = session.positionMs,
                durationMs = session.durationMs,
                paused = session.paused,
                startedAt = session.startedAt.toString(),
                deviceName = session.deviceName,
            )
        }.sortedByDescending { it.startedAt }

    fun heartbeat(username: String, id: String, body: PlaybackHeartbeatRequest): PlaybackHeartbeatView {
        val userId = progress.requireUserId(username)
        val session = sessions[id]
        if (session == null) {
            val end = ended[id]
            val reason = if (end != null && end.userId == userId) end.reason else null
            return PlaybackHeartbeatView(active = false, reason = reason)
        }
        if (session.userId != userId) return PlaybackHeartbeatView(active = false)
        session.lastAccess = Instant.now()
        body.positionMs?.let { session.positionMs = it.coerceAtLeast(0) }
        body.paused?.let { session.paused = it }
        return PlaybackHeartbeatView(active = true)
    }

    fun noteProgress(username: String, fileId: Long, positionMs: Long) {
        val userId = runCatching { progress.requireUserId(username) }.getOrNull() ?: return
        sessions.values
            .filter { it.userId == userId && it.fileId == fileId }
            .forEach { session ->
                session.lastAccess = Instant.now()
                session.positionMs = positionMs.coerceAtLeast(0)
                session.paused = false
            }
    }

    fun stopForAdmin(id: String) {
        if (sessions[id] == null) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.playbackSessionGone")
        }
        discard(id, "admin")
    }

    private fun hardwareOf(process: Process?): String {
        val text = process?.info()?.arguments()?.orElse(null)?.joinToString(" ").orEmpty().lowercase()
        return when {
            text.contains("qsv") -> "qsv"
            text.contains("vaapi") -> "vaapi"
            else -> "software"
        }
    }

    fun open(
        username: String,
        fileId: Long,
        body: PlaybackOpenRequest,
        deviceId: String? = null,
        deviceName: String? = null,
    ): PlaybackOpenView {
        access.requireFileReadable(fileId)
        val userId = progress.requireUserId(username)
        val device = deviceId?.trim()?.takeIf { it.isNotEmpty() }
        discardConflicts(userId, device, fileId)
        val file = loadFile(fileId)
        val choice = decide(file, body)
        if (choice.failure != null) {
            throw ResponseStatusException(HttpStatus.CONFLICT, choice.failure)
        }
        val startMs = body.startMs?.coerceAtLeast(0) ?: 0
        log.info(
            "播放决策 fileId={} quality={} applied={} action={} toneMap={} startMs={} container={} video={} range={} clientVideo={} clientHdr={}",
            fileId,
            body.quality,
            choice.appliedQuality,
            choice.action,
            choice.toneMap,
            startMs,
            file.mediaContainer,
            file.videoCodec,
            file.videoDynamicRange,
            body.videoCodecs,
            body.hdr,
        )
        if (choice.delivery == PlaybackDelivery.DIRECT) {
            val id = UUID.randomUUID().toString()
            sessions[id] = LiveSession(
                id = id,
                userId = userId,
                fileId = fileId,
                input = file.locator,
                dir = null,
                delivery = PlaybackDelivery.DIRECT,
                action = choice.action,
                choice = choice,
                durationMs = file.durationMs,
                sourceHeight = file.videoHeight,
                startMs = 0,
                bitrateBps = bitrateOf(file, choice),
                positionMs = startMs,
                deviceId = device,
                deviceName = deviceName?.trim()?.takeIf { it.isNotEmpty() },
            )
            return PlaybackOpenView(
                sessionId = id,
                delivery = "direct",
                action = choice.action.name.lowercase(),
                url = "/api/library/files/$fileId/content",
                startMs = 0,
                appliedQuality = choice.appliedQuality,
                durationMs = file.durationMs,
                sourceHeight = file.videoHeight,
            )
        }
        if (choice.action == PlaybackAction.VIDEO && !reserveVideoSlot()) {
            reapIdle()
            if (!reserveVideoSlot()) {
                throw ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "error.transcodeBusy")
            }
        }
        val id = UUID.randomUUID().toString()
        val dir = root().resolve(id)
        Files.createDirectories(dir)
        val session = LiveSession(
            id = id,
            userId = userId,
            fileId = fileId,
            input = file.locator,
            dir = dir,
            delivery = PlaybackDelivery.HLS,
            action = choice.action,
            choice = choice,
            durationMs = file.durationMs,
            sourceHeight = file.videoHeight,
            startMs = startMs,
            bitrateBps = bitrateOf(file, choice),
            positionMs = startMs,
            deviceId = device,
            deviceName = deviceName?.trim()?.takeIf { it.isNotEmpty() },
        )
        sessions[id] = session
        try {
            if (!launch(session)) {
                discard(id)
                throw ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "error.transcodeFailed")
            }
        } catch (error: ResponseStatusException) {
            discard(id)
            throw error
        } catch (error: Exception) {
            log.warn("转码启动失败 fileId={}", fileId, error)
            discard(id)
            throw ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "error.transcodeFailed")
        }
        return PlaybackOpenView(
            sessionId = id,
            delivery = "hls",
            action = choice.action.name.lowercase(),
            url = "/api/playback/sessions/$id/index.m3u8",
            startMs = startMs,
            appliedQuality = choice.appliedQuality,
            durationMs = file.durationMs,
            sourceHeight = file.videoHeight,
        )
    }

    fun seek(id: String, positionMs: Long): PlaybackOpenView {
        val session = sessions[id] ?: throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        val dir = session.dir
        if (session.delivery != PlaybackDelivery.HLS || dir == null) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.playbackDirectSeek")
        }
        synchronized(session) {
            stopProcess(session)
            clearDir(dir)
            session.startMs = positionMs.coerceAtLeast(0)
            session.positionMs = session.startMs
            session.lastAccess = Instant.now()
            session.paused = false
            if (!launch(session)) {
                throw ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "error.transcodeFailed")
            }
            return PlaybackOpenView(
                sessionId = id,
                delivery = "hls",
                action = session.action.name.lowercase(),
                url = "/api/playback/sessions/$id/index.m3u8",
                startMs = session.startMs,
                appliedQuality = session.choice.appliedQuality,
                durationMs = session.durationMs,
                sourceHeight = session.sourceHeight,
            )
        }
    }

    fun resolve(id: String, name: String): Path {
        if (!FILE_NAME.matches(name)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.empty")
        }
        val session = sessions[id] ?: throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        val dir = session.dir ?: throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        session.lastAccess = Instant.now()
        val path = dir.resolve(name)
        if (!Files.isRegularFile(path)) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        }
        return path
    }

    fun close(id: String) {
        discard(id)
    }

    @PostConstruct
    fun cleanLeftovers() {
        val path = runCatching { root() }.getOrNull() ?: return
        Files.list(path).use { stream ->
            stream.filter { Files.isDirectory(it) }.forEach { dir ->
                runCatching { dirDelete(dir) }
            }
        }
    }

    @Scheduled(fixedDelay = 20_000)
    fun reapIdle() {
        val cutoff = Instant.now().minusSeconds(IDLE_SECONDS)
        sessions.values.filter { it.lastAccess.isBefore(cutoff) }.forEach { discard(it.id, "idle") }
        val expireBefore = Instant.now().minusSeconds(ENDED_KEEP_SECONDS)
        ended.entries.removeIf { it.value.endedAt.isBefore(expireBefore) }
    }

    @PreDestroy
    fun shutdown() {
        sessions.keys.toList().forEach { discard(it) }
    }

    private fun decide(file: com.scatl.folio.entity.LibraryFile, body: PlaybackOpenRequest): PlaybackChoice {
        val current = settings.current()
        val audio = probe.decodeAudio(file.audioTracks).map { PlaybackAudio(it.codec, it.channels) }
        val media = PlaybackMedia(
            container = file.mediaContainer ?: probe.containerOf(file.fileName),
            videoCodec = file.videoCodec,
            videoHeight = file.videoHeight,
            videoBitrate = file.videoBitrate,
            dynamicRange = file.videoDynamicRange,
            audio = audio,
        )
        return PlaybackDecision.decide(
            media,
            PlaybackClient(
                directContainers = body.directContainers.orEmpty().toSet(),
                videoCodecs = body.videoCodecs.orEmpty().toSet(),
                audioCodecs = body.audioCodecs.orEmpty().toSet(),
                maxAudioChannels = body.maxAudioChannels ?: 2,
                hdr = body.hdr == true,
            ),
            PlaybackRequest(body.quality, body.bandwidthBps, body.network, body.audioIndex ?: 0),
            TranscodePolicy(current.transcodeVideoEnabled, current.remoteQuality),
        )
    }

    private fun loadFile(fileId: Long): com.scatl.folio.entity.LibraryFile {
        val existing = files.findById(fileId).orElseThrow {
            ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        }
        if (existing.probedAt != null) return existing
        probe.probeAndSave(fileId)
        return files.findById(fileId).orElseThrow {
            ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        }
    }

    private fun launch(session: LiveSession): Boolean {
        if (!Files.isRegularFile(Path.of(session.input))) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        }
        val info = ffmpegInfo
        val hardware = PlaybackCommands.selectHardware(settings.current().transcodeHw, info.qsv, info.vaapi, info.dri)
        val attempts = PlaybackCommands.attempts(
            info.binary,
            session.input,
            session.startMs / 1000.0,
            session.choice,
            hardware,
            info.zscale,
        )
        val dir = session.dir ?: return false
        for (args in attempts) {
            clearDir(dir)
            val started = System.nanoTime()
            val process = ProcessBuilder(args)
                .directory(dir.toFile())
                .redirectError(ProcessBuilder.Redirect.appendTo(dir.resolve("ffmpeg.log").toFile()))
                .start()
            session.process = process
            log.info("转码启动 fileId={} session={} args={}", session.fileId, session.id, args.joinToString(" "))
            val timeout = if (session.action == PlaybackAction.VIDEO) VIDEO_START_SECONDS else START_SECONDS
            if (waitForPlaylist(process, dir, timeout)) {
                log.info(
                    "转码已出片 fileId={} session={} elapsedMs={}",
                    session.fileId,
                    session.id,
                    elapsedMs(started),
                )
                return true
            }
            val alive = process.isAlive
            val exit = if (alive) null else runCatching { process.exitValue() }.getOrNull()
            val stderr = logTail(dir.resolve("ffmpeg.log"))
            stopProcess(session)
            log.warn(
                "转码未出片 fileId={} session={} elapsedMs={} alive={} exit={} stderr={}",
                session.fileId,
                session.id,
                elapsedMs(started),
                alive,
                exit,
                stderr.ifBlank { "(empty)" },
            )
        }
        return false
    }

    private fun elapsedMs(startedNanos: Long): Long =
        TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - startedNanos)

    private fun logTail(path: Path, maxChars: Int = 2_000): String {
        if (!Files.isRegularFile(path)) return ""
        val text = runCatching { path.readText() }.getOrDefault("").trim()
        if (text.length <= maxChars) return text
        return text.takeLast(maxChars)
    }

    private fun waitForPlaylist(process: Process, dir: Path, timeoutSeconds: Long): Boolean {
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(timeoutSeconds)
        val playlist = dir.resolve("index.m3u8")
        while (System.nanoTime() < deadline) {
            if (playlistReady(playlist)) return true
            if (!process.isAlive) return playlistReady(playlist)
            Thread.sleep(200)
        }
        return playlistReady(playlist)
    }

    private fun playlistReady(playlist: Path): Boolean {
        if (!playlist.exists()) return false
        return runCatching { playlist.readText().contains("#EXTINF") }.getOrDefault(false)
    }

    private fun reserveVideoSlot(): Boolean {
        val limit = settings.current().transcodeMaxVideo.coerceAtLeast(1)
        val active = sessions.values.count { it.action == PlaybackAction.VIDEO && it.process?.isAlive == true }
        return active < limit
    }

    private fun discardConflicts(userId: Long, deviceId: String?, fileId: Long) {
        sessions.values
            .filter { session ->
                session.userId == userId && (
                    session.fileId == fileId ||
                        if (deviceId == null) session.deviceId.isNullOrBlank() else session.deviceId == deviceId
                    )
            }
            .map { it.id }
            .toList()
            .forEach { discard(it, "replaced") }
    }

    private fun discard(id: String, reason: String = "closed") {
        val session = sessions.remove(id) ?: return
        ended[id] = EndedSession(session.userId, reason, Instant.now())
        log.info("转码结束 fileId={} session={} reason={}", session.fileId, id, reason)
        synchronized(session) {
            stopProcess(session)
            session.dir?.let { dir -> runCatching { dirDelete(dir) } }
        }
    }

    private fun bitrateOf(file: com.scatl.folio.entity.LibraryFile, choice: PlaybackChoice): Long? {
        val target = choice.targetVideoBitrate?.takeIf { it > 0 }
        if (choice.action == PlaybackAction.VIDEO && target != null) return target
        return file.videoBitrate?.takeIf { it > 0 }
    }

    private fun stopProcess(session: LiveSession) {
        val process = session.process ?: return
        session.process = null
        if (!process.isAlive) return
        process.destroy()
        if (!process.waitFor(2, TimeUnit.SECONDS)) process.destroyForcibly()
    }

    private fun clearDir(dir: Path) {
        if (!Files.isDirectory(dir)) return
        Files.list(dir).use { stream ->
            stream.forEach { path ->
                if (Files.isDirectory(path)) dirDelete(path) else Files.deleteIfExists(path)
            }
        }
    }

    private fun dirDelete(dir: Path) {
        if (!Files.exists(dir)) return
        Files.walk(dir).use { stream ->
            stream.sorted(Comparator.reverseOrder()).forEach { Files.deleteIfExists(it) }
        }
    }

    private fun root(): Path {
        val configured = properties.transcode.dir.trim()
        val path = if (configured.isNotEmpty()) {
            Path.of(configured)
        } else if (Files.isDirectory(Path.of("/data"))) {
            Path.of("/data/transcode")
        } else {
            Path.of(System.getProperty("java.io.tmpdir"), "folio-transcode")
        }
        Files.createDirectories(path)
        return path
    }

    private fun probeFfmpeg(): FfmpegInfo {
        val binary = properties.library.ffmpeg.trim().ifBlank { "ffmpeg" }
        val encoders = runCapture(binary, "-hide_banner", "-encoders")
        val filters = runCapture(binary, "-hide_banner", "-filters")
        if (encoders == null) {
            log.warn("未找到 ffmpeg：{}", binary)
        }
        return FfmpegInfo(
            binary = binary,
            qsv = encoders?.contains("h264_qsv") == true,
            vaapi = encoders?.contains("h264_vaapi") == true,
            zscale = filters?.contains("zscale") == true,
            dri = Files.isDirectory(Path.of("/dev/dri")),
        )
    }

    private fun runCapture(vararg command: String): String? =
        runCatching {
            val process = ProcessBuilder(*command).redirectErrorStream(true).start()
            val text = process.inputStream.bufferedReader().readText()
            process.waitFor(15, TimeUnit.SECONDS)
            text
        }.getOrNull()

    private class LiveSession(
        val id: String,
        val userId: Long,
        val fileId: Long,
        val input: String,
        val dir: Path?,
        val delivery: PlaybackDelivery,
        val action: PlaybackAction,
        val choice: PlaybackChoice,
        val durationMs: Long?,
        val sourceHeight: Int?,
        var startMs: Long,
        val bitrateBps: Long?,
        var positionMs: Long,
        val deviceId: String? = null,
        val deviceName: String? = null,
    ) {
        var process: Process? = null
        var paused: Boolean = false
        val startedAt: Instant = Instant.now()
        @Volatile var lastAccess: Instant = Instant.now()
    }

    private data class EndedSession(
        val userId: Long,
        val reason: String,
        val endedAt: Instant,
    )

    private data class FfmpegInfo(
        val binary: String,
        val qsv: Boolean,
        val vaapi: Boolean,
        val zscale: Boolean,
        val dri: Boolean,
    )

    companion object {
        private const val IDLE_SECONDS = 120L
        private const val ENDED_KEEP_SECONDS = 300L
        private const val START_SECONDS = 25L
        private const val VIDEO_START_SECONDS = 90L
        private val FILE_NAME = Regex("^(index\\.m3u8|init\\.mp4|seg_\\d+\\.m4s)$")
    }
}
