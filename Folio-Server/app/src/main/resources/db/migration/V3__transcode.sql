ALTER TABLE app_settings
    ADD COLUMN transcode_hw VARCHAR(16) NOT NULL DEFAULT 'auto',
    ADD COLUMN transcode_max_video INT NOT NULL DEFAULT 1,
    ADD COLUMN transcode_video_enabled TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN remote_quality VARCHAR(32) NOT NULL DEFAULT 'auto';
