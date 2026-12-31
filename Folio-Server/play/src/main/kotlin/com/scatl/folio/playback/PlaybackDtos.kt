package com.scatl.folio.playback

import jakarta.validation.constraints.Min
import jakarta.validation.constraints.NotNull

data class WorkWatchRequest(
    @field:NotNull
    val watched: Boolean?,
)

data class WorkWatchView(
    val workId: Long,
    val watchState: String,
)

data class PlaybackLiveSessionView(
    val id: String,
    val fileId: Long,
    val fileName: String,
    val action: String,
    val hardware: String,
    val pid: Long?,
    val alive: Boolean,
)

data class PlaybackWatchSession(
    val id: String,
    val userId: Long,
    val fileId: Long,
    val fileName: String,
    val delivery: String,
    val action: String,
    val quality: String,
    val bitrateBps: Long?,
    val hardware: String?,
    val positionMs: Long,
    val durationMs: Long?,
    val paused: Boolean,
    val startedAt: String,
    val deviceName: String? = null,
)

data class PlaybackHeartbeatRequest(
    @field:Min(0)
    val positionMs: Long? = null,
    val paused: Boolean? = null,
)

data class PlaybackHeartbeatView(
    val active: Boolean,
    val reason: String? = null,
)

data class NowPlayingItemView(
    val id: String,
    val username: String,
    val fileId: Long,
    val workId: Long?,
    val title: String,
    val subtitle: String,
    val posterUrl: String?,
    val adult: Boolean?,
    val delivery: String,
    val action: String,
    val quality: String,
    val bitrateBps: Long?,
    val positionMs: Long,
    val durationMs: Long?,
    val paused: Boolean,
    val startedAt: String,
    val deviceName: String? = null,
)

data class PlaybackProgressEvent(
    val workId: Long,
    val username: String,
)

data class PlaybackProgressUpsertRequest(
    @field:NotNull
    @field:Min(1)
    val libraryFileId: Long,
    @field:NotNull
    @field:Min(0)
    val positionMs: Long,
    @field:Min(0)
    val durationMs: Long? = null,
)

data class PlaybackProgressView(
    val libraryFileId: Long,
    val workId: Long?,
    val episodeId: Long?,
    val fileName: String? = null,
    val positionMs: Long,
    val durationMs: Long?,
    val completed: Boolean,
    val resumePositionMs: Long?,
    val updatedAt: String,
    val seasonNumber: Int? = null,
    val episodeNumber: Int? = null,
    val episodeTitle: String? = null,
)

data class PlaybackOpenRequest(
    val quality: String? = null,
    val bandwidthBps: Long? = null,
    val network: String? = null,
    val audioIndex: Int? = null,
    val startMs: Long? = null,
    val directContainers: List<String>? = null,
    val videoCodecs: List<String>? = null,
    val audioCodecs: List<String>? = null,
    val maxAudioChannels: Int? = null,
    val hdr: Boolean? = null,
)

data class PlaybackOpenView(
    val sessionId: String?,
    val delivery: String,
    val action: String,
    val url: String,
    val startMs: Long,
    val appliedQuality: String,
    val durationMs: Long? = null,
    val sourceHeight: Int? = null,
)

data class PlaybackSeekRequest(
    @field:Min(0)
    val positionMs: Long,
)

data class PlaybackConfigView(
    val remoteQuality: String,
    val videoTranscodeEnabled: Boolean,
)

data class ContinueWatchView(
    val workId: Long,
    val workTitle: String,
    val kind: String,
    val posterUrl: String?,
    val libraryFileId: Long,
    val fileName: String? = null,
    val positionMs: Long,
    val durationMs: Long?,
    val completed: Boolean,
    val resumePositionMs: Long?,
    val progressRatio: Double,
    val seasonNumber: Int?,
    val episodeNumber: Int?,
    val episodeTitle: String?,
    val subtitle: String,
    val adult: Boolean? = null,
)
