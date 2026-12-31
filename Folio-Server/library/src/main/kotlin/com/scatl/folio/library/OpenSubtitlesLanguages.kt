package com.scatl.folio.library

import com.scatl.folio.settings.UiLocales

object OpenSubtitlesLanguages {
    fun osCode(raw: String?): String {
        return when (UiLocales.resolve(raw)) {
            "zh-CN" -> "zh-CN"
            "zh-TW" -> "zh-TW"
            "ja-JP" -> "ja"
            "ko-KR" -> "ko"
            else -> "en"
        }
    }
}
