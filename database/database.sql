DROP MATERIALIZED VIEW IF EXISTS mv_errors_by_modules CASCADE;

DROP FUNCTION IF EXISTS refresh_mv_errors_by_modules() CASCADE;
DROP FUNCTION IF EXISTS restore_audit_record(INT) CASCADE;
DROP FUNCTION IF EXISTS restore_card_audit(INT) CASCADE;
DROP FUNCTION IF EXISTS restore_module_audit(INT) CASCADE;
DROP FUNCTION IF EXISTS restore_dictionary_audit(INT) CASCADE;
DROP FUNCTION IF EXISTS audit_trigger_func() CASCADE;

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
DROP TABLE IF EXISTS backup_log CASCADE;
DROP TABLE IF EXISTS import_log CASCADE;
DROP TABLE IF EXISTS audit_log CASCADE;
DROP TABLE IF EXISTS app_user CASCADE;
DROP TABLE IF EXISTS language CASCADE;

-- ============================================================
-- СПРАВОЧНИКИ И ПОЛЬЗОВАТЕЛИ
-- ============================================================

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

-- ============================================================
-- СЛОВАРИ, МОДУЛИ, КАРТОЧКИ, ТЕГИ
-- ============================================================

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

-- ============================================================
-- ЗАДАНИЯ И РЕЗУЛЬТАТЫ
-- ============================================================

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

-- ============================================================
-- ИНТЕРВАЛЬНОЕ ПОВТОРЕНИЕ (SRS)
-- ============================================================

CREATE TABLE card_progress (
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    card_id INT NOT NULL REFERENCES card(id) ON DELETE CASCADE,
    repetitions INT NOT NULL DEFAULT 0,
    ease_factor REAL NOT NULL DEFAULT 2.5,
    interval_days INT NOT NULL DEFAULT 0,
    next_review_date DATE NOT NULL DEFAULT CURRENT_DATE,
    PRIMARY KEY (user_id, card_id),
    CONSTRAINT chk_card_progress_repetitions_non_negative CHECK (repetitions >= 0),
    CONSTRAINT chk_card_progress_interval_non_negative CHECK (interval_days >= 0),
    CONSTRAINT chk_card_progress_ease_factor CHECK (ease_factor >= 1.3)
);

-- ============================================================
-- УЧЕБНЫЕ СЕССИИ И ПРОГРЕСС ПО СЛОВАРЯМ
-- ============================================================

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

-- ============================================================
-- ЖУРНАЛЫ: БЭКАП, ИМПОРТ, АУДИТ
-- ============================================================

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

CREATE TABLE audit_log (
    id SERIAL PRIMARY KEY,
    table_name VARCHAR(64) NOT NULL,
    record_id INT NOT NULL,
    operation VARCHAR(10) NOT NULL,
    old_data JSONB,
    new_data JSONB,
    changed_by VARCHAR(128) NOT NULL,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    app_user_id INT,
    app_user_name VARCHAR(100),
    CONSTRAINT chk_audit_operation CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE'))
);

-- ============================================================
-- ИНДЕКСЫ ПО ВНЕШНИМ КЛЮЧАМ
-- ============================================================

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

CREATE INDEX idx_backup_log_started ON backup_log(started_at);
CREATE INDEX idx_backup_log_user ON backup_log(user_id);

CREATE INDEX idx_import_log_module ON import_log(module_id);
CREATE INDEX idx_import_log_user ON import_log(user_id);
CREATE INDEX idx_import_log_started ON import_log(started_at);

CREATE INDEX idx_audit_table_record ON audit_log(table_name, record_id, id DESC);
CREATE INDEX idx_audit_changed_at ON audit_log(changed_at);
CREATE INDEX idx_audit_user ON audit_log(app_user_id);

-- ============================================================
-- ИНДЕКСЫ ДЛЯ ПОИСКА, ФИЛЬТРАЦИИ И ПРОИЗВОДИТЕЛЬНОСТИ
-- ============================================================

CREATE INDEX idx_dictionary_name_lower ON dictionary (LOWER(name));
CREATE INDEX idx_module_dictionary_name ON module (dictionary_id, LOWER(name));
CREATE INDEX idx_card_dictionary_term ON card (dictionary_id, LOWER(term));
CREATE INDEX idx_card_term_lower ON card (LOWER(term));
CREATE INDEX idx_card_translation_lower ON card (LOWER(translation));

-- Индексы, добавленные в рамках Задания 8 (производительность)
CREATE INDEX idx_result_task_errors_pos ON result(task_id) WHERE errors_count > 0;
CREATE INDEX idx_result_task_id_errors ON result(task_id, errors_count);
CREATE INDEX idx_card_progress_ease ON card_progress(ease_factor, repetitions, card_id);
CREATE INDEX idx_card_progress_card_interval_ease
    ON card_progress(card_id, interval_days, ease_factor);

-- ============================================================
-- МАТЕРИАЛИЗОВАННОЕ ПРЕДСТАВЛЕНИЕ ДЛЯ ОТЧЁТА "ОШИБКИ ПО МОДУЛЯМ"
-- ============================================================

CREATE MATERIALIZED VIEW mv_errors_by_modules AS
SELECT d.id AS dictionary_id,
       d.name AS dictionary,
       d.author_id,
       u.name AS author,
       m.id AS module_id,
       m.name AS module,
       COUNT(*) AS attempts,
       SUM(r.errors_count) AS total_errors,
       ROUND(AVG(r.errors_count)::numeric, 2) AS avg_errors
FROM result r
JOIN task t ON t.id = r.task_id
JOIN module m ON m.id = t.module_id
JOIN dictionary d ON d.id = m.dictionary_id
JOIN app_user u ON u.id = d.author_id
GROUP BY d.id, d.name, d.author_id, u.name, m.id, m.name
HAVING SUM(r.errors_count) > 0;

CREATE UNIQUE INDEX idx_mv_errors_by_modules_key
    ON mv_errors_by_modules(dictionary_id, module_id);
CREATE INDEX idx_mv_errors_by_modules_total_errors
    ON mv_errors_by_modules(total_errors DESC);

CREATE OR REPLACE FUNCTION refresh_mv_errors_by_modules() RETURNS void AS $$
BEGIN
    REFRESH MATERIALIZED VIEW mv_errors_by_modules;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- АУДИТ: ТРИГГЕРЫ И ФУНКЦИИ ВОССТАНОВЛЕНИЯ
-- ============================================================

CREATE OR REPLACE FUNCTION audit_trigger_func() RETURNS TRIGGER AS $$
DECLARE
    v_user_id INT;
    v_user_name VARCHAR;
    v_old JSONB;
    v_new JSONB;
BEGIN
    v_user_id := NULLIF(current_setting('app.audit_user_id', true), '')::INT;
    v_user_name := NULLIF(current_setting('app.audit_user_name', true), '');

    IF TG_OP = 'DELETE' THEN
        v_old := to_jsonb(OLD);
        v_new := NULL;
    ELSIF TG_OP = 'UPDATE' THEN
        v_old := to_jsonb(OLD);
        v_new := to_jsonb(NEW);
    ELSE
        v_old := NULL;
        v_new := to_jsonb(NEW);
    END IF;

    INSERT INTO audit_log(table_name, record_id, operation, old_data, new_data,
                          changed_by, changed_at, app_user_id, app_user_name)
    VALUES (TG_TABLE_NAME,
            COALESCE((v_new->>'id')::INT, (v_old->>'id')::INT),
            TG_OP, v_old, v_new, session_user, now(), v_user_id, v_user_name);

    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_audit_card
    AFTER INSERT OR UPDATE OR DELETE ON card
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_func();

CREATE TRIGGER trg_audit_module
    AFTER INSERT OR UPDATE OR DELETE ON module
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_func();

CREATE TRIGGER trg_audit_dictionary
    AFTER INSERT OR UPDATE OR DELETE ON dictionary
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_func();

CREATE OR REPLACE FUNCTION restore_card_audit(p_audit_id INT) RETURNS JSONB AS $$
DECLARE
    v_row audit_log%ROWTYPE;
    v_old JSONB;
BEGIN
    SELECT * INTO v_row FROM audit_log WHERE id = p_audit_id AND table_name = 'card';
    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Запись аудита карточки не найдена');
    END IF;

    IF v_row.operation = 'INSERT' THEN
        DELETE FROM card WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'delete_inserted');
    END IF;

    v_old := v_row.old_data;
    IF v_old IS NULL THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Нет old_data для восстановления');
    END IF;

    IF v_row.operation = 'DELETE' THEN
        INSERT INTO card (id, dictionary_id, term, translation)
        VALUES ((v_old->>'id')::INT, (v_old->>'dictionary_id')::INT,
                v_old->>'term', v_old->>'translation')
        ON CONFLICT (id) DO UPDATE
        SET dictionary_id = EXCLUDED.dictionary_id,
            term = EXCLUDED.term,
            translation = EXCLUDED.translation;
        RETURN jsonb_build_object('ok', true, 'action', 'insert_deleted');
    ELSE
        UPDATE card
        SET dictionary_id = (v_old->>'dictionary_id')::INT,
            term = v_old->>'term',
            translation = v_old->>'translation'
        WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'update_old');
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION restore_module_audit(p_audit_id INT) RETURNS JSONB AS $$
DECLARE
    v_row audit_log%ROWTYPE;
    v_old JSONB;
BEGIN
    SELECT * INTO v_row FROM audit_log WHERE id = p_audit_id AND table_name = 'module';
    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Запись аудита модуля не найдена');
    END IF;

    IF v_row.operation = 'INSERT' THEN
        DELETE FROM module WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'delete_inserted');
    END IF;

    v_old := v_row.old_data;
    IF v_old IS NULL THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Нет old_data');
    END IF;

    IF v_row.operation = 'DELETE' THEN
        INSERT INTO module (id, dictionary_id, name)
        VALUES ((v_old->>'id')::INT, (v_old->>'dictionary_id')::INT, v_old->>'name')
        ON CONFLICT (id) DO UPDATE
        SET dictionary_id = EXCLUDED.dictionary_id,
            name = EXCLUDED.name;
        RETURN jsonb_build_object('ok', true, 'action', 'insert_deleted');
    ELSE
        UPDATE module
        SET dictionary_id = (v_old->>'dictionary_id')::INT,
            name = v_old->>'name'
        WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'update_old');
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION restore_dictionary_audit(p_audit_id INT) RETURNS JSONB AS $$
DECLARE
    v_row audit_log%ROWTYPE;
    v_old JSONB;
BEGIN
    SELECT * INTO v_row FROM audit_log WHERE id = p_audit_id AND table_name = 'dictionary';
    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Запись аудита словаря не найдена');
    END IF;

    IF v_row.operation = 'INSERT' THEN
        DELETE FROM dictionary WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'delete_inserted');
    END IF;

    v_old := v_row.old_data;
    IF v_old IS NULL THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Нет old_data');
    END IF;

    IF v_row.operation = 'DELETE' THEN
        INSERT INTO dictionary (id, name, author_id, source_language_id, target_language_id)
        VALUES ((v_old->>'id')::INT, v_old->>'name',
                (v_old->>'author_id')::INT,
                (v_old->>'source_language_id')::INT,
                (v_old->>'target_language_id')::INT)
        ON CONFLICT (id) DO UPDATE
        SET name = EXCLUDED.name,
            author_id = EXCLUDED.author_id,
            source_language_id = EXCLUDED.source_language_id,
            target_language_id = EXCLUDED.target_language_id;
        RETURN jsonb_build_object('ok', true, 'action', 'insert_deleted');
    ELSE
        UPDATE dictionary
        SET name = v_old->>'name',
            author_id = (v_old->>'author_id')::INT,
            source_language_id = (v_old->>'source_language_id')::INT,
            target_language_id = (v_old->>'target_language_id')::INT
        WHERE id = v_row.record_id;
        RETURN jsonb_build_object('ok', true, 'action', 'update_old');
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION restore_audit_record(p_audit_id INT) RETURNS JSONB AS $$
DECLARE
    v_table VARCHAR;
BEGIN
    SELECT table_name INTO v_table FROM audit_log WHERE id = p_audit_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('ok', false, 'message', 'Запись аудита не найдена');
    END IF;

    IF v_table = 'card' THEN
        RETURN restore_card_audit(p_audit_id);
    ELSIF v_table = 'module' THEN
        RETURN restore_module_audit(p_audit_id);
    ELSIF v_table = 'dictionary' THEN
        RETURN restore_dictionary_audit(p_audit_id);
    ELSE
        RETURN jsonb_build_object('ok', false, 'message', 'Восстановление не поддерживается');
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- РОЛЬ СУБД С МИНИМАЛЬНЫМИ ПРИВИЛЕГИЯМИ
-- ============================================================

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

-- Аудит: приложение только читает и вызывает восстановление
REVOKE ALL ON audit_log FROM app_user_role;
GRANT SELECT ON audit_log TO app_user_role;
GRANT EXECUTE ON FUNCTION restore_audit_record(INT) TO app_user_role;

-- Материализованное представление: чтение и обновление через функцию
GRANT SELECT ON mv_errors_by_modules TO app_user_role;
REVOKE ALL ON FUNCTION refresh_mv_errors_by_modules() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION refresh_mv_errors_by_modules() TO app_user_role;