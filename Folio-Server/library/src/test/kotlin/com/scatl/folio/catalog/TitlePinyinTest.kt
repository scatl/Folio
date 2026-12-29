package com.scatl.folio.catalog

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class TitlePinyinTest {
    @Test
    fun matrixTitleContainsHeike() {
        val pinyin = TitlePinyin.compact("黑客帝国")
        assertTrue(pinyin.contains("heike"), pinyin)
    }

    @Test
    fun spacedLettersBecomeOneQuery() {
        assertEquals("heike", TitlePinyin.query("hei ke"))
        assertEquals("heike", TitlePinyin.query("Heike"))
        assertEquals(null, TitlePinyin.query("黑客"))
        assertEquals(null, TitlePinyin.query("a"))
    }
}
