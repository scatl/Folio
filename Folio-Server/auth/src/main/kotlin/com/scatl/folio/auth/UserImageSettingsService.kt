package com.scatl.folio.auth

import com.scatl.folio.entity.AppUserSettings
import com.scatl.folio.repository.AppUserRepository
import com.scatl.folio.repository.AppUserSettingsRepository
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.time.Instant

@Service
open class UserImageSettingsService(
    private val users: AppUserRepository,
    private val settings: AppUserSettingsRepository,
) {
    @Transactional(readOnly = true)
    open fun view(username: String): UserImageSizesView {
        val userId = requireUserId(username)
        val row = settings.findById(userId).orElse(null) ?: return UserImageSizesView.defaults()
        return row.toView()
    }

    @Transactional
    open fun update(username: String, body: UserImageSizesUpdate): UserImageSizesView {
        val userId = requireUserId(username)
        val row = settings.findById(userId).orElseGet {
            AppUserSettings().apply { this.userId = userId }
        }
        row.tmdbPosterSize = size(body.poster, "settings.posterSize")
        row.tmdbBackdropSize = size(body.backdrop, "settings.backdropSize")
        row.tmdbStillSize = size(body.still, "settings.stillSize")
        row.tmdbProfileSize = size(body.profile, "settings.profileSize")
        row.tmdbLogoSize = size(body.logo, "settings.logoSize")
        row.updatedAt = Instant.now()
        return settings.save(row).toView()
    }

    private fun requireUserId(username: String): Long {
        val user = users.findByUsername(username)
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        return user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
    }

    private fun size(raw: String, label: String): String {
        val value = raw.trim()
        if (!IMAGE_SIZE.matches(value)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, label)
        }
        return value
    }

    private fun AppUserSettings.toView() = UserImageSizesView(
        poster = tmdbPosterSize,
        backdrop = tmdbBackdropSize,
        still = tmdbStillSize,
        profile = tmdbProfileSize,
        logo = tmdbLogoSize,
    )

    companion object {
        private val IMAGE_SIZE = Regex("""^(original|[wh]\d+)$""", RegexOption.IGNORE_CASE)
    }
}
