package com.scatl.folio.backup

import com.scatl.folio.server.ServerEndpointService
import com.scatl.folio.settings.AppSettingsService
import org.slf4j.LoggerFactory
import org.springframework.security.crypto.password.PasswordEncoder
import org.springframework.stereotype.Service
import java.io.InputStream
import java.io.OutputStream
import java.nio.file.Files
import java.nio.file.Path
import java.sql.Connection
import java.sql.PreparedStatement
import java.sql.Types
import java.time.Instant
import java.util.UUID
import java.util.concurrent.TimeUnit
import javax.sql.DataSource
import kotlin.io.path.deleteIfExists
import kotlin.io.path.getLastModifiedTime
import kotlin.io.path.outputStream

@Service
class BackupService(
    private val dataSource: DataSource,
    private val passwords: PasswordEncoder,
    private val appSettings: AppSettingsService,
    private val serverEndpoints: ServerEndpointService,
) {
    private val log = LoggerFactory.getLogger(javaClass)
    private val dir: Path = Path.of(System.getProperty("java.io.tmpdir"), "folio-backup")

    fun writeExport(out: OutputStream) {
        Files.createDirectories(dir)
        val file = Files.createTempFile(dir, "export-", ".zip")
        try {
            dataSource.connection.use { conn ->
                conn.autoCommit = false
                conn.createStatement().use { it.execute("START TRANSACTION WITH CONSISTENT SNAPSHOT") }
                try {
                    val tables = LinkedHashMap<String, List<Map<String, Any?>>>()
                    for (name in BackupTables.ORDERED) {
                        tables[name] = readTable(conn, name)
                    }
                    file.outputStream().use { BackupCodec.write(it, tables) }
                    conn.commit()
                } catch (e: Exception) {
                    conn.rollback()
                    throw e
                }
            }
            Files.copy(file, out)
        } finally {
            file.deleteIfExists()
        }
    }

    fun upload(source: InputStream): String {
        sweep()
        Files.createDirectories(dir)
        val token = UUID.randomUUID().toString()
        val file = zipPath(token)
        source.use { Files.copy(it, file) }
        try {
            BackupCodec.read(file)
        } catch (e: Exception) {
            file.deleteIfExists()
            throw e
        }
        return token
    }

    fun verify(token: String, username: String, password: String): BackupPreview {
        val bundle = load(token)
        val ok = BackupCodec.matchingAdmin(bundle.tables["app_users"].orEmpty(), username, password, passwords::matches)
        if (!ok) {
            delete(token)
            throw BackupException("error.backupRejected")
        }
        Files.write(marker(token), ByteArray(0))
        return BackupPreview(
            roots = BackupCodec.rootsOf(bundle.tables),
            workCount = bundle.tables["works"].orEmpty().size.toLong(),
            fileCount = bundle.tables["library_files"].orEmpty().size.toLong(),
        )
    }

    fun restore(token: String, roots: Map<String, String>, userId: Long?, username: String?): Boolean {
        val file = requireFresh(token)
        if (!Files.exists(marker(token))) throw BackupException("error.backupRejected")
        val bundle = BackupCodec.read(file)
        val rewritten = BackupPaths.applyRoots(
            bundle.tables["library_files"].orEmpty(),
            bundle.tables["media_library_roots"].orEmpty(),
            roots,
        )
        val tables = bundle.tables.toMutableMap()
        tables["library_files"] = rewritten.files
        tables["media_library_roots"] = rewritten.roots
        val relogin = !sessionKept(tables["app_users"].orEmpty(), userId, username)
        dataSource.connection.use { conn ->
            conn.autoCommit = false
            try {
                replace(conn, tables)
                conn.commit()
            } catch (e: BackupException) {
                conn.rollback()
                throw e
            } catch (e: Exception) {
                conn.rollback()
                log.warn("恢复备份失败", e)
                throw BackupException("error.backupInvalid")
            } finally {
                conn.createStatement().use { it.execute("SET FOREIGN_KEY_CHECKS=1") }
            }
        }
        appSettings.reloadFromDatabase()
        serverEndpoints.reloadFromDatabase()
        delete(token)
        return relogin
    }

    private fun sessionKept(users: List<Map<String, Any?>>, userId: Long?, username: String?): Boolean {
        if (userId == null || username.isNullOrBlank()) return false
        val row = users.firstOrNull { longOf(it["id"]) == userId } ?: return false
        if (row["username"]?.toString() != username) return false
        return !truthy(row["disabled"])
    }

    private fun replace(conn: Connection, tables: Map<String, List<Map<String, Any?>>>) {
        conn.createStatement().use { it.execute("SET FOREIGN_KEY_CHECKS=0") }
        for (name in BackupTables.ORDERED.asReversed()) {
            conn.createStatement().use { it.executeUpdate("DELETE FROM `$name`") }
        }
        for (name in BackupTables.ORDERED) {
            insert(conn, name, tables[name].orEmpty())
        }
        conn.createStatement().use { it.execute("SET FOREIGN_KEY_CHECKS=1") }
        conn.createStatement().use { it.executeUpdate("DELETE FROM auth_devices") }
        conn.createStatement().use { it.executeUpdate("DELETE FROM auth_login_logs") }
        val attempts = tables["app_settings"].orEmpty().firstOrNull()
            ?.get("worker_max_attempts")
            ?.let { longOf(it)?.toInt() }
            ?: 3
        conn.prepareStatement(
            """
            INSERT INTO scrape_jobs (
                library_file_id, status, attempts, max_attempts, next_run_at, progress, created_at, updated_at
            )
            SELECT id, 'queued', 0, ?, CURRENT_TIMESTAMP(6), 'scrape.waiting', CURRENT_TIMESTAMP(6), CURRENT_TIMESTAMP(6)
            FROM library_files
            WHERE match_status = 'pending'
            """.trimIndent(),
        ).use { ps ->
            ps.setInt(1, attempts.coerceIn(1, 10))
            ps.executeUpdate()
        }
    }

    private fun readTable(conn: Connection, table: String): List<Map<String, Any?>> {
        conn.createStatement().use { st ->
            st.executeQuery("SELECT * FROM `$table`").use { rs ->
                val meta = rs.metaData
                val rows = ArrayList<Map<String, Any?>>()
                while (rs.next()) {
                    val row = LinkedHashMap<String, Any?>()
                    for (i in 1..meta.columnCount) {
                        row[meta.getColumnLabel(i).lowercase()] = BackupCodec.jsonValue(rs.getObject(i))
                    }
                    rows += row
                }
                return rows
            }
        }
    }

    private fun insert(conn: Connection, table: String, rows: List<Map<String, Any?>>) {
        if (rows.isEmpty()) return
        val columns = columns(conn, table)
        val present = columns.filter { col -> rows.any { it.containsKey(col.name) } }
        if (present.isEmpty()) return
        val sql = "INSERT INTO `$table` (${present.joinToString { "`${it.name}`" }}) VALUES (${present.joinToString { "?" }})"
        conn.prepareStatement(sql).use { ps ->
            for (row in rows) {
                present.forEachIndexed { index, col -> bind(ps, index + 1, row[col.name], col.type) }
                ps.addBatch()
            }
            ps.executeBatch()
        }
    }

    private fun columns(conn: Connection, table: String): List<Column> {
        conn.prepareStatement("SELECT * FROM `$table` WHERE 1 = 0").use { ps ->
            ps.executeQuery().use { rs ->
                val meta = rs.metaData
                return (1..meta.columnCount).map { Column(meta.getColumnLabel(it).lowercase(), meta.getColumnType(it)) }
            }
        }
    }

    private fun bind(ps: PreparedStatement, index: Int, value: Any?, sqlType: Int) {
        if (value == null) {
            ps.setNull(index, sqlType)
            return
        }
        when (sqlType) {
            Types.BIT, Types.BOOLEAN -> ps.setBoolean(index, truthy(value))
            Types.TINYINT, Types.SMALLINT, Types.INTEGER -> ps.setInt(index, longOf(value)?.toInt() ?: 0)
            Types.BIGINT -> ps.setLong(index, longOf(value) ?: 0L)
            Types.DECIMAL, Types.NUMERIC -> ps.setBigDecimal(index, java.math.BigDecimal(value.toString()))
            Types.FLOAT, Types.REAL, Types.DOUBLE -> ps.setDouble(index, value.toString().toDouble())
            else -> ps.setString(index, value.toString())
        }
    }

    private fun load(token: String): BackupBundle = BackupCodec.read(requireFresh(token))

    private fun requireFresh(token: String): Path {
        sweep()
        if (!token.matches(TOKEN)) throw BackupException("error.backupInvalid")
        val file = zipPath(token)
        if (!Files.exists(file)) throw BackupException("error.backupInvalid")
        val age = System.currentTimeMillis() - file.getLastModifiedTime().toMillis()
        if (age > TimeUnit.MINUTES.toMillis(30)) {
            delete(token)
            throw BackupException("error.backupInvalid")
        }
        return file
    }

    private fun sweep() {
        if (!Files.isDirectory(dir)) return
        val cutoff = Instant.now().minusSeconds(TimeUnit.MINUTES.toSeconds(30))
        Files.list(dir).use { stream ->
            stream.forEach { path ->
                if (path.getLastModifiedTime().toInstant().isBefore(cutoff)) path.deleteIfExists()
            }
        }
    }

    private fun delete(token: String) {
        zipPath(token).deleteIfExists()
        marker(token).deleteIfExists()
    }

    private fun zipPath(token: String): Path = dir.resolve("$token.zip")

    private fun marker(token: String): Path = dir.resolve("$token.verified")

    private fun longOf(value: Any?): Long? = when (value) {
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

    private data class Column(val name: String, val type: Int)

    companion object {
        private val TOKEN = Regex("^[0-9a-fA-F-]{36}$")
    }
}

data class BackupPreview(
    val roots: List<String>,
    val workCount: Long,
    val fileCount: Long,
)
