package com.scatl.folio.backup

object BackupFormat {
    const val CURRENT = 1
    const val MIN = 1
    const val MAX = 1

    /** 与 Gradle 工程版本一致，只写入清单，不参与能否恢复的判断。 */
    const val APP_VERSION = "0.1.0"

    const val MAX_ENTRIES = 10_000
    const val MAX_UNCOMPRESSED_BYTES = 1024L * 1024L * 1024L
}
