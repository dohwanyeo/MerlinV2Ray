ALTER TABLE review_queue ADD COLUMN merge_retry_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE review_queue ADD COLUMN last_bot_fix_sha TEXT;
