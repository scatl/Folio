package com.scatl.folio.dto

import java.math.BigDecimal
import java.time.LocalDate

data class ExternalIdView(val provider: String, val externalId: String, val logoUrl: String?)
data class RatingView(val provider: String, val value: BigDecimal, val votes: Int?, val scale: BigDecimal, val logoUrl: String?)
data class ArtworkView(val provider: String, val kind: String, val locale: String?, val remoteUrl: String)
data class CreditView(
    val provider: String,
    val externalId: String,
    val name: String,
    val profileUrl: String?,
    val department: String?,
    val job: String?,
    val character: String?,
    val order: Int,
    val episodeCount: Int? = null,
)
data class PersonView(
    val provider: String,
    val externalId: String,
    val name: String,
    val profileUrl: String?,
    val images: List<ArtworkView>,
)
data class EpisodeView(
    val id: Long,
    val episodeNumber: Int,
    val absoluteNumber: Int?,
    val title: String?,
    val overview: String?,
    val airDate: LocalDate?,
    val runtimeMinutes: Int?,
    val voteAverage: BigDecimal?,
    val voteCount: Int?,
    val artworks: List<ArtworkView>,
    val files: List<ReviewFileRow> = emptyList(),
    val stillUrl: String? = null,
)
data class SeasonView(
    val id: Long,
    val seasonNumber: Int,
    val name: String?,
    val episodeCount: Int?,
    val localEpisodeCount: Int,
    val airDate: LocalDate?,
    val overview: String?,
    val artworks: List<ArtworkView>,
    val episodes: List<EpisodeView>,
    val posterUrl: String? = null,
)

data class SeasonDetailView(
    val workId: Long,
    val workKind: String,
    val workTitle: String,
    val originalTitle: String,
    val season: SeasonView,
    val seriesTmdbId: String? = null,
    val credits: List<CreditView> = emptyList(),
    val externalIds: List<ExternalIdView> = emptyList(),
    val videos: List<VideoView> = emptyList(),
)

data class EpisodeDetailView(
    val workId: Long,
    val workKind: String,
    val workTitle: String,
    val originalTitle: String,
    val seasonNumber: Int,
    val seasonName: String?,
    val episode: EpisodeView,
    val productionCode: String? = null,
    val credits: List<CreditView> = emptyList(),
    val externalIds: List<ExternalIdView> = emptyList(),
    val videos: List<VideoView> = emptyList(),
)
data class NameView(val externalId: String, val name: String)
data class CompanyView(
    val externalId: String,
    val name: String,
    val originCountry: String?,
    val logoUrl: String?,
    val role: String,
)
data class CountryView(val code: String, val name: String?, val kind: String)
data class ContentRatingView(val countryCode: String, val rating: String)
data class LanguageView(val code: String, val name: String?)
data class VideoView(
    val externalId: String,
    val site: String?,
    val type: String?,
    val name: String?,
    val key: String?,
    val language: String?,
    val official: Boolean?,
)
data class WorkView(
    val id: Long,
    val kind: String,
    val originalTitle: String,
    val originalLanguage: String?,
    val year: Int?,
    val premiereDate: LocalDate?,
    val runtimeMinutes: Int?,
    val status: String?,
    val homepage: String?,
    val popularity: BigDecimal?,
    val budget: Long?,
    val revenue: Long?,
    val adult: Boolean?,
    val showType: String?,
    val inProduction: Boolean?,
    val lastAirDate: LocalDate?,
    val numberOfSeasons: Int?,
    val numberOfEpisodes: Int?,
    val collectionExternalId: String?,
    val collectionName: String?,
    val awards: String?,
    val sourceProvider: String,
    val translations: List<TranslationView>,
    val externalIds: List<ExternalIdView>,
    val ratings: List<RatingView>,
    val artworks: List<ArtworkView>,
    val posterUrl: String? = null,
    val backdropUrl: String? = null,
    val credits: List<CreditView>,
    val people: List<PersonView>,
    val genres: List<NameView>,
    val companies: List<CompanyView>,
    val countries: List<CountryView>,
    val spokenLanguages: List<LanguageView>,
    val keywords: List<NameView>,
    val videos: List<VideoView>,
    val seasons: List<SeasonView>,
    val libraryFiles: List<ReviewFileRow>,
    val contentRatings: List<ContentRatingView> = emptyList(),
)
