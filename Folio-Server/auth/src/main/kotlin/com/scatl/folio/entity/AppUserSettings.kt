package com.scatl.folio.entity

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.Id
import jakarta.persistence.Table
import java.time.Instant

@Entity
@Table(name = "app_user_settings")
open class AppUserSettings {
    @Id
    @Column(name = "user_id", nullable = false)
    open var userId: Long = 0

    @Column(name = "tmdb_poster_size", nullable = false, length = 32)
    open var tmdbPosterSize: String = "original"

    @Column(name = "tmdb_backdrop_size", nullable = false, length = 32)
    open var tmdbBackdropSize: String = "original"

    @Column(name = "tmdb_still_size", nullable = false, length = 32)
    open var tmdbStillSize: String = "original"

    @Column(name = "tmdb_profile_size", nullable = false, length = 32)
    open var tmdbProfileSize: String = "original"

    @Column(name = "tmdb_logo_size", nullable = false, length = 32)
    open var tmdbLogoSize: String = "original"

    /** Null means follow the client system/browser language. */
    @Column(name = "ui_locale", length = 16)
    open var uiLocale: String? = null

    /** show | blur | hide — how adult-flagged works appear for this account. */
    @Column(name = "adult_content", nullable = false, length = 16)
    open var adultContent: String = "blur"

    @Column(name = "updated_at", nullable = false)
    open var updatedAt: Instant = Instant.EPOCH
}
