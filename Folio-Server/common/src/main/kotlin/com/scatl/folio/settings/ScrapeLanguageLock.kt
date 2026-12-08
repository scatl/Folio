package com.scatl.folio.settings

/** Gates whether the locked scrape/display language may still be changed. */
interface ScrapeLanguageLock {
    fun hasWorks(): Boolean

    fun isScraping(): Boolean
}
