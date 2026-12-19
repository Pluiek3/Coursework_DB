CREATE INDEX IF NOT EXISTS idx_result_task_errors_pos
    ON result(task_id) WHERE errors_count > 0;

CREATE INDEX IF NOT EXISTS idx_result_task_id_errors
    ON result(task_id, errors_count);

CREATE INDEX IF NOT EXISTS idx_card_progress_ease
    ON card_progress(ease_factor, repetitions, card_id);

CREATE INDEX IF NOT EXISTS idx_card_progress_card_interval_ease
    ON card_progress(card_id, interval_days, ease_factor);
