package com.scatl.folio.auth

import com.scatl.folio.entity.AuthLoginLog
import com.scatl.folio.repository.AuthDeviceRepository
import com.scatl.folio.repository.AuthLoginLogRepository
import org.springframework.data.domain.PageRequest
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import java.time.Instant
import kotlin.math.max

@Service
open class LoginLogService(
    private val logs: AuthLoginLogRepository,
    private val devices: AuthDeviceRepository,
) {
    @Transactional
    open fun record(
        userId: Long?,
        username: String,
        success: Boolean,
        failureReason: String?,
        deviceId: String?,
        deviceName: String?,
        ip: String?,
        userAgent: String?,
    ) {
        logs.save(
            AuthLoginLog().apply {
                this.userId = userId
                this.username = username.trim().ifEmpty { "-" }
                this.success = success
                this.failureReason = failureReason?.trim()?.takeIf { it.isNotEmpty() }?.take(128)
                this.deviceId = deviceId?.trim()?.takeIf { it.isNotEmpty() }?.take(64)
                this.deviceName = deviceName?.trim()?.takeIf { it.isNotEmpty() }?.take(128)
                this.ip = ip?.trim()?.takeIf { it.isNotEmpty() }?.take(64)
                this.userAgent = userAgent?.trim()?.takeIf { it.isNotEmpty() }?.take(512)
                createdAt = Instant.now()
            },
        )
    }

    @Transactional(readOnly = true)
    open fun pageForUser(userId: Long, success: Boolean?, page: Int, size: Int): AuthLoginLogPage {
        val pageable = pageRequest(page, size)
        val result = if (success == null) {
            logs.findByUserIdOrderByCreatedAtDesc(userId, pageable)
        } else {
            logs.findByUserIdAndSuccessOrderByCreatedAtDesc(userId, success, pageable)
        }
        return toPage(result.number, result.size, result.totalElements, result.content)
    }

    @Transactional(readOnly = true)
    open fun pageAll(username: String?, success: Boolean?, page: Int, size: Int): AuthLoginLogPage {
        val q = username?.trim().orEmpty()
        val pageable = pageRequest(page, size)
        val result = when {
            q.isEmpty() && success == null -> logs.findAllByOrderByCreatedAtDesc(pageable)
            q.isEmpty() && success != null -> logs.findBySuccessOrderByCreatedAtDesc(success, pageable)
            q.isNotEmpty() && success == null ->
                logs.findByUsernameContainingIgnoreCaseOrderByCreatedAtDesc(q, pageable)
            else ->
                logs.findByUsernameContainingIgnoreCaseAndSuccessOrderByCreatedAtDesc(q, success!!, pageable)
        }
        return toPage(result.number, result.size, result.totalElements, result.content)
    }

    private fun pageRequest(page: Int, size: Int) =
        PageRequest.of(max(page, 0), size.coerceIn(1, 100))

    private fun toPage(page: Int, size: Int, total: Long, rows: List<AuthLoginLog>) = AuthLoginLogPage(
        items = rows.map { view(it) },
        page = page,
        size = size,
        total = total,
        totalPages = if (size <= 0) 0 else ((total + size - 1) / size).toInt(),
    )

    private fun view(row: AuthLoginLog): AuthLoginLogView {
        val storedName = row.deviceName?.trim()?.takeIf { it.isNotEmpty() }
        val resolvedName = storedName ?: resolveDeviceName(row.userId, row.deviceId)
        return AuthLoginLogView(
            id = row.id ?: 0,
            userId = row.userId,
            username = row.username,
            success = row.success,
            failureReason = row.failureReason,
            deviceId = row.deviceId,
            deviceName = resolvedName,
            ip = row.ip,
            userAgent = row.userAgent,
            createdAt = row.createdAt,
        )
    }

    private fun resolveDeviceName(userId: Long?, deviceId: String?): String? {
        if (userId == null || deviceId.isNullOrBlank()) return null
        return devices.findByUserIdAndDeviceId(userId, deviceId).orElse(null)?.name?.trim()?.takeIf { it.isNotEmpty() }
    }
}
