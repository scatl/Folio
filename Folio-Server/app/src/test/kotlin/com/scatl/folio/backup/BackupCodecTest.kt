package com.scatl.folio.backup

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder
import java.nio.file.Path
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipOutputStream
import kotlin.io.path.outputStream

class BackupCodecTest {
    @TempDir
    lateinit var directory: Path

    private val encoder = BCryptPasswordEncoder()

    @Test
    fun prefixStopsAtDirectoryBoundary() {
        assertEquals(
            "/media/films/a.mkv",
            BackupPaths.replacePrefix("/media/movies/a.mkv", "/media/movies", "/media/films"),
        )
        assertNull(BackupPaths.replacePrefix("/media/movies-extra/a.mkv", "/media/movies", "/media/films"))
    }

    @Test
    fun rewriteRejectsHashCollision() {
        val files = listOf(
            mapOf("id" to 1, "media_library_id" to 1L, "locator" to "/media/movies/nested/a.mkv"),
            mapOf("id" to 2, "media_library_id" to 1L, "locator" to "/media/other/a.mkv"),
        )
        val roots = listOf(
            mapOf("id" to 1, "root_path" to "/media/movies"),
            mapOf("id" to 2, "root_path" to "/media/other"),
        )
        val requested = mapOf(
            "/media/movies" to "/media/films",
            "/media/other" to "/media/films/nested",
        )
        val error = assertThrows(BackupException::class.java) {
            BackupPaths.applyRoots(files, roots, requested)
        }
        assertEquals("error.backupPath", error.key)
    }

    @Test
    fun rewriteKeepsFilesUnderTheNewRoot() {
        val files = listOf(mapOf("id" to 1, "media_library_id" to 1L, "locator" to "/media/movies/a.mkv"))
        val roots = listOf(mapOf("id" to 1, "root_path" to "/media/movies"))
        val rewritten = BackupPaths.applyRoots(files, roots, mapOf("/media/movies" to "/media/films"))
        assertEquals("/media/films", rewritten.roots[0]["root_path"])
        assertEquals("/media/films/a.mkv", rewritten.files[0]["locator"])
    }

    @Test
    fun rejectsPathOutsideMedia() {
        val files = listOf(mapOf("id" to 1, "media_library_id" to 1L, "locator" to "/media/movies/a.mkv"))
        val roots = listOf(mapOf("id" to 1, "root_path" to "/media/movies"))
        val error = assertThrows(BackupException::class.java) {
            BackupPaths.applyRoots(files, roots, mapOf("/media/movies" to "/data/films"))
        }
        assertEquals("error.backupPath", error.key)
    }

    @Test
    fun rejectsUnknownTable() {
        val zip = directory.resolve("extra.zip")
        writeValid(directory.resolve("base.zip"))
        copyWith(directory.resolve("base.zip"), zip, "tables/scrape_jobs.ndjson", "")
        val error = assertThrows(BackupException::class.java) { BackupCodec.read(zip) }
        assertEquals("error.backupInvalid", error.key)
    }

    @Test
    fun rejectsZipSlip() {
        val zip = directory.resolve("slip.zip")
        ZipOutputStream(zip.outputStream()).use { out ->
            out.putNextEntry(ZipEntry("../secret.txt"))
            out.write("no".toByteArray())
            out.closeEntry()
        }
        val error = assertThrows(BackupException::class.java) { BackupCodec.read(zip) }
        assertEquals("error.backupInvalid", error.key)
    }

    @Test
    fun rejectsPackageWithoutScrapeLanguage() {
        val tables = baseTables()
        tables["app_settings"] = listOf(mapOf("id" to 1, "tmdb_language" to ""))
        val error = assertThrows(BackupException::class.java) { read(tables) }
        assertEquals("error.backupInvalid", error.key)
    }

    @Test
    fun rejectsBrokenFileReference() {
        val tables = baseTables()
        tables["library_files"] = listOf(
            mapOf("id" to 1, "locator" to "/media/movies/a.mkv", "work_id" to 99),
        )
        val error = assertThrows(BackupException::class.java) { read(tables) }
        assertEquals("error.backupBroken", error.key)
    }

    @Test
    fun rejectsNewerFormat() {
        val zip = directory.resolve("new.zip")
        writeValid(directory.resolve("base.zip"))
        copyReplacing(directory.resolve("base.zip"), zip, "manifest.json", """{"format":2,"appVersion":"0.1.0","exportedAt":"2026-12-15T00:00:00Z"}""")
        val error = assertThrows(BackupException::class.java) { BackupCodec.read(zip) }
        assertEquals("error.backupFormat", error.key)
    }

    @Test
    fun adminPasswordChecks() {
        val hash = checkNotNull(encoder.encode("secret"))
        val admin = user("ada", hash, "ADMIN", disabled = false)
        assertTrue(matches(listOf(admin), "ada", "secret"))
        assertFalse(matches(listOf(admin), "ada", "wrong"))
        assertFalse(matches(listOf(user("ada", hash, "USER", disabled = false)), "ada", "secret"))
        assertFalse(matches(listOf(user("ada", hash, "ADMIN", disabled = true)), "ada", "secret"))
        assertFalse(matches(listOf(admin), "missing", "secret"))
    }

    private fun matches(users: List<Map<String, Any?>>, username: String, password: String) =
        BackupCodec.matchingAdmin(users, username, password, encoder::matches)

    private fun user(name: String, hash: String, role: String, disabled: Boolean) = mapOf(
        "username" to name,
        "password_hash" to hash,
        "role" to role,
        "disabled" to disabled,
    )

    private fun read(tables: Map<String, List<Map<String, Any?>>>) {
        val zip = directory.resolve("sample.zip")
        zip.outputStream().use { BackupCodec.write(it, tables) }
        BackupCodec.read(zip)
    }

    private fun writeValid(path: Path) {
        path.outputStream().use { BackupCodec.write(it, baseTables()) }
    }

    private fun baseTables(): MutableMap<String, List<Map<String, Any?>>> =
        BackupTables.ORDERED.associateWith { emptyList<Map<String, Any?>>() }.toMutableMap().apply {
            this["app_settings"] = listOf(mapOf("id" to 1, "tmdb_language" to "zh-CN"))
        }

    private fun copyWith(source: Path, dest: Path, name: String, body: String) {
        ZipFile(source.toFile()).use { zip ->
            ZipOutputStream(dest.outputStream()).use { out ->
                for (entry in zip.entries()) {
                    out.putNextEntry(ZipEntry(entry.name))
                    zip.getInputStream(entry).use { it.copyTo(out) }
                    out.closeEntry()
                }
                out.putNextEntry(ZipEntry(name))
                out.write(body.toByteArray())
                out.closeEntry()
            }
        }
    }

    private fun copyReplacing(source: Path, dest: Path, name: String, body: String) {
        ZipFile(source.toFile()).use { zip ->
            ZipOutputStream(dest.outputStream()).use { out ->
                for (entry in zip.entries()) {
                    out.putNextEntry(ZipEntry(entry.name))
                    if (entry.name == name) out.write(body.toByteArray()) else zip.getInputStream(entry).use { it.copyTo(out) }
                    out.closeEntry()
                }
            }
        }
    }
}
