package com.scatl.folio.library

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class OpenSubtitlesNamesTest {
    @Test
    fun savedNameUsesLanguageAndFileId() {
        assertEquals("zh-CN.123456.srt", OpenSubtitlesNames.savedFileName("zh-CN", 123456, "movie.srt"))
        assertEquals("en.1.ass", OpenSubtitlesNames.savedFileName("en", 1, "a.ass"))
    }

    @Test
    fun rejectsUnsafeLanguageAndUnknownExtension() {
        assertEquals("und.9.srt", OpenSubtitlesNames.savedFileName("", 9, "movie.mkv"))
        assertTrue(LibraryPaths.isSafeSiblingSubtitleName(OpenSubtitlesNames.savedFileName("zh-TW", 2, "a.srt")))
    }
}
