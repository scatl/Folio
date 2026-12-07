CREATE TABLE app_user_settings (
    user_id BIGINT NOT NULL,
    tmdb_poster_size VARCHAR(32) NOT NULL DEFAULT 'original',
    tmdb_backdrop_size VARCHAR(32) NOT NULL DEFAULT 'original',
    tmdb_still_size VARCHAR(32) NOT NULL DEFAULT 'original',
    tmdb_profile_size VARCHAR(32) NOT NULL DEFAULT 'original',
    tmdb_logo_size VARCHAR(32) NOT NULL DEFAULT 'original',
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (user_id),
    CONSTRAINT fk_app_user_settings_user FOREIGN KEY (user_id) REFERENCES app_users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
