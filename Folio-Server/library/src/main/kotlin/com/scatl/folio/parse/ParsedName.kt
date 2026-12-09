package com.scatl.folio.parse

data class ParsedName(
    val title: String?,
    val year: Int?,
    val season: Int?,
    val episode: Int?,
    val imdbId: String?,
) {
    fun hasIdentity(): Boolean = !title.isNullOrBlank() || imdbId != null

    /**
     * 参与标题打分的年份。剧集为空：文件名四位数常是播出年，不能和开播年比。
     * 剧集搜索用 [year] 走 TMDB `year` 参数，见 FilenameScrapeService。
     */
    fun catalogYear(): Int? = if (season != null || episode != null) null else year
}
