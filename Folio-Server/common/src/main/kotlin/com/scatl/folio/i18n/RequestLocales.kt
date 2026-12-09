package com.scatl.folio.i18n

import com.scatl.folio.settings.UiLocales

object RequestLocales {
    fun resolve(acceptLanguage: String?): String =
        UiLocales.resolve(primaryTag(acceptLanguage))

    fun primaryTag(header: String?): String? {
        val raw = header?.trim().orEmpty()
        if (raw.isEmpty()) return null
        val first = raw.split(',').firstOrNull()?.trim().orEmpty()
        if (first.isEmpty()) return null
        return first.substringBefore(';').trim().takeIf { it.isNotEmpty() }
    }
}
