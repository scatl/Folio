package com.scatl.folio.library

import com.scatl.folio.auth.LibraryAccessService
import com.scatl.folio.catalog.CatalogService
import com.scatl.folio.catalog.ExternalProvider
import com.scatl.folio.dto.RankedCandidate
import com.scatl.folio.entity.LibraryFile
import com.scatl.folio.entity.MatchStatus
import com.scatl.folio.parse.TitleScore
import com.scatl.folio.provider.SearchCandidate
import com.scatl.folio.provider.TmdbClient
import com.scatl.folio.provider.TvdbClient
import com.scatl.folio.repository.LibraryFileRepository
import com.scatl.folio.settings.FolioSettings
import com.scatl.folio.util.TmdbImageUrls
import org.slf4j.LoggerFactory
import org.springframework.beans.factory.annotation.Qualifier
import org.springframework.data.domain.Page
import org.springframework.data.domain.PageRequest
import org.springframework.data.domain.Sort
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.util.concurrent.Executor

@Service
open class ManualMatchService(
    private val files: LibraryFileRepository,
    private val matchState: FileMatchService,
    private val tmdb: TmdbClient,
    private val tvdb: TvdbClient,
    private val catalog: CatalogService,
    private val seriesIngest: SeriesEpisodeIngest,
    private val aliases: SeriesTitleAliasService,
    private val omdbRatings: OmdbRatingService,
    private val fingerprints: FileFingerprintService,
    private val events: ScrapeEventPublisher,
    private val libraryAccess: LibraryAccessService,
    private val appSettings: FolioSettings,
    @Qualifier("manualMatchExecutor") private val matchExecutor: Executor,
) {
    private val log = LoggerFactory.getLogger(javaClass)

    @Transactional(readOnly = true)
    open fun listForReview(page: Int, size: Int): Page<LibraryFile> {
        val pageable = PageRequest.of(page.coerceAtLeast(0), size.coerceIn(1, 100), Sort.by(Sort.Direction.DESC, "id"))
        return files.findByMatchStatus(MatchStatus.needs_review, pageable)
    }

    @Transactional(readOnly = true)
    open fun fileForMatch(id: Long): LibraryFile {
        val file = files.findById(id).orElseThrow { ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound") }
        if (
            file.matchStatus != MatchStatus.needs_review &&
            file.matchStatus != MatchStatus.failed &&
            file.matchStatus != MatchStatus.matched
        ) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.manualMatchNotAllowed")
        }
        return file
    }

    fun searchCandidates(fileId: Long, query: String?, kind: String?, year: Int? = null): List<RankedCandidate> {
        if (!tmdb.configured()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.tmdbKeyMissing")
        }
        val file = fileForMatch(fileId)
        val q = query?.trim()?.takeIf { it.isNotEmpty() } ?: file.parsedTitle?.trim().orEmpty()
        if (q.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.searchQueryRequired")
        }
        val resolvedKind = when (kind?.trim()?.lowercase()) {
            "movie" -> "movie"
            "series", "tv" -> "series"
            else -> if (file.parsedSeason != null) "series" else "movie"
        }
        // 留空时用文件名年份。剧集走 TMDB `year`（含各集播出年），不是 first_air_date_year。
        val resolvedYear = year ?: file.parsedYear
        log.info("人工匹配搜索 fileId={} kind={} query={} year={}", fileId, resolvedKind, q, resolvedYear)
        val hits = if (resolvedKind == "series") {
            tmdb.searchSeriesCandidates(q, resolvedYear)
        } else {
            tmdb.searchMovieCandidates(q, resolvedYear)
        }
        // 剧集文件名年份常是播出年，打分时不要和开播年比。
        val scoreYear = if (resolvedKind == "series") null else resolvedYear
        return hits.map { it.toRanked(q, scoreYear) }
            .sortedByDescending { it.score }
    }

    fun confirm(
        fileId: Long,
        kind: String,
        tmdbId: Long,
        year: Int? = null,
        season: Int? = null,
        episode: Int? = null,
        scope: String? = null,
        fileIds: List<Long>? = null,
    ) {
        if (!tmdb.configured()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.tmdbKeyMissing")
        }
        val file = fileForMatch(fileId)
        val resolvedKind = when (kind.trim().lowercase()) {
            "movie" -> "movie"
            "series", "tv" -> "series"
            else -> throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.kindInvalid")
        }
        val selectedIds = fileIds?.map { it }?.distinct().orEmpty()
        if (selectedIds.isNotEmpty()) {
            if (resolvedKind != "series") {
                throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.kindInvalid")
            }
            confirmSelectedFiles(fileId, file, tmdbId, year ?: file.parsedYear, file.parsedTitle, selectedIds)
            return
        }
        val previousWorkId = files.findWorkIdById(fileId)
        val wholeWork = when (scope?.trim()?.lowercase()) {
            null, "", "file" -> false
            "work" -> true
            else -> throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.scopeInvalid")
        }
        if (wholeWork && resolvedKind == "series") {
            confirmWholeSeries(fileId, tmdbId, year ?: file.parsedYear, file.parsedTitle)
            return
        }
        val resolvedSeason = season ?: file.parsedSeason
        val resolvedEpisode = episode ?: file.parsedEpisode
        val parsedTitle = file.parsedTitle
        val parsedYear = year ?: file.parsedYear
        log.info(
            "人工匹配已入队 fileId={} kind={} tmdbId={} season={} episode={}",
            fileId,
            resolvedKind,
            tmdbId,
            resolvedSeason,
            resolvedEpisode,
        )
        matchState.beginManualMatch(fileId)
        matchExecutor.execute {
            scrapeManualMatch(
                fileId,
                resolvedKind,
                tmdbId,
                resolvedSeason,
                resolvedEpisode,
                parsedTitle,
                parsedYear,
                previousWorkId,
            )
        }
    }

    /** 勾选多集：显式 fileIds，须与锚点同影库、同剧文件夹。 */
    private fun confirmSelectedFiles(
        anchorId: Long,
        anchor: LibraryFile,
        tmdbId: Long,
        parsedYear: Int?,
        parsedTitle: String?,
        fileIds: List<Long>,
    ) {
        val anchorLibraryId = anchor.mediaLibrary?.id
        val ids = ManualMatchSelection.mergeIds(anchorId, fileIds)
        val loaded = files.findAllById(ids)
        if (loaded.size != ids.size) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.fileNotFound")
        }
        val byId = loaded.associateBy { requireNotNull(it.id) }
        // 按 mergeIds 顺序建候选，保证「只处理选中」且顺序稳定
        val candidates = ids.map { id ->
            val row = requireNotNull(byId[id])
            if (
                row.matchStatus != MatchStatus.needs_review &&
                row.matchStatus != MatchStatus.failed &&
                row.matchStatus != MatchStatus.matched
            ) {
                throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.manualMatchNotAllowed")
            }
            libraryAccess.requireFileWritable(id)
            ManualMatchSelection.Candidate(
                id = id,
                locator = row.locator,
                mediaLibraryId = row.mediaLibrary?.id,
                parsedSeason = row.parsedSeason,
                parsedEpisode = row.parsedEpisode,
            )
        }
        val resolved = try {
            ManualMatchSelection.resolve(anchor.locator, anchorLibraryId, candidates)
        } catch (ex: IllegalArgumentException) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, ex.message)
        }
        for (target in resolved.skipped) {
            matchState.markReview(target.id, 0.0, "scrape.skipNoEpisode")
        }
        val ready = resolved.ready.map { SeriesFileTarget(it.id, it.parsedSeason, it.parsedEpisode) }
        for (target in ready) {
            matchState.beginManualMatch(target.id)
        }
        log.info(
            "勾选匹配已入队 anchorId={} tmdbId={} files={} skipped={}",
            anchorId,
            tmdbId,
            ready.size,
            resolved.skipped.size,
        )
        matchExecutor.execute {
            scrapeSelectedSeries(tmdbId, parsedTitle, parsedYear, ready)
        }
    }

    private fun scrapeSelectedSeries(
        tmdbId: Long,
        parsedTitle: String?,
        parsedYear: Int?,
        ready: List<SeriesFileTarget>,
    ) {
        var linkedWorkId: Long? = null
        var enriched = false
        for ((season, group) in ready.groupBy { requireNotNull(it.season) }) {
            try {
                val refreshed = seriesIngest.refreshSeason(tmdbId, season)
                val work = refreshed.work
                val savedWorkId = refreshed.saved.workId
                if (!enriched && work != null && tvdb.configured()) {
                    try {
                        catalog.applySupplement(
                            savedWorkId,
                            tvdb.enrich(work.kind, parsedTitle ?: work.originalTitle, parsedYear, work.originalTitle, season),
                        )
                    } catch (ex: RuntimeException) {
                        log.warn("勾选匹配 TVDB 补充失败 workId={} reason={}", savedWorkId, ex.message)
                    }
                    enriched = true
                }
                for (target in group) {
                    val episode = target.episode ?: continue
                    val saved = catalog.findSavedEpisode(ExternalProvider.tmdb, tmdbId.toString(), season, episode)
                    if (saved == null) {
                        matchState.markFailed(target.id, "scrape.episodeMissing")
                        continue
                    }
                    linkFile(target.id, saved.workId, saved.episodeId)
                    linkedWorkId = saved.workId
                }
            } catch (ex: Exception) {
                log.warn("勾选匹配失败 season={} reason={}", season, ex.message)
                for (target in group) {
                    matchState.markFailed(
                        target.id,
                        ex.message?.takeIf { com.scatl.folio.i18n.I18nMessages.isKey(it) } ?: "scrape.manualMatchFailed",
                    )
                }
            }
        }
        val linked = linkedWorkId
        if (linked != null) {
            supplementRatings(linked)
            aliases.remember(parsedTitle, parsedYear, linked, tmdbId)
        }
        log.info("勾选匹配结束 tmdbId={} linkedWorkId={} files={}", tmdbId, linkedWorkId, ready.size)
    }

    /** 整部剧改挂：每个视频用自己文件名里的季、集，不把所有文件挂到同一集。 */
    private fun confirmWholeSeries(anchorId: Long, tmdbId: Long, parsedYear: Int?, parsedTitle: String?) {
        val previousWorkId = files.findWorkIdById(anchorId)
            ?: throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.fileNotLinked")
        val targets = files.findByWork_IdOrderByIdAsc(previousWorkId).map { file ->
            SeriesFileTarget(
                id = requireNotNull(file.id),
                season = file.parsedSeason,
                episode = file.parsedEpisode,
            )
        }
        if (targets.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.seriesNoRematchFiles")
        }
        for (target in targets) {
            libraryAccess.requireFileWritable(target.id)
        }
        val ready = targets.filter { it.season != null && it.episode != null }
        val skipped = targets.filter { it.season == null || it.episode == null }
        if (ready.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.filenamesMissingSeasonEpisode")
        }
        for (target in skipped) {
            matchState.markReview(target.id, 0.0, "scrape.skipNoEpisode")
        }
        for (target in ready) {
            matchState.beginManualMatch(target.id)
        }
        log.info("整部改挂已入队 workId={} files={} skipped={}", previousWorkId, ready.size, skipped.size)
        matchExecutor.execute {
            scrapeWholeSeries(previousWorkId, tmdbId, parsedTitle, parsedYear, ready)
        }
    }

    private fun scrapeManualMatch(
        fileId: Long,
        resolvedKind: String,
        tmdbId: Long,
        season: Int?,
        episode: Int?,
        parsedTitle: String?,
        parsedYear: Int?,
        previousWorkId: Long?,
    ) {
        try {
            val knownSeason = season
            val knownEpisode = episode
            if (resolvedKind != "movie" && knownSeason != null && knownEpisode != null) {
                matchSeriesEpisode(
                    fileId,
                    tmdbId,
                    knownSeason,
                    knownEpisode,
                    parsedTitle,
                    parsedYear,
                    previousWorkId,
                )
                return
            }
            val work = if (resolvedKind == "movie") {
                tmdb.movie(tmdbId)
            } else {
                tmdb.series(tmdbId, season)
            }
            val saved = catalog.save(work, season, episode)
            if (tvdb.configured()) {
                try {
                    catalog.applySupplement(
                        saved.workId,
                        tvdb.enrich(work.kind, parsedTitle ?: work.originalTitle, parsedYear, work.originalTitle, season),
                    )
                } catch (ex: RuntimeException) {
                    log.warn("人工匹配 TVDB 补充失败 fileId={} reason={}", fileId, ex.message)
                }
            }
            supplementRatings(saved.workId)
            matchState.markMatched(fileId, saved.workId, saved.episodeId, 1.0, "tasks.manualMatch")
            fingerprints.remember(fileId, saved.workId, saved.episodeId)
            if (resolvedKind != "movie") {
                aliases.remember(parsedTitle, parsedYear, saved.workId, tmdbId)
            }
            if (previousWorkId != null && previousWorkId != saved.workId && files.findByWork_IdOrderByIdAsc(previousWorkId).isEmpty()) {
                events.notifyWorkRemovedAfterCommit(previousWorkId)
            }
            log.info("人工匹配完成 fileId={} workId={} episodeId={}", fileId, saved.workId, saved.episodeId)
        } catch (ex: Exception) {
            log.warn("人工匹配失败 fileId={} reason={}", fileId, ex.message)
            matchState.markFailed(fileId, ex.message?.takeIf { com.scatl.folio.i18n.I18nMessages.isKey(it) } ?: "scrape.manualMatchFailed")
        }
    }

    /** 人工匹配电视剧：只改挂当前文件，不连带同名其它集。 */
    private fun matchSeriesEpisode(
        fileId: Long,
        tmdbId: Long,
        season: Int,
        episode: Int,
        parsedTitle: String?,
        parsedYear: Int?,
        previousWorkId: Long?,
    ) {
        val refreshed = seriesIngest.refreshSeason(tmdbId, season)
        val saved = catalog.findSavedEpisode(ExternalProvider.tmdb, tmdbId.toString(), season, episode)
            ?: throw IllegalStateException("scrape.episodeMissing")
        val work = refreshed.work
        if (work != null && tvdb.configured()) {
            try {
                catalog.applySupplement(
                    saved.workId,
                    tvdb.enrich(work.kind, parsedTitle ?: work.originalTitle, parsedYear, work.originalTitle, season),
                )
            } catch (ex: RuntimeException) {
                log.warn("人工匹配 TVDB 补充失败 fileId={} reason={}", fileId, ex.message)
            }
        }
        supplementRatings(saved.workId)
        linkFile(fileId, saved.workId, saved.episodeId)
        aliases.remember(parsedTitle, parsedYear, saved.workId, tmdbId)
        if (previousWorkId != null && previousWorkId != saved.workId && files.findByWork_IdOrderByIdAsc(previousWorkId).isEmpty()) {
            events.notifyWorkRemovedAfterCommit(previousWorkId)
        }
        log.info(
            "人工匹配单集完成 fileId={} tmdbId={} workId={} season={} episode={}",
            fileId,
            tmdbId,
            saved.workId,
            season,
            episode,
        )
    }

    private fun scrapeWholeSeries(
        previousWorkId: Long,
        tmdbId: Long,
        parsedTitle: String?,
        parsedYear: Int?,
        ready: List<SeriesFileTarget>,
    ) {
        var linkedWorkId: Long? = null
        var enriched = false
        for ((season, group) in ready.groupBy { requireNotNull(it.season) }) {
            try {
                val refreshed = seriesIngest.refreshSeason(tmdbId, season)
                val work = refreshed.work
                val savedWorkId = refreshed.saved.workId
                if (!enriched && work != null && tvdb.configured()) {
                    try {
                        catalog.applySupplement(
                            savedWorkId,
                            tvdb.enrich(work.kind, parsedTitle ?: work.originalTitle, parsedYear, work.originalTitle, season),
                        )
                    } catch (ex: RuntimeException) {
                        log.warn("整部改挂 TVDB 补充失败 workId={} reason={}", savedWorkId, ex.message)
                    }
                    enriched = true
                }
                for (target in group) {
                    val episode = target.episode ?: continue
                    val saved = catalog.findSavedEpisode(ExternalProvider.tmdb, tmdbId.toString(), season, episode)
                    if (saved == null) {
                        matchState.markFailed(target.id, "scrape.episodeMissing")
                        continue
                    }
                    linkFile(target.id, saved.workId, saved.episodeId)
                    linkedWorkId = saved.workId
                }
            } catch (ex: Exception) {
                log.warn("整部改挂失败 season={} reason={}", season, ex.message)
                for (target in group) {
                    matchState.markFailed(target.id, ex.message?.takeIf { com.scatl.folio.i18n.I18nMessages.isKey(it) } ?: "scrape.rematchFailed")
                }
            }
        }
        val linked = linkedWorkId
        if (linked != null) {
            supplementRatings(linked)
            aliases.remember(parsedTitle, parsedYear, linked, tmdbId)
            if (files.findByWork_IdOrderByIdAsc(previousWorkId).isEmpty()) {
                events.notifyWorkRemovedAfterCommit(previousWorkId)
            }
        }
        log.info("整部改挂结束 previousWorkId={} linkedWorkId={}", previousWorkId, linkedWorkId)
    }

    private fun linkFile(fileId: Long, workId: Long, episodeId: Long?) {
        matchState.markMatched(fileId, workId, episodeId, 1.0, "tasks.manualMatch")
        fingerprints.remember(fileId, workId, episodeId)
    }

    private fun supplementRatings(workId: Long) {
        try {
            omdbRatings.enrichWork(workId)
        } catch (ex: RuntimeException) {
            log.warn("OMDb 评分补充失败 workId={} reason={}", workId, ex.message)
        }
    }

    private fun SearchCandidate.toRanked(query: String?, queryYear: Int?): RankedCandidate {
        val score = TitleScore.of(query, queryYear, title, originalTitle, year)
        return RankedCandidate(
            provider = "tmdb",
            kind = kind,
            externalId = id.toString(),
            title = title,
            originalTitle = originalTitle,
            year = year,
            overview = overview,
            posterUrl = TmdbImageUrls.resolve(posterUrl, TmdbImageUrls.CANONICAL_BASE),
            score = score,
        )
    }
}

data class SeriesFileLink(
    val id: Long,
    val workId: Long,
    val episodeId: Long?,
    val parsedTitle: String,
    val parsedYear: Int?,
    val parsedSeason: Int,
    val parsedEpisode: Int,
)

private data class SeriesFileTarget(
    val id: Long,
    val season: Int?,
    val episode: Int?,
)
