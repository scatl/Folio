package com.scatl.folio.entity

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.GeneratedValue
import jakarta.persistence.GenerationType
import jakarta.persistence.Id
import jakarta.persistence.Table
import java.time.Instant

@Entity
@Table(name = "opensubtitles_sessions")
open class OpenSubtitlesSession {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    open var id: Long? = null

    @Column(name = "user_id", nullable = false)
    open var userId: Long = 0

    @Column(nullable = false, columnDefinition = "TEXT")
    open var token: String = ""

    @Column(name = "base_url", nullable = false, length = 512)
    open var baseUrl: String = ""

    @Column(length = 128)
    open var username: String? = null

    @Column(name = "expires_at", nullable = false)
    open var expiresAt: Instant = Instant.EPOCH

    @Column(name = "updated_at", nullable = false)
    open var updatedAt: Instant = Instant.EPOCH
}
