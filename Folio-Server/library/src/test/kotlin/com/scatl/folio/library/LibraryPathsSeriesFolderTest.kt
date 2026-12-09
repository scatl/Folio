package com.scatl.folio.library

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class LibraryPathsSeriesFolderTest {
    @Test
    fun seasonSubfolderUsesShowDirectory() {
        assertEquals(
            "/media/TestTv/The Office US (2005)",
            LibraryPaths.seriesFolderLocator(
                "/media/TestTv/The Office US (2005)/Season 02 (2005)/The.Office.US.2005.S02E02.mkv",
            ),
        )
        assertEquals(
            "/media/TestTv/Chernobyl (2019)",
            LibraryPaths.seriesFolderLocator(
                "/media/TestTv/Chernobyl (2019)/Season 01/Chernobyl.2019.S01E01.mkv",
            ),
        )
    }

    @Test
    fun flatLayoutUsesParentDirectory() {
        assertEquals(
            "/media/TestTv/Show",
            LibraryPaths.seriesFolderLocator("/media/TestTv/Show/Show.S01E01.mkv"),
        )
    }

    @Test
    fun rootFileHasEmptySeriesFolder() {
        assertEquals("", LibraryPaths.seriesFolderLocator("file.mkv"))
        assertEquals("", LibraryPaths.seriesFolderLocator("/file.mkv"))
    }
}
