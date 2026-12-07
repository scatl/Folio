UPDATE app_settings
SET tmdb_poster_size = 'original'
WHERE tmdb_poster_size = 'w500';

UPDATE app_settings
SET tmdb_backdrop_size = 'original'
WHERE tmdb_backdrop_size = 'w780';

UPDATE app_settings
SET tmdb_still_size = 'original'
WHERE tmdb_still_size = 'w300';

UPDATE app_settings
SET tmdb_profile_size = 'original'
WHERE tmdb_profile_size = 'w185';
