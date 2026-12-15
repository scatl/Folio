package com.scatl.folio.backup

import com.scatl.folio.library.LibraryPaths

data class RewrittenPaths(
    val files: List<Map<String, Any?>>,
    val roots: List<Map<String, Any?>>,
)

object BackupPaths {
    fun normalize(path: String): String = path.trim().replace('\\', '/').trimEnd('/')

    fun underMedia(path: String): Boolean {
        val normalized = normalize(path)
        return normalized == "/media" || normalized.startsWith("/media/")
    }

    /**
     * 按目录边界替换。`/media/movies` 能改 `/media/movies/a`，不能改 `/media/movies-extra`。
     * 对不上时返回 null。
     */
    fun replacePrefix(path: String, from: String, to: String): String? {
        val value = normalize(path)
        val source = normalize(from)
        val target = normalize(to)
        if (source.isEmpty() || target.isEmpty()) return null
        if (value == source) return target
        val boundary = "$source/"
        if (!value.startsWith(boundary)) return null
        return target + value.removePrefix(source)
    }

    fun rewrite(path: String, roots: List<Pair<String, String>>): String? {
        val match = roots
            .mapNotNull { (from, to) ->
                val next = replacePrefix(path, from, to) ?: return@mapNotNull null
                normalize(from).length to next
            }
            .maxByOrNull { it.first }
        return match?.second
    }

    fun hashesCollide(locators: List<Pair<Long?, String>>): Boolean {
        val seen = HashSet<String>()
        for ((libraryId, locator) in locators) {
            val key = "${libraryId ?: ""}:${LibraryPaths.locatorHash(locator)}"
            if (!seen.add(key)) return true
        }
        return false
    }

    fun applyRoots(
        files: List<Map<String, Any?>>,
        roots: List<Map<String, Any?>>,
        requested: Map<String, String>,
    ): RewrittenPaths {
        val wanted = requested.mapKeys { normalize(it.key) }
        val seenFrom = HashSet<String>()
        val pairs = roots.map { row ->
            val from = row["root_path"]?.toString()?.takeIf { it.isNotBlank() }
                ?: throw BackupException("error.backupPath")
            val key = normalize(from)
            if (!seenFrom.add(key)) throw BackupException("error.backupPath")
            val to = wanted[key]?.takeIf { it.isNotBlank() } ?: throw BackupException("error.backupPath")
            if (!underMedia(to)) throw BackupException("error.backupPath")
            from to normalize(to)
        }
        if (pairs.map { it.second }.distinct().size != pairs.size) throw BackupException("error.backupPath")
        val rewrittenFiles = files.map { row ->
            val locator = row["locator"]?.toString()?.takeIf { it.isNotBlank() }
                ?: throw BackupException("error.backupPath")
            val next = rewrite(locator, pairs) ?: throw BackupException("error.backupPath")
            if (!underMedia(next)) throw BackupException("error.backupPath")
            row.toMutableMap().apply {
                this["locator"] = next
                this["locator_hash"] = LibraryPaths.locatorHash(next)
            }
        }
        val locators = rewrittenFiles.map { longId(it["media_library_id"]) to it["locator"].toString() }
        if (hashesCollide(locators)) throw BackupException("error.backupPath")
        val rewrittenRoots = roots.mapIndexed { index, row ->
            row.toMutableMap().apply { this["root_path"] = pairs[index].second }
        }
        return RewrittenPaths(rewrittenFiles, rewrittenRoots)
    }

    private fun longId(value: Any?): Long? = when (value) {
        null -> null
        is Number -> value.toLong()
        is String -> value.toLongOrNull()
        else -> null
    }
}
