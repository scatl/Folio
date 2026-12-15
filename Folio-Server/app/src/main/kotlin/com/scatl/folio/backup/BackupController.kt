package com.scatl.folio.backup

import com.scatl.folio.auth.DeviceService
import jakarta.servlet.http.HttpServletRequest
import jakarta.servlet.http.HttpServletResponse
import org.springframework.security.core.context.SecurityContextHolder
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RequestParam
import org.springframework.web.bind.annotation.RestController
import org.springframework.web.multipart.MultipartFile

@RestController
@RequestMapping("/api/backup")
class BackupController(
    private val backups: BackupService,
) {
    @GetMapping("/export")
    fun export(response: HttpServletResponse) {
        response.contentType = "application/zip"
        response.setHeader("Content-Disposition", "attachment; filename=\"folio-backup.zip\"")
        backups.writeExport(response.outputStream)
        response.outputStream.flush()
    }

    @PostMapping("/upload")
    fun upload(@RequestParam("file") file: MultipartFile): Map<String, String> =
        mapOf("token" to backups.upload(file.inputStream))

    @PostMapping("/verify")
    fun verify(@RequestBody body: BackupVerifyRequest): BackupPreview =
        backups.verify(body.token, body.username, body.password)

    @PostMapping("/restore")
    fun restore(
        @RequestBody body: BackupRestoreRequest,
        request: HttpServletRequest,
    ): Map<String, Boolean> {
        val session = request.getSession(false)
        val userId = (session?.getAttribute(DeviceService.SESSION_USER_ID) as? Number)?.toLong()
        val relogin = backups.restore(body.token, body.roots, userId, request.userPrincipal?.name)
        if (relogin) {
            SecurityContextHolder.clearContext()
            session?.invalidate()
        }
        return mapOf("relogin" to relogin)
    }
}

data class BackupVerifyRequest(
    val token: String = "",
    val username: String = "",
    val password: String = "",
)

data class BackupRestoreRequest(
    val token: String = "",
    val roots: Map<String, String> = emptyMap(),
)
