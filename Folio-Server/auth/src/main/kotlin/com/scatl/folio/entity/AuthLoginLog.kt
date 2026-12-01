package com.scatl.folio.entity

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.GeneratedValue
import jakarta.persistence.GenerationType
import jakarta.persistence.Id
import jakarta.persistence.Table
import java.time.Instant

@Entity
@Table(name = "auth_login_logs")
open class AuthLoginLog {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    open var id: Long? = null

    @Column(name = "user_id")
    open var userId: Long? = null

    @Column(nullable = false, length = 64)
    open var username: String = ""

    @Column(nullable = false)
    open var success: Boolean = false

    @Column(name = "failure_reason", length = 128)
    open var failureReason: String? = null

    @Column(name = "device_id", length = 64)
    open var deviceId: String? = null

    @Column(name = "device_name", length = 128)
    open var deviceName: String? = null

    @Column(length = 64)
    open var ip: String? = null

    @Column(name = "user_agent", length = 512)
    open var userAgent: String? = null

    @Column(name = "created_at", nullable = false)
    open var createdAt: Instant = Instant.EPOCH
}
