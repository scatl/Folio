package com.scatl.folio.settings

object AdultContentModes {
    const val SHOW = "show"
    const val BLUR = "blur"
    const val HIDE = "hide"

    val choices = listOf(SHOW, BLUR, HIDE)

    fun normalize(raw: String?): String {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return BLUR
        return choices.firstOrNull { it.equals(value, ignoreCase = true) } ?: BLUR
    }

    fun isAdult(flag: Boolean?): Boolean = flag == true

    fun shouldHide(mode: String): Boolean = normalize(mode) == HIDE

    fun shouldBlur(mode: String): Boolean = normalize(mode) == BLUR
}
