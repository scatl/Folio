ALTER TABLE works
    ADD COLUMN original_title_pinyin VARCHAR(1024) NULL,
    ADD COLUMN collection_name_pinyin VARCHAR(1024) NULL;

ALTER TABLE work_translations
    ADD COLUMN title_pinyin VARCHAR(1024) NULL;
