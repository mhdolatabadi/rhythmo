ALTER TABLE track_transcriptions
    ADD COLUMN language text NOT NULL DEFAULT ''
    CHECK (language IN ('', 'auto', 'fa', 'ar'));
