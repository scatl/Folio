package com.scatl.folio.library

import com.scatl.folio.auth.DeviceRevokedEvent
import org.springframework.stereotype.Component
import org.springframework.transaction.event.TransactionPhase
import org.springframework.transaction.event.TransactionalEventListener

@Component
class DeviceRevokedSseListener(
    private val hub: ScrapeEventHub,
) {
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    fun onDeviceRevoked(event: DeviceRevokedEvent) {
        hub.publish(
            "auth.device-revoked",
            mapOf(
                "userId" to event.userId,
                "deviceId" to event.deviceId,
            ),
        )
    }
}
