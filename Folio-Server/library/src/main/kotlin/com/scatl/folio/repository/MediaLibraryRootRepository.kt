package com.scatl.folio.repository

import com.scatl.folio.entity.MediaLibraryRoot
import org.springframework.data.jpa.repository.JpaRepository
import org.springframework.data.jpa.repository.Query
import org.springframework.data.repository.query.Param

interface MediaLibraryRootRepository : JpaRepository<MediaLibraryRoot, Long> {
    fun findByMediaLibrary_IdOrderBySortOrderAscIdAsc(mediaLibraryId: Long): List<MediaLibraryRoot>

    fun findByMediaLibrary_IdIn(mediaLibraryIds: Collection<Long>): List<MediaLibraryRoot>

    fun deleteByMediaLibrary_Id(mediaLibraryId: Long)

    @Query("select r.mediaLibrary.id from MediaLibraryRoot r where r.rootPath = :rootPath")
    fun findOwnerLibraryId(@Param("rootPath") rootPath: String): Long?
}
