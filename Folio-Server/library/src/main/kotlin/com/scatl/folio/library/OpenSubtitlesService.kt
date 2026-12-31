package com.scatl.folio.library

import com.scatl.folio.auth.LibraryAccessService
import com.scatl.folio.catalog.ExternalProvider
import com.scatl.folio.catalog.OwnerType
import com.scatl.folio.catalog.WorkKind
import com.scatl.folio.dto.OpenSubtitlesDownloadView
import com.scatl.folio.dto.OpenSubtitlesSearchHit
import com.scatl.folio.dto.OpenSubtitlesSearchView
import com.scatl.folio.dto.OpenSubtitlesSessionView
import com.scatl.folio.entity.LibraryFile
import com.scatl.folio.entity.OpenSubtitlesSession
import com.scatl.folio.i18n.I18nKeys
import com.scatl.folio.provider.OpenSubtitlesAuthException
import com.scatl.folio.provider.OpenSubtitlesClient
import com.scatl.folio.provider.OpenSubtitlesHttpException
import com.scatl.folio.provider.OpenSubtitlesQuotaException
import com.scatl.folio.provider.ProviderException
import com.scatl.folio.repository.ExternalIdRepository
import com.scatl.folio.repository.LibraryFileRepository
import com.scatl.folio.repository.OpenSubtitlesSessionRepository
import com.scatl.folio.repository.SeasonRepository
import com.scatl.folio.settings.FolioSettings
import org.slf4j.LoggerFactory
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.time.Instant
import java.time.temporal.ChronoUnit

@Service
class OpenSubtitlesService(
    private val settings: FolioSettings,
    private val client: OpenSubtitlesClient,
    private val libraryAccess: LibraryAccessService,
    private val files: LibraryFileRepository,
    private val seasons: SeasonRepository,
    private val externalIds: ExternalIdRepository,
    private val sessions: OpenSubtitlesSessionRepository,
    private val subtitles: ExternalSubtitleService,
) {
    private val log = LoggerFactory.getLogger(javaClass)

    fun search(fileId: Long, languageRaw: String?): OpenSubtitlesSearchView {
        requireKey()
        libraryAccess.requireFileReadable(fileId)
        val language = OpenSubtitlesLanguages.osCode(languageRaw)
        val file = files.findWithMatchById(fileId)
            .orElseThrow { ResponseStatusException(HttpStatus.NOT_FOUND, I18nKeys.Error.fileNotFound) }
        val query = lookup(file)
        val items = try {
            client.search(query, language)
        } catch (ex: OpenSubtitlesAuthException) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.openSubtitlesNotConfigured)
        } catch (ex: OpenSubtitlesHttpException) {
            log.warn("OpenSubtitles 搜索失败 fileId={}: {}", fileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesSearchFailed)
        } catch (ex: ProviderException) {
            log.warn("OpenSubtitles 搜索失败 fileId={}: {}", fileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesSearchFailed)
        } catch (ex: RuntimeException) {
            log.warn("OpenSubtitles 搜索失败 fileId={}: {}", fileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesUnreachable)
        }
        val hits = items
            .distinctBy { it.fileId }
            .take(40)
            .map {
                OpenSubtitlesSearchHit(
                    fileId = it.fileId,
                    language = it.language,
                    title = it.title,
                    releaseName = it.releaseName,
                    downloadCount = it.downloadCount,
                    hearingImpaired = it.hearingImpaired,
                    fileName = it.fileName,
                )
            }
        return OpenSubtitlesSearchView(language = language, items = hits)
    }

    fun download(libraryFileId: Long, osFileId: Long, language: String?): OpenSubtitlesDownloadView {
        requireKey()
        libraryAccess.requireFileReadable(libraryFileId)
        val userId = libraryAccess.requireUserId()
        val session = validSession(userId)
        return try {
            saveDownload(
                libraryFileId,
                osFileId,
                language,
                client.requestDownload(osFileId, token = null, baseUrl = OpenSubtitlesClient.DEFAULT_BASE),
            )
        } catch (ex: OpenSubtitlesQuotaException) {
            if (session == null) {
                OpenSubtitlesDownloadView(loginRequired = true)
            } else {
                downloadWithSession(userId, libraryFileId, osFileId, language, session)
            }
        } catch (ex: OpenSubtitlesAuthException) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.openSubtitlesNotConfigured)
        } catch (ex: OpenSubtitlesHttpException) {
            log.warn("OpenSubtitles 下载失败 fileId={} osFileId={}: {}", libraryFileId, osFileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesDownloadFailed)
        } catch (ex: ProviderException) {
            log.warn("OpenSubtitles 下载失败 fileId={} osFileId={}: {}", libraryFileId, osFileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesDownloadFailed)
        } catch (ex: ResponseStatusException) {
            throw ex
        } catch (ex: RuntimeException) {
            log.warn("OpenSubtitles 下载失败 fileId={} osFileId={}: {}", libraryFileId, osFileId, ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesUnreachable)
        }
    }

    @Transactional
    fun login(username: String, password: String): OpenSubtitlesSessionView {
        requireKey()
        val userId = libraryAccess.requireUserId()
        val result = try {
            client.login(username.trim(), password)
        } catch (ex: OpenSubtitlesAuthException) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.openSubtitlesLoginFailed)
        } catch (ex: OpenSubtitlesHttpException) {
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesUnreachable)
        } catch (ex: ProviderException) {
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesUnreachable)
        } catch (ex: RuntimeException) {
            log.warn("OpenSubtitles 登录失败: {}", ex.message)
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesUnreachable)
        }
        val now = Instant.now()
        val row = sessions.findByUserId(userId).orElseGet { OpenSubtitlesSession().also { it.userId = userId } }
        row.token = result.token
        row.baseUrl = result.baseUrl
        row.username = result.username.take(128)
        row.expiresAt = now.plus(TOKEN_HOURS, ChronoUnit.HOURS)
        row.updatedAt = now
        sessions.save(row)
        return OpenSubtitlesSessionView(loggedIn = true, username = row.username)
    }

    @Transactional
    fun session(): OpenSubtitlesSessionView {
        val row = validSession(libraryAccess.requireUserId()) ?: return OpenSubtitlesSessionView(loggedIn = false)
        return OpenSubtitlesSessionView(loggedIn = true, username = row.username)
    }

    @Transactional
    fun logout(): OpenSubtitlesSessionView {
        val userId = libraryAccess.requireUserId()
        val row = sessions.findByUserId(userId).orElse(null)
        if (row != null) {
            client.logout(row.token, row.baseUrl)
            sessions.delete(row)
        }
        return OpenSubtitlesSessionView(loggedIn = false)
    }

    private fun downloadWithSession(
        userId: Long,
        libraryFileId: Long,
        osFileId: Long,
        language: String?,
        session: OpenSubtitlesSession,
    ): OpenSubtitlesDownloadView {
        return try {
            saveDownload(
                libraryFileId,
                osFileId,
                language,
                client.requestDownload(osFileId, session.token, session.baseUrl),
            )
        } catch (ex: OpenSubtitlesAuthException) {
            clearSession(userId)
            OpenSubtitlesDownloadView(loginRequired = true)
        } catch (ex: OpenSubtitlesQuotaException) {
            throw ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, I18nKeys.Error.openSubtitlesQuotaExceeded)
        }
    }

    private fun saveDownload(
        libraryFileId: Long,
        osFileId: Long,
        language: String?,
        link: OpenSubtitlesClient.DownloadLink,
    ): OpenSubtitlesDownloadView {
        val bytes = try {
            client.fetchBytes(link.url)
        } catch (ex: OpenSubtitlesHttpException) {
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, I18nKeys.Error.openSubtitlesDownloadFailed)
        }
        val saved = OpenSubtitlesNames.savedFileName(language, osFileId, link.fileName)
        subtitles.saveDownloaded(libraryFileId, saved, bytes)
        return OpenSubtitlesDownloadView(name = saved)
    }

    private fun lookup(file: LibraryFile): OpenSubtitlesClient.SearchQuery {
        val work = file.work
        val series = work?.kind == WorkKind.series ||
            (work == null && file.parsedSeason != null && file.parsedEpisode != null)
        var season: Int? = null
        var episode: Int? = null
        if (series) {
            val row = file.episode
            if (row != null) {
                season = seasons.findById(row.seasonId).orElse(null)?.seasonNumber
                episode = row.episodeNumber
            } else {
                season = file.parsedSeason
                episode = file.parsedEpisode
            }
        }
        var tmdbId: Long? = null
        var imdbId: String? = null
        val workId = work?.id
        if (workId != null) {
            val ids = externalIds.findByOwnerTypeAndOwnerIdOrderByProviderAsc(OwnerType.work, workId)
            tmdbId = ids.firstOrNull { it.provider == ExternalProvider.tmdb }?.externalId?.toLongOrNull()
            imdbId = ids.firstOrNull { it.provider == ExternalProvider.imdb }?.externalId
                ?.trim()
                ?.takeIf { IMDB.matches(it) }
        }
        if (imdbId == null) {
            imdbId = file.parsedImdbId?.trim()?.takeIf { IMDB.matches(it) }
        }
        val title = work?.originalTitle?.trim()?.takeIf { it.isNotEmpty() }
            ?: file.parsedTitle?.trim()?.takeIf { it.isNotEmpty() }
        val year = work?.releaseYear ?: file.parsedYear
        return OpenSubtitlesClient.SearchQuery(
            movie = !series,
            tmdbId = tmdbId,
            imdbId = imdbId,
            season = season,
            episode = episode,
            title = title,
            year = year,
        )
    }

    private fun requireKey() {
        if (!settings.current().opensubtitlesConfigured()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.openSubtitlesNotConfigured)
        }
    }

    private fun validSession(userId: Long): OpenSubtitlesSession? {
        val row = sessions.findByUserId(userId).orElse(null) ?: return null
        if (row.expiresAt.isBefore(Instant.now()) || row.token.isBlank()) {
            sessions.delete(row)
            return null
        }
        return row
    }

    private fun clearSession(userId: Long) {
        sessions.findByUserId(userId).ifPresent { sessions.delete(it) }
    }

    companion object {
        private val IMDB = Regex("^tt\\d+$")
        private const val TOKEN_HOURS = 23L
    }
}
