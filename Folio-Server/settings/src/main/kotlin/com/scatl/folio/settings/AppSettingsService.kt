package com.scatl.folio.settings

import com.scatl.folio.dto.AppSettingsUpdateRequest
import com.scatl.folio.dto.AppSettingsView
import com.scatl.folio.dto.SetupRequest
import com.scatl.folio.entity.AppSettings
import com.scatl.folio.repository.AppSettingsRepository
import org.springframework.context.ApplicationEventPublisher
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.time.Instant

@Service
class AppSettingsService(
    private val repository: AppSettingsRepository,
    private val events: ApplicationEventPublisher,
    private val languageLock: ScrapeLanguageLock,
) : FolioSettings {
    @Volatile
    private var cached: RuntimeSettings? = null

    override fun current(): RuntimeSettings {
        cached?.let { return it }
        synchronized(this) {
            cached?.let { return it }
            val loaded = load()
            cached = loaded
            return loaded
        }
    }

    fun view(): AppSettingsView = toView(current())

    /** Reload after out-of-band DB writes (e.g. backup restore) so /auth/me sees fresh scrape language. */
    fun reloadFromDatabase() {
        val previous = cached
        val next = synchronized(this) {
            cached = null
            val loaded = load()
            cached = loaded
            loaded
        }
        events.publishEvent(AppSettingsChangedEvent(this, previous, next))
    }

    @Transactional
    fun completeSetup(body: SetupRequest): AppSettingsView {
        val language = ScrapeLanguages.normalize(body.tmdbLanguage)
            ?: throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.unsupportedScrapeLanguage")
        val apiKey = body.tmdbApiKey.trim()
        if (apiKey.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.tmdbKeyRequired")
        }
        val previous = cached
        val row = repository.findById(ROW_ID).orElseGet { AppSettings().apply { id = ROW_ID } }
        if (!row.tmdbLanguage.isNullOrBlank()) {
            throw ResponseStatusException(HttpStatus.CONFLICT, "error.scrapeLanguageLocked")
        }
        row.tmdbApiKey = apiKey
        row.tmdbLanguage = language
        row.omdbApiKey = body.omdbApiKey?.trim()?.takeIf { it.isNotEmpty() }
        row.tvdbApiKey = body.tvdbApiKey?.trim()?.takeIf { it.isNotEmpty() }
        row.tvdbPin = body.tvdbPin?.trim()?.takeIf { it.isNotEmpty() }
        row.tvdbEnabled = !row.tvdbApiKey.isNullOrBlank()
        row.updatedAt = Instant.now()
        repository.save(row)
        val next = toRuntime(row)
        cached = next
        events.publishEvent(AppSettingsChangedEvent(this, previous, next))
        return toView(next)
    }

    @Transactional
    fun update(body: AppSettingsUpdateRequest): AppSettingsView {
        val previous = cached
        val row = repository.findById(ROW_ID).orElseGet { AppSettings().apply { id = ROW_ID } }
        apply(row, body)
        row.updatedAt = Instant.now()
        repository.save(row)
        val next = toRuntime(row)
        cached = next
        events.publishEvent(AppSettingsChangedEvent(this, previous, next))
        return toView(next)
    }

    private fun load(): RuntimeSettings {
        val row = repository.findById(ROW_ID).orElseGet {
            AppSettings().apply {
                id = ROW_ID
                updatedAt = Instant.now()
            }.also { repository.save(it) }
        }
        return toRuntime(row)
    }

    private fun apply(row: AppSettings, body: AppSettingsUpdateRequest) {
        row.tmdbApiKey = mergeSecret(body.tmdbApiKey, row.tmdbApiKey)
        applyLanguage(row, body.tmdbLanguage)
        row.tmdbBaseUrl = trimUrl(body.tmdbBaseUrl, "tmdbBaseUrl")
        row.tmdbRequestsPerSecond = body.tmdbRequestsPerSecond
        row.omdbApiKey = mergeSecret(body.omdbApiKey, row.omdbApiKey)
        row.omdbBaseUrl = trimUrl(body.omdbBaseUrl, "omdbBaseUrl")
        row.omdbRequestsPerSecond = body.omdbRequestsPerSecond
        row.tvdbApiKey = mergeSecret(body.tvdbApiKey, row.tvdbApiKey)
        row.tvdbPin = mergeSecret(body.tvdbPin, row.tvdbPin)
        row.tvdbEnabled = !row.tvdbApiKey.isNullOrBlank()
        row.tvdbBaseUrl = trimUrl(body.tvdbBaseUrl, "tvdbBaseUrl")
        row.tvdbRequestsPerSecond = body.tvdbRequestsPerSecond
        row.opensubtitlesApiKey = mergeSecret(body.opensubtitlesApiKey, row.opensubtitlesApiKey)
        row.httpTimeoutSeconds = body.httpTimeoutSeconds
        row.matchAutoThreshold = body.matchAutoThreshold
        row.workerDelayMs = body.workerDelayMs
        row.workerMaxAttempts = body.workerMaxAttempts
        row.workerConcurrency = body.workerConcurrency
        row.scanIntervalMinutes = body.scanIntervalMinutes
        row.watchEnabled = body.watchEnabled
        row.playbackIgnoreBelowSeconds = body.playbackIgnoreBelowSeconds
        row.playbackCompleteRemainingSeconds = body.playbackCompleteRemainingSeconds
        row.transcodeHw = normalizeHw(body.transcodeHw)
        row.transcodeMaxVideo = body.transcodeMaxVideo
        row.transcodeVideoEnabled = body.transcodeVideoEnabled
        row.remoteQuality = normalizeRemoteQuality(body.remoteQuality)
    }

    private fun applyLanguage(row: AppSettings, incoming: String?) {
        if (incoming == null) return
        val language = ScrapeLanguages.normalize(incoming)
            ?: throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.unsupportedScrapeLanguage")
        val current = row.tmdbLanguage?.trim()?.takeIf { it.isNotEmpty() }
        if (language.equals(current, ignoreCase = true)) return
        ensureLanguageEditable()
        row.tmdbLanguage = language
    }

    private fun ensureLanguageEditable() {
        if (languageLock.hasWorks()) {
            throw ResponseStatusException(HttpStatus.CONFLICT, "error.scrapeLanguageHasWorks")
        }
        if (languageLock.isScraping()) {
            throw ResponseStatusException(HttpStatus.CONFLICT, "error.scrapeLanguageScraping")
        }
    }

    private fun languageEditable(): Boolean = !languageLock.hasWorks() && !languageLock.isScraping()

    private fun mergeSecret(incoming: String?, current: String?): String? {
        if (incoming == null) return current
        val trimmed = incoming.trim()
        return trimmed.ifEmpty { null }
    }

    private fun trimUrl(raw: String, label: String): String {
        val url = raw.trim().trimEnd('/')
        if (!url.startsWith("https://") && !url.startsWith("http://")) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.urlMustBeHttp")
        }
        return url
    }

    private fun toRuntime(row: AppSettings) = RuntimeSettings(
        tmdbApiKey = row.tmdbApiKey.orEmpty(),
        tmdbBaseUrl = row.tmdbBaseUrl,
        tmdbLanguage = row.tmdbLanguage?.trim()?.takeIf { it.isNotEmpty() },
        tmdbRequestsPerSecond = row.tmdbRequestsPerSecond,
        omdbApiKey = row.omdbApiKey.orEmpty(),
        omdbBaseUrl = row.omdbBaseUrl,
        omdbRequestsPerSecond = row.omdbRequestsPerSecond,
        tvdbEnabled = !row.tvdbApiKey.isNullOrBlank(),
        tvdbApiKey = row.tvdbApiKey.orEmpty(),
        tvdbPin = row.tvdbPin.orEmpty(),
        tvdbBaseUrl = row.tvdbBaseUrl,
        tvdbRequestsPerSecond = row.tvdbRequestsPerSecond,
        opensubtitlesApiKey = row.opensubtitlesApiKey.orEmpty(),
        httpTimeoutSeconds = row.httpTimeoutSeconds,
        matchAutoThreshold = row.matchAutoThreshold,
        workerDelayMs = row.workerDelayMs,
        workerMaxAttempts = row.workerMaxAttempts,
        workerConcurrency = row.workerConcurrency,
        scanIntervalMinutes = row.scanIntervalMinutes,
        watchEnabled = row.watchEnabled,
        playbackIgnoreBelowSeconds = row.playbackIgnoreBelowSeconds,
        playbackCompleteRemainingSeconds = row.playbackCompleteRemainingSeconds,
        transcodeHw = row.transcodeHw,
        transcodeMaxVideo = row.transcodeMaxVideo,
        transcodeVideoEnabled = row.transcodeVideoEnabled,
        remoteQuality = row.remoteQuality,
    )

    private fun toView(settings: RuntimeSettings) = AppSettingsView(
        tmdbApiKeyConfigured = settings.tmdbConfigured(),
        tmdbBaseUrl = settings.tmdbBaseUrl,
        tmdbLanguage = settings.tmdbLanguage,
        tmdbLanguageEditable = languageEditable(),
        tmdbRequestsPerSecond = settings.tmdbRequestsPerSecond,
        omdbApiKeyConfigured = settings.omdbConfigured(),
        omdbBaseUrl = settings.omdbBaseUrl,
        omdbRequestsPerSecond = settings.omdbRequestsPerSecond,
        tvdbEnabled = settings.tvdbEnabled,
        tvdbApiKeyConfigured = settings.tvdbApiKey.isNotBlank(),
        tvdbPinConfigured = settings.tvdbPin.isNotBlank(),
        tvdbBaseUrl = settings.tvdbBaseUrl,
        tvdbRequestsPerSecond = settings.tvdbRequestsPerSecond,
        opensubtitlesApiKeyConfigured = settings.opensubtitlesConfigured(),
        httpTimeoutSeconds = settings.httpTimeoutSeconds,
        matchAutoThreshold = settings.matchAutoThreshold,
        workerDelayMs = settings.workerDelayMs,
        workerMaxAttempts = settings.workerMaxAttempts,
        workerConcurrency = settings.workerConcurrency,
        scanIntervalMinutes = settings.scanIntervalMinutes,
        watchEnabled = settings.watchEnabled,
        playbackIgnoreBelowSeconds = settings.playbackIgnoreBelowSeconds,
        playbackCompleteRemainingSeconds = settings.playbackCompleteRemainingSeconds,
        transcodeHw = settings.transcodeHw,
        transcodeMaxVideo = settings.transcodeMaxVideo,
        transcodeVideoEnabled = settings.transcodeVideoEnabled,
        remoteQuality = settings.remoteQuality,
    )

    private fun normalizeHw(raw: String): String {
        val value = raw.trim().lowercase()
        if (value !in HARDWARE) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.transcodeHwInvalid")
        }
        return value
    }

    private fun normalizeRemoteQuality(raw: String): String {
        val value = raw.trim().lowercase()
        if (value !in REMOTE_QUALITY) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.remoteQualityInvalid")
        }
        return value
    }

    companion object {
        private const val ROW_ID = 1L
        private val HARDWARE = setOf("auto", "none", "qsv", "vaapi")
        private val REMOTE_QUALITY = setOf("original", "auto", "2160p-20", "1080p-8", "720p-4", "480p-1.5")
    }
}
