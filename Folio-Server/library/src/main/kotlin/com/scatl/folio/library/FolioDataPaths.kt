package com.scatl.folio.library

import java.nio.file.Files
import java.nio.file.Path

object FolioDataPaths {
    fun root(): Path {
        val data = Path.of("/data")
        return if (Files.isDirectory(data)) {
            data.toAbsolutePath().normalize()
        } else {
            Path.of(System.getProperty("java.io.tmpdir"), "folio-data").toAbsolutePath().normalize()
        }
    }

    fun downloadedSubtitlesDir(fileId: Long): Path =
        root().resolve("subtitles").resolve(fileId.toString())
}
