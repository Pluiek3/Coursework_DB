-- Установка пароля прикладной роли.
-- Пароль передаётся переменной и НЕ хранится в файле.
-- Запуск:
--   psql -U <владелец> -h localhost -d slovnicek \
--        -v role_password="..." -f scripts/setup_role_password.sql

-- Защита: переменная обязательно должна быть задана
\if :{?role_password}
\else
\echo 'ОШИБКА: переменная role_password не задана.'
\echo 'Запуск: psql -v role_password="..." -f scripts/setup_role_password.sql'
\quit
\endif

-- Гарантируем существование роли (она уже создаётся в database.sql,
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_user_role') THEN
        CREATE ROLE app_user_role LOGIN;
    END IF;
END
$$;

-- Устанавливаем пароль. :'role_password' подставляется как строковый
-- литерал с экранированием — форматировать через format() не нужно.
ALTER ROLE app_user_role WITH LOGIN PASSWORD :'role_password';

\echo 'Пароль роли app_user_role установлен.'
