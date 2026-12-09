package com.scatl.folio.util

object DisplayLabels {
    private val workStatusLabels = mapOf(
        "Rumored" to "meta.status.rumored",
        "Planned" to "meta.status.planned",
        "In Production" to "meta.status.inProduction",
        "Post Production" to "meta.status.postProduction",
        "Released" to "meta.status.released",
        "Canceled" to "meta.status.canceled",
        "Cancelled" to "meta.status.canceled",
        "Returning" to "meta.status.returning",
        "Returning Series" to "meta.status.returning",
        "Ended" to "meta.status.ended",
        "Pilot" to "meta.status.pilot",
    )

    private val showTypeLabels = mapOf(
        "Scripted" to "meta.showType.scripted",
        "Reality" to "meta.showType.reality",
        "Documentary" to "meta.showType.documentary",
        "News" to "meta.showType.news",
        "Talk" to "meta.showType.talk",
        "Miniseries" to "meta.showType.miniseries",
        "Video" to "meta.showType.video",
    )

    fun workStatus(value: String?): String? = value?.let { workStatusLabels[it] ?: it }

    fun showType(value: String?): String? = value?.let { showTypeLabels[it] ?: it }
}
