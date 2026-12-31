package com.scatl.folio.playback

import com.scatl.folio.auth.DeviceService
import jakarta.servlet.http.HttpServletRequest
import jakarta.validation.Valid
import org.springframework.security.core.Authentication
import org.springframework.validation.annotation.Validated
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController
import jakarta.servlet.http.HttpServletResponse
import org.springframework.http.HttpHeaders
import java.nio.file.Files

@Validated
@RestController
@RequestMapping("/api/playback")
class PlaybackController(
    private val playback: PlaybackProgressService,
    private val sessions: PlaybackSessionService,
    private val nowPlaying: NowPlayingService,
    private val devices: DeviceService,
) {
    @GetMapping("/now")
    fun now(): List<NowPlayingItemView> = nowPlaying.list()

    @DeleteMapping("/now/{id}")
    fun stopNow(@PathVariable id: String): Map<String, Boolean> {
        nowPlaying.stop(id)
        return mapOf("stopped" to true)
    }
    @GetMapping("/config")
    fun config(): PlaybackConfigView = sessions.config()

    @PostMapping("/sessions")
    fun open(
        authentication: Authentication,
        request: HttpServletRequest,
        @RequestParam fileId: Long,
        @Valid @RequestBody body: PlaybackOpenRequest,
    ): PlaybackOpenView {
        val userId = playback.requireUserId(authentication.name)
        val session = request.getSession(false)
        val deviceId = session?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String
        val deviceName = devices.displayName(
            userId,
            deviceId,
            request.getHeader(DeviceService.DEVICE_NAME_HEADER),
        )
        return sessions.open(authentication.name, fileId, body, deviceId, deviceName)
    }

    @PostMapping("/sessions/{id}/seek")
    fun seek(
        @PathVariable id: String,
        @Valid @RequestBody body: PlaybackSeekRequest,
    ): PlaybackOpenView = sessions.seek(id, body.positionMs)

    @PostMapping("/sessions/{id}/heartbeat")
    fun heartbeat(
        authentication: Authentication,
        @PathVariable id: String,
        @Valid @RequestBody body: PlaybackHeartbeatRequest,
    ): PlaybackHeartbeatView = sessions.heartbeat(authentication.name, id, body)

    @DeleteMapping("/sessions/{id}")
    fun close(@PathVariable id: String): Map<String, Boolean> {
        sessions.close(id)
        return mapOf("closed" to true)
    }

    @GetMapping("/sessions/{id}/{name}")
    fun media(
        @PathVariable id: String,
        @PathVariable name: String,
        response: HttpServletResponse,
    ) {
        val path = sessions.resolve(id, name)
        response.contentType = when {
            name.endsWith(".m3u8") -> "application/vnd.apple.mpegurl"
            else -> "video/mp4"
        }
        response.setHeader(HttpHeaders.CACHE_CONTROL, "no-cache")
        response.setContentLengthLong(Files.size(path))
        Files.newInputStream(path).use { input -> input.transferTo(response.outputStream) }
    }

    @PutMapping("/progress")
    fun upsert(
        authentication: Authentication,
        @Valid @RequestBody body: PlaybackProgressUpsertRequest,
    ): PlaybackProgressView {
        val view = playback.upsert(authentication.name, body)
        sessions.noteProgress(authentication.name, body.libraryFileId, body.positionMs)
        return view
    }

    @GetMapping("/progress")
    fun getForFile(
        authentication: Authentication,
        @RequestParam libraryFileId: Long,
    ): PlaybackProgressView? = playback.getForFile(authentication.name, libraryFileId)

    @GetMapping("/progress/work/{workId}")
    fun latestForWork(
        authentication: Authentication,
        @PathVariable workId: Long,
    ): PlaybackProgressView? = playback.latestForWork(authentication.name, workId)

    @GetMapping("/works/{workId}")
    fun workWatch(
        authentication: Authentication,
        @PathVariable workId: Long,
    ): WorkWatchView = playback.workWatch(authentication.name, workId)

    @PutMapping("/works/{workId}")
    fun setWorkWatch(
        authentication: Authentication,
        @PathVariable workId: Long,
        @Valid @RequestBody body: WorkWatchRequest,
    ): WorkWatchView = playback.setWorkWatched(authentication.name, workId, body.watched == true)

    @GetMapping("/continue")
    fun continueWatching(
        authentication: Authentication,
        @RequestParam(defaultValue = "20") limit: Int,
    ): List<ContinueWatchView> = playback.continueWatching(authentication.name, limit)
}
