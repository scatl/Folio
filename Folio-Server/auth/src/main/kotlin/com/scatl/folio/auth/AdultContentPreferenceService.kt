package com.scatl.folio.auth

import com.scatl.folio.repository.AppUserSettingsRepository
import com.scatl.folio.settings.AdultContentModes
import org.springframework.stereotype.Service

@Service
class AdultContentPreferenceService(
    private val userSettings: AppUserSettingsRepository,
    private val libraryAccess: LibraryAccessService,
) {
    fun modeForCurrentUser(): String = modeForUser(libraryAccess.currentUserId())

    fun modeForUser(userId: Long?): String {
        if (userId == null) return AdultContentModes.SHOW
        val raw = userSettings.findById(userId).orElse(null)?.adultContent
        return AdultContentModes.normalize(raw)
    }

    fun hideAdultForCurrentUser(): Boolean =
        AdultContentModes.shouldHide(modeForCurrentUser())

    fun hideAdultForUser(userId: Long?): Boolean =
        AdultContentModes.shouldHide(modeForUser(userId))
}
