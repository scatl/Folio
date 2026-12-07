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
        row.tmdbPosterSize = size(body.poster, "海报尺寸")
        row.tmdbBackdropSize = size(body.backdrop, "背景尺寸")
        row.tmdbStillSize = size(body.still, "剧照尺寸")
        row.tmdbProfileSize = size(body.profile, "头像尺寸")
        row.tmdbLogoSize = size(body.logo, "Logo 尺寸")
        row.updatedAt = Instant.now()
        return settings.save(row).toView()
    }

    private fun requireUserId(username: String): Long {
        val user = users.findByUsername(username)
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "请先登录")
        return user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "请先登录")
    }

    private fun size(raw: String, label: String): String {
        val value = raw.trim()
        if (!IMAGE_SIZE.matches(value)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "$label 格式无效，应为 original / w数字 / h数字")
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
