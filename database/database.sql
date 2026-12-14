DROP TABLE IF EXISTS result CASCADE;
DROP TABLE IF EXISTS task CASCADE;
DROP TABLE IF EXISTS module_card CASCADE;
DROP TABLE IF EXISTS module CASCADE;
DROP TABLE IF EXISTS card_tag CASCADE;
DROP TABLE IF EXISTS tag CASCADE;
DROP TABLE IF EXISTS card CASCADE;
DROP TABLE IF EXISTS dictionary CASCADE;
DROP TABLE IF EXISTS progress CASCADE;
DROP TABLE IF EXISTS app_user CASCADE;
DROP TABLE IF EXISTS language CASCADE;

CREATE TABLE language (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL
);

CREATE TABLE app_user (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    password VARCHAR(255) NOT NULL
);

CREATE TABLE progress (
    id SERIAL PRIMARY KEY,
    user_id INT UNIQUE REFERENCES app_user(id) ON DELETE CASCADE
);

CREATE TABLE dictionary (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    author_id INT REFERENCES app_user(id) ON DELETE CASCADE,
    source_language_id INT REFERENCES language(id) ON DELETE RESTRICT,
    target_language_id INT REFERENCES language(id) ON DELETE RESTRICT
);

CREATE TABLE card (
    id SERIAL PRIMARY KEY,
    dictionary_id INT REFERENCES dictionary(id) ON DELETE CASCADE,
    term VARCHAR(255) NOT NULL,
    translation VARCHAR(255) NOT NULL
);

CREATE TABLE tag (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL
);

CREATE TABLE card_tag (
    card_id INT REFERENCES card(id) ON DELETE CASCADE,
    tag_id INT REFERENCES tag(id) ON DELETE CASCADE,
    PRIMARY KEY (card_id, tag_id)
);

CREATE TABLE module (
    id SERIAL PRIMARY KEY,
    dictionary_id INT REFERENCES dictionary(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL
);

CREATE TABLE module_card (
    module_id INT REFERENCES module(id) ON DELETE CASCADE,
    card_id INT REFERENCES card(id) ON DELETE CASCADE,
    PRIMARY KEY (module_id, card_id)
);

CREATE TABLE task (
    id SERIAL PRIMARY KEY,
    module_id INT REFERENCES module(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL
);

CREATE TABLE result (
    id SERIAL PRIMARY KEY,
    task_id INT REFERENCES task(id) ON DELETE CASCADE,
    user_id INT REFERENCES app_user(id) ON DELETE CASCADE,
    errors_count INT DEFAULT 0
);

CREATE TABLE study_session (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    module_id INT REFERENCES module(id) ON DELETE SET NULL,
    dictionary_id INT REFERENCES dictionary(id) ON DELETE SET NULL,
    mode VARCHAR(50) NOT NULL,
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TIMESTAMP,
    cards_studied INT NOT NULL DEFAULT 0 CHECK (cards_studied >= 0),
    correct_count INT NOT NULL DEFAULT 0 CHECK (correct_count >= 0),
    errors_count INT NOT NULL DEFAULT 0 CHECK (errors_count >= 0),
    duration_sec INT NOT NULL DEFAULT 0 CHECK (duration_sec >= 0)
);

CREATE INDEX idx_study_session_user ON study_session(user_id);
CREATE INDEX idx_study_session_started ON study_session(started_at);

CREATE TABLE dictionary_progress (
    id SERIAL PRIMARY KEY,
    user_id INT NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    dictionary_id INT NOT NULL REFERENCES dictionary(id) ON DELETE CASCADE,
    learned_count INT NOT NULL DEFAULT 0 CHECK (learned_count >= 0),
    mastered_count INT NOT NULL DEFAULT 0 CHECK (mastered_count >= 0),
    completion_percent REAL NOT NULL DEFAULT 0.0
        CHECK (completion_percent >= 0 AND completion_percent <= 100),
    last_studied_at TIMESTAMP,
    UNIQUE (user_id, dictionary_id)
);

CREATE INDEX idx_dict_progress_user ON dictionary_progress(user_id);
CREATE INDEX idx_dict_progress_dict ON dictionary_progress(dictionary_id);

CREATE INDEX idx_dict_langs ON dictionary(source_language_id, target_language_id);
CREATE INDEX idx_card_dict ON card(dictionary_id);
CREATE INDEX idx_module_dict ON module(dictionary_id);
CREATE INDEX idx_result_user ON result(user_id);
CREATE INDEX idx_task_module ON task(module_id);


INSERT INTO language (name) VALUES ('Русский'), ('Чешский'), ('Английский');

INSERT INTO app_user (name, password) VALUES ('Pluiek', 'pluiek');

INSERT INTO dictionary (name, author_id, source_language_id, target_language_id) 
VALUES 
('Чешский', 1, 1, 2),
('Английский', 1, 1, 3);

INSERT INTO module (dictionary_id, name) VALUES 
(1, 'Фрукты'),
(1, 'Глаголы'),
(1, 'Приветствия'),
(2, 'Еда'),
(2, 'Путешествия');

INSERT INTO card (dictionary_id, term, translation) VALUES
(1, 'Jablko', 'Яблоко'),
(1, 'Banán', 'Банан'),
(1, 'Pomeranč', 'Апельсин'),
(1, 'Hruška', 'Груша');

INSERT INTO module_card (module_id, card_id) VALUES
(1, 1), (1, 2), (1, 3), (1, 4);

ALTER TABLE tag ADD CONSTRAINT unique_tag_name UNIQUE (name);
