ALTER TABLE app_settings
    ADD COLUMN tmdb_poster_size VARCHAR(32) NOT NULL DEFAULT 'w500',
    ADD COLUMN tmdb_backdrop_size VARCHAR(32) NOT NULL DEFAULT 'w780',
    ADD COLUMN tmdb_still_size VARCHAR(32) NOT NULL DEFAULT 'w300',
    ADD COLUMN tmdb_profile_size VARCHAR(32) NOT NULL DEFAULT 'w185',
    ADD COLUMN tmdb_logo_size VARCHAR(32) NOT NULL DEFAULT 'original';
