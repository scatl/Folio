package com.scatl.folio.playback

import com.scatl.folio.library.LibraryQueryService
import com.scatl.folio.repository.AppUserRepository
import com.scatl.folio.repository.EpisodeRepository
import com.scatl.folio.repository.LibraryFileRepository
import com.scatl.folio.repository.SeasonRepository
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional

@Service
class NowPlayingService(
    private val sessions: PlaybackSessionService,
    private val users: AppUserRepository,
    private val files: LibraryFileRepository,
    private val episodes: EpisodeRepository,
    private val seasons: SeasonRepository,
    private val query: LibraryQueryService,
) {
    @Transactional(readOnly = true)
    fun list(): List<NowPlayingItemView> =
        sessions.watchSessions().map { session ->
            val file = files.findWithMatchById(session.fileId).orElse(null)
            val work = file?.work
            val card = work?.id?.let { runCatching { query.workCard(it) }.getOrNull() }
            val episode = file?.episode?.id?.let { episodes.findById(it).orElse(null) }
            val season = episode?.seasonId?.let { seasons.findById(it).orElse(null) }
            val username = users.findById(session.userId).orElse(null)?.username.orEmpty()
            NowPlayingItemView(
                id = session.id,
                username = username.ifBlank { "—" },
                fileId = session.fileId,
                workId = work?.id,
                title = card?.title?.takeIf { it.isNotBlank() }
                    ?: work?.originalTitle?.takeIf { it.isNotBlank() }
                    ?: session.fileName,
                subtitle = subtitle(season?.seasonNumber, episode?.episodeNumber, episode?.title, session.fileName, work != null),
                posterUrl = card?.posterUrl,
                adult = work?.adult,
                delivery = session.delivery,
                action = session.action,
                quality = session.quality,
                bitrateBps = session.bitrateBps,
                positionMs = session.positionMs,
                durationMs = session.durationMs ?: file?.durationMs,
                paused = session.paused,
                startedAt = session.startedAt,
                deviceName = session.deviceName,
            )
        }

    fun stop(id: String) {
        sessions.stopForAdmin(id)
    }

    private fun subtitle(
        seasonNumber: Int?,
        episodeNumber: Int?,
        episodeTitle: String?,
        fileName: String,
        matched: Boolean,
    ): String {
        if (seasonNumber != null && episodeNumber != null) {
            val label = "S${seasonNumber}E${episodeNumber}"
            val title = episodeTitle?.trim().orEmpty()
            return if (title.isEmpty()) label else "$label · $title"
        }
        return if (matched) "" else fileName
    }
}
