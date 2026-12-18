DROP TABLE IF EXISTS import_log CASCADE;
DROP TABLE IF EXISTS backup_log CASCADE;
DROP TABLE IF EXISTS dictionary_progress CASCADE;
DROP TABLE IF EXISTS study_session CASCADE;
DROP TABLE IF EXISTS card_progress CASCADE;
DROP TABLE IF EXISTS result CASCADE;
DROP TABLE IF EXISTS task CASCADE;
DROP TABLE IF EXISTS module_card CASCADE;
DROP TABLE IF EXISTS card_tag CASCADE;
DROP TABLE IF EXISTS card CASCADE;
DROP TABLE IF EXISTS module CASCADE;
DROP TABLE IF EXISTS dictionary CASCADE;
DROP TABLE IF EXISTS tag CASCADE;
DROP TABLE IF EXISTS progress CASCADE;
DROP TABLE IF EXISTS app_user CASCADE;
DROP TABLE IF EXISTS language CASCADE;

CREATE TABLE language (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    CONSTRAINT chk_language_name_not_empty CHECK (btrim(name) <> '')
);

CREATE TABLE app_user (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL DEFAULT 'student',
    is_blocked BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_app_user_name_not_empty CHECK (btrim(name) <> ''),
    CONSTRAINT chk_app_user_password_not_empty CHECK (btrim(password) <> ''),
    CONSTRAINT chk_app_user_role CHECK (role IN ('admin', 'teacher', 'student'))
);

CREATE TABLE progress (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL UNIQUE REFERENCES app_user(id) ON DELETE CASCADE
);

CREATE TABLE dictionary (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    author_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    source_language_id INT NOT NULL REFERENCES language(id) ON DELETE RESTRICT,
    target_language_id INT NOT NULL REFERENCES language(id) ON DELETE RESTRICT,
    CONSTRAINT chk_dictionary_name_not_empty CHECK (btrim(name) <> '')
);

CREATE TABLE module (
    id SERIAL PRIMARY KEY,
    dictionary_id INT NOT NULL REFERENCES dictionary(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    CONSTRAINT chk_module_name_not_empty CHECK (btrim(name) <> '')
);

CREATE TABLE card (
    id SERIAL PRIMARY KEY,
    dictionary_id INT NOT NULL REFERENCES dictionary(id) ON DELETE CASCADE,
    term VARCHAR(255) NOT NULL,
    translation VARCHAR(255) NOT NULL,
    CONSTRAINT chk_card_term_not_empty CHECK (btrim(term) <> ''),
    CONSTRAINT chk_card_translation_not_empty CHECK (btrim(translation) <> '')
);

CREATE TABLE tag (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    CONSTRAINT chk_tag_name_not_empty CHECK (btrim(name) <> '')
);

CREATE TABLE card_tag (
    card_id INT NOT NULL REFERENCES card(id) ON DELETE CASCADE,
    tag_id INT NOT NULL REFERENCES tag(id) ON DELETE CASCADE,
    PRIMARY KEY (card_id, tag_id)
);

CREATE TABLE module_card (
    module_id INT NOT NULL REFERENCES module(id) ON DELETE CASCADE,
    card_id INT NOT NULL REFERENCES card(id) ON DELETE CASCADE,
    PRIMARY KEY (module_id, card_id)
);

CREATE TABLE task (
    id SERIAL PRIMARY KEY,
    module_id INT NOT NULL REFERENCES module(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL,
    CONSTRAINT chk_task_type_not_empty CHECK (btrim(type) <> '')
);

CREATE TABLE result (
    id SERIAL PRIMARY KEY,
    task_id INT NOT NULL REFERENCES task(id) ON DELETE CASCADE,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    errors_count INT NOT NULL DEFAULT 0,
    CONSTRAINT chk_result_errors_count_non_negative CHECK (errors_count >= 0)
);

CREATE TABLE card_progress (
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    card_id INT NOT NULL REFERENCES card(id) ON DELETE CASCADE,
    repetitions INT NOT NULL DEFAULT 0,
    ease_factor DOUBLE PRECISION NOT NULL DEFAULT 2.5,
    interval_days INT NOT NULL DEFAULT 0,
    next_review_date DATE NOT NULL DEFAULT CURRENT_DATE,
    PRIMARY KEY (user_id, card_id),
    CONSTRAINT chk_card_progress_repetitions_non_negative CHECK (repetitions >= 0),
    CONSTRAINT chk_card_progress_interval_non_negative CHECK (interval_days >= 0),
    CONSTRAINT chk_card_progress_ease_factor CHECK (ease_factor >= 1.3)
);

CREATE TABLE study_session (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    module_id INT REFERENCES module(id) ON DELETE SET NULL,
    dictionary_id INT REFERENCES dictionary(id) ON DELETE SET NULL,
    mode VARCHAR(50) NOT NULL,
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMP,
    cards_studied INT NOT NULL DEFAULT 0,
    correct_count INT NOT NULL DEFAULT 0,
    errors_count INT NOT NULL DEFAULT 0,
    duration_sec INT NOT NULL DEFAULT 0,
    CONSTRAINT chk_study_session_mode_not_empty CHECK (btrim(mode) <> ''),
    CONSTRAINT chk_study_session_cards_studied CHECK (cards_studied >= 0),
    CONSTRAINT chk_study_session_correct_count CHECK (correct_count >= 0),
    CONSTRAINT chk_study_session_errors_count CHECK (errors_count >= 0),
    CONSTRAINT chk_study_session_duration CHECK (duration_sec >= 0),
    CONSTRAINT chk_study_session_finished_after_started
        CHECK (finished_at IS NULL OR finished_at >= started_at)
);

CREATE TABLE dictionary_progress (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    dictionary_id INT NOT NULL REFERENCES dictionary(id) ON DELETE CASCADE,
    learned_count INT NOT NULL DEFAULT 0,
    mastered_count INT NOT NULL DEFAULT 0,
    completion_percent REAL NOT NULL DEFAULT 0.0,
    last_studied_at TIMESTAMP,
    CONSTRAINT uq_dictionary_progress_user_dict UNIQUE (user_id, dictionary_id),
    CONSTRAINT chk_dict_progress_learned_non_negative CHECK (learned_count >= 0),
    CONSTRAINT chk_dict_progress_mastered_non_negative CHECK (mastered_count >= 0),
    CONSTRAINT chk_dict_progress_mastered_le_learned CHECK (mastered_count <= learned_count),
    CONSTRAINT chk_dict_progress_percent_range
        CHECK (completion_percent >= 0 AND completion_percent <= 100)
);

CREATE TABLE backup_log (
    id SERIAL PRIMARY KEY,
    operation VARCHAR(20) NOT NULL DEFAULT 'backup',
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMP,
    file_name VARCHAR(255),
    file_size BIGINT,
    status VARCHAR(20) NOT NULL DEFAULT 'running',
    message TEXT,
    user_id INT REFERENCES app_user(id) ON DELETE SET NULL,
    remote_target VARCHAR(255),
    remote_status VARCHAR(20),
    CONSTRAINT chk_backup_log_operation CHECK (operation IN ('backup', 'restore')),
    CONSTRAINT chk_backup_log_status CHECK (status IN ('running', 'success', 'error'))
);

CREATE TABLE import_log (
    id SERIAL PRIMARY KEY,
    user_id INT REFERENCES app_user(id) ON DELETE SET NULL,
    module_id INT REFERENCES module(id) ON DELETE SET NULL,
    dictionary_id INT REFERENCES dictionary(id) ON DELETE SET NULL,
    file_name VARCHAR(255) NOT NULL,
    format VARCHAR(10) NOT NULL DEFAULT 'csv',
    total_rows INT NOT NULL DEFAULT 0,
    imported_count INT NOT NULL DEFAULT 0,
    rejected_count INT NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'running',
    message TEXT,
    rejected_json TEXT,
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMP,
    CONSTRAINT chk_import_log_format CHECK (format IN ('csv', 'json')),
    CONSTRAINT chk_import_log_status
        CHECK (status IN ('running', 'success', 'partial', 'dry_run', 'error')),
    CONSTRAINT chk_import_log_counts
        CHECK (total_rows >= 0 AND imported_count >= 0 AND rejected_count >= 0)
);

CREATE INDEX idx_backup_log_started ON backup_log(started_at);

CREATE INDEX idx_import_log_module ON import_log(module_id);
CREATE INDEX idx_import_log_user ON import_log(user_id);
CREATE INDEX idx_import_log_started ON import_log(started_at);

CREATE INDEX idx_dictionary_author ON dictionary(author_id);
CREATE INDEX idx_dictionary_source_lang ON dictionary(source_language_id);
CREATE INDEX idx_dictionary_target_lang ON dictionary(target_language_id);

CREATE INDEX idx_module_dictionary ON module(dictionary_id);
CREATE INDEX idx_card_dictionary ON card(dictionary_id);

CREATE INDEX idx_card_tag_tag ON card_tag(tag_id);
CREATE INDEX idx_module_card_card ON module_card(card_id);

CREATE INDEX idx_task_module ON task(module_id);

CREATE INDEX idx_result_task ON result(task_id);
CREATE INDEX idx_result_user ON result(user_id);

CREATE INDEX idx_card_progress_card ON card_progress(card_id);
CREATE INDEX idx_card_progress_user_next ON card_progress(user_id, next_review_date);

CREATE INDEX idx_study_session_user ON study_session(user_id);
CREATE INDEX idx_study_session_started ON study_session(started_at);
CREATE INDEX idx_study_session_user_started ON study_session(user_id, started_at);
CREATE INDEX idx_study_session_module ON study_session(module_id);
CREATE INDEX idx_study_session_dictionary ON study_session(dictionary_id);

CREATE INDEX idx_dict_progress_user ON dictionary_progress(user_id);
CREATE INDEX idx_dict_progress_dict ON dictionary_progress(dictionary_id);

CREATE INDEX idx_dictionary_name_lower ON dictionary (LOWER(name));
CREATE INDEX idx_module_dictionary_name ON module (dictionary_id, LOWER(name));
CREATE INDEX idx_card_dictionary_term ON card (dictionary_id, LOWER(term));
CREATE INDEX idx_card_term_lower ON card (LOWER(term));
CREATE INDEX idx_card_translation_lower ON card (LOWER(translation));

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_user_role') THEN
        CREATE ROLE app_user_role LOGIN PASSWORD 'AppRole_Pass_2026';
    ELSE
        ALTER ROLE app_user_role LOGIN PASSWORD 'AppRole_Pass_2026';
    END IF;
END
$$;

DO $$
BEGIN
    EXECUTE format('REVOKE ALL ON DATABASE %I FROM PUBLIC', current_database());
    EXECUTE format('GRANT CONNECT ON DATABASE %I TO app_user_role', current_database());
END
$$;

GRANT USAGE ON SCHEMA public TO app_user_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_user_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_user_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO app_user_role;

REVOKE CREATE ON SCHEMA public FROM app_user_role;

SELECT id, operation, status, file_name, file_size,
       remote_target, remote_status, message, started_at
FROM backup_log
ORDER BY id DESC
LIMIT 5;

REVOKE CREATE ON SCHEMA public FROM app_user_role;
