package com.scatl.folio.library

/**
 * 勾选匹配：校验显式 fileIds 与锚点同影库、同剧文件夹，并按各自 S/E 分区。
 * 纯逻辑，便于单测；服务层负责加载实体与写库。
 */
object ManualMatchSelection {
    data class Candidate(
        val id: Long,
        val locator: String,
        val mediaLibraryId: Long?,
        val parsedSeason: Int?,
        val parsedEpisode: Int?,
    )

    data class Resolved(
        val ready: List<Candidate>,
        val skipped: List<Candidate>,
    )

    /** 合并锚点 id，去重后保持输入顺序（锚点补到末尾若缺失）。 */
    fun mergeIds(anchorId: Long, fileIds: List<Long>): List<Long> {
        val distinct = fileIds.distinct()
        return if (distinct.contains(anchorId)) distinct else distinct + anchorId
    }

    /**
     * @throws IllegalArgumentException with message key when group/folder invalid or no S/E
     */
    fun resolve(
        anchorLocator: String,
        anchorLibraryId: Long?,
        candidates: List<Candidate>,
    ): Resolved {
        val anchorFolder = LibraryPaths.seriesFolderLocator(anchorLocator)
        if (anchorFolder.isEmpty()) {
            throw IllegalArgumentException("error.seriesFolderMissing")
        }
        for (row in candidates) {
            if (row.mediaLibraryId != anchorLibraryId) {
                throw IllegalArgumentException("error.matchGroupMismatch")
            }
            if (LibraryPaths.seriesFolderLocator(row.locator) != anchorFolder) {
                throw IllegalArgumentException("error.matchGroupMismatch")
            }
        }
        val ready = candidates.filter { it.parsedSeason != null && it.parsedEpisode != null }
        val skipped = candidates.filter { it.parsedSeason == null || it.parsedEpisode == null }
        if (ready.isEmpty()) {
            throw IllegalArgumentException("error.filenamesMissingSeasonEpisode")
        }
        return Resolved(ready = ready, skipped = skipped)
    }
}
