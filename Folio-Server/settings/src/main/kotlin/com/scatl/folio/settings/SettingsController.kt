package com.scatl.folio.settings

import com.scatl.folio.dto.AppSettingsUpdateRequest
import com.scatl.folio.dto.AppSettingsView
import com.scatl.folio.dto.TmdbImageSizesView
import com.scatl.folio.provider.TmdbClient
import com.scatl.folio.provider.TmdbImageSizeLists
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController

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
