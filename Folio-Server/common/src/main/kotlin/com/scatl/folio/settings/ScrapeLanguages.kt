package com.scatl.folio.settings

object ScrapeLanguages {
    const val SEARCH = "en-US"

    val choices = listOf("zh-CN", "zh-TW", "en-US", "ja-JP", "ko-KR")

    fun normalize(raw: String?): String? {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return null
        return choices.firstOrNull { it.equals(value, ignoreCase = true) }
    }

    /** 海报上的语言是两位码，`zh-CN` 对应 `zh`。 */
    fun artworkCode(locale: String?): String? {
        val value = locale?.trim()?.substringBefore('-')?.lowercase().orEmpty()
        return value.takeIf { it.isNotEmpty() }
    }

    fun tvdbCode(locale: String): String = when (locale.lowercase()) {
        "zh-cn" -> "zho"
        "zh-tw" -> "zht"
        "en-us" -> "eng"
        "ja-jp" -> "jpn"
        "ko-kr" -> "kor"
        else -> "eng"
    }

    /** TVDB 三位码收成和 TMDB 海报一样的两位码。 */
    fun artworkLanguage(raw: String?): String? {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return null
        return when (value.lowercase()) {
            "zho", "zht" -> "zh"
            "eng" -> "en"
            "jpn" -> "ja"
            "kor" -> "ko"
            else -> value.lowercase()
        }
    }
}
