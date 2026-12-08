package com.scatl.folio.library

import com.scatl.folio.entity.JobStatus
import com.scatl.folio.repository.ScrapeJobRepository
import com.scatl.folio.repository.WorkRepository
import com.scatl.folio.settings.ScrapeLanguageLock
import org.springframework.stereotype.Component

@Component
class CatalogScrapeLanguageLock(
    private val works: WorkRepository,
    private val jobs: ScrapeJobRepository,
) : ScrapeLanguageLock {
    override fun hasWorks(): Boolean = works.count() > 0

    override fun isScraping(): Boolean =
        jobs.countByStatusIn(listOf(JobStatus.queued, JobStatus.running)) > 0
}
