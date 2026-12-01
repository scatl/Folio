package com.scatl.folio.auth

import org.springframework.security.core.session.SessionInformation
import org.springframework.security.core.session.SessionRegistry
import org.springframework.security.core.userdetails.User
import org.springframework.stereotype.Service
import java.util.concurrent.ConcurrentHashMap

@Service
class UserSessionService(
    private val sessions: SessionRegistry,
) {
    private val deviceBySession = ConcurrentHashMap<String, Pair<Long, String>>()

    fun bindDevice(sessionId: String, userId: Long, deviceId: String) {
        val id = deviceId.trim()
        if (sessionId.isEmpty() || id.isEmpty()) return
        deviceBySession[sessionId] = userId to id
    }

    fun unbind(sessionId: String) {
        deviceBySession.remove(sessionId)
    }

    fun deviceIdOf(sessionId: String?): String? {
        if (sessionId.isNullOrBlank()) return null
        return deviceBySession[sessionId]?.second
    }

    fun expire(username: String) {
        val name = username.trim()
        if (name.isEmpty()) return
        for (info in sessionsFor(name)) {
            info.expireNow()
            deviceBySession.remove(info.sessionId)
        }
    }

    fun expireByDevice(userId: Long, deviceId: String) {
        val wanted = deviceId.trim()
        if (wanted.isEmpty()) return
        val victims = deviceBySession.entries
            .filter { it.value.first == userId && it.value.second == wanted }
            .map { it.key }
        for (sessionId in victims) {
            sessions.getSessionInformation(sessionId)?.expireNow()
            deviceBySession.remove(sessionId)
        }
    }

    private fun sessionsFor(username: String): List<SessionInformation> {
        val principal = User.withUsername(username).password("").roles("USER").build()
        return sessions.getAllSessions(principal, false)
    }
}
