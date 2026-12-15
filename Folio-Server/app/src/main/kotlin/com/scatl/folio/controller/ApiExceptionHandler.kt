package com.scatl.folio.controller

import com.scatl.folio.backup.BackupException
import com.scatl.folio.dto.ApiResponse
import com.scatl.folio.i18n.I18nMessages
import com.scatl.folio.i18n.RequestLocales
import jakarta.servlet.http.HttpServletRequest
import org.apache.catalina.connector.ClientAbortException
import org.slf4j.LoggerFactory
import org.springframework.http.HttpStatus
import org.springframework.http.ResponseEntity
import org.springframework.web.bind.MethodArgumentNotValidException
import org.springframework.web.bind.MissingServletRequestParameterException
import org.springframework.web.bind.annotation.ExceptionHandler
import org.springframework.web.bind.annotation.RestControllerAdvice
import org.springframework.web.context.request.async.AsyncRequestNotUsableException
import org.springframework.web.method.annotation.HandlerMethodValidationException
import org.springframework.web.servlet.resource.NoResourceFoundException
import org.springframework.web.server.ResponseStatusException
import java.io.IOException

@RestControllerAdvice
class ApiExceptionHandler {
    private val log = LoggerFactory.getLogger(javaClass)

    @ExceptionHandler(
        AsyncRequestNotUsableException::class,
        ClientAbortException::class,
    )
    fun clientGone(exception: Exception) {
        // SSE / 长连接：浏览器刷新或关掉页时连接已断，无需写 JSON 响应
        log.debug("客户端已断开: {}", exception.message)
    }

    @ExceptionHandler(BackupException::class)
    fun backup(
        exception: BackupException,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        val msg = I18nMessages.translate(locale, exception.key, "error.requestFailed")
        return ResponseEntity.badRequest().body(ApiResponse.fail(400, msg))
    }

    @ExceptionHandler(ResponseStatusException::class)
    fun status(
        exception: ResponseStatusException,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        val code = exception.statusCode.value()
        val msg = I18nMessages.translate(locale, exception.reason, "error.requestFailed")
        return ResponseEntity.status(exception.statusCode)
            .body(ApiResponse.fail(code, msg))
    }

    @ExceptionHandler(MethodArgumentNotValidException::class)
    fun invalid(
        exception: MethodArgumentNotValidException,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        val message = exception.bindingResult.fieldErrors.firstOrNull()
            ?.let { err ->
                val detail = I18nMessages.translate(locale, err.defaultMessage, "error.empty")
                "${err.field} $detail"
            }
            ?: I18nMessages.translate(locale, "error.requestFailed")
        return ResponseEntity.badRequest().body(ApiResponse.fail(400, message))
    }

    @ExceptionHandler(HandlerMethodValidationException::class)
    fun paramInvalid(
        exception: HandlerMethodValidationException,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        val message = exception.parameterValidationResults
            .flatMap { it.resolvableErrors }
            .firstNotNullOfOrNull { I18nMessages.translate(locale, it.defaultMessage, "error.requestFailed") }
            ?: I18nMessages.translate(locale, "error.requestFailed")
        return ResponseEntity.badRequest().body(ApiResponse.fail(400, message))
    }

    @ExceptionHandler(MissingServletRequestParameterException::class)
    fun missingParam(
        exception: MissingServletRequestParameterException,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        val detail = I18nMessages.translate(locale, "error.empty")
        return ResponseEntity.badRequest().body(ApiResponse.fail(400, "${exception.parameterName} $detail"))
    }

    @ExceptionHandler(NoResourceFoundException::class)
    fun missing(request: HttpServletRequest): ResponseEntity<ApiResponse<Nothing>> {
        val locale = localeOf(request)
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
            .body(ApiResponse.fail(404, I18nMessages.translate(locale, "error.notFound")))
    }

    @ExceptionHandler(Exception::class)
    fun unexpected(
        exception: Exception,
        request: HttpServletRequest,
    ): ResponseEntity<ApiResponse<Nothing>>? {
        if (isClientDisconnect(exception)) {
            log.debug("客户端已断开: {}", exception.message)
            return null
        }
        log.error("接口处理失败", exception)
        val locale = localeOf(request)
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
            .body(ApiResponse.fail(500, I18nMessages.translate(locale, "error.serverError")))
    }

    private fun localeOf(request: HttpServletRequest): String =
        RequestLocales.resolve(request.getHeader("Accept-Language"))

    private fun isClientDisconnect(exception: Throwable): Boolean {
        var current: Throwable? = exception
        while (current != null) {
            when (current) {
                is AsyncRequestNotUsableException,
                is ClientAbortException,
                -> return true
                is IOException -> {
                    val msg = current.message.orEmpty()
                    if (
                        msg.contains("中止了一个已建立的连接") ||
                        msg.contains("Broken pipe", ignoreCase = true) ||
                        msg.contains("Connection reset", ignoreCase = true)
                    ) {
                        return true
                    }
                }
            }
            current = current.cause
        }
        return false
    }
}
