package com.scatl.folio.playback

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class PlaybackCommandsTest {
    private val remux = PlaybackChoice(
        delivery = PlaybackDelivery.HLS,
        action = PlaybackAction.REMUX,
        appliedQuality = "original",
        targetHeight = null,
        targetVideoBitrate = null,
        transcodeAudio = false,
        audioChannels = 2,
        audioIndex = 0,
        toneMap = false,
        failure = null,
    )

    @Test
    fun remuxCopiesStreams() {
        val args = PlaybackCommands.command("ffmpeg", "in.mkv", 12.5, remux, HardwareChoice.NONE, true)
        assertTrue(args.contains("copy"))
        assertTrue(args.contains("-c:v"))
        assertTrue(args.contains("-readrate"))
        assertTrue(args.contains("12.500"))
    }

    @Test
    fun videoUsesSoftwareAndToneMap() {
        val choice = remux.copy(
            action = PlaybackAction.VIDEO,
            toneMap = true,
            dynamicRange = "Dolby Vision",
            targetHeight = 720,
            targetVideoBitrate = 4_000_000,
        )
        val attempts = PlaybackCommands.attempts("ffmpeg", "in.mp4", 0.0, choice, HardwareChoice.QSV, true)
        assertEquals(1, attempts.size)
        assertTrue(attempts[0].contains("libx264"))
        val filter = attempts[0][attempts[0].indexOf("-vf") + 1]
        assertTrue(filter.contains("pin=bt2020:tin=smpte2084"))
        assertTrue(filter.contains("tonemap=hable:desat=0"))
        assertTrue(filter.indexOf("tonemap") < filter.indexOf(",scale="))
        assertTrue(attempts[0].contains("expr:gte(t,n_forced*4)"))
    }

    @Test
    fun hlgUsesItsOwnTransfer() {
        val choice = remux.copy(action = PlaybackAction.VIDEO, toneMap = true, dynamicRange = "HLG", targetHeight = 1080)
        val args = PlaybackCommands.command("ffmpeg", "in.mkv", 0.0, choice, HardwareChoice.NONE, true)
        val filter = args[args.indexOf("-vf") + 1]
        assertTrue(filter.contains("tin=arib-std-b67"))
        assertTrue(filter.contains("desat=0"))
    }

    @Test
    fun hardwareFallsBackToSoftware() {
        val choice = remux.copy(action = PlaybackAction.VIDEO, targetHeight = 1080, targetVideoBitrate = 8_000_000)
        val attempts = PlaybackCommands.attempts("ffmpeg", "in.mp4", 0.0, choice, HardwareChoice.QSV, true)
        assertEquals(2, attempts.size)
        assertTrue(attempts[0].contains("h264_qsv"))
        assertTrue(attempts[1].contains("libx264"))
    }

    @Test
    fun autoHardwareNeedsDevice() {
        assertEquals(HardwareChoice.NONE, PlaybackCommands.selectHardware("auto", qsv = true, vaapi = true, dri = false))
        assertEquals(HardwareChoice.QSV, PlaybackCommands.selectHardware("auto", qsv = true, vaapi = true, dri = true))
        assertEquals(HardwareChoice.NONE, PlaybackCommands.selectHardware("none", qsv = true, vaapi = true, dri = true))
    }
}
