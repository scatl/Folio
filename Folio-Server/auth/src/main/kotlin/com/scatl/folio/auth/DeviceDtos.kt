package com.scatl.folio.auth

import java.time.Instant

data class AuthDeviceView(
    val id: Long,
    val deviceId: String,
    val name: String,
    val platform: String,
    val lastIp: String?,
    val lastUserAgent: String?,
    val lastSeenAt: Instant,
    val createdAt: Instant,
    val revoked: Boolean,
    val current: Boolean,
)

data class AuthLoginLogView(
    val id: Long,
    val userId: Long?,
    val username: String,
    val success: Boolean,
    val failureReason: String?,
    val deviceId: String?,
    val deviceName: String?,
    val ip: String?,
    val userAgent: String?,
    val createdAt: Instant,
)

data class AuthLoginLogPage(
    val items: List<AuthLoginLogView>,
    val page: Int,
    val size: Int,
    val total: Long,
    val totalPages: Int,
)
