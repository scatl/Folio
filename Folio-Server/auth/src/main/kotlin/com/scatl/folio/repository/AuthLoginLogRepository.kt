package com.scatl.folio.repository

import com.scatl.folio.entity.AuthLoginLog
import org.springframework.data.domain.Page
import org.springframework.data.domain.Pageable
import org.springframework.data.jpa.repository.JpaRepository
import org.springframework.data.jpa.repository.Query
import org.springframework.data.repository.query.Param

interface AuthLoginLogRepository : JpaRepository<AuthLoginLog, Long> {
    @Query(
        """
        SELECT l FROM AuthLoginLog l
        WHERE (:userId IS NULL OR l.userId = :userId)
          AND (:success IS NULL OR l.success = :success)
          AND (
            :q IS NULL OR :q = ''
            OR LOWER(l.username) LIKE LOWER(CONCAT('%', :q, '%'))
            OR LOWER(COALESCE(l.ip, '')) LIKE LOWER(CONCAT('%', :q, '%'))
            OR LOWER(COALESCE(l.deviceId, '')) LIKE LOWER(CONCAT('%', :q, '%'))
            OR LOWER(COALESCE(l.deviceName, '')) LIKE LOWER(CONCAT('%', :q, '%'))
          )
        ORDER BY l.createdAt DESC
        """,
    )
    fun search(
        @Param("userId") userId: Long?,
        @Param("q") q: String?,
        @Param("success") success: Boolean?,
        pageable: Pageable,
    ): Page<AuthLoginLog>
}
