package com.scatl.folio.auth

import jakarta.servlet.http.HttpSessionEvent
import jakarta.servlet.http.HttpSessionListener
import org.springframework.stereotype.Component

@Component
class DeviceSessionListener(
    private val sessions: UserSessionService,
) : HttpSessionListener {
    override fun sessionDestroyed(event: HttpSessionEvent) {
        sessions.unbind(event.session.id)
    }
}
