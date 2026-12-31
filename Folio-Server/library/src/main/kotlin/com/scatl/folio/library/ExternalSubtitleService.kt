package com.scatl.folio.library

import com.scatl.folio.dto.ExternalSubtitleListView
import com.scatl.folio.i18n.I18nKeys
import com.scatl.folio.repository.LibraryFileRepository
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.web.server.ResponseStatusException
import java.nio.file.Files
import java.nio.file.Path
import kotlin.streams.asSequence

@Service
class ExternalSubtitleService(
    private val files: LibraryFileRepository,
) {
    fun listNames(fileId: Long): List<String> {
        val listed = listGrouped(fileId)
        return (listed.folder + listed.downloaded).distinct().sorted()
    }

    fun listGrouped(fileId: Long): ExternalSubtitleListView {
        val folder = siblingDir(fileId)?.let { subtitleNamesIn(it) }.orEmpty().sorted()
        val downloadedDir = FolioDataPaths.downloadedSubtitlesDir(fileId)
        val downloaded = if (Files.isDirectory(downloadedDir)) {
            subtitleNamesIn(downloadedDir).filter { it !in folder }.sorted()
        } else {
            emptyList()
        }
        return ExternalSubtitleListView(folder = folder, downloaded = downloaded)
    }

    fun resolve(fileId: Long, name: String): Path {
        if (!LibraryPaths.isSafeSiblingSubtitleName(name)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.subtitleNameInvalid)
        }
        siblingFile(fileId, name)?.let { return ensureReadable(it) }
        downloadedFile(fileId, name)?.let { return ensureReadable(it) }
        throw ResponseStatusException(HttpStatus.NOT_FOUND, I18nKeys.Error.subtitleNotFound)
    }

    fun saveDownloaded(fileId: Long, name: String, bytes: ByteArray): String {
        if (!LibraryPaths.isSafeSiblingSubtitleName(name)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.subtitleNameInvalid)
        }
        if (bytes.size > MAX_BYTES) {
            throw ResponseStatusException(HttpStatus.PAYLOAD_TOO_LARGE, I18nKeys.Error.subtitleTooLarge)
        }
        if (looksBinary(bytes)) {
            throw ResponseStatusException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, I18nKeys.Error.subtitleNotText)
        }
        val dir = FolioDataPaths.downloadedSubtitlesDir(fileId).toAbsolutePath().normalize()
        Files.createDirectories(dir)
        val target = dir.resolve(name).normalize()
        if (target.parent != dir) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, I18nKeys.Error.subtitleNameInvalid)
        }
        Files.write(target, bytes)
        return name
    }

    private fun siblingDir(fileId: Long): Path? {
        val video = videoPathOrNull(fileId) ?: return null
        val parent = video.parent ?: return null
        return parent.takeIf { Files.isDirectory(it) }
    }

    private fun siblingFile(fileId: Long, name: String): Path? {
        val dir = siblingDir(fileId)?.toAbsolutePath()?.normalize() ?: return null
        val target = dir.resolve(name).normalize()
        if (target.parent != dir) return null
        return target.takeIf { Files.isRegularFile(it) }
    }

    private fun downloadedFile(fileId: Long, name: String): Path? {
        val dir = FolioDataPaths.downloadedSubtitlesDir(fileId).toAbsolutePath().normalize()
        if (!Files.isDirectory(dir)) return null
        val target = dir.resolve(name).normalize()
        if (target.parent != dir) return null
        return target.takeIf { Files.isRegularFile(it) }
    }

    private fun subtitleNamesIn(dir: Path): List<String> {
        if (!Files.isDirectory(dir)) return emptyList()
        return Files.list(dir).use { stream ->
            stream.asSequence()
                .filter { Files.isRegularFile(it) }
                .mapNotNull { it.fileName?.toString() }
                .filter { LibraryPaths.isSubtitleFileName(it) }
                .toList()
        }
    }

    private fun ensureReadable(path: Path): Path {
        val size = Files.size(path)
        if (size > MAX_BYTES) {
            throw ResponseStatusException(HttpStatus.PAYLOAD_TOO_LARGE, I18nKeys.Error.subtitleTooLarge)
        }
        return path
    }

    private fun videoPathOrNull(fileId: Long): Path? {
        val row = files.findById(fileId).orElse(null) ?: return null
        val path = Path.of(row.locator).toAbsolutePath().normalize()
        return path.takeIf { Files.isRegularFile(it) }
    }

    companion object {
        private const val MAX_BYTES = 5L * 1024 * 1024

        fun looksBinary(bytes: ByteArray): Boolean {
            val sample = minOf(bytes.size, 512)
            var zeros = 0
            for (i in 0 until sample) {
                if (bytes[i] == 0.toByte()) zeros++
            }
            return zeros > 8
        }
    }
}
