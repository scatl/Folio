package com.scatl.folio.dto

import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.NotNull
import jakarta.validation.constraints.Positive
import java.math.BigDecimal
import java.time.Instant

data class FileAccepted(val id: Long, val status: String)
data class FileView(
    val id: Long,
    val fileName: String,
    val locator: String,
    val status: String,
    val parsedTitle: String?,
    val parsedYear: Int?,
    val parsedSeason: Int?,
    val parsedEpisode: Int?,
    val parsedImdbId: String?,
    val confidence: BigDecimal?,
    val message: String?,
    val workId: Long?,
    val episodeId: Long?,
    val work: WorkSummary?,
)

data class AudioTrackView(
    val codec: String?,
    val channels: Int?,
    val language: String?,
    val bitrate: Long?,
    val sampleRate: Int? = null,
    val channelLayout: String? = null,
    val profile: String? = null,
)

data class SubtitleTrackView(
    val codec: String?,
    val language: String?,
)

data class EmbeddedSubtitleView(
    val index: Int,
    val codec: String?,
    val language: String?,
    val title: String?,
)

data class ExternalSubtitleListView(
    val folder: List<String>,
    val downloaded: List<String>,
)

data class ReviewFileRow(
    val id: Long,
    val fileName: String,
    val locator: String,
    val status: String,
    val parsedTitle: String?,
    val parsedYear: Int?,
    val parsedSeason: Int?,
    val parsedEpisode: Int?,
    val confidence: BigDecimal?,
    val message: String?,
    val fileSize: Long? = null,
    val sourceModifiedAt: Instant? = null,
    val container: String? = null,
    val durationMs: Long? = null,
    val videoCodec: String? = null,
    val videoWidth: Int? = null,
    val videoHeight: Int? = null,
    val videoFrameRate: Double? = null,
    val videoBitrate: Long? = null,
    val videoBitDepth: Int? = null,
    val videoDynamicRange: String? = null,
    val videoProfile: String? = null,
    val videoPixelFormat: String? = null,
    val audioTracks: List<AudioTrackView> = emptyList(),
    val subtitleTracks: List<SubtitleTrackView> = emptyList(),
)

data class MatchCandidateView(
    val provider: String,
    val kind: String,
    val externalId: String,
    val title: String?,
    val originalTitle: String?,
    val year: Int?,
    val overview: String?,
    val posterUrl: String?,
    val score: Double,
)

data class ManualMatchRequest(
    @field:NotBlank(message = "error.empty")
    val kind: String,
    @field:NotNull(message = "error.empty")
    @field:Positive(message = "error.mustBePositive")
    val tmdbId: Long,
    val year: Int? = null,
    val season: Int? = null,
    val episode: Int? = null,
    /** `work`：把当前作品下的分集按各自文件名里的季、集改挂。空或 `file` 只改这一个文件。 */
    val scope: String? = null,
    /** 显式多文件挂载（勾选）；须与路径 id 同属一个剧文件夹。 */
    val fileIds: List<Long>? = null,
)

data class ManualMatchResult(
    val fileId: Long,
    val workId: Long?,
    val status: String,
)
data class VideoDetail(
    val id: Long,
    val fileName: String,
    val locator: String,
    val status: String,
    val parsedTitle: String?,
    val parsedYear: Int?,
    val parsedSeason: Int?,
    val parsedEpisode: Int?,
    val parsedImdbId: String?,
    val confidence: BigDecimal?,
    val message: String?,
    val episodeId: Long?,
    val work: WorkView?,
)
