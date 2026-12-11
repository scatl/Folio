ALTER TABLE media_libraries
    ADD COLUMN icon VARCHAR(32) NOT NULL DEFAULT 'movie' AFTER name;
