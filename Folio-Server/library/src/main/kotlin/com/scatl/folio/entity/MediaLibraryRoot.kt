package com.scatl.folio.entity

import jakarta.persistence.Column
import jakarta.persistence.Entity
import jakarta.persistence.FetchType
import jakarta.persistence.GeneratedValue
import jakarta.persistence.GenerationType
import jakarta.persistence.Id
import jakarta.persistence.JoinColumn
import jakarta.persistence.ManyToOne
import jakarta.persistence.Table
import java.time.Instant

@Entity
@Table(name = "media_library_roots")
open class MediaLibraryRoot {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    open var id: Long? = null

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "media_library_id", nullable = false)
    open var mediaLibrary: MediaLibrary? = null

    @Column(name = "root_path", nullable = false, length = 1024)
    open var rootPath: String = ""

    @Column(name = "sort_order", nullable = false)
    open var sortOrder: Int = 0

    @Column(name = "created_at", nullable = false)
    open var createdAt: Instant = Instant.EPOCH
}
