package com.scatl.folio.backup

object BackupTables {
    /** 插入顺序：父表在前。删除时倒序。 */
    val ORDERED = listOf(
        "app_users",
        "app_settings",
        "server_identity",
        "genres",
        "companies",
        "keywords",
        "people",
        "media_libraries",
        "works",
        "app_user_settings",
        "media_library_roots",
        "work_translations",
        "seasons",
        "episodes",
        "external_ids",
        "credits",
        "person_credits",
        "ratings",
        "artworks",
        "work_genres",
        "work_companies",
        "work_countries",
        "work_languages",
        "work_keywords",
        "videos",
        "work_content_ratings",
        "series_title_aliases",
        "provider_snapshots",
        "media_segment_cache",
        "library_files",
        "file_fingerprints",
        "user_library_permissions",
        "watchlist",
        "playlists",
        "playlist_items",
        "playback_progress",
    )

    val NAMES = ORDERED.toSet()
}
