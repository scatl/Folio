package com.scatl.folio.library

import com.scatl.folio.auth.LibraryAccessService
import com.scatl.folio.settings.FolioSettings
import com.scatl.folio.dto.BrowseEntry
import com.scatl.folio.dto.BrowseResult
import com.scatl.folio.dto.MediaLibraryDetail
import com.scatl.folio.dto.MediaLibraryFileView
import com.scatl.folio.dto.MediaLibraryView
import com.scatl.folio.entity.LibraryFile
import com.scatl.folio.entity.MediaLibrary
import com.scatl.folio.entity.MediaLibraryRoot
import com.scatl.folio.repository.LibraryFileRepository
import com.scatl.folio.repository.MediaLibraryRepository
import com.scatl.folio.repository.MediaLibraryRootRepository
import jakarta.persistence.EntityManager
import org.slf4j.LoggerFactory
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.PlatformTransactionManager
import org.springframework.transaction.annotation.Transactional
import org.springframework.transaction.support.TransactionTemplate
import org.springframework.web.server.ResponseStatusException
import java.nio.file.Files
import java.nio.file.Path
import java.time.Instant
import kotlin.io.path.isDirectory
import kotlin.io.path.listDirectoryEntries
import kotlin.io.path.name

@Service
open class MediaLibraryService(
    private val libraries: MediaLibraryRepository,
    private val roots: MediaLibraryRootRepository,
    private val files: LibraryFileRepository,
    private val reconcile: LibraryReconcileService,
    private val watch: LibraryWatchService,
    private val events: ScrapeEventPublisher,
    private val entityManager: EntityManager,
    private val libraryAccess: LibraryAccessService,
    private val appSettings: FolioSettings,
    transactionManager: PlatformTransactionManager,
) {
    private val log = LoggerFactory.getLogger(javaClass)

    private fun requireScrapeReady() {
        if (!appSettings.current().scrapeReady()) {
            throw ResponseStatusException(HttpStatus.CONFLICT, "error.setupRequired")
        }
    }
    private val tx = TransactionTemplate(transactionManager)
    @Transactional(readOnly = true)
    open fun workCounts(): Map<Long, Long> =
        files.countDistinctWorksByLibrary().associate { row ->
            (row[0] as Number).toLong() to (row[1] as Number).toLong()
        }

    @Transactional(readOnly = true)
    open fun workCount(libraryId: Long): Long = files.countDistinctWorks(libraryId)

    @Transactional(readOnly = true)
    open fun kindsByLibrary(): Map<Long, Set<String>> {
        val acc = mutableMapOf<Long, MutableSet<String>>()
        for (row in files.distinctKindsByLibrary()) {
            val id = (row[0] as Number).toLong()
            val kind = row[1]?.toString().orEmpty()
            if (kind.isNotEmpty()) acc.getOrPut(id) { linkedSetOf() }.add(kind)
        }
        return acc
    }

    @Transactional(readOnly = true)
    open fun kinds(libraryId: Long): Set<String> = kindsByLibrary()[libraryId].orEmpty()

    @Transactional(readOnly = true)
    open fun rootPaths(libraryId: Long): List<String> =
        roots.findByMediaLibrary_IdOrderBySortOrderAscIdAsc(libraryId).map { it.rootPath }

    @Transactional(readOnly = true)
    open fun list(): List<MediaLibraryDetail> {
        val listed = libraries.findAllByOrderBySortOrderAscIdAsc()
        val ids = listed.mapNotNull { it.id }
        val rootsByLibrary = roots.findByMediaLibrary_IdIn(ids).groupBy { requireNotNull(it.mediaLibrary?.id) }
        return listed.map { library ->
            val id = requireNotNull(library.id)
            MediaLibraryDetail(
                library = library,
                rootPaths = rootsByLibrary[id].orEmpty()
                    .sortedWith(compareBy({ it.sortOrder }, { it.id }))
                    .map { it.rootPath },
                files = files.findByMediaLibrary_IdOrderByIdAsc(id),
            )
        }
    }

    @Transactional(readOnly = true)
    open fun listViews(): List<MediaLibraryView> {
        val counts = workCounts()
        val kinds = kindsByLibrary()
        val readable = libraryAccess.readableLibraryIds()
        val writable = libraryAccess.writableLibraryIds()
        return list()
            .asSequence()
            .filter { detail ->
                val id = requireNotNull(detail.library.id)
                readable == null || id in readable
            }
            .map { detail ->
                val id = requireNotNull(detail.library.id)
                val access = when {
                    writable == null || id in writable -> "WRITE"
                    else -> "READ"
                }
                val libraryKinds = kinds[id].orEmpty()
                detail.toView(
                    workCount = counts[id] ?: 0,
                    access = access,
                    hasMovies = "movie" in libraryKinds,
                    hasSeries = "series" in libraryKinds,
                )
            }
            .toList()
    }

    private fun LibraryFile.toFileView() =
        MediaLibraryFileView(
            id = requireNotNull(id),
            fileName = fileName,
            locator = locator,
            status = matchStatus.name,
        )

    @Transactional(readOnly = true)
    open fun get(id: Long): MediaLibraryDetail {
        libraryAccess.requireRead(id)
        val library = libraries.findById(id)
            .orElseThrow { ResponseStatusException(HttpStatus.NOT_FOUND, "error.libraryNotFound") }
        return MediaLibraryDetail(
            library = library,
            rootPaths = rootPaths(id),
            files = files.findByMediaLibrary_IdOrderByIdAsc(id),
        )
    }

    open fun create(name: String?, rootPaths: List<String>, icon: String? = null): MediaLibraryDetail {
        requireScrapeReady()
        val normalized = normalizeRootPaths(rootPaths)
        if (normalized.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.empty")
        }
        ensureRootsAvailable(normalized, exceptLibraryId = null)
        val nextIcon = icon?.let(::normalizeIcon) ?: "movie"
        val library = tx.execute {
            val now = Instant.now()
            val saved = libraries.save(
                MediaLibrary().apply {
                    this.name = name?.trim()?.takeIf { it.isNotEmpty() } ?: defaultName(normalized.first())
                    this.icon = nextIcon
                    createdAt = now
                    updatedAt = now
                    sortOrder = (libraries.findMinSortOrder() ?: 1) - 1
                },
            )
            replaceRoots(saved, normalized, now)
            saved
        } ?: throw ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "error.libraryCreateFailed")

        val libraryId = requireNotNull(library.id)
        watch.registerLibrary(libraryId)
        reconcile.requestScan(libraryId)
        return MediaLibraryDetail(library = library, rootPaths = normalized, files = emptyList())
    }

    open fun update(libraryId: Long, name: String?, rootPaths: List<String>?, icon: String?): MediaLibraryDetail {
        libraryAccess.requireWrite(libraryId)
        requireScrapeReady()
        val library = libraries.findById(libraryId)
            .orElseThrow { ResponseStatusException(HttpStatus.NOT_FOUND, "error.libraryNotFound") }
        val nextIcon = icon?.let(::normalizeIcon)
        val normalizedRoots = rootPaths?.let(::normalizeRootPaths)
        if (normalizedRoots != null) {
            ensureRootsAvailable(normalizedRoots, exceptLibraryId = libraryId)
        }
        val previous = if (normalizedRoots != null) rootPaths(libraryId) else emptyList()
        val removedRoots = if (normalizedRoots != null) previous.filter { it !in normalizedRoots.toSet() } else emptyList()
        val detail = tx.execute {
            val now = Instant.now()
            val nextName = name?.trim()
            if (!nextName.isNullOrEmpty()) {
                library.name = nextName
            }
            if (nextIcon != null) {
                library.icon = nextIcon
            }
            library.updatedAt = now
            libraries.save(library)
            if (normalizedRoots != null) {
                if (removedRoots.isNotEmpty()) {
                    removeFilesUnderRoots(libraryId, removedRoots)
                }
                replaceRoots(library, normalizedRoots, now)
            }
            MediaLibraryDetail(
                library = library,
                rootPaths = normalizedRoots ?: rootPaths(libraryId),
                files = files.findByMediaLibrary_IdOrderByIdAsc(libraryId),
            )
        } ?: throw ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "error.libraryUpdateFailed")

        if (normalizedRoots != null) {
            watch.unregisterLibrary(libraryId)
            watch.registerLibrary(libraryId)
            if (normalizedRoots.isNotEmpty()) {
                reconcile.requestScan(libraryId)
            }
        }
        return detail
    }

    private fun normalizeIcon(raw: String): String {
        val value = raw.trim().lowercase()
        if (value !in LIBRARY_ICONS) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.libraryIconInvalid")
        }
        return value
    }

    @Transactional
    open fun reorder(ids: List<Long>) {
        val rows = libraries.findAll()
        val known = rows.mapNotNull { it.id }
        if (ids.size != known.size || ids.toSet() != known.toSet()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.libraryOrderIncomplete")
        }
        val byId = rows.associateBy { it.id }
        val now = Instant.now()
        ids.forEachIndexed { index, id ->
            val row = byId.getValue(id)
            row.sortOrder = index
            row.updatedAt = now
        }
        libraries.saveAll(rows)
    }

    fun scan(libraryId: Long) {
        libraryAccess.requireWrite(libraryId)
        reconcile.requireLibrary(libraryId)
        reconcile.requestScan(libraryId)
    }

    fun delete(libraryId: Long) {
        if (!libraries.existsById(libraryId)) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.libraryNotFound")
        }
        reconcile.abandon(libraryId)
        watch.unregisterLibrary(libraryId)
        val removed = tx.execute {
            @Suppress("UNCHECKED_CAST")
            val jobIds = (entityManager.createNativeQuery(
                """
                SELECT j.id FROM scrape_jobs j
                INNER JOIN library_files f ON f.id = j.library_file_id
                WHERE f.media_library_id = :id
                """.trimIndent(),
            ).setParameter("id", libraryId).resultList as List<Number>).map { it.toLong() }
            @Suppress("UNCHECKED_CAST")
            val workIds = (entityManager.createNativeQuery(
                """
                SELECT DISTINCT f.work_id FROM library_files f
                WHERE f.media_library_id = :id AND f.work_id IS NOT NULL
                """.trimIndent(),
            ).setParameter("id", libraryId).resultList as List<Number>).map { it.toLong() }
            entityManager.createNativeQuery(
                """
                DELETE j FROM scrape_jobs j
                INNER JOIN library_files f ON f.id = j.library_file_id
                WHERE f.media_library_id = :id
                """.trimIndent(),
            ).setParameter("id", libraryId).executeUpdate()
            entityManager.createNativeQuery(
                "DELETE FROM library_files WHERE media_library_id = :id",
            ).setParameter("id", libraryId).executeUpdate()
            val orphanWorks = workIds.filter { workId ->
                val count = entityManager.createNativeQuery(
                    "SELECT COUNT(*) FROM library_files WHERE work_id = :workId",
                ).setParameter("workId", workId).singleResult as Number
                count.toLong() == 0L
            }
            entityManager.createNativeQuery(
                "DELETE FROM media_libraries WHERE id = :id",
            ).setParameter("id", libraryId).executeUpdate()
            RemovedLibrary(jobIds, orphanWorks)
        } ?: throw ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "error.libraryDeleteFailed")
        removed.jobIds.forEach { events.notifyDeletedAfterCommit(it) }
        removed.workIds.forEach { events.notifyWorkRemovedAfterCommit(it) }
        if (removed.jobIds.isEmpty()) events.notifyStats()
        log.info(
            "资料库已删除 libraryId={} jobs={} worksRemoved={}",
            libraryId,
            removed.jobIds.size,
            removed.workIds.size,
        )
    }

    fun browse(path: String?): BrowseResult {
        val roots = mediaRoots()
        if (roots.isEmpty()) {
            throw ResponseStatusException(
                HttpStatus.BAD_REQUEST,
                "error.mediaRootUnavailable",
            )
        }

        val requested = path?.trim().orEmpty()
        if (requested.isEmpty()) {
            return BrowseResult(
                path = "",
                parent = null,
                directories = roots.map { root ->
                    val display = toDisplayPath(root)
                    BrowseEntry(
                        name = root.fileName?.toString()?.ifBlank { display } ?: display,
                        path = display,
                    )
                },
            )
        }

        val current = resolveAllowedDirectory(requested)
        val display = toDisplayPath(current)
        val parentDisplay = parentWithinRoots(current)

        val directories = try {
            current.listDirectoryEntries()
                .filter { it.isDirectory() && !Files.isHidden(it) && !it.name.startsWith('.') }
                .sortedBy { it.name.lowercase() }
                .map { child ->
                    BrowseEntry(name = child.name, path = toDisplayPath(child))
                }
        } catch (e: Exception) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.dirUnreadable")
        }

        return BrowseResult(path = display, parent = parentDisplay, directories = directories)
    }

    private fun normalizeRootPaths(raw: List<String>): List<String> {
        val normalized = raw.map { toDisplayPath(resolveAllowedDirectory(it)) }.distinct()
        for (i in normalized.indices) {
            for (j in normalized.indices) {
                if (i == j) continue
                if (isSameOrUnder(normalized[i], normalized[j])) {
                    throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.libraryRootNested")
                }
            }
        }
        return normalized
    }

    private fun ensureRootsAvailable(paths: List<String>, exceptLibraryId: Long?) {
        for (path in paths) {
            val ownerId = roots.findOwnerLibraryId(path) ?: continue
            if (ownerId != exceptLibraryId) {
                throw ResponseStatusException(HttpStatus.CONFLICT, "error.libraryRootInUse")
            }
        }
    }

    private fun replaceRoots(library: MediaLibrary, paths: List<String>, now: Instant) {
        val libraryId = requireNotNull(library.id)
        roots.deleteByMediaLibrary_Id(libraryId)
        entityManager.flush()
        paths.forEachIndexed { index, path ->
            roots.save(
                MediaLibraryRoot().apply {
                    mediaLibrary = library
                    rootPath = path
                    sortOrder = index
                    createdAt = now
                },
            )
        }
    }

    private fun removeFilesUnderRoots(libraryId: Long, removedRoots: List<String>) {
        @Suppress("UNCHECKED_CAST")
        val rows = entityManager.createNativeQuery(
            """
            SELECT f.id, f.work_id, f.locator FROM library_files f
            WHERE f.media_library_id = :id
            """.trimIndent(),
        ).setParameter("id", libraryId).resultList as List<Array<*>>
        val doomed = rows.filter { row ->
            val locator = row[2]?.toString().orEmpty()
            removedRoots.any { root -> isSameOrUnder(locator, root) }
        }
        if (doomed.isEmpty()) return
        val fileIds = doomed.map { (it[0] as Number).toLong() }
        val workIds = doomed.mapNotNull { (it[1] as? Number)?.toLong() }.distinct()
        @Suppress("UNCHECKED_CAST")
        val jobIds = (entityManager.createNativeQuery(
            """
            SELECT j.id FROM scrape_jobs j
            WHERE j.library_file_id IN (:ids)
            """.trimIndent(),
        ).setParameter("ids", fileIds).resultList as List<Number>).map { it.toLong() }
        entityManager.createNativeQuery(
            "DELETE FROM scrape_jobs WHERE library_file_id IN (:ids)",
        ).setParameter("ids", fileIds).executeUpdate()
        entityManager.createNativeQuery(
            "DELETE FROM library_files WHERE id IN (:ids)",
        ).setParameter("ids", fileIds).executeUpdate()
        val orphanWorks = workIds.filter { workId ->
            val count = entityManager.createNativeQuery(
                "SELECT COUNT(*) FROM library_files WHERE work_id = :workId",
            ).setParameter("workId", workId).singleResult as Number
            count.toLong() == 0L
        }
        jobIds.forEach { events.notifyDeletedAfterCommit(it) }
        orphanWorks.forEach { events.notifyWorkRemovedAfterCommit(it) }
        if (jobIds.isEmpty() && orphanWorks.isNotEmpty()) events.notifyStats()
        log.info(
            "已移除资料库目录下的文件 libraryId={} roots={} files={} worksRemoved={}",
            libraryId,
            removedRoots.size,
            fileIds.size,
            orphanWorks.size,
        )
    }

    private fun isSameOrUnder(locator: String, root: String): Boolean {
        val path = locator.trimEnd('/')
        val base = root.trimEnd('/')
        return path == base || path.startsWith("$base/")
    }

    private fun mediaRoots(): List<Path> = LibraryPaths.mediaRoots()

    private fun resolveAllowedDirectory(raw: String): Path {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.dirPathEmpty")
        }
        val path = Path.of(trimmed).toAbsolutePath().normalize()
        if (!isUnderMediaRoots(path)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.pathMustBeUnderMedia")
        }
        if (!path.isDirectory()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.dirMissing")
        }
        return path
    }

    private fun isUnderMediaRoots(path: Path): Boolean = LibraryPaths.isUnderMediaRoots(path)

    private fun parentWithinRoots(current: Path): String? {
        val roots = mediaRoots()
        if (roots.any { it == current }) {
            return ""
        }
        val parent = current.parent ?: return ""
        if (!isUnderMediaRoots(parent)) {
            return ""
        }
        return toDisplayPath(parent)
    }

    private fun defaultName(rootPath: String): String =
        rootPath.trimEnd('/').substringAfterLast('/').ifBlank { rootPath }

    private fun toDisplayPath(path: Path): String =
        path.toAbsolutePath().normalize().toString().replace('\\', '/')

    private data class RemovedLibrary(val jobIds: List<Long>, val workIds: List<Long>)

    private companion object {
        val LIBRARY_ICONS = setOf("movie", "series", "folder", "star", "disc", "play")
    }
}

fun MediaLibraryDetail.toView(
    workCount: Long,
    access: String,
    hasMovies: Boolean = false,
    hasSeries: Boolean = false,
) = MediaLibraryView(
    id = requireNotNull(library.id),
    name = library.name,
    icon = library.icon.ifBlank { "movie" },
    rootPaths = rootPaths,
    files = files.map {
        MediaLibraryFileView(
            id = requireNotNull(it.id),
            fileName = it.fileName,
            locator = it.locator,
            status = it.matchStatus.name,
        )
    },
    createdAt = library.createdAt,
    workCount = workCount,
    hasMovies = hasMovies,
    hasSeries = hasSeries,
    access = access,
)
