package com.scatl.folio.resources

import org.springframework.web.bind.annotation.GetMapping
import org.springframework.web.bind.annotation.RequestMapping
import org.springframework.web.bind.annotation.RestController

@RestController
@RequestMapping("/api/server")
class ServerResourceController(
    private val resources: ServerResourceService,
) {
    @GetMapping("/resources")
    fun resources(): ServerResourcesView = resources.snapshot()
}
