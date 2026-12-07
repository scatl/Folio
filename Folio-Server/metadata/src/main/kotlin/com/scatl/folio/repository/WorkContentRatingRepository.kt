package com.scatl.folio.repository

import com.scatl.folio.entity.WorkContentRating
import org.springframework.data.jpa.repository.JpaRepository
import org.springframework.data.jpa.repository.Modifying
import org.springframework.data.jpa.repository.Query
import org.springframework.data.repository.query.Param

interface WorkContentRatingRepository : JpaRepository<WorkContentRating, Long> {
    fun findByWorkId(workId: Long): List<WorkContentRating>

    @Modifying(flushAutomatically = true)
    @Query("delete from WorkContentRating r where r.workId = :workId")
    fun deleteByWorkId(@Param("workId") workId: Long)
}
