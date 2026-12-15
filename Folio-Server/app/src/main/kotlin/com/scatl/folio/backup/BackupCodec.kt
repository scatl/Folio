package com.scatl.folio.backup

import com.fasterxml.jackson.databind.ObjectMapper
import java.io.InputStream
import java.io.OutputStream
import java.nio.file.Path
import java.time.Instant
import java.util.Base64
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipOutputStream

data class BackupManifest(
    val format: Int,
    val appVersion: String,
    val exportedAt: String,
)

data class BackupBundle(
    val manifest: BackupManifest,
    val tables: Map<String, List<Map<String, Any?>>>,
)

class BackupException(val key: String) : RuntimeException(key)

object BackupCodec {
    private val json: ObjectMapper = ObjectMapper()

    private val REFERENCES = listOf(
        Ref("work_translations", "work_id", "works", true),
        Ref("seasons", "work_id", "works", true),
        Ref("episodes", "work_id", "works", true),
        Ref("episodes", "season_id", "seasons", true),
        Ref("credits", "person_id", "people", true),
        Ref("person_credits", "person_id", "people", true),
        Ref("work_genres", "work_id", "works", true),
        Ref("work_genres", "genre_id", "genres", true),
        Ref("work_companies", "work_id", "works", true),
        Ref("work_companies", "company_id", "companies", true),
        Ref("work_countries", "work_id", "works", true),
        Ref("work_languages", "work_id", "works", true),
        Ref("work_keywords", "work_id", "works", true),
        Ref("work_keywords", "keyword_id", "keywords", true),
        Ref("media_library_roots", "media_library_id", "media_libraries", true),
        Ref("library_files", "work_id", "works", false),
        Ref("library_files", "episode_id", "episodes", false),
        Ref("library_files", "media_library_id", "media_libraries", false),
        Ref("file_fingerprints", "work_id", "works", true),
        Ref("file_fingerprints", "episode_id", "episodes", false),
        Ref("series_title_aliases", "work_id", "works", true),
        Ref("work_content_ratings", "work_id", "works", true),
        Ref("media_segment_cache", "work_id", "works", true),
        Ref("app_user_settings", "user_id", "app_users", true),
        Ref("user_library_permissions", "user_id", "app_users", true),
        Ref("user_library_permissions", "library_id", "media_libraries", true),
        Ref("watchlist", "user_id", "app_users", true),
        Ref("watchlist", "work_id", "works", true),
        Ref("playlists", "user_id", "app_users", true),
        Ref("playlist_items", "playlist_id", "playlists", true),
        Ref("playlist_items", "work_id", "works", true),
        Ref("playback_progress", "user_id", "app_users", true),
        Ref("playback_progress", "library_file_id", "library_files", true),
    )

    fun manifest(now: Instant = Instant.now()): BackupManifest = BackupManifest(
        format = BackupFormat.CURRENT,
        appVersion = BackupFormat.APP_VERSION,
        exportedAt = now.toString(),
    )

    fun write(out: OutputStream, tables: Map<String, List<Map<String, Any?>>>, now: Instant = Instant.now()) {
        ZipOutputStream(out).use { zip ->
            put(zip, "manifest.json", json.writeValueAsBytes(manifest(now)))
            for (name in BackupTables.ORDERED) {
                val rows = tables[name].orEmpty()
                val body = rows.joinToString("\n") { json.writeValueAsString(it) }
                put(zip, "tables/$name.ndjson", body.toByteArray(Charsets.UTF_8))
            }
        }
    }

    fun read(file: Path): BackupBundle = try {
        ZipFile(file.toFile()).use { zip ->
            if (zip.size() > BackupFormat.MAX_ENTRIES) throw BackupException("error.backupInvalid")
            var uncompressed = 0L
            val entryNames = zip.entries().toList().map { it.name }
            for (entry in zip.entries()) {
                if (entry.isDirectory) continue
                rejectPath(entry.name)
                val size = if (entry.size >= 0) entry.size else zip.getInputStream(entry).use { it.countCapped() }
                uncompressed += size
                if (uncompressed > BackupFormat.MAX_UNCOMPRESSED_BYTES) throw BackupException("error.backupInvalid")
            }
            val manifestEntry = zip.getEntry("manifest.json") ?: throw BackupException("error.backupInvalid")
            val manifest = zip.getInputStream(manifestEntry).use { parseManifest(it) }
            if (manifest.format < BackupFormat.MIN || manifest.format > BackupFormat.MAX) {
                throw BackupException("error.backupFormat")
            }
            val tables = LinkedHashMap<String, List<Map<String, Any?>>>()
            for (name in BackupTables.ORDERED) {
                val entryName = "tables/$name.ndjson"
                if (entryName !in entryNames) throw BackupException("error.backupInvalid")
                val entry = zip.getEntry(entryName) ?: throw BackupException("error.backupInvalid")
                tables[name] = zip.getInputStream(entry).use { parseNdjson(it) }
            }
            for (name in entryNames) {
                if (name == "manifest.json" || name.startsWith("tables/") || name.startsWith("images/")) continue
                throw BackupException("error.backupInvalid")
            }
            for (name in entryNames) {
                if (!name.startsWith("tables/")) continue
                val table = name.removePrefix("tables/").removeSuffix(".ndjson")
                if (table !in BackupTables.NAMES || name != "tables/$table.ndjson") {
                    throw BackupException("error.backupInvalid")
                }
            }
            validateReady(tables)
            validateImages(tables, entryNames)
            validateReferences(tables)
            BackupBundle(manifest, tables)
        }
    } catch (e: BackupException) {
        throw e
    } catch (_: Exception) {
        throw BackupException("error.backupInvalid")
    }

    fun validateReady(tables: Map<String, List<Map<String, Any?>>>) {
        val settings = tables["app_settings"].orEmpty()
        if (settings.size != 1) throw BackupException("error.backupInvalid")
        val language = settings[0]["tmdb_language"]?.toString()?.trim().orEmpty()
        if (language.isEmpty()) throw BackupException("error.backupInvalid")
    }

    fun validateImages(tables: Map<String, List<Map<String, Any?>>>, entryNames: Collection<String>) {
        val names = entryNames.toSet()
        for (row in tables["artworks"].orEmpty()) {
            val raw = row["local_path"]?.toString()?.trim().orEmpty()
            if (raw.isEmpty()) continue
            val relative = raw.replace('\\', '/')
            if (relative.startsWith("/") || relative.contains("..") || relative.startsWith("images/")) {
                throw BackupException("error.backupInvalid")
            }
            if ("images/$relative" !in names) throw BackupException("error.backupInvalid")
        }
    }

    fun validateReferences(tables: Map<String, List<Map<String, Any?>>>) {
        val known = BackupTables.ORDERED.associateWith { ids(tables, it) }
        for ((table, column, target, required) in REFERENCES) {
            val ids = known[target].orEmpty()
            for (row in tables[table].orEmpty()) {
                ref(row[column], ids, required)
            }
        }
    }

    fun matchingAdmin(users: List<Map<String, Any?>>, username: String, password: String, matches: (String, String) -> Boolean): Boolean {
        val name = username.trim()
        if (name.isEmpty() || password.isEmpty()) return false
        val row = users.firstOrNull { it["username"]?.toString() == name } ?: return false
        if (row["role"]?.toString() != "ADMIN") return false
        if (truthy(row["disabled"])) return false
        val hash = row["password_hash"]?.toString().orEmpty()
        if (hash.isEmpty()) return false
        return matches(password, hash)
    }

    fun rootsOf(tables: Map<String, List<Map<String, Any?>>>): List<String> =
        tables["media_library_roots"].orEmpty().mapNotNull { it["root_path"]?.toString()?.trim()?.takeIf { path -> path.isNotEmpty() } }

    fun jsonValue(value: Any?): Any? = when (value) {
        null -> null
        is Boolean, is String, is Int, is Long, is Double, is Float -> value
        is java.math.BigDecimal -> value
        is java.math.BigInteger -> value.toLong()
        is java.sql.Date -> value.toString()
        is java.sql.Time -> value.toString()
        is java.sql.Timestamp -> timestamp(value.toLocalDateTime())
        is java.time.Instant -> timestamp(java.time.LocalDateTime.ofInstant(value, java.time.ZoneOffset.UTC))
        is java.time.LocalDate -> value.toString()
        is java.time.LocalDateTime -> timestamp(value)
        is java.time.OffsetDateTime -> timestamp(value.toLocalDateTime())
        is ByteArray -> if (value.size == 1) value[0].toInt() else Base64.getEncoder().encodeToString(value)
        is Number -> value
        else -> value.toString()
    }

    private fun timestamp(value: java.time.LocalDateTime): String = value.toString().replace('T', ' ')

    private fun put(zip: ZipOutputStream, name: String, bytes: ByteArray) {
        val entry = ZipEntry(name)
        zip.putNextEntry(entry)
        zip.write(bytes)
        zip.closeEntry()
    }

    private fun parseManifest(input: InputStream): BackupManifest {
        val node = try {
            json.readTree(input)
        } catch (_: Exception) {
            throw BackupException("error.backupInvalid")
        }
        val format = node.path("format").takeIf { it.isInt || it.isLong }?.asInt() ?: throw BackupException("error.backupInvalid")
        val appVersion = node.path("appVersion").asText("").ifBlank { throw BackupException("error.backupInvalid") }
        val exportedAt = node.path("exportedAt").asText("").ifBlank { throw BackupException("error.backupInvalid") }
        return BackupManifest(format, appVersion, exportedAt)
    }

    private fun parseNdjson(input: InputStream): List<Map<String, Any?>> {
        val text = input.readBytes().toString(Charsets.UTF_8)
        if (text.isBlank()) return emptyList()
        return text.lineSequence().filter { it.isNotBlank() }.map { line ->
            try {
                @Suppress("UNCHECKED_CAST")
                json.readValue(line, Map::class.java) as Map<String, Any?>
            } catch (_: Exception) {
                throw BackupException("error.backupInvalid")
            }
        }.map { row -> row.mapKeys { it.key.lowercase() } }.toList()
    }

    private data class Ref(val table: String, val column: String, val target: String, val required: Boolean)

    private fun ids(tables: Map<String, List<Map<String, Any?>>>, name: String): Set<Long> =
        tables[name].orEmpty().mapNotNull { long(it["id"]) }.toSet()

    private fun ref(value: Any?, known: Set<Long>, required: Boolean = false) {
        if (value == null) {
            if (required) throw BackupException("error.backupBroken")
            return
        }
        val id = long(value) ?: throw BackupException("error.backupBroken")
        if (id !in known) throw BackupException("error.backupBroken")
    }

    private fun long(value: Any?): Long? = when (value) {
        null -> null
        is Number -> value.toLong()
        is String -> value.toLongOrNull()
        else -> null
    }

    private fun truthy(value: Any?): Boolean = when (value) {
        is Boolean -> value
        is Number -> value.toInt() != 0
        is String -> value == "1" || value.equals("true", ignoreCase = true)
        else -> false
    }

    private fun rejectPath(name: String) {
        val normalized = name.replace('\\', '/')
        if (normalized.startsWith("/") || normalized.startsWith("\\") || normalized.contains("..")) {
            throw BackupException("error.backupInvalid")
        }
    }

    private fun InputStream.countCapped(): Long {
        val buffer = ByteArray(8192)
        var total = 0L
        while (true) {
            val n = read(buffer)
            if (n < 0) return total
            total += n
            if (total > BackupFormat.MAX_UNCOMPRESSED_BYTES) throw BackupException("error.backupInvalid")
        }
    }
}

fun Path.readBackup(): BackupBundle = BackupCodec.read(this)
