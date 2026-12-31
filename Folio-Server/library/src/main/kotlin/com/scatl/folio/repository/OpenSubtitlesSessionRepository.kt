package com.scatl.folio.repository

import com.scatl.folio.entity.OpenSubtitlesSession
import org.springframework.data.jpa.repository.JpaRepository
import java.util.Optional

interface OpenSubtitlesSessionRepository : JpaRepository<OpenSubtitlesSession, Long> {
    fun findByUserId(userId: Long): Optional<OpenSubtitlesSession>
}
