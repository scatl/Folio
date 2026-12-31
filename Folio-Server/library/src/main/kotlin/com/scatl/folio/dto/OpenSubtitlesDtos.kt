package com.scatl.folio.dto

import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Positive
import jakarta.validation.constraints.Size

data class OpenSubtitlesLoginRequest(
    @field:NotBlank(message = "error.empty")
    @field:Size(max = 128, message = "error.max128Chars")
    val username: String,
    @field:NotBlank(message = "error.empty")
    @field:Size(max = 512, message = "error.max512Chars")
    val password: String,
)

data class OpenSubtitlesSessionView(
    val loggedIn: Boolean,
    val username: String? = null,
)

data class OpenSubtitlesSearchHit(
    val fileId: Long,
    val language: String?,
    val title: String?,
    val releaseName: String?,
    val downloadCount: Int,
    val hearingImpaired: Boolean,
    val fileName: String?,
)

data class OpenSubtitlesSearchView(
    val language: String,
    val items: List<OpenSubtitlesSearchHit>,
)

data class OpenSubtitlesDownloadRequest(
    @field:Positive(message = "error.mustBePositive")
    val fileId: Long,
    @field:Size(max = 32, message = "error.max128Chars")
    val language: String? = null,
)

data class OpenSubtitlesDownloadView(
    val loginRequired: Boolean = false,
    val name: String? = null,
)
