package com.scatl.folio.provider

import com.scatl.folio.settings.FolioSettings
import org.slf4j.LoggerFactory
import org.springframework.http.HttpHeaders
import org.springframework.http.HttpStatusCode
import org.springframework.http.MediaType
import org.springframework.http.client.JdkClientHttpRequestFactory
import org.springframework.stereotype.Component
import org.springframework.web.client.RestClient
import org.springframework.web.client.RestClientException
import org.springframework.web.client.body
import org.springframework.web.util.UriBuilder
import java.net.URI
import java.net.http.HttpClient
import java.nio.charset.StandardCharsets
import java.time.Duration

class OpenSubtitlesQuotaException : RuntimeException("error.openSubtitlesQuotaExceeded")

class OpenSubtitlesAuthException : RuntimeException("error.openSubtitlesLoginFailed")

class OpenSubtitlesHttpException(val status: Int) : RuntimeException("error.openSubtitlesRequestFailed")

@Component
class OpenSubtitlesClient(
    private val appSettings: FolioSettings,
) {
    private val log = LoggerFactory.getLogger(javaClass)
    private val pacer = RequestPacer(2.0)
    private val settings get() = appSettings.current()

    fun configured(): Boolean = settings.opensubtitlesConfigured()

    fun search(query: SearchQuery, language: String): List<Hit> {
        val params = linkedMapOf<String, String>()
        params["languages"] = language
        params["order_by"] = "download_count"
        params["order_direction"] = "desc"
        if (query.movie) {
            params["type"] = "movie"
            query.tmdbId?.let { params["tmdb_id"] = it.toString() }
            query.imdbNumeric?.let { params["imdb_id"] = it.toString() }
        } else {
            params["type"] = "episode"
            query.tmdbId?.let { params["parent_tmdb_id"] = it.toString() }
            query.imdbNumeric?.let { params["parent_imdb_id"] = it.toString() }
            query.season?.let { params["season_number"] = it.toString() }
            query.episode?.let { params["episode_number"] = it.toString() }
        }
        val missingIds = query.tmdbId == null && query.imdbNumeric == null
        val missingEpisode = !query.movie && (query.season == null || query.episode == null)
        if (missingIds || missingEpisode) {
            query.title?.takeIf { it.isNotBlank() }?.let { params["query"] = it }
            query.year?.let { params["year"] = it.toString() }
        }
        val root = JsonBodies.read("opensubtitles", get("/subtitles", params))
        return JsonBodies.maps(root["data"]).mapNotNull { toHit(it) }
    }

    fun login(username: String, password: String): LoginResult {
        val body = """{"username":${jsonString(username)},"password":${jsonString(password)}}"""
        val root = JsonBodies.read("opensubtitles", post("/login", body, token = null, baseUrl = DEFAULT_BASE))
        val token = JsonBodies.text(root, "token")
            ?: throw OpenSubtitlesAuthException()
        val base = JsonBodies.text(root, "base_url")
        return LoginResult(token = token, baseUrl = normalizeBase(base), username = username.trim())
    }

    fun logout(token: String, baseUrl: String) {
        try {
            post("/logout", "{}", token = token, baseUrl = baseUrl)
        } catch (ex: RuntimeException) {
            log.debug("OpenSubtitles 退出会话失败: {}", ex.message)
        }
    }

    fun requestDownload(fileId: Long, token: String?, baseUrl: String): DownloadLink {
        val body = """{"file_id":$fileId}"""
        val root = JsonBodies.read(
            "opensubtitles",
            post("/download", body, token = token, baseUrl = baseUrl),
        )
        val link = JsonBodies.text(root, "link")
            ?: throw OpenSubtitlesHttpException(200)
        return DownloadLink(
            url = link,
            fileName = JsonBodies.text(root, "file_name"),
            remaining = JsonBodies.integer(root, "remaining"),
        )
    }

    fun fetchBytes(url: String): ByteArray {
        pacer.acquire()
        val timeout = Duration.ofSeconds(settings.httpTimeoutSeconds.coerceAtLeast(20))
        val http = httpClient(timeout)
        val factory = JdkClientHttpRequestFactory(http).apply { setReadTimeout(timeout) }
        val client = RestClient.builder().requestFactory(factory).build()
        return try {
            client.get()
                .uri(url)
                .header(HttpHeaders.USER_AGENT, USER_AGENT)
                .retrieve()
                .onStatus(::isFailedStatus) { _, response ->
                    throw OpenSubtitlesHttpException(response.statusCode.value())
                }
                .body<ByteArray>()
                ?: throw OpenSubtitlesHttpException(200)
        } catch (ex: OpenSubtitlesHttpException) {
            throw ex
        } catch (ex: RestClientException) {
            log.warn("OpenSubtitles 拉取字幕失败: {}", ex.message)
            throw OpenSubtitlesHttpException(0)
        }
    }

    private fun toHit(row: Map<String, Any?>): Hit? {
        val attributes = JsonBodies.map(row["attributes"])
        val files = JsonBodies.maps(attributes["files"])
        val file = files.firstOrNull() ?: return null
        val fileId = JsonBodies.longValue(file, "file_id") ?: return null
        val feature = JsonBodies.map(attributes["feature_details"])
        val title = JsonBodies.text(feature, "movie_name")
            ?: JsonBodies.text(feature, "title")
        return Hit(
            fileId = fileId,
            language = JsonBodies.text(attributes, "language"),
            title = title,
            releaseName = JsonBodies.text(attributes, "release"),
            downloadCount = JsonBodies.integer(attributes, "download_count") ?: 0,
            hearingImpaired = JsonBodies.bool(attributes, "hearing_impaired") == true,
            fileName = JsonBodies.text(file, "file_name"),
        )
    }

    private fun get(path: String, query: Map<String, String>): String {
        pacer.acquire()
        val client = restClient(DEFAULT_BASE)
        return try {
            client.get()
                .uri { builder -> applyQuery(builder.path(apiPath(DEFAULT_BASE, path)), query).build() }
                .headers { applyHeaders(it, token = null) }
                .retrieve()
                .onStatus(::isFailedStatus) { _, response -> handleError(response) }
                .body<String>()
                ?: throw OpenSubtitlesHttpException(200)
        } catch (ex: OpenSubtitlesQuotaException) {
            throw ex
        } catch (ex: OpenSubtitlesAuthException) {
            throw ex
        } catch (ex: OpenSubtitlesHttpException) {
            throw ex
        } catch (ex: RestClientException) {
            log.warn("OpenSubtitles GET {} 失败: {}", path, ex.message)
            throw OpenSubtitlesHttpException(0)
        }
    }

    private fun post(path: String, json: String, token: String?, baseUrl: String): String {
        pacer.acquire()
        val client = restClient(baseUrl)
        return try {
            client.post()
                .uri(apiPath(baseUrl, path))
                .contentType(MediaType.APPLICATION_JSON)
                .headers { applyHeaders(it, token) }
                .body(json.toByteArray(StandardCharsets.UTF_8))
                .retrieve()
                .onStatus(::isFailedStatus) { _, response -> handleError(response) }
                .body<String>()
                ?: throw OpenSubtitlesHttpException(200)
        } catch (ex: OpenSubtitlesQuotaException) {
            throw ex
        } catch (ex: OpenSubtitlesAuthException) {
            throw ex
        } catch (ex: OpenSubtitlesHttpException) {
            throw ex
        } catch (ex: RestClientException) {
            log.warn("OpenSubtitles POST {} 失败: {}", path, ex.message)
            throw OpenSubtitlesHttpException(0)
        }
    }

    private fun handleError(response: org.springframework.http.client.ClientHttpResponse) {
        val status = response.statusCode.value()
        val raw = response.body.readAllBytes()
        val text = raw.toString(StandardCharsets.UTF_8)
        val map = try {
            JsonBodies.read("opensubtitles", text)
        } catch (_: RuntimeException) {
            emptyMap()
        }
        if (status == 401 || status == 403) {
            throw OpenSubtitlesAuthException()
        }
        if (isQuota(status, map, text)) {
            throw OpenSubtitlesQuotaException()
        }
        log.warn("OpenSubtitles 请求失败 status={} body={}", status, text.take(240))
        throw OpenSubtitlesHttpException(status)
    }

    private fun isQuota(status: Int, map: Map<String, Any?>, text: String): Boolean {
        if (JsonBodies.integer(map, "remaining") == 0) return true
        val message = (JsonBodies.text(map, "message") ?: text).lowercase()
        if (status != 406 && status != 429) return false
        return "quota" in message ||
            "limit" in message ||
            "too many" in message ||
            "download" in message && ("remain" in message || "reset" in message)
    }

    private fun applyHeaders(headers: HttpHeaders, token: String?) {
        headers.set("Api-Key", settings.opensubtitlesApiKey.trim())
        headers.set(HttpHeaders.USER_AGENT, USER_AGENT)
        headers.accept = listOf(MediaType.APPLICATION_JSON)
        if (!token.isNullOrBlank()) {
            headers.set(HttpHeaders.AUTHORIZATION, "Bearer $token")
        }
    }

    private fun applyQuery(builder: UriBuilder, query: Map<String, String>): UriBuilder {
        query.forEach { (key, value) -> builder.queryParam(key, value) }
        return builder
    }

    private fun restClient(baseUrl: String): RestClient {
        val timeout = Duration.ofSeconds(settings.httpTimeoutSeconds.coerceAtLeast(8))
        val http = httpClient(timeout)
        val factory = JdkClientHttpRequestFactory(http).apply { setReadTimeout(timeout) }
        return RestClient.builder()
            .baseUrl(originOf(baseUrl))
            .requestFactory(factory)
            .build()
    }

    private fun httpClient(timeout: Duration): HttpClient =
        HttpClient.newBuilder()
            .connectTimeout(timeout)
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build()

    private fun isFailedStatus(status: HttpStatusCode): Boolean =
        status.isError || status.is3xxRedirection

    private fun originOf(baseUrl: String): String {
        val uri = URI.create(normalizeBase(baseUrl))
        val port = if (uri.port > 0) ":${uri.port}" else ""
        return "${uri.scheme}://${uri.host}$port"
    }

    private fun apiPath(baseUrl: String, path: String): String {
        val prefix = URI.create(normalizeBase(baseUrl)).path.trimEnd('/').ifBlank { "/api/v1" }
        val suffix = if (path.startsWith("/")) path else "/$path"
        return prefix + suffix
    }

    data class SearchQuery(
        val movie: Boolean,
        val tmdbId: Long?,
        val imdbId: String?,
        val season: Int?,
        val episode: Int?,
        val title: String?,
        val year: Int?,
    ) {
        val imdbNumeric: Long?
            get() = imdbId
                ?.trim()
                ?.removePrefix("tt")
                ?.removePrefix("TT")
                ?.toLongOrNull()
    }

    data class Hit(
        val fileId: Long,
        val language: String?,
        val title: String?,
        val releaseName: String?,
        val downloadCount: Int,
        val hearingImpaired: Boolean,
        val fileName: String?,
    )

    data class LoginResult(
        val token: String,
        val baseUrl: String,
        val username: String,
    )

    data class DownloadLink(
        val url: String,
        val fileName: String?,
        val remaining: Int?,
    )

    companion object {
        const val DEFAULT_BASE = "https://api.opensubtitles.com/api/v1"
        const val USER_AGENT = "Folio v0.1.0"

        fun normalizeBase(raw: String?): String {
            val value = raw?.trim().orEmpty()
            if (value.isEmpty()) return DEFAULT_BASE
            val withScheme = if (value.startsWith("http://") || value.startsWith("https://")) {
                value
            } else {
                "https://$value"
            }
            val trimmed = withScheme.trimEnd('/')
            return if (trimmed.endsWith("/api/v1")) trimmed else "$trimmed/api/v1"
        }

        private fun jsonString(value: String): String {
            val escaped = value
                .replace("\\", "\\\\")
                .replace("\"", "\\\"")
                .replace("\n", "\\n")
                .replace("\r", "\\r")
                .replace("\t", "\\t")
            return "\"$escaped\""
        }
    }
}
