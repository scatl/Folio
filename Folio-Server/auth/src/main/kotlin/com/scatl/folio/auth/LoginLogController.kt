package com.scatl.folio.auth

import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController

@RestController
@RequestMapping("/api/login-logs")
class LoginLogController(
    private val loginLogs: LoginLogService,
) {
    @GetMapping
    fun list(
        @RequestParam(required = false) username: String?,
        @RequestParam(required = false) success: Boolean?,
        @RequestParam(defaultValue = "0") page: Int,
        @RequestParam(defaultValue = "20") size: Int,
    ): AuthLoginLogPage = loginLogs.pageAll(username, success, page, size)
}
