package com.scatl.folio.playback

data class PlaybackAudio(
    val codec: String?,
    val channels: Int?,
)

data class PlaybackMedia(
    val container: String?,
    val videoCodec: String?,
    val videoHeight: Int?,
    val videoBitrate: Long?,
    val dynamicRange: String?,
    val audio: List<PlaybackAudio>,
)

data class PlaybackClient(
    val directContainers: Set<String>,
    val videoCodecs: Set<String>,
    val audioCodecs: Set<String>,
    val maxAudioChannels: Int,
    val hdr: Boolean,
)

data class PlaybackRequest(
    val quality: String?,
    val bandwidthBps: Long?,
    val network: String?,
    val audioIndex: Int,
)

data class TranscodePolicy(
    val videoEnabled: Boolean,
    val remoteDefaultQuality: String,
)

enum class PlaybackDelivery {
    DIRECT,
    HLS,
}

enum class PlaybackAction {
    DIRECT,
    REMUX,
    AUDIO,
    VIDEO,
}

data class PlaybackChoice(
    val delivery: PlaybackDelivery,
    val action: PlaybackAction,
    val appliedQuality: String,
    val targetHeight: Int?,
    val targetVideoBitrate: Long?,
    val transcodeAudio: Boolean,
    val audioChannels: Int,
    val audioIndex: Int,
    val toneMap: Boolean,
    val dynamicRange: String? = null,
    val failure: String?,
)

object PlaybackDecision {
    const val ORIGINAL = "original"
    const val AUTO = "auto"
    const val FAILURE_DISABLED = "error.transcodeDisabled"

    val tiers: List<QualityTier> = listOf(
        QualityTier("2160p-20", 2160, 20_000_000),
        QualityTier("1080p-8", 1080, 8_000_000),
        QualityTier("720p-4", 720, 4_000_000),
        QualityTier("480p-1.5", 480, 1_500_000),
    )

    private val copyableVideo = setOf("h264", "hevc", "av1")

    fun offeredTiers(sourceHeight: Int?): List<QualityTier> {
        if (sourceHeight == null || sourceHeight <= 0) return tiers
        return tiers.filter { it.height <= sourceHeight }
    }

    fun decide(
        media: PlaybackMedia,
        client: PlaybackClient,
        request: PlaybackRequest,
        policy: TranscodePolicy,
    ): PlaybackChoice {
        val audioIndex = if (media.audio.isEmpty()) -1 else request.audioIndex.coerceIn(0, media.audio.size - 1)
        val audio = media.audio.getOrNull(audioIndex)
        val applied = resolveQuality(media, request, policy)
        val tier = tiers.firstOrNull { it.id == applied }
        val shrink = tier != null && needsShrink(media, tier)
        val videoCodec = normCodec(media.videoCodec)
        val container = normContainer(media.container)
        val videoOk = videoCodec != null && normCodecs(client.videoCodecs).contains(videoCodec)
        val hdr = isHdr(media.dynamicRange)
        val toneMap = hdr && !client.hdr
        val audioOk = audioFits(audio, client)
        val containerOk = container != null && normContainers(client.directContainers).contains(container)
        val channels = outputChannels(audio, client)
        val base = PlaybackChoice(
            delivery = PlaybackDelivery.DIRECT,
            action = PlaybackAction.DIRECT,
            appliedQuality = applied,
            targetHeight = null,
            targetVideoBitrate = null,
            transcodeAudio = false,
            audioChannels = channels,
            audioIndex = audioIndex,
            toneMap = false,
            failure = null,
        )
        if (!shrink && !toneMap && videoOk && audioOk && containerOk) {
            return base
        }
        val copyable = videoCodec != null && copyableVideo.contains(videoCodec)
        if (!shrink && !toneMap && videoOk && copyable) {
            val transcodeAudio = !audioOk
            return base.copy(
                delivery = PlaybackDelivery.HLS,
                action = if (transcodeAudio) PlaybackAction.AUDIO else PlaybackAction.REMUX,
                transcodeAudio = transcodeAudio,
            )
        }
        if (!policy.videoEnabled) {
            return base.copy(failure = FAILURE_DISABLED)
        }
        return base.copy(
            delivery = PlaybackDelivery.HLS,
            action = PlaybackAction.VIDEO,
            targetHeight = tier?.height ?: media.videoHeight,
            targetVideoBitrate = tier?.bitrate,
            transcodeAudio = true,
            toneMap = hdr,
            dynamicRange = media.dynamicRange,
        )
    }

    fun resolveQuality(media: PlaybackMedia, request: PlaybackRequest, policy: TranscodePolicy): String {
        val raw = request.quality?.trim()?.lowercase().orEmpty()
        val local = !request.network.equals("remote", ignoreCase = true)
        val selected = when {
            raw.isEmpty() || raw == "default" -> if (local) ORIGINAL else normQuality(policy.remoteDefaultQuality)
            raw == AUTO -> pickAuto(media, request.bandwidthBps, local)
            else -> normQuality(raw)
        }
        val tier = tiers.firstOrNull { it.id == selected } ?: return ORIGINAL
        if (!needsShrink(media, tier)) return ORIGINAL
        return tier.id
    }

    private fun pickAuto(media: PlaybackMedia, bandwidthBps: Long?, local: Boolean): String {
        val bandwidth = bandwidthBps?.takeIf { it > 0 }
        if (bandwidth == null) return if (local) ORIGINAL else "720p-4"
        val budget = (bandwidth * 0.8).toLong()
        val candidates = offeredTiers(media.videoHeight).filter { it.bitrate <= budget }
        return candidates.maxByOrNull { it.bitrate }?.id ?: "480p-1.5"
    }

    private fun needsShrink(media: PlaybackMedia, tier: QualityTier): Boolean {
        val height = media.videoHeight
        val bitrate = media.videoBitrate
        val heightOver = height != null && height > 0 && tier.height < height
        val bitrateOver = bitrate != null && bitrate > 0 && tier.bitrate < bitrate
        if (height == null && bitrate == null) return true
        return heightOver || bitrateOver
    }

    private fun audioFits(audio: PlaybackAudio?, client: PlaybackClient): Boolean {
        if (audio == null) return true
        val codec = normCodec(audio.codec) ?: return false
        if (!normCodecs(client.audioCodecs).contains(codec)) return false
        val channels = audio.channels ?: return true
        return channels <= client.maxAudioChannels.coerceAtLeast(1)
    }

    private fun outputChannels(audio: PlaybackAudio?, client: PlaybackClient): Int {
        val max = client.maxAudioChannels.coerceIn(1, 8)
        val source = audio?.channels?.coerceAtLeast(1) ?: 2
        return minOf(source, max)
    }

    fun normQuality(raw: String?): String {
        val value = raw?.trim()?.lowercase().orEmpty()
        if (value == ORIGINAL || value == AUTO) return value
        return tiers.firstOrNull { it.id == value }?.id ?: ORIGINAL
    }

    fun normCodec(raw: String?): String? {
        val key = raw?.trim()?.lowercase()?.replace(".", "")?.replace("-", "") ?: return null
        if (key.isEmpty()) return null
        return when (key) {
            "h264", "avc", "avc1" -> "h264"
            "hevc", "h265", "hev1", "hvc1" -> "hevc"
            "av1", "av01" -> "av1"
            "vp9", "vp09" -> "vp9"
            "aac", "mp4a" -> "aac"
            "ac3" -> "ac3"
            "eac3" -> "eac3"
            "dts" -> "dts"
            "truehd" -> "truehd"
            "mp3" -> "mp3"
            "opus" -> "opus"
            "flac" -> "flac"
            "vorbis" -> "vorbis"
            "mpeg4", "mp4v" -> "mpeg4"
            "vc1" -> "vc1"
            else -> key
        }
    }

    fun isHdr(dynamicRange: String?): Boolean {
        val value = dynamicRange?.trim()?.lowercase().orEmpty()
        if (value.isEmpty() || value == "sdr") return false
        return true
    }

    private fun normCodecs(values: Set<String>): Set<String> =
        values.mapNotNull { normCodec(it) }.toSet()

    private fun normContainer(raw: String?): String? =
        raw?.trim()?.lowercase()?.removePrefix(".")?.takeIf { it.isNotEmpty() }

    private fun normContainers(values: Set<String>): Set<String> =
        values.mapNotNull { normContainer(it) }.toSet()
}

data class QualityTier(
    val id: String,
    val height: Int,
    val bitrate: Long,
)
