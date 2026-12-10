package com.scatl.folio.auth

import com.scatl.folio.repository.AppUserRepository
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletResponse
import jakarta.validation.Valid
import org.springframework.http.CacheControl
import org.springframework.http.HttpStatus
import org.springframework.http.ResponseEntity
import org.springframework.security.authentication.AuthenticationManager
import org.springframework.security.authentication.DisabledException
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken
import org.springframework.security.core.Authentication
import org.springframework.security.core.AuthenticationException
import org.springframework.security.core.context.SecurityContextHolder
import org.springframework.security.core.userdetails.User
import org.springframework.security.web.authentication.session.SessionAuthenticationStrategy
import org.springframework.security.web.context.SecurityContextRepository
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PathVariable
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.PutMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController
import org.springframework.web.server.ResponseStatusException

@RestController
@RequestMapping("/api/auth")
class AuthController(
    private val authenticationManager: AuthenticationManager,
    private val securityContextRepository: SecurityContextRepository,
    private val sessionAuthenticationStrategy: SessionAuthenticationStrategy,
    private val authService: AuthService,
    private val imageSettings: UserImageSettingsService,
    private val devices: DeviceService,
    private val loginLogs: LoginLogService,
    private val users: AppUserRepository,
    private val sessions: UserSessionService,
) {
    private val contextHolder = SecurityContextHolder.getContextHolderStrategy()

    @PostMapping("/login")
    fun login(
        @Valid @RequestBody body: LoginRequest,
        request: HttpServletRequest,
        response: HttpServletResponse,
    ): AuthUserView {
        val username = body.username.trim()
        val ip = clientIp(request)
        val ua = request.getHeader("User-Agent")
        val deviceId = body.deviceId?.trim()?.takeIf { it.isNotEmpty() }
        try {
            val authentication = authenticationManager.authenticate(
                UsernamePasswordAuthenticationToken(username, body.password),
            )
            val user = users.findByUsername(authentication.name)
                ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.badCredentials")
            val userId = user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.badCredentials")
            val device =
                devices.touchOnLogin(userId, deviceId, body.deviceName, body.platform, ip, ua)
            loginLogs.record(
                userId,
                authentication.name,
                true,
                null,
                deviceId,
                device?.name ?: body.deviceName,
                ip,
                ua,
            )
            val session = request.getSession(true)
            if (deviceId != null) {
                session.setAttribute(DeviceService.SESSION_DEVICE_ID, deviceId)
                session.setAttribute(DeviceService.SESSION_USER_ID, userId)
            }
            val context = contextHolder.createEmptyContext()
            context.authentication = authentication
            contextHolder.context = context
            sessionAuthenticationStrategy.onAuthentication(authentication, request, response)
            securityContextRepository.saveContext(context, request, response)
            if (deviceId != null) {
                sessions.bindDevice(session.id, userId, deviceId)
            }
            return authService.viewByUsername(authentication.name)
        } catch (error: DisabledException) {
            val userId = users.findByUsername(username)?.id
            loginLogs.record(userId, username, false, "error.accountDisabled", deviceId, body.deviceName, ip, ua)
            throw ResponseStatusException(HttpStatus.FORBIDDEN, "error.accountDisabled")
        } catch (error: AuthenticationException) {
            val userId = users.findByUsername(username)?.id
            loginLogs.record(userId, username, false, "error.badCredentials", deviceId, body.deviceName, ip, ua)
            throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.badCredentials")
        }
    }

    @GetMapping("/me")
    fun me(authentication: Authentication): AuthUserView = authService.viewByUsername(authentication.name)

    @PutMapping("/ui-locale")
    fun updateUiLocale(
        authentication: Authentication,
        @RequestBody body: UiLocaleUpdate,
    ): AuthUserView = authService.updateUiLocale(authentication.name, body)

    @PutMapping("/adult-content")
    fun updateAdultContent(
        authentication: Authentication,
        @RequestBody body: AdultContentUpdate,
    ): AuthUserView = authService.updateAdultContent(authentication.name, body)

    @GetMapping("/image-sizes")
    fun imageSizes(authentication: Authentication): ResponseEntity<UserImageSizesView> =
        ResponseEntity.ok()
            .cacheControl(CacheControl.noStore())
            .body(imageSettings.view(authentication.name))

    @PutMapping("/image-sizes")
    fun updateImageSizes(
        authentication: Authentication,
        @Valid @RequestBody body: UserImageSizesUpdate,
    ): UserImageSizesView = imageSettings.update(authentication.name, body)

    @GetMapping("/posters")
    fun posters(): List<String> = authService.loginPosters()

    @PostMapping("/logout")
    fun logout(request: HttpServletRequest, response: HttpServletResponse): Map<String, Boolean> {
        val session = request.getSession(false)
        if (session != null) {
            sessions.unbind(session.id)
            session.invalidate()
        }
        contextHolder.clearContext()
        return mapOf("ok" to true)
    }

    @GetMapping("/devices")
    fun myDevices(authentication: Authentication, request: HttpServletRequest): List<AuthDeviceView> {
        val userId = devices.requireUserId(authentication.name)
        return devices.listForUser(userId, currentDeviceId(request))
    }

    @DeleteMapping("/devices/{id}")
    fun revokeMyDevice(
        @PathVariable id: Long,
        authentication: Authentication,
        request: HttpServletRequest,
        response: HttpServletResponse,
    ): Map<String, Boolean> {
        val userId = devices.requireUserId(authentication.name)
        val current = currentDeviceId(request)
        val revokedCurrent = devices.revokeForUser(userId, id, current)
        if (revokedCurrent) {
            request.getSession(false)?.invalidate()
            contextHolder.clearContext()
        }
        return mapOf("ok" to true, "current" to revokedCurrent)
    }

    @GetMapping("/login-logs")
    fun myLoginLogs(
        authentication: Authentication,
        @RequestParam(required = false) q: String?,
        @RequestParam(required = false) success: Boolean?,
        @RequestParam(defaultValue = "0") page: Int,
        @RequestParam(defaultValue = "20") size: Int,
    ): AuthLoginLogPage {
        val userId = devices.requireUserId(authentication.name)
        return loginLogs.pageForUser(userId, q, success, page, size)
    }

    @PostMapping("/account")
    fun account(
        @Valid @RequestBody body: AccountUpdateRequest,
        authentication: Authentication,
        request: HttpServletRequest,
        response: HttpServletResponse,
    ): AuthUserView {
        val view = authService.updateAccount(authentication.name, body)
        val principal = User.withUsername(view.username)
            .password("")
            .authorities(authentication.authorities)
            .build()
        val refreshed = UsernamePasswordAuthenticationToken(principal, null, principal.authorities)
        val context = contextHolder.createEmptyContext()
        context.authentication = refreshed
        contextHolder.context = context
        sessionAuthenticationStrategy.onAuthentication(refreshed, request, response)
        securityContextRepository.saveContext(context, request, response)
        val session = request.getSession(false)
        val deviceId = session?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String
        val userId = (session?.getAttribute(DeviceService.SESSION_USER_ID) as? Number)?.toLong()
        if (session != null && !deviceId.isNullOrBlank() && userId != null) {
            sessions.bindDevice(session.id, userId, deviceId)
        }
        return view
    }

    private fun currentDeviceId(request: HttpServletRequest): String? =
        request.getSession(false)?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String

    private fun clientIp(request: HttpServletRequest): String? {
        val forwarded = request.getHeader("X-Forwarded-For")?.split(',')?.firstOrNull()?.trim()
        if (!forwarded.isNullOrEmpty()) return forwarded
        return request.remoteAddr
    }
}
