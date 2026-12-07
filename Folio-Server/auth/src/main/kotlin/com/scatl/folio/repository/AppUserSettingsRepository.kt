package com.scatl.folio.repository

import com.scatl.folio.entity.AppUserSettings
import org.springframework.data.jpa.repository.JpaRepository

interface AppUserSettingsRepository : JpaRepository<AppUserSettings, Long>
