package com.scatl.folio.entity

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.GeneratedValue
import jakarta.persistence.GenerationType
import jakarta.persistence.Id
import jakarta.persistence.Table
import java.time.Instant

@Entity
@Table(name = "auth_devices")
open class AuthDevice {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    open var id: Long? = null

    @Column(name = "user_id", nullable = false)
    open var userId: Long = 0

    @Column(name = "device_id", nullable = false, length = 64)
    open var deviceId: String = ""

    @Column(nullable = false, length = 128)
    open var name: String = ""

    @Column(nullable = false, length = 32)
    open var platform: String = "unknown"

    @Column(name = "last_ip", length = 64)
    open var lastIp: String? = null

    @Column(name = "last_user_agent", length = 512)
    open var lastUserAgent: String? = null

    @Column(name = "last_seen_at", nullable = false)
    open var lastSeenAt: Instant = Instant.EPOCH

    @Column(name = "created_at", nullable = false)
    open var createdAt: Instant = Instant.EPOCH

    @Column(name = "revoked_at")
    open var revokedAt: Instant? = null
}
