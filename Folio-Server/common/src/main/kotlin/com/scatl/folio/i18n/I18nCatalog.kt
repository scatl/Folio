package com.scatl.folio.i18n

import com.fasterxml.jackson.core.type.TypeReference
import com.fasterxml.jackson.databind.ObjectMapper
import com.scatl.folio.settings.UiLocales
import java.util.concurrent.ConcurrentHashMap

object I18nCatalog {
    private val mapper = ObjectMapper()
    private val flatPacks = ConcurrentHashMap<String, Map<String, String>>()

    init {
        for (locale in UiLocales.choices) {
            flatPacks[locale] = flatten(loadNested(locale))
        }
    }

    fun pack(locale: String?): Map<String, String> {
        val key = UiLocales.resolve(locale)
        return flatPacks[key] ?: flatPacks.getValue(UiLocales.FALLBACK)
    }

    fun t(locale: String?, key: String, args: Map<String, Any?> = emptyMap()): String {
        val bundle = pack(locale)
        val fallback = flatPacks.getValue(UiLocales.FALLBACK)
        var template = bundle[key] ?: fallback[key] ?: key
        for ((name, value) in args) {
            template = template.replace("{$name}", value?.toString().orEmpty())
        }
        return template
    }

    private fun loadNested(locale: String): Map<String, Any?> {
        val stream = I18nCatalog::class.java.getResourceAsStream("/i18n/$locale.json")
            ?: return if (locale == UiLocales.FALLBACK) emptyMap() else loadNested(UiLocales.FALLBACK)
        stream.use {
            return mapper.readValue(it, object : TypeReference<Map<String, Any?>>() {})
        }
    }

    private fun flatten(source: Map<String, Any?>, prefix: String = ""): Map<String, String> {
        val out = linkedMapOf<String, String>()
        for ((key, value) in source) {
            val path = if (prefix.isEmpty()) key else "$prefix.$key"
            when (value) {
                null -> Unit
                is Map<*, *> -> {
                    @Suppress("UNCHECKED_CAST")
                    out.putAll(flatten(value as Map<String, Any?>, path))
                }
                else -> out[path] = value.toString()
            }
        }
        return out
    }
}
