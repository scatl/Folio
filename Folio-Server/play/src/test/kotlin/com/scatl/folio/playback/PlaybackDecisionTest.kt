package com.scatl.folio.playback

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class PlaybackDecisionTest {
    private val web = PlaybackClient(
        directContainers = setOf("mp4", "m4v", "webm"),
        videoCodecs = setOf("h264"),
        audioCodecs = setOf("aac", "mp3", "opus"),
        maxAudioChannels = 2,
        hdr = false,
    )
    private val policy = TranscodePolicy(videoEnabled = true, remoteDefaultQuality = PlaybackDecision.AUTO)

    @Test
    fun mkvH264AacRemuxesForWeb() {
        val choice = PlaybackDecision.decide(
            media("mkv", "h264", 720, 3_000_000, audio("aac", 2)),
            web,
            original(),
            policy,
        )
        assertEquals(PlaybackAction.REMUX, choice.action)
        assertEquals(false, choice.transcodeAudio)
        assertNull(choice.failure)
    }

    @Test
    fun mkvH264DtsTranscodesAudio() {
        val choice = PlaybackDecision.decide(
            media("mkv", "h264", 720, 3_000_000, audio("dts", 6)),
            web,
            original(),
            policy,
        )
        assertEquals(PlaybackAction.AUDIO, choice.action)
        assertEquals(true, choice.transcodeAudio)
        assertEquals(2, choice.audioChannels)
    }

    @Test
    fun hevcWithoutClientSupportTranscodesVideo() {
        val choice = PlaybackDecision.decide(
            media("mp4", "hevc", 1080, 8_000_000, audio("aac", 2)),
            web,
            original(),
            policy,
        )
        assertEquals(PlaybackAction.VIDEO, choice.action)
        assertEquals(true, choice.toneMap.not())
    }

    @Test
    fun mp4H264AacDirectPlays() {
        val choice = PlaybackDecision.decide(
            media("mp4", "h264", 1080, 5_000_000, audio("aac", 2)),
            web,
            original(),
            policy,
        )
        assertEquals(PlaybackDelivery.DIRECT, choice.delivery)
        assertEquals(PlaybackAction.DIRECT, choice.action)
    }

    @Test
    fun fourKAt720pTranscodesVideo() {
        val choice = PlaybackDecision.decide(
            media("mp4", "h264", 2160, 20_000_000, audio("aac", 2)),
            web,
            PlaybackRequest("720p-4", null, "local", 0),
            policy,
        )
        assertEquals(PlaybackAction.VIDEO, choice.action)
        assertEquals(720, choice.targetHeight)
        assertEquals(4_000_000L, choice.targetVideoBitrate)
    }

    @Test
    fun smallerSourceDoesNotUpscale() {
        val choice = PlaybackDecision.decide(
            media("mp4", "h264", 480, 1_000_000, audio("aac", 2)),
            web,
            PlaybackRequest("1080p-8", null, "local", 0),
            policy,
        )
        assertEquals(PlaybackAction.DIRECT, choice.action)
        assertEquals(PlaybackDecision.ORIGINAL, choice.appliedQuality)
    }

    @Test
    fun disabledVideoTranscodeFailsWhenRequired() {
        val choice = PlaybackDecision.decide(
            media("mp4", "hevc", 1080, 8_000_000, audio("aac", 2)),
            web,
            original(),
            policy.copy(videoEnabled = false),
        )
        assertEquals(PlaybackDecision.FAILURE_DISABLED, choice.failure)
    }

    @Test
    fun hdrWithoutClientSupportTranscodesVideo() {
        val choice = PlaybackDecision.decide(
            media("mp4", "hevc", 2160, 20_000_000, audio("aac", 2), "HDR10"),
            web.copy(videoCodecs = setOf("h264", "hevc")),
            original(),
            policy,
        )
        assertEquals(PlaybackAction.VIDEO, choice.action)
        assertEquals(true, choice.toneMap)
    }

    @Test
    fun hdrStillToneMapsWhenClientCanPlayHdrButOutputIsH264() {
        val choice = PlaybackDecision.decide(
            media("mkv", "hevc", 2160, 24_000_000, audio("eac3", 6), "Dolby Vision"),
            web.copy(videoCodecs = setOf("h264", "hevc"), hdr = true, maxAudioChannels = 8),
            PlaybackRequest("720p-4", null, "local", 0),
            policy,
        )
        assertEquals(PlaybackAction.VIDEO, choice.action)
        assertEquals(true, choice.toneMap)
    }

    @Test
    fun autoWithoutBandwidthOnRemoteUses720p() {
        val choice = PlaybackDecision.decide(
            media("mp4", "h264", 1080, 8_000_000, audio("aac", 2)),
            web,
            PlaybackRequest("auto", null, "remote", 0),
            policy,
        )
        assertEquals("720p-4", choice.appliedQuality)
        assertEquals(PlaybackAction.VIDEO, choice.action)
    }

    private fun original() = PlaybackRequest("original", null, "local", 0)

    private fun audio(codec: String, channels: Int) = PlaybackAudio(codec, channels)

    private fun media(
        container: String,
        video: String,
        height: Int,
        bitrate: Long,
        audio: PlaybackAudio,
        range: String? = null,
    ) = PlaybackMedia(container, video, height, bitrate, range, listOf(audio))
}
