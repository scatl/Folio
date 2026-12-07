CREATE TABLE work_content_ratings (
    id BIGINT NOT NULL AUTO_INCREMENT,
    work_id BIGINT NOT NULL,
    country_code VARCHAR(8) NOT NULL,
    rating VARCHAR(32) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_work_content_rating (work_id, country_code),
    CONSTRAINT fk_work_content_rating_work FOREIGN KEY (work_id) REFERENCES works (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
