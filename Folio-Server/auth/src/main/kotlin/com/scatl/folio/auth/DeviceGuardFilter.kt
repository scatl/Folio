package com.scatl.folio.auth

import com.scatl.folio.i18n.I18nMessages
import com.scatl.folio.i18n.RequestLocales
import jakarta.servlet.FilterChain
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletResponse
import org.springframework.http.MediaType
import org.springframework.security.core.context.SecurityContextHolder
import org.springframework.web.filter.OncePerRequestFilter

class DeviceGuardFilter(
    private val devices: DeviceService,
) : OncePerRequestFilter() {
    override fun shouldNotFilter(request: HttpServletRequest): Boolean {
        val path = request.requestURI ?: return true
        return !path.startsWith("/api/") ||
            path == "/api/auth/login" ||
            path == "/api/auth/posters" ||
            path == "/api/server/identity"
    }

    override fun doFilterInternal(
        request: HttpServletRequest,
        response: HttpServletResponse,
        filterChain: FilterChain,
    ) {
        val session = request.getSession(false)
        val deviceId = session?.getAttribute(DeviceService.SESSION_DEVICE_ID) as? String
        val userId = (session?.getAttribute(DeviceService.SESSION_USER_ID) as? Number)?.toLong()
        if (session != null && !deviceId.isNullOrBlank() && userId != null) {
            if (devices.isRevoked(userId, deviceId)) {
                session.invalidate()
                SecurityContextHolder.clearContext()
                val locale = RequestLocales.resolve(request.getHeader("Accept-Language"))
                val msg = I18nMessages.translate(locale, "error.deviceRevoked")
                    .replace("\\", "\\\\")
                    .replace("\"", "\\\"")
                response.status = HttpServletResponse.SC_UNAUTHORIZED
                response.contentType = MediaType.APPLICATION_JSON_VALUE
                response.characterEncoding = Charsets.UTF_8.name()
                response.writer.write("""{"code":401,"data":null,"msg":"$msg"}""")
                return
            }
            devices.touchIfDue(
                userId,
                deviceId,
                clientIp(request),
                request.getHeader("User-Agent"),
                request.getHeader(DeviceService.DEVICE_NAME_HEADER),
            )
        }
        filterChain.doFilter(request, response)
    }

    private fun clientIp(request: HttpServletRequest): String? {
        val forwarded = request.getHeader("X-Forwarded-For")?.split(',')?.firstOrNull()?.trim()
        if (!forwarded.isNullOrEmpty()) return forwarded
        return request.remoteAddr
    }
}
