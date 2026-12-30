package com.scatl.folio.dto

import java.math.BigDecimal

data class CollectionCard(
    val id: String,
    val name: String,
    val posterUrl: String?,
    val count: Int,
)

data class CollectionPartView(
    val tmdbId: String,
    val title: String,
    val originalTitle: String?,
    val overview: String?,
    val year: Int?,
    val releaseDate: String?,
    val posterUrl: String?,
    val backdropUrl: String?,
    val workId: Long?,
    /** 是否有本地视频文件（与是否已有元数据行无关）。 */
    val hasLocalMedia: Boolean = false,
    val rating: BigDecimal? = null,
    val voteCount: Int? = null,
    val genres: List<String> = emptyList(),
    val originalLanguage: String? = null,
    val adult: Boolean? = null,
)

data class CollectionView(
    val id: String,
    val name: String,
    val overview: String?,
    val posterUrl: String?,
    val backdropUrl: String?,
    val parts: List<CollectionPartView>,
    val localCount: Int,
)
