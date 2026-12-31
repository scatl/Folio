package com.scatl.folio.library

object OpenSubtitlesNames {
    private val LANG = Regex("[^A-Za-z0-9-]+")

    fun savedFileName(language: String?, fileId: Long, sourceName: String?): String {
        val lang = sanitizeLanguage(language)
        val ext = extension(sourceName)
        return "$lang.$fileId.$ext"
    }

    fun sanitizeLanguage(raw: String?): String {
        val value = raw?.trim().orEmpty().replace(LANG, "")
        return value.take(32).ifBlank { "und" }
    }

    fun extension(sourceName: String?): String {
        val ext = sourceName
            ?.substringAfterLast('.', missingDelimiterValue = "")
            ?.trim()
            ?.lowercase()
            .orEmpty()
        return if (LibraryPaths.isSubtitleFileName("x.$ext")) ext else "srt"
    }
}
