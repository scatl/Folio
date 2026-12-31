package com.scatl.folio.library

import com.scatl.folio.dto.OpenSubtitlesLoginRequest
import com.scatl.folio.dto.OpenSubtitlesSessionView
import jakarta.validation.Valid
import org.springframework.web.bind.annotation.DeleteMapping
import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.PostMapping
import org.springframework.web.bind.annotation.RequestBody
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController

@RestController
@RequestMapping("/api/opensubtitles")
class OpenSubtitlesController(
    private val opensubtitles: OpenSubtitlesService,
) {
    @PostMapping("/login")
    fun login(@Valid @RequestBody body: OpenSubtitlesLoginRequest): OpenSubtitlesSessionView =
        opensubtitles.login(body.username, body.password)

    @GetMapping("/session")
    fun session(): OpenSubtitlesSessionView = opensubtitles.session()

    @DeleteMapping("/session")
    fun logout(): OpenSubtitlesSessionView = opensubtitles.logout()
}
