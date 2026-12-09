package com.scatl.folio.i18n

object I18nMessages {
    private val keyPattern = Regex("""^[a-z][a-zA-Z0-9]*(\.[a-zA-Z0-9]+)+$""")

    fun translate(locale: String?, raw: String?, fallbackKey: String = "error.requestFailed"): String {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return I18nCatalog.t(locale, fallbackKey)
        if (isKey(value)) return I18nCatalog.t(locale, value)
        return value
    }

    fun isKey(value: String): Boolean = keyPattern.matches(value)
}
