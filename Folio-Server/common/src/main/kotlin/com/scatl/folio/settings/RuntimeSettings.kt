package com.scatl.folio.settings

import com.scatl.folio.catalog.ArtworkKind

data class RuntimeSettings(
    val tmdbApiKey: String,
    val tmdbBaseUrl: String,
    val tmdbImageBaseUrl: String,
    val tmdbPosterSize: String,
    val tmdbBackdropSize: String,
    val tmdbStillSize: String,
    val tmdbProfileSize: String,
    val tmdbLogoSize: String,
    val tmdbLanguage: String,
    val tmdbSearchLanguage: String,
    val tmdbRequestsPerSecond: Double,
    val omdbApiKey: String,
    val omdbBaseUrl: String,
    val omdbRequestsPerSecond: Double,
    val tvdbEnabled: Boolean,
    val tvdbApiKey: String,
    val tvdbPin: String,
    val tvdbBaseUrl: String,
    val tvdbRequestsPerSecond: Double,
    val httpTimeoutSeconds: Long,
    val matchAutoThreshold: Double,
    val workerDelayMs: Long,
    val workerMaxAttempts: Int,
    val workerConcurrency: Int,
    val scanIntervalMinutes: Int,
    val watchEnabled: Boolean,
    val playbackIgnoreBelowSeconds: Int,
    val playbackCompleteRemainingSeconds: Int,
) {
    fun tmdbConfigured(): Boolean = tmdbApiKey.isNotBlank()

    fun omdbConfigured(): Boolean = omdbApiKey.isNotBlank()

    fun tvdbConfigured(): Boolean = tvdbApiKey.isNotBlank()

    fun tmdbSize(kind: ArtworkKind): String = when (kind) {
        ArtworkKind.poster, ArtworkKind.collection_poster -> tmdbPosterSize
        ArtworkKind.backdrop, ArtworkKind.collection_backdrop -> tmdbBackdropSize
        ArtworkKind.still -> tmdbStillSize
        ArtworkKind.logo -> tmdbLogoSize
    }

    fun clientSignature(): String =
        listOf(
            tmdbBaseUrl,
            omdbBaseUrl,
            tvdbBaseUrl,
            httpTimeoutSeconds,
            tmdbRequestsPerSecond,
            omdbRequestsPerSecond,
            tvdbRequestsPerSecond,
        ).joinToString("|")
}
