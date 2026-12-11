package com.scatl.folio.dto

import com.scatl.folio.entity.LibraryFile
import com.scatl.folio.entity.MediaLibrary
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.NotEmpty
import jakarta.validation.constraints.Size
import java.time.Instant

data class ReorderLibrariesRequest(
    @field:NotEmpty(message = "error.empty")
    val ids: List<Long>,
)

data class CreateMediaLibraryRequest(
    @field:Size(max = 128, message = "error.max128Chars")
    val name: String? = null,
    @field:NotEmpty(message = "error.empty")
    val rootPaths: List<@NotBlank(message = "error.empty") @Size(max = 1024, message = "error.max1024Chars") String>,
    val icon: String? = null,
)

data class UpdateMediaLibraryRequest(
    @field:Size(max = 128, message = "error.max128Chars")
    val name: String? = null,
    /** null 表示不改目录；空列表表示清空目录但保留资料库。 */
    val rootPaths: List<@NotBlank(message = "error.empty") @Size(max = 1024, message = "error.max1024Chars") String>? = null,
    val icon: String? = null,
)

data class MediaLibraryFileView(
    val id: Long,
    val fileName: String,
    val locator: String,
    val status: String,
)

data class MediaLibraryView(
    val id: Long,
    val name: String,
    val icon: String,
    val rootPaths: List<String>,
    val files: List<MediaLibraryFileView>,
    val createdAt: Instant,
    val workCount: Long = 0,
    val hasMovies: Boolean = false,
    val hasSeries: Boolean = false,
    /** READ 或 WRITE；管理员对所有库为 WRITE。 */
    val access: String = "READ",
)

data class BrowseEntryView(
    val name: String,
    val path: String,
)

data class BrowseView(
    val path: String,
    val parent: String?,
    val directories: List<BrowseEntryView>,
)

data class BrowseEntry(
    val name: String,
    val path: String,
)

data class BrowseResult(
    val path: String,
    val parent: String?,
    val directories: List<BrowseEntry>,
)

data class MediaLibraryDetail(
    val library: MediaLibrary,
    val rootPaths: List<String>,
    val files: List<LibraryFile>,
)
