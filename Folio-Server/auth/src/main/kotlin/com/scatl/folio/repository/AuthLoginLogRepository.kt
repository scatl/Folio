package com.scatl.folio.repository

import com.scatl.folio.entity.AuthLoginLog
import org.springframework.data.domain.Page
import org.springframework.data.domain.Pageable
import org.springframework.data.jpa.repository.JpaRepository

interface AuthLoginLogRepository : JpaRepository<AuthLoginLog, Long> {
    fun findByUserIdOrderByCreatedAtDesc(userId: Long, pageable: Pageable): Page<AuthLoginLog>

    fun findByUserIdAndSuccessOrderByCreatedAtDesc(
        userId: Long,
        success: Boolean,
        pageable: Pageable,
    ): Page<AuthLoginLog>

    fun findAllByOrderByCreatedAtDesc(pageable: Pageable): Page<AuthLoginLog>

    fun findBySuccessOrderByCreatedAtDesc(success: Boolean, pageable: Pageable): Page<AuthLoginLog>

    fun findByUsernameContainingIgnoreCaseOrderByCreatedAtDesc(
        username: String,
        pageable: Pageable,
    ): Page<AuthLoginLog>

    fun findByUsernameContainingIgnoreCaseAndSuccessOrderByCreatedAtDesc(
        username: String,
        success: Boolean,
        pageable: Pageable,
    ): Page<AuthLoginLog>
}
