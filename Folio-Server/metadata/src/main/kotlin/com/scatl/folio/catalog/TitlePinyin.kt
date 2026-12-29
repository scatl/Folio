package com.scatl.folio.catalog

import com.github.promeg.pinyinhelper.Pinyin

object TitlePinyin {
    /** 无汉字时返回空串，表示已经处理过、不必再回填。 */
    fun compact(raw: String?): String {
        val text = raw?.trim().orEmpty()
        if (text.isEmpty() || text.none { isHan(it) }) return ""
        val converted = Pinyin.toPinyin(text, "").lowercase()
        return converted.filter { it.isLetterOrDigit() }.take(1024)
    }

    /** 纯字母查询才走拼音，例如 heike、hei ke。 */
    fun query(raw: String?): String? {
        val compact = raw.orEmpty().lowercase().filter { it.isLetter() }
        if (compact.length < 2) return null
        if (raw.orEmpty().any { isHan(it) }) return null
        return compact
    }

    private fun isHan(char: Char): Boolean = Character.UnicodeScript.of(char.code) == Character.UnicodeScript.HAN
}
