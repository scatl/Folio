package com.scatl.folio.config

import jakarta.servlet.FilterChain
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletResponse
import org.springframework.boot.web.servlet.FilterRegistrationBean
import org.springframework.context.annotation.Bean
import org.springframework.context.annotation.Configuration
import org.springframework.core.Ordered
import org.springframework.http.CacheControl
import org.springframework.web.filter.OncePerRequestFilter
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer
import java.util.concurrent.TimeUnit

/**
 * index.html / SPA 入口禁止缓存，避免部署后仍引用旧的 hashed JS；
 * assets 下带内容哈希的文件可长期缓存。
 */
@Configuration
class StaticAssetCacheConfig {
    @Bean
    fun staticAssetCacheConfigurer(): WebMvcConfigurer =
        object : WebMvcConfigurer {
            override fun addResourceHandlers(registry: ResourceHandlerRegistry) {
                registry
                    .addResourceHandler("/assets/flags/**")
                    .addResourceLocations("classpath:/static/assets/flags/")
                    .setCacheControl(CacheControl.maxAge(7, TimeUnit.DAYS).cachePublic())

                registry
                    .addResourceHandler("/assets/**")
                    .addResourceLocations("classpath:/static/assets/")
                    .setCacheControl(
                        CacheControl.maxAge(365, TimeUnit.DAYS).cachePublic().immutable(),
                    )

                registry
                    .addResourceHandler("/index.html")
                    .addResourceLocations("classpath:/static/")
                    .setCacheControl(CacheControl.noStore())
            }
        }

    @Bean
    fun spaHtmlNoCacheFilter(): FilterRegistrationBean<OncePerRequestFilter> {
        val filter: OncePerRequestFilter =
            object : OncePerRequestFilter() {
                override fun shouldNotFilter(request: HttpServletRequest): Boolean {
                    val path = request.requestURI ?: return true
                    if (path.startsWith("/api/") || path.startsWith("/assets/")) return true
                    if (path == "/" || path == "/index.html") return false
                    val accept = request.getHeader("Accept").orEmpty()
                    return !accept.contains("text/html")
                }

                override fun doFilterInternal(
                    request: HttpServletRequest,
                    response: HttpServletResponse,
                    filterChain: FilterChain,
                ) {
                    response.setHeader("Cache-Control", "no-cache, no-store, must-revalidate")
                    response.setHeader("Pragma", "no-cache")
                    filterChain.doFilter(request, response)
                }
            }
        return FilterRegistrationBean<OncePerRequestFilter>(filter).apply {
            order = Ordered.HIGHEST_PRECEDENCE + 20
            addUrlPatterns("/*")
        }
    }
}
