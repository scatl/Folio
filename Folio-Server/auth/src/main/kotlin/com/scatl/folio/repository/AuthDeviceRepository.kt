package com.scatl.folio.repository

import com.scatl.folio.entity.AuthDevice
import org.springframework.data.jpa.repository.JpaRepository
import java.util.Optional

interface AuthDeviceRepository : JpaRepository<AuthDevice, Long> {
    fun findByUserIdAndDeviceId(userId: Long, deviceId: String): Optional<AuthDevice>

    fun findByUserIdOrderByLastSeenAtDesc(userId: Long): List<AuthDevice>

    fun findByUserIdAndId(userId: Long, id: Long): Optional<AuthDevice>
}
