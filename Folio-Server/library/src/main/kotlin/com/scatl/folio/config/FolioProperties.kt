package com.scatl.folio.config

import org.springframework.boot.context.properties.ConfigurationProperties

@ConfigurationProperties(prefix = "folio")
class FolioProperties {
    var library = Library()
    var transcode = Transcode()

    class Transcode {
        /** HLS 临时目录。环境变量：FOLIO_TRANSCODE_DIR。空则 Docker 用 /data/transcode，否则用系统临时目录。 */
        var dir: String = ""
    }

    class Library {
        /** ffprobe 可执行文件。环境变量：FOLIO_FFPROBE */
        var ffprobe: String = "ffprobe"

        /** ffmpeg 可执行文件。环境变量：FOLIO_FFMPEG */
        var ffmpeg: String = "ffmpeg"
    }
}
