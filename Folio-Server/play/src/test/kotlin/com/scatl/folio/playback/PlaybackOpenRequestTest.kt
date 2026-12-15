package com.scatl.folio.playback

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import tools.jackson.databind.json.JsonMapper

class PlaybackOpenRequestTest {
    private val mapper = JsonMapper.builder().build()

    @Test
    fun `omitted and null fields use playback defaults`() {
        val json = """
            {
              "quality": null,
              "bandwidthBps": null,
              "network": "local",
              "audioIndex": null,
              "startMs": null,
              "hdr": null,
              "maxAudioChannels": null,
              "directContainers": null,
              "videoCodecs": ["h264"],
              "audioCodecs": ["aac"]
            }
        """.trimIndent()
        val body = mapper.readValue(json, PlaybackOpenRequest::class.java)
        assertEquals(null, body.audioIndex)
        assertEquals(null, body.startMs)
        assertEquals(null, body.maxAudioChannels)
        assertEquals(null, body.hdr)
        assertEquals(null, body.directContainers)
        assertEquals(listOf("h264"), body.videoCodecs)
    }
}
