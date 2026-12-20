\set ON_ERROR_STOP on

-- Создаём роль, если её ещё нет (на случай запуска отдельно от database.sql)
SELECT format('CREATE ROLE app_user_role LOGIN PASSWORD %L', :'app_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_user_role')
\gexec

-- Устанавливаем/обновляем пароль из переменной psql
ALTER ROLE app_user_role WITH LOGIN PASSWORD :'app_password';
