package com.scatl.folio.auth

import com.scatl.folio.entity.AuthDevice
import com.scatl.folio.repository.AppUserRepository
import com.scatl.folio.repository.AuthDeviceRepository
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.mockito.kotlin.any
import org.mockito.kotlin.argumentCaptor
import org.mockito.kotlin.eq
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.springframework.context.ApplicationEventPublisher
import java.util.Optional

class DeviceServiceTest {
    private val devices = mock<AuthDeviceRepository>()
    private val users = mock<AppUserRepository>()
    private val sessions = mock<UserSessionService>()
    private val events = mock<ApplicationEventPublisher>()
    private val service = DeviceService(devices, users, sessions, events)

    @Test
    fun touchOnLoginCreatesDeviceAndClearsRevoked() {
        whenever(devices.findByUserIdAndDeviceId(1, "phone-1")).thenReturn(Optional.empty())
        whenever(devices.save(any<AuthDevice>())).thenAnswer { invocation ->
            val row = invocation.getArgument<AuthDevice>(0)
            row.id = 9
            row
        }

        val saved = service.touchOnLogin(1, "phone-1", "Pixel", "android", "10.0.0.2", "ua")

        assertNotNull(saved)
        assertEquals("phone-1", saved!!.deviceId)
        assertEquals("Pixel", saved.name)
        assertEquals("android", saved.platform)
        assertNull(saved.revokedAt)
        assertEquals("10.0.0.2", saved.lastIp)
    }

    @Test
    fun touchOnLoginKeepsAndroidVersionInPlatform() {
        whenever(devices.findByUserIdAndDeviceId(1, "phone-1")).thenReturn(Optional.empty())
        whenever(devices.save(any<AuthDevice>())).thenAnswer { invocation ->
            val row = invocation.getArgument<AuthDevice>(0)
            row.id = 11
            row
        }

        val saved = service.touchOnLogin(1, "phone-1", "小米 Mi 10", "android 13", "10.0.0.2", "ua")

        assertNotNull(saved)
        assertEquals("android 13", saved!!.platform)
    }

    @Test
    fun revokeMarksDeviceAndExpiresSessions() {
        val row = AuthDevice().apply {
            id = 3
            userId = 1
            deviceId = "phone-1"
            name = "Pixel"
            platform = "android"
        }
        whenever(devices.findByUserIdAndId(1, 3)).thenReturn(Optional.of(row))
        whenever(devices.save(any<AuthDevice>())).thenAnswer { it.getArgument(0) }

        val revokedCurrent = service.revokeForUser(1, 3, "phone-1")

        assertTrue(revokedCurrent)
        assertNotNull(row.revokedAt)
        verify(sessions).expireByDevice(1, "phone-1")
        verify(events).publishEvent(eq(DeviceRevokedEvent(userId = 1, deviceId = "phone-1")))
        val captor = argumentCaptor<AuthDevice>()
        verify(devices).save(captor.capture())
        assertTrue(captor.firstValue.revokedAt != null)
    }

    @Test
    fun isRevokedTrueAfterRevoke() {
        val row = AuthDevice().apply {
            id = 3
            userId = 1
            deviceId = "phone-1"
            revokedAt = java.time.Instant.now()
        }
        whenever(devices.findByUserIdAndDeviceId(1, "phone-1")).thenReturn(Optional.of(row))
        assertTrue(service.isRevoked(1, "phone-1"))
    }

    @Test
    fun touchOnLoginWithoutDeviceIdSkipsPersist() {
        assertNull(service.touchOnLogin(1, null, "x", "web", "1.1.1.1", "ua"))
        verify(devices, never()).save(any())
    }

    @Test
    fun listMarksCurrentDevice() {
        val current = AuthDevice().apply {
            id = 1
            userId = 7
            deviceId = "a"
            name = "A"
            platform = "web"
            lastSeenAt = java.time.Instant.parse("2026-01-02T00:00:00Z")
            createdAt = java.time.Instant.parse("2026-01-01T00:00:00Z")
        }
        val other = AuthDevice().apply {
            id = 2
            userId = 7
            deviceId = "b"
            name = "B"
            platform = "android"
            lastSeenAt = java.time.Instant.parse("2026-01-01T00:00:00Z")
            createdAt = java.time.Instant.parse("2026-01-01T00:00:00Z")
        }
        whenever(devices.findByUserIdOrderByLastSeenAtDesc(7)).thenReturn(listOf(current, other))

        val views = service.listForUser(7, "a")
        assertEquals(2, views.size)
        assertTrue(views[0].current)
        assertFalse(views[1].current)
        assertEquals(current.lastSeenAt, views[0].lastSeenAt)
    }
}
