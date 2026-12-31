package com.scatl.folio.auth

import com.scatl.folio.entity.AuthDevice
import com.scatl.folio.repository.AppUserRepository
import com.scatl.folio.repository.AuthDeviceRepository
import org.springframework.context.ApplicationEventPublisher
import org.springframework.http.HttpStatus
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.time.Duration
import java.time.Instant
import java.util.concurrent.ConcurrentHashMap

@Service
open class DeviceService(
    private val devices: AuthDeviceRepository,
    private val users: AppUserRepository,
    private val sessions: UserSessionService,
    private val events: ApplicationEventPublisher,
) {
    private val lastTouch = ConcurrentHashMap<String, Instant>()

    @Transactional
    open fun touchOnLogin(
        userId: Long,
        deviceId: String?,
        deviceName: String?,
        platform: String?,
        ip: String?,
        userAgent: String?,
    ): AuthDevice? {
        val id = deviceId?.trim().orEmpty()
        if (id.isEmpty()) return null
        val now = Instant.now()
        val existing = devices.findByUserIdAndDeviceId(userId, id).orElse(null)
        val row = existing ?: AuthDevice().apply {
            this.userId = userId
            this.deviceId = id
            createdAt = now
        }
        val resolvedName =
            deviceName?.trim()?.takeIf { it.isNotEmpty() }
                ?: row.name.ifBlank { defaultName(platform) }
        row.name = clip(resolvedName, 128) ?: resolvedName
        row.platform = normalizePlatform(platform)
        row.lastIp = clip(ip, 64)
        row.lastUserAgent = clip(userAgent, 512)
        row.lastSeenAt = now
        row.revokedAt = null
        val saved = devices.save(row)
        lastTouch["$userId:$id"] = now
        return saved
    }

    @Transactional
    open fun touchIfDue(
        userId: Long,
        deviceId: String,
        ip: String?,
        userAgent: String?,
        deviceName: String? = null,
    ) {
        val key = "$userId:$deviceId"
        val now = Instant.now()
        val previous = lastTouch[key]
        val due = previous == null || Duration.between(previous, now) >= TOUCH_INTERVAL
        val incoming = deviceName?.trim()?.takeIf { it.isNotEmpty() }
        if (!due && incoming == null) return
        val row = devices.findByUserIdAndDeviceId(userId, deviceId).orElse(null) ?: return
        if (row.revokedAt != null) return
        var dirty = false
        if (due) {
            row.lastIp = clip(ip, 64) ?: row.lastIp
            row.lastUserAgent = clip(userAgent, 512) ?: row.lastUserAgent
            row.lastSeenAt = now
            lastTouch[key] = now
            dirty = true
        }
        if (incoming != null && incoming != row.name) {
            row.name = clip(incoming, 128) ?: row.name
            dirty = true
        }
        if (dirty) devices.save(row)
    }

    @Transactional(readOnly = true)
    open fun displayName(userId: Long, deviceId: String?, headerName: String?): String? {
        val incoming = clip(headerName, 128)
        if (incoming != null) return incoming
        val id = deviceId?.trim().orEmpty()
        if (id.isEmpty()) return null
        return devices.findByUserIdAndDeviceId(userId, id).orElse(null)?.name?.trim()?.takeIf { it.isNotEmpty() }
    }

    @Transactional(readOnly = true)
    open fun isRevoked(userId: Long, deviceId: String): Boolean {
        val row = devices.findByUserIdAndDeviceId(userId, deviceId).orElse(null) ?: return false
        return row.revokedAt != null
    }

    @Transactional(readOnly = true)
    open fun listForUser(userId: Long, currentDeviceId: String?): List<AuthDeviceView> =
        devices.findByUserIdOrderByLastSeenAtDesc(userId).map { view(it, currentDeviceId) }

    @Transactional
    open fun revokeForUser(userId: Long, deviceRowId: Long, currentDeviceId: String?): Boolean {
        val row = devices.findByUserIdAndId(userId, deviceRowId).orElse(null)
            ?: throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.deviceNotFound")
        if (row.revokedAt == null) {
            row.revokedAt = Instant.now()
            devices.save(row)
        }
        sessions.expireByDevice(userId, row.deviceId)
        events.publishEvent(DeviceRevokedEvent(userId = userId, deviceId = row.deviceId))
        return currentDeviceId != null && currentDeviceId == row.deviceId
    }

    @Transactional(readOnly = true)
    open fun requireUserId(username: String): Long {
        val user = users.findByUsername(username.trim())
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        return user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
    }

    @Transactional(readOnly = true)
    open fun requireUserIdById(userId: Long): Long {
        if (!users.existsById(userId)) {
            throw ResponseStatusException(HttpStatus.NOT_FOUND, "error.userNotFound")
        }
        return userId
    }

    private fun view(row: AuthDevice, currentDeviceId: String?) = AuthDeviceView(
        id = row.id ?: 0,
        deviceId = row.deviceId,
        name = row.name,
        platform = row.platform,
        lastIp = row.lastIp,
        lastUserAgent = row.lastUserAgent,
        lastSeenAt = row.lastSeenAt,
        createdAt = row.createdAt,
        revoked = row.revokedAt != null,
        current = currentDeviceId != null && currentDeviceId == row.deviceId && row.revokedAt == null,
    )

    private fun normalizePlatform(raw: String?): String {
        val value = raw?.trim()?.lowercase()?.replace(Regex("\\s+"), " ").orEmpty()
        return when {
            value == "web" -> "web"
            value == "android" || value.startsWith("android ") -> value.take(32)
            value == "ios" || value.startsWith("ios ") -> value.take(32)
            else -> "unknown"
        }
    }

    private fun defaultName(platform: String?): String {
        val normalized = normalizePlatform(platform)
        return when {
            normalized.startsWith("android") || normalized.startsWith("ios") -> "Folio Client"
            normalized == "web" -> "Folio Web"
            else -> "account.unknownDevice"
        }
    }

    private fun clip(value: String?, max: Int): String? {
        val text = value?.trim().orEmpty()
        if (text.isEmpty()) return null
        return if (text.length <= max) text else text.take(max)
    }

    companion object {
        private val TOUCH_INTERVAL: Duration = Duration.ofMinutes(5)
        const val SESSION_DEVICE_ID = "folio.deviceId"
        const val SESSION_USER_ID = "folio.userId"
        const val DEVICE_NAME_HEADER = "X-Folio-Device-Name"
    }
}
