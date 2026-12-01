package com.scatl.folio.auth

import com.scatl.folio.entity.AuthLoginLog
import com.scatl.folio.repository.AuthDeviceRepository
import com.scatl.folio.repository.AuthLoginLogRepository
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.mockito.kotlin.any
import org.mockito.kotlin.argumentCaptor
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.springframework.data.domain.PageImpl
import org.springframework.data.domain.PageRequest

class LoginLogServiceTest {
    private val logs = mock<AuthLoginLogRepository>()
    private val devices = mock<AuthDeviceRepository>()
    private val service = LoginLogService(logs, devices)

    @Test
    fun recordWritesFailureReason() {
        whenever(logs.save(any<AuthLoginLog>())).thenAnswer { it.getArgument(0) }

        service.record(null, "folio", false, "用户名或密码错误", "dev-1", "小米 15", "127.0.0.1", "ua")

        val captor = argumentCaptor<AuthLoginLog>()
        verify(logs).save(captor.capture())
        assertFalse(captor.firstValue.success)
        assertEquals("用户名或密码错误", captor.firstValue.failureReason)
        assertEquals("dev-1", captor.firstValue.deviceId)
        assertEquals("小米 15", captor.firstValue.deviceName)
    }

    @Test
    fun pageForUserMapsRows() {
        val row = AuthLoginLog().apply {
            id = 11
            userId = 2
            username = "folio"
            success = true
            createdAt = java.time.Instant.parse("2026-01-01T00:00:00Z")
        }
        whenever(logs.findByUserIdOrderByCreatedAtDesc(2, PageRequest.of(0, 20)))
            .thenReturn(PageImpl(listOf(row), PageRequest.of(0, 20), 1))

        val page = service.pageForUser(2, null, 0, 20)
        assertEquals(1, page.total)
        assertEquals(1, page.items.size)
        assertTrue(page.items[0].success)
        assertEquals(11, page.items[0].id)
    }
}
