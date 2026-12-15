package com.scatl.folio.playback

enum class HardwareChoice {
    NONE,
    QSV,
    VAAPI,
}

object PlaybackCommands {
    fun selectHardware(setting: String?, qsv: Boolean, vaapi: Boolean, dri: Boolean): HardwareChoice {
        val value = setting?.trim()?.lowercase().orEmpty().ifEmpty { "auto" }
        return when (value) {
            "none" -> HardwareChoice.NONE
            "qsv" -> if (qsv) HardwareChoice.QSV else HardwareChoice.NONE
            "vaapi" -> if (vaapi && dri) HardwareChoice.VAAPI else HardwareChoice.NONE
            else -> when {
                qsv && dri -> HardwareChoice.QSV
                vaapi && dri -> HardwareChoice.VAAPI
                else -> HardwareChoice.NONE
            }
        }
    }

    fun attempts(
        ffmpeg: String,
        input: String,
        startSeconds: Double,
        choice: PlaybackChoice,
        hardware: HardwareChoice,
        zscale: Boolean,
    ): List<List<String>> {
        val software = command(ffmpeg, input, startSeconds, choice, HardwareChoice.NONE, zscale)
        if (choice.action != PlaybackAction.VIDEO || choice.toneMap || hardware == HardwareChoice.NONE) {
            return listOf(software)
        }
        val accelerated = command(ffmpeg, input, startSeconds, choice, hardware, zscale)
        return listOf(accelerated, software)
    }

    fun command(
        ffmpeg: String,
        input: String,
        startSeconds: Double,
        choice: PlaybackChoice,
        hardware: HardwareChoice,
        zscale: Boolean,
    ): List<String> {
        val args = mutableListOf(ffmpeg, "-hide_banner", "-loglevel", "error", "-nostdin", "-y")
        if (hardware == HardwareChoice.QSV) {
            args += listOf("-init_hw_device", "qsv=hw", "-filter_hw_device", "hw")
        }
        if (hardware == HardwareChoice.VAAPI) {
            args += listOf("-vaapi_device", "/dev/dri/renderD128")
        }
        args += listOf("-readrate", "2", "-ss", formatSeconds(startSeconds), "-i", input, "-map", "0:v:0")
        val hasAudio = choice.audioIndex >= 0
        if (hasAudio) args += listOf("-map", "0:a:${choice.audioIndex}")
        when (choice.action) {
            PlaybackAction.DIRECT, PlaybackAction.REMUX -> {
                args += listOf("-c:v", "copy")
                if (hasAudio) args += listOf("-c:a", "copy")
            }
            PlaybackAction.AUDIO -> {
                args += listOf("-c:v", "copy")
                if (hasAudio) args += aac(choice.audioChannels)
            }
            PlaybackAction.VIDEO -> {
                args += videoEncoder(choice, hardware, zscale)
                args += listOf("-force_key_frames", "expr:gte(t,n_forced*4)")
                if (hasAudio) args += aac(choice.audioChannels) else args += "-an"
            }
        }
        args += listOf(
            "-f", "hls",
            "-hls_time", "4",
            "-hls_playlist_type", "event",
            "-hls_segment_type", "fmp4",
            "-hls_fmp4_init_filename", "init.mp4",
            "-hls_flags", "independent_segments+temp_file",
            "-hls_segment_filename", "seg_%05d.m4s",
            "index.m3u8",
        )
        return args
    }

    private fun videoEncoder(choice: PlaybackChoice, hardware: HardwareChoice, zscale: Boolean): List<String> {
        val rate = choice.targetVideoBitrate?.takeIf { it > 0 }
        val video = when (hardware) {
            HardwareChoice.QSV -> listOf("-c:v", "h264_qsv", "-preset", "veryfast", "-profile:v", "high", "-g", "96")
            HardwareChoice.VAAPI -> listOf("-c:v", "h264_vaapi", "-profile", "high", "-g", "96")
            HardwareChoice.NONE -> listOf(
                "-c:v", "libx264",
                "-preset", "veryfast",
                "-profile:v", "high",
                "-pix_fmt", "yuv420p",
                "-g", "96",
                "-keyint_min", "48",
            )
        }
        val limit = if (rate == null) {
            listOf("-crf", "20")
        } else {
            val text = rate.toString()
            listOf("-b:v", text, "-maxrate", text, "-bufsize", (rate * 2).toString())
        }
        val colors = if (choice.toneMap && hardware == HardwareChoice.NONE) {
            listOf("-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709")
        } else {
            emptyList()
        }
        return video + limit + colors + listOf("-vf", videoFilter(choice, hardware, zscale))
    }

    private fun videoFilter(choice: PlaybackChoice, hardware: HardwareChoice, zscale: Boolean): String {
        val height = choice.targetHeight?.takeIf { it > 0 }
        val scale = if (height == null) null else "scale=-2:$height"
        if (hardware == HardwareChoice.QSV) {
            return if (height == null) "scale_qsv=format=nv12" else "scale_qsv=w=-2:h=$height:format=nv12"
        }
        if (hardware == HardwareChoice.VAAPI) {
            val hw = if (height == null) "scale_vaapi=format=nv12" else "scale_vaapi=w=-2:h=$height:format=nv12"
            return "format=nv12,hwupload,$hw"
        }
        val tone = if (choice.toneMap && hardware == HardwareChoice.NONE && zscale) {
            val transfer = hdrTransfer(choice.dynamicRange)
            "zscale=pin=bt2020:tin=$transfer:min=bt2020nc:rin=tv," +
                "zscale=t=linear:npl=100,format=gbrpf32le,tonemap=hable:desat=0," +
                "zscale=p=bt709:t=bt709:m=bt709:r=tv,format=yuv420p"
        } else {
            null
        }
        val tag = if (choice.toneMap && hardware == HardwareChoice.NONE) {
            "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv"
        } else {
            null
        }
        if (tone != null) {
            val sized = if (height == null) null else "scale=-2:$height:in_color_matrix=bt709:out_color_matrix=bt709"
            return listOfNotNull(tone, sized, tag).joinToString(",")
        }
        return listOfNotNull(scale, tag).joinToString(",").ifEmpty { "format=yuv420p" }
    }

    private fun hdrTransfer(dynamicRange: String?): String {
        val value = dynamicRange?.trim()?.lowercase().orEmpty()
        if (value.contains("hlg") || value.contains("arib")) return "arib-std-b67"
        return "smpte2084"
    }

    private fun aac(channels: Int): List<String> =
        listOf("-c:a", "aac", "-ac", channels.coerceIn(1, 8).toString(), "-b:a", "160k")

    private fun formatSeconds(seconds: Double): String {
        if (seconds <= 0.0) return "0"
        return "%.3f".format(seconds)
    }
}
