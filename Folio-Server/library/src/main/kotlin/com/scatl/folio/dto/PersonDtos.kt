package com.scatl.folio.dto

import java.time.Instant
import java.time.LocalDate

data class PersonWorkCreditView(
    val mediaType: String,
    val tmdbId: String,
    val title: String,
    val originalTitle: String?,
    val year: Int?,
    val releaseDate: String?,
    val posterUrl: String?,
    val character: String?,
    val job: String?,
    val department: String?,
    val workId: Long?,
    /** 是否有本地视频文件（与是否已有元数据行无关）。 */
    val hasLocalMedia: Boolean = false,
    val adult: Boolean? = null,
)

data class PersonDetailView(
    val provider: String,
    val externalId: String,
    val name: String,
    val biography: String?,
    val birthday: LocalDate?,
    val deathday: LocalDate?,
    val placeOfBirth: String?,
    val profileUrl: String?,
    val knownForDepartment: String?,
    val alsoKnownAs: List<String> = emptyList(),
    val credits: List<PersonWorkCreditView> = emptyList(),
    val localCount: Int = 0,
    val detailFetchedAt: Instant? = null,
)
