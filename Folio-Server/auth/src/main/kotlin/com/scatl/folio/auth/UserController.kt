package com.scatl.folio.auth

import jakarta.servlet.http.HttpServletRequest
import jakarta.validation.Valid
import org.springframework.security.core.Authentication
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PatchMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController

@RestController
@RequestMapping("/api/users")
class UserController(
    private val authService: AuthService,
    private val devices: DeviceService,
    private val loginLogs: LoginLogService,
) {
    @GetMapping
    fun list(): List<AuthUserView> = authService.listUsers()

    @PostMapping
    fun create(@Valid @RequestBody body: CreateUserRequest): AuthUserView = authService.createUser(body)

    @PatchMapping("/{id}")
    fun update(
        @PathVariable id: Long,
        @Valid @RequestBody body: UpdateUserRequest,
        authentication: Authentication,
    ): AuthUserView = authService.updateUser(id, authentication.name, body)

    @DeleteMapping("/{id}")
    fun delete(@PathVariable id: Long, authentication: Authentication): Map<String, Boolean> {
        authService.deleteUser(id, authentication.name)
        return mapOf("ok" to true)
    }

    @GetMapping("/{id}/devices")
    fun devices(@PathVariable id: Long, request: HttpServletRequest): List<AuthDeviceView> {
        val userId = devices.requireUserIdById(id)
        val current = request.getSession(false)?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String
        return devices.listForUser(userId, current)
    }

    @DeleteMapping("/{id}/devices/{deviceId}")
    fun revokeDevice(
        @PathVariable id: Long,
        @PathVariable deviceId: Long,
        request: HttpServletRequest,
    ): Map<String, Boolean> {
        val userId = devices.requireUserIdById(id)
        val current = request.getSession(false)?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String
        val revokedCurrent = devices.revokeForUser(userId, deviceId, current)
        return mapOf("ok" to true, "current" to revokedCurrent)
    }

    @GetMapping("/{id}/login-logs")
    fun loginLogs(
        @PathVariable id: Long,
        @RequestParam(required = false) q: String?,
        @RequestParam(required = false) success: Boolean?,
        @RequestParam(defaultValue = "0") page: Int,
        @RequestParam(defaultValue = "20") size: Int,
    ): AuthLoginLogPage {
        val userId = devices.requireUserIdById(id)
        return loginLogs.pageForUser(userId, q, success, page, size)
    }
}
