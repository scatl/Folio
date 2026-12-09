package com.scatl.folio.library

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class ManualMatchSelectionTest {
    private val show = "/media/TestTv/The Office US (2005)"
    private val ep1 = "$show/Season 01/Office.S01E01.mkv"
    private val ep2 = "$show/Season 01/Office.S01E02.mkv"
    private val otherShow = "/media/TestTv/Chernobyl (2019)/Season 01/Chernobyl.S01E01.mkv"

    @Test
    fun mergeIdsKeepsDistinctAndAppendsAnchor() {
        assertEquals(listOf(2L, 3L, 1L), ManualMatchSelection.mergeIds(1L, listOf(2L, 3L)))
        assertEquals(listOf(1L, 2L), ManualMatchSelection.mergeIds(1L, listOf(1L, 2L, 1L)))
    }

    @Test
    fun resolveOnlySelectedReadyFiles() {
        val resolved = ManualMatchSelection.resolve(
            ep1,
            10L,
            listOf(
                ManualMatchSelection.Candidate(1, ep1, 10L, 1, 1),
                ManualMatchSelection.Candidate(2, ep2, 10L, 1, 2),
                ManualMatchSelection.Candidate(3, "$show/Season 02/Office.S02E01.mkv", 10L, null, null),
            ),
        )
        assertEquals(listOf(1L, 2L), resolved.ready.map { it.id })
        assertEquals(listOf(3L), resolved.skipped.map { it.id })
    }

    @Test
    fun rejectCrossSeriesFolder() {
        val ex = assertThrows(IllegalArgumentException::class.java) {
            ManualMatchSelection.resolve(
                ep1,
                10L,
                listOf(
                    ManualMatchSelection.Candidate(1, ep1, 10L, 1, 1),
                    ManualMatchSelection.Candidate(9, otherShow, 10L, 1, 1),
                ),
            )
        }
        assertEquals("error.matchGroupMismatch", ex.message)
    }

    @Test
    fun rejectDifferentLibrary() {
        val ex = assertThrows(IllegalArgumentException::class.java) {
            ManualMatchSelection.resolve(
                ep1,
                10L,
                listOf(
                    ManualMatchSelection.Candidate(1, ep1, 10L, 1, 1),
                    ManualMatchSelection.Candidate(2, ep2, 99L, 1, 2),
                ),
            )
        }
        assertEquals("error.matchGroupMismatch", ex.message)
    }

    @Test
    fun rejectWhenNoSeasonEpisode() {
        val ex = assertThrows(IllegalArgumentException::class.java) {
            ManualMatchSelection.resolve(
                ep1,
                10L,
                listOf(ManualMatchSelection.Candidate(1, ep1, 10L, null, null)),
            )
        }
        assertEquals("error.filenamesMissingSeasonEpisode", ex.message)
    }

    @Test
    fun rejectEmptySeriesFolder() {
        val ex = assertThrows(IllegalArgumentException::class.java) {
            ManualMatchSelection.resolve(
                "file.mkv",
                10L,
                listOf(ManualMatchSelection.Candidate(1, "file.mkv", 10L, 1, 1)),
            )
        }
        assertEquals("error.seriesFolderMissing", ex.message)
    }

    @Test
    fun sameFolderSeasonAndFlatShareKey() {
        val flat = "$show/Office.S01E01.mkv"
        val nested = ep1
        assertEquals(
            LibraryPaths.seriesFolderLocator(flat),
            LibraryPaths.seriesFolderLocator(nested),
        )
        val resolved = ManualMatchSelection.resolve(
            flat,
            1L,
            listOf(
                ManualMatchSelection.Candidate(1, flat, 1L, 1, 1),
                ManualMatchSelection.Candidate(2, nested, 1L, 1, 2),
            ),
        )
        assertTrue(resolved.ready.size == 2)
    }
}
