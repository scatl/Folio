package com.scatl.folio.auth

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.springframework.security.core.session.SessionInformation
import org.springframework.security.core.session.SessionRegistry

class UserSessionServiceTest {
    private val registry = mock<SessionRegistry>()
    private val service = UserSessionService(registry)

    @Test
    fun expireByDeviceExpiresBoundSessionsOnly() {
        service.bindDevice("s1", 1, "phone")
        service.bindDevice("s2", 1, "tablet")
        val info = mock<SessionInformation>()
        whenever(registry.getSessionInformation("s1")).thenReturn(info)

        service.expireByDevice(1, "phone")

        verify(info).expireNow()
        assertNull(service.deviceIdOf("s1"))
        assertEquals("tablet", service.deviceIdOf("s2"))
    }

    @Test
    fun bindAndUnbindTrackDeviceId() {
        service.bindDevice("abc", 9, "web-1")
        assertEquals("web-1", service.deviceIdOf("abc"))
        service.unbind("abc")
        assertNull(service.deviceIdOf("abc"))
    }
}
