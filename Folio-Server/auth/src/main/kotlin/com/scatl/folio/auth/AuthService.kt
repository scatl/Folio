package com.scatl.folio.auth

import com.scatl.folio.catalog.ArtworkKind
import com.scatl.folio.catalog.OwnerType
import com.scatl.folio.entity.AppUser
import com.scatl.folio.entity.AppUserSettings
import com.scatl.folio.settings.FolioSettings
import com.scatl.folio.entity.LibraryAccess
import com.scatl.folio.entity.UserLibraryPermission
import com.scatl.folio.entity.UserLibraryPermissionId
import com.scatl.folio.entity.UserRole
import com.scatl.folio.repository.AppUserRepository
import com.scatl.folio.repository.AppUserSettingsRepository
import com.scatl.folio.repository.ArtworkRepository
import com.scatl.folio.repository.UserLibraryPermissionRepository
import com.scatl.folio.settings.AdultContentModes
import com.scatl.folio.settings.UiLocales
import com.scatl.folio.util.TmdbImageUrls
import jakarta.persistence.EntityManager
import org.springframework.http.HttpStatus
import org.springframework.security.crypto.password.PasswordEncoder
import org.springframework.stereotype.Service
import org.springframework.transaction.annotation.Transactional
import org.springframework.web.server.ResponseStatusException
import java.time.Instant

@Service
open class AuthService(
    private val users: AppUserRepository,
    private val passwords: PasswordEncoder,
    private val artworks: ArtworkRepository,
    private val sessions: UserSessionService,
    private val libraryPermissions: UserLibraryPermissionRepository,
    private val userSettings: AppUserSettingsRepository,
    private val entityManager: EntityManager,
    private val appSettings: FolioSettings,
) {
    @Transactional
    open fun ensureDefaultUser() {
        if (users.count() > 0) return
        val now = Instant.now()
        users.save(AppUser().apply {
            username = "folio"
            passwordHash = hash("folio")
            role = UserRole.ADMIN
            disabled = false
            createdAt = now
            updatedAt = now
        })
    }

    @Transactional(readOnly = true)
    open fun viewByUsername(username: String): AuthUserView {
        val user = users.findByUsername(username.trim())
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        return view(user)
    }

    @Transactional
    open fun updateUiLocale(username: String, body: UiLocaleUpdate): AuthUserView {
        val user = users.findByUsername(username.trim())
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        val userId = user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        val incoming = body.uiLocale?.trim().orEmpty()
        val locale = if (incoming.isEmpty()) {
            null
        } else {
            UiLocales.normalize(incoming)
                ?: throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.unsupportedUiLanguage")
        }
        val row = userSettings.findById(userId).orElseGet {
            AppUserSettings().apply { this.userId = userId }
        }
        row.uiLocale = locale
        row.updatedAt = Instant.now()
        userSettings.save(row)
        return view(user)
    }

    @Transactional
    open fun updateAdultContent(username: String, body: AdultContentUpdate): AuthUserView {
        val user = users.findByUsername(username.trim())
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        val userId = user.id ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        val mode = AdultContentModes.choices.firstOrNull { it.equals(body.adultContent.trim(), ignoreCase = true) }
            ?: throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.unsupportedAdultContent")
        val row = userSettings.findById(userId).orElseGet {
            AppUserSettings().apply { this.userId = userId }
        }
        row.adultContent = mode
        row.updatedAt = Instant.now()
        userSettings.save(row)
        return view(user)
    }

    @Transactional(readOnly = true)
    open fun listUsers(): List<AuthUserView> {
        val rows = users.findAllByOrderByIdAsc()
        val byUser = libraryPermissions
            .findByIdUserIdIn(rows.mapNotNull { it.id })
            .groupBy { it.id.userId }
        return rows.map { view(it, byUser[it.id].orEmpty()) }
    }

    @Transactional
    open fun createUser(body: CreateUserRequest): AuthUserView {
        val username = body.username.trim()
        validateUsername(username)
        validatePassword(body.password)
        if (users.existsByUsername(username)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.usernameTaken")
        }
        val now = Instant.now()
        val role = body.role?.let(::parseRole) ?: UserRole.USER
        val saved = users.save(AppUser().apply {
            this.username = username
            passwordHash = hash(body.password)
            this.role = role
            disabled = false
            createdAt = now
            updatedAt = now
        })
        replaceLibraries(requireNotNull(saved.id), role, body.libraries.orEmpty())
        return view(saved)
    }

    @Transactional
    open fun updateUser(id: Long, actor: String, body: UpdateUserRequest): AuthUserView {
        val user = users.findById(id).orElseThrow {
            ResponseStatusException(HttpStatus.NOT_FOUND, "error.userNotFound")
        }
        val nextUsername = body.username?.trim().orEmpty()
        val nextPassword = body.newPassword?.takeIf { it.isNotBlank() }
        val nextRole = body.role?.let(::parseRole)
        val nextDisabled = body.disabled
        val libraries = body.libraries
        if (
            nextUsername.isEmpty() &&
            nextPassword == null &&
            nextRole == null &&
            nextDisabled == null &&
            libraries == null
        ) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.nothingToUpdate")
        }
        val role = nextRole ?: user.role
        val disabled = nextDisabled ?: user.disabled
        if (disabled && !user.disabled && user.username == actor) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.cannotDisableSelf")
        }
        ensureAdminRemains(user, deleting = false, nextRole = role, nextDisabled = disabled)
        val previousUsername = user.username
        if (nextUsername.isNotEmpty() && nextUsername != user.username) {
            validateUsername(nextUsername)
            if (users.existsByUsername(nextUsername)) {
                throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.usernameTaken")
            }
            user.username = nextUsername
        }
        if (nextPassword != null) {
            validatePassword(nextPassword)
            user.passwordHash = hash(nextPassword)
        }
        val roleChanged = nextRole != null && nextRole != user.role
        val disabledChanged = nextDisabled != null && nextDisabled != user.disabled
        val credentialChanged = previousUsername != (if (nextUsername.isNotEmpty()) nextUsername else user.username) ||
            nextPassword != null
        user.role = role
        user.disabled = disabled
        user.updatedAt = Instant.now()
        users.save(user)
        if (libraries != null || nextRole != null) {
            replaceLibraries(requireNotNull(user.id), role, libraries.orEmpty())
        }
        if (credentialChanged || roleChanged || disabledChanged) {
            if (previousUsername != user.username) sessions.expire(previousUsername)
            sessions.expire(user.username)
        }
        return view(user)
    }

    @Transactional
    open fun deleteUser(id: Long, actor: String) {
        val user = users.findById(id).orElseThrow {
            ResponseStatusException(HttpStatus.NOT_FOUND, "error.userNotFound")
        }
        if (user.username == actor) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.cannotDeleteSelf")
        }
        ensureAdminRemains(user, deleting = true, nextRole = UserRole.USER, nextDisabled = true)
        val username = user.username
        users.delete(user)
        sessions.expire(username)
    }

    @Transactional
    open fun updateAccount(currentUsername: String, body: AccountUpdateRequest): AuthUserView {
        val user = users.findByUsername(currentUsername)
            ?: throw ResponseStatusException(HttpStatus.UNAUTHORIZED, "error.unauthorized")
        if (!passwords.matches(body.currentPassword, user.passwordHash)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.wrongPassword")
        }
        val nextUsername = body.username?.trim().orEmpty()
        val nextPassword = body.newPassword?.takeIf { it.isNotBlank() }
        if (nextUsername.isEmpty() && nextPassword == null) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.nothingToUpdate")
        }
        val previousUsername = user.username
        if (nextUsername.isNotEmpty() && nextUsername != user.username) {
            validateUsername(nextUsername)
            if (users.existsByUsername(nextUsername)) {
                throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.usernameTaken")
            }
            user.username = nextUsername
        }
        if (nextPassword != null) {
            validatePassword(nextPassword)
            user.passwordHash = hash(nextPassword)
        }
        user.updatedAt = Instant.now()
        users.save(user)
        if (previousUsername != user.username) sessions.expire(previousUsername)
        sessions.expire(user.username)
        return view(user)
    }

    private fun hash(raw: String): String =
        passwords.encode(raw) ?: error("password hash failed")

    private fun view(user: AppUser): AuthUserView =
        view(user, libraryPermissions.findByIdUserId(requireNotNull(user.id)))

    private fun view(user: AppUser, rows: List<UserLibraryPermission>): AuthUserView {
        val settings = userSettings.findById(requireNotNull(user.id)).orElse(null)
        return AuthUserView(
            id = requireNotNull(user.id),
            username = user.username,
            role = user.role.name,
            disabled = user.disabled,
            libraries = if (user.role == UserRole.ADMIN) {
                emptyList()
            } else {
                rows
                    .sortedBy { it.id.libraryId }
                    .map { LibraryPermissionView(it.id.libraryId, it.access.name) }
            },
            scrapeLanguage = appSettings.current().tmdbLanguage,
            uiLocale = settings?.uiLocale,
            adultContent = AdultContentModes.normalize(settings?.adultContent),
        )
    }

    private fun replaceLibraries(userId: Long, role: UserRole, inputs: List<LibraryPermissionInput>) {
        libraryPermissions.deleteByUserId(userId)
        entityManager.flush()
        if (role == UserRole.ADMIN) return
        if (inputs.isEmpty()) return
        val normalized = linkedMapOf<Long, LibraryAccess>()
        for (item in inputs) {
            val access = parseAccess(item.access)
            val previous = normalized[item.libraryId]
            if (previous == null || access == LibraryAccess.WRITE) {
                normalized[item.libraryId] = access
            }
        }
        ensureLibrariesExist(normalized.keys)
        libraryPermissions.saveAll(
            normalized.map { (libraryId, access) ->
                UserLibraryPermission().apply {
                    id = UserLibraryPermissionId().apply {
                        this.userId = userId
                        this.libraryId = libraryId
                    }
                    this.access = access
                }
            },
        )
    }

    private fun ensureLibrariesExist(ids: Collection<Long>) {
        if (ids.isEmpty()) return
        @Suppress("UNCHECKED_CAST")
        val found = (entityManager.createNativeQuery(
            "SELECT id FROM media_libraries WHERE id IN (:ids)",
        ).setParameter("ids", ids).resultList as List<Number>).map { it.toLong() }.toSet()
        val missing = ids.filterNot { it in found }
        if (missing.isNotEmpty()) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.librariesMissing")
        }
    }

    private fun parseAccess(raw: String): LibraryAccess =
        when (raw.trim().uppercase()) {
            "READ" -> LibraryAccess.READ
            "WRITE" -> LibraryAccess.WRITE
            else -> throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.invalidLibraryAccess")
        }

    private fun parseRole(raw: String): UserRole =
        when (raw.trim().uppercase()) {
            "ADMIN" -> UserRole.ADMIN
            "USER" -> UserRole.USER
            else -> throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.invalidRole")
        }

    private fun validateUsername(name: String) {
        if (!USERNAME.matches(name)) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.invalidUsername")
        }
    }

    private fun validatePassword(raw: String) {
        if (raw.length < 4) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.passwordMinLength")
        }
    }

    private fun ensureAdminRemains(
        user: AppUser,
        deleting: Boolean,
        nextRole: UserRole,
        nextDisabled: Boolean,
    ) {
        val activeAdmin = user.role == UserRole.ADMIN && !user.disabled
        val staysActiveAdmin = !deleting && nextRole == UserRole.ADMIN && !nextDisabled
        if (activeAdmin && !staysActiveAdmin && users.countByRoleAndDisabled(UserRole.ADMIN, false) <= 1) {
            throw ResponseStatusException(HttpStatus.BAD_REQUEST, "error.keepOneAdmin")
        }
    }

    @Transactional(readOnly = true)
    open fun loginPosters(): List<String> {
        return artworks.findRandomWorkPosterUrls(OwnerType.work.name, ArtworkKind.poster.name)
            .mapNotNull { TmdbImageUrls.resolve(it, TmdbImageUrls.CANONICAL_BASE) }
            .filter { it.isNotBlank() }
    }

    companion object {
        private val USERNAME = Regex("^[\\p{L}\\p{N}._-]{2,64}$")
    }
}
