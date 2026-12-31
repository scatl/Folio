package com.scatl.folio.dto

import jakarta.validation.constraints.DecimalMax
import jakarta.validation.constraints.DecimalMin
import jakarta.validation.constraints.Max
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Positive

data class TmdbImageSizesView(
    val source: String,
    val poster: List<String>,
    val backdrop: List<String>,
    val still: List<String>,
    val profile: List<String>,
    val logo: List<String>,
)

data class AppSettingsView(
    val tmdbApiKeyConfigured: Boolean,
    val tmdbBaseUrl: String,
    val tmdbLanguage: String?,
    val tmdbLanguageEditable: Boolean,
    val tmdbRequestsPerSecond: Double,
    val omdbApiKeyConfigured: Boolean,
    val omdbBaseUrl: String,
    val omdbRequestsPerSecond: Double,
    val tvdbEnabled: Boolean,
    val tvdbApiKeyConfigured: Boolean,
    val tvdbPinConfigured: Boolean,
    val tvdbBaseUrl: String,
    val tvdbRequestsPerSecond: Double,
    val opensubtitlesApiKeyConfigured: Boolean,
    val httpTimeoutSeconds: Long,
    val matchAutoThreshold: Double,
    val workerDelayMs: Long,
    val workerMaxAttempts: Int,
    val workerConcurrency: Int,
    val scanIntervalMinutes: Int,
    val watchEnabled: Boolean,
    val playbackIgnoreBelowSeconds: Int,
    val playbackCompleteRemainingSeconds: Int,
    val transcodeHw: String,
    val transcodeMaxVideo: Int,
    val transcodeVideoEnabled: Boolean,
    val remoteQuality: String,
)

data class SetupRequest(
    @field:NotBlank(message = "error.empty")
    val tmdbApiKey: String,
    @field:NotBlank(message = "error.empty")
    val tmdbLanguage: String,
    val omdbApiKey: String? = null,
    val tvdbApiKey: String? = null,
    val tvdbPin: String? = null,
)

data class AppSettingsUpdateRequest(
    val tmdbApiKey: String? = null,
    val tmdbLanguage: String? = null,
    @field:NotBlank(message = "error.empty")
    val tmdbBaseUrl: String,
    @field:Positive(message = "error.mustBePositive")
    val tmdbRequestsPerSecond: Double,
    val omdbApiKey: String? = null,
    @field:NotBlank(message = "error.empty")
    val omdbBaseUrl: String,
    @field:Positive(message = "error.mustBePositive")
    val omdbRequestsPerSecond: Double,
    val tvdbEnabled: Boolean = true,
    val tvdbApiKey: String? = null,
    val tvdbPin: String? = null,
    val opensubtitlesApiKey: String? = null,
    @field:NotBlank(message = "error.empty")
    val tvdbBaseUrl: String,
    @field:Positive(message = "error.mustBePositive")
    val tvdbRequestsPerSecond: Double,
    @field:Min(1, message = "error.minOneSecond")
    @field:Max(120, message = "error.max120Seconds")
    val httpTimeoutSeconds: Long,
    @field:DecimalMin("0.1", message = "error.minThreshold")
    @field:DecimalMax("1.0", message = "error.maxThreshold")
    val matchAutoThreshold: Double,
    @field:Min(200, message = "error.minWorkerDelay")
    @field:Max(60_000, message = "error.maxWorkerDelay")
    val workerDelayMs: Long,
    @field:Min(1, message = "error.minAttempts")
    @field:Max(10, message = "error.maxAttempts")
    val workerMaxAttempts: Int,
    @field:Min(1, message = "error.minOne")
    @field:Max(64, message = "error.max64")
    val workerConcurrency: Int,
    @field:Min(1, message = "error.minOneMinute")
    @field:Max(1440, message = "error.max1440Minutes")
    val scanIntervalMinutes: Int,
    val watchEnabled: Boolean,
    @field:Min(0, message = "error.minZeroSeconds")
    @field:Max(3600, message = "error.max3600Seconds")
    val playbackIgnoreBelowSeconds: Int,
    @field:Min(0, message = "error.minZeroSeconds")
    @field:Max(3600, message = "error.max3600Seconds")
    val playbackCompleteRemainingSeconds: Int,
    val transcodeHw: String = "auto",
    @field:Min(1, message = "error.minOne")
    @field:Max(8, message = "error.max8")
    val transcodeMaxVideo: Int = 1,
    val transcodeVideoEnabled: Boolean = true,
    val remoteQuality: String = "auto",
)
