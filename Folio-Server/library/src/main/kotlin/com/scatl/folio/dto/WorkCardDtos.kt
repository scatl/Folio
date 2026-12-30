package com.scatl.folio.dto

import java.math.BigDecimal

data class TranslationView(val locale: String, val title: String, val overview: String?, val tagline: String? = null)

data class WorkSummary(
    val id: Long,
    val kind: String,
    val originalTitle: String,
    val year: Int?,
    val sourceProvider: String,
    val translations: List<TranslationView>,
)
data class WorkCard(
    val id: Long,
    val kind: String,
    val originalTitle: String,
    val title: String,
    val year: Int?,
    val posterUrl: String?,
    val backdropUrl: String?,
    val rating: BigDecimal?,
    val voteCount: Int?,
    val genres: List<String>,
    val popularity: BigDecimal?,
    val overview: String?,
    val watchState: String? = null,
    val adult: Boolean? = null,
)

data class FacetOption(
    val id: String,
    val label: String,
    val count: Int,
)

data class WorkFacets(
    val genres: List<FacetOption>,
    val countries: List<FacetOption>,
    val languages: List<FacetOption>,
    val keywords: List<FacetOption>,
    val companies: List<FacetOption>,
    val collections: List<FacetOption>,
    val videoCodecs: List<String>,
    val dynamicRanges: List<String>,
    val audioCodecs: List<String>,
    val yearMin: Int?,
    val yearMax: Int?,
    val people: List<FacetOption>,
)

/** 海报墙筛选。字段由查询参数绑定，缺省表示不限。 */
class WorkBrowseQuery {
    var kind: String? = null
    var libraryId: Long? = null
    var q: String? = null
    var page: Int = 0
    var size: Int = 48
    var sort: String? = null
    var watch: String? = null
    /** 多选时用逗号分隔，作品命中其中任意一项即可。 */
    var genreId: String? = null
    var yearFrom: Int? = null
    var yearTo: Int? = null
    var ratingProvider: String? = null
    var ratingMin: Double? = null
    var country: String? = null
    var language: String? = null
    var runtime: String? = null
    var keywordId: String? = null
    var personId: Long? = null
    var companyId: String? = null
    var collectionId: String? = null
    var inCollection: Boolean? = null
    var showStatus: String? = null
    var resolution: String? = null
    var dynamicRange: String? = null
    var videoCodec: String? = null
    var audioCodec: String? = null
    var subtitle: String? = null
    var personQ: String? = null
}
