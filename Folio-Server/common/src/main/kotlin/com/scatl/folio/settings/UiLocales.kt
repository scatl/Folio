package com.scatl.folio.settings

object UiLocales {
    const val FALLBACK = "en-US"

    val choices = listOf("zh-CN", "zh-TW", "en-US", "ja-JP", "ko-KR")

    fun normalize(raw: String?): String? {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return null
        return choices.firstOrNull { it.equals(value, ignoreCase = true) }
    }

    /** Map system/browser tags onto a supported pack; unknown → en-US. */
    fun resolve(raw: String?): String {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return FALLBACK
        normalize(value)?.let { return it }
        val lower = value.lowercase().replace('_', '-')
        val primary = lower.substringBefore('-')
        val region = lower.substringAfter('-', missingDelimiterValue = "")
        return when {
            primary == "zh" && (region == "tw" || region == "hk" || region == "mo" || region == "hant") -> "zh-TW"
            primary == "zh" -> "zh-CN"
            primary == "en" -> "en-US"
            primary == "ja" -> "ja-JP"
            primary == "ko" -> "ko-KR"
            else -> FALLBACK
        }
    }
}
