ALTER TABLE app_settings
    ADD COLUMN opensubtitles_api_key VARCHAR(256) NULL;

CREATE TABLE opensubtitles_sessions (
    id BIGINT NOT NULL AUTO_INCREMENT,
    user_id BIGINT NOT NULL,
    token TEXT NOT NULL,
    base_url VARCHAR(512) NOT NULL,
    username VARCHAR(128) NULL,
    expires_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_opensubtitles_sessions_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
