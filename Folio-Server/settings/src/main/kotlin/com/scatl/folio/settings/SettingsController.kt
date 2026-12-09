package com.scatl.folio.settings

import com.scatl.folio.dto.AppSettingsUpdateRequest
import com.scatl.folio.dto.AppSettingsView
import com.scatl.folio.dto.SetupRequest
import com.scatl.folio.dto.TmdbImageSizesView
import com.scatl.folio.provider.ProviderException
import com.scatl.folio.provider.RateLimitException
import com.scatl.folio.provider.TmdbClient
import com.scatl.folio.provider.TmdbImageSizeLists
import jakarta.validation.Valid
import org.springframework.http.HttpStatus
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController
import org.springframework.web.server.ResponseStatusException

@RestController
@RequestMapping("/api/settings")
class SettingsController(
    private val settings: AppSettingsService,
    private val tmdb: TmdbClient,
) {
    @GetMapping
    fun get(): AppSettingsView = settings.view()

    @PutMapping
    fun update(@Valid @RequestBody body: AppSettingsUpdateRequest): AppSettingsView = settings.update(body)

    @PostMapping("/setup")
    fun setup(@Valid @RequestBody body: SetupRequest): AppSettingsView {
        verifyTmdbApiKey(body.tmdbApiKey)
        return settings.completeSetup(body)
    }

    private fun verifyTmdbApiKey(raw: String) {
        try {
            tmdb.verifyApiKey(raw)
        } catch (ex: IllegalArgumentException) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.tmdbKeyRequired")
        } catch (ex: ProviderException) {
            when (ex.status) {
                401, 403 -> throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.tmdbKeyInvalid")
                else -> throw ResponseStatusException(HttpStatus.BAD_GATEWAY, "error.tmdbUnreachable")
            }
        } catch (ex: RateLimitException) {
            throw ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "error.tmdbRateLimited")
        } catch (ex: RuntimeException) {
            throw ResponseStatusException(HttpStatus.BAD_GATEWAY, "error.tmdbUnreachable")
        }
    }

    @GetMapping("/tmdb-image-sizes")
    fun tmdbImageSizes(): TmdbImageSizesView {
        val live = tmdb.configurationImageSizes()
        if (live != null) return live.toView("tmdb")
        return FALLBACK.toView("fallback")
    }

    private fun TmdbImageSizeLists.toView(source: String) = TmdbImageSizesView(
        source = source,
        poster = poster,
        backdrop = backdrop,
        still = still,
        profile = profile,
        logo = logo,
    )

    companion object {
        private val FALLBACK = TmdbImageSizeLists(
            poster = listOf("w92", "w154", "w185", "w342", "w500", "w780", "original"),
            backdrop = listOf("w300", "w780", "w1280", "original"),
            still = listOf("w92", "w185", "w300", "original"),
            profile = listOf("w45", "w185", "h632", "original"),
            logo = listOf("w45", "w92", "w154", "w185", "w300", "w500", "original"),
        )
    }
}
