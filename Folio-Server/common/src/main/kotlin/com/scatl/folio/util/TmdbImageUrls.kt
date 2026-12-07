package com.scatl.folio.util

/**
 * 入库与读接口均用官方 CDN；端上再按本地偏好改写成官方 / 自定义前缀。
 */
object TmdbImageUrls {
    /**
     * 国内部分线路对 `image.tmdb.org` 握手会被掐，`images.tmdb.org`（BunnyCDN）通常可达。
     * 入库 / 读接口统一用复数域名；旧数据里的 image.tmdb.org 仍可由 [filePath] 识别。
     */
    const val CANONICAL_BASE = "https://images.tmdb.org/t/p/original"

    /** 刮削入库用：相对路径 → 官方完整 URL */
    fun store(path: String?): String? {
        if (path.isNullOrBlank()) return null
        val suffix = if (path.startsWith("/")) path else "/$path"
        return trimSlash(CANONICAL_BASE) + suffix
    }

    /** 读接口用：已存 URL 按官方前缀重写。展示尺寸由网页和客户端的本机设置决定。 */
    fun resolve(stored: String?, imageBaseUrl: String = CANONICAL_BASE, size: String? = null): String? {
        if (stored.isNullOrBlank()) return stored
        val path = filePath(stored) ?: return stored
        val base = baseWithSize(imageBaseUrl, size)
        return trimSlash(base) + path
    }

    /** 从完整 URL 中取出 `/xxxx.jpg` 这类文件路径；非 TMDB 形态则返回 null。 */
    fun filePath(url: String): String? {
        val marker = "/t/p/"
        val idx = url.indexOf(marker, ignoreCase = true)
        if (idx >= 0) {
            val after = url.substring(idx + marker.length)
                .substringBefore('&')
                .substringBefore('?')
            val slash = after.indexOf('/')
            if (slash < 0) return null
            val path = after.substring(slash)
            return if (path.startsWith("/")) path else "/$path"
        }
        // 仅文件路径：/abc.jpg
        if (
            url.startsWith("/") &&
            !url.startsWith("//") &&
            !url.contains("://") &&
            url.count { it == '/' } == 1 &&
            url.contains('.')
        ) {
            return url
        }
        return null
    }

    private fun baseWithSize(imageBaseUrl: String, size: String?): String {
        var base = imageBaseUrl.trim().trimEnd('/')
        if (size.isNullOrBlank()) return base
        val marker = "/t/p/"
        val idx = base.lastIndexOf(marker)
        if (idx < 0) return base
        return base.substring(0, idx + marker.length) + size
    }

    private fun trimSlash(value: String): String = value.trimEnd('/')
}
