# Slovníček — приложение для изучения лексики иностранного языка

Десктопное приложение (PySide6 + QML) для работы с базой данных PostgreSQL:
словари, модули, карточки, теги, упражнения, интервальное повторение (SRS),
отчёты с экспортом, импорт CSV/JSON, аудит изменений и автоматическое
резервное копирование.

Курсовая работа по дисциплине «Базы данных».


---

## 1. Используемые технологии и версии

| Технология | Версия | Назначение |
|---|---|---|
| Python | 3.11+ (проверено на 3.15) | язык приложения и скриптов |
| PostgreSQL | 14+ | клиент-серверная СУБД |
| PySide6 (Qt 6 / QML) | 6.6+ | десктопный интерфейс |
| Peewee | 3.17+ | ORM (доступ к данным) |
| psycopg2-binary | 2.9.9+ | драйвер PostgreSQL для Python |
| python-dotenv | 1.0+ | загрузка `.env` |
| bcrypt | 4.1+ (проверено на 5.1.0) | хеширование паролей с солью |
| Faker | 24.0+ (проверено на 40.69.0) | генерация тестовых данных |
| openpyxl | 3.1+ | экспорт отчётов в XLSX |
| reportlab | 4.0+ | экспорт отчётов в PDF (с кириллицей) |
| paramiko | 3.4+ | отправка бэкапов по SFTP |
| OpenSSH (`sshd`, `sftp`) | системный | удалённый узел для бэкапа |
| `pg_dump` / `pg_restore` / `dropdb` / `createdb` | из состава PostgreSQL | резервное копирование и восстановление |
| cronie (`crontab`) | системный | запуск бэкапа по расписанию |

---

## 2. Роли и демонстрационные учётные записи

### Роли пользователей приложения

Разграничение доступа реализовано на двух уровнях: в приложении (проверка прав
и скрытие элементов интерфейса) и в СУБД (роль `app_user_role` с минимальными
привилегиями).

| Роль | Права в приложении |
|---|---|
| `admin` | всё: управление пользователями (роль, блокировка), создание/удаление любых словарей, модулей и карточек, отчёты, резервные копии, импорт, аудит |
| `teacher` | создание и редактирование **только своих** словарей, модулей и карточек; отчёты (по своим данным); импорт; аудит |
| `student` | просмотр словарей и карточек, прохождение упражнений и SRS, смена своего пароля; кнопки редактирования скрыты |

Первый зарегистрированный пользователь автоматически получает роль `admin`.
Пароли хранятся только как bcrypt-хеши с солью. Заблокированный администратором
пользователь не может войти.

---

## 3. Инструкция по развёртыванию

### 3.1. Предварительные требования

- Python 3.11+, PostgreSQL 14+ (запущенный сервер);
- утилиты `pg_dump`, `pg_restore`, `dropdb`, `createdb` в `PATH`;
- для SFTP-бэкапа — запущенный `sshd` (`openssh-server`);
- для PDF с кириллицей — шрифт DejaVu (`dejavu-sans-fonts`);
- для cron — пакет `cronie` (в Fedora) и активная служба `crond`.

### 3.2. Получение кода и окружения

```bash
cd ~/Coursework_DB
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 3.3. Создание базы данных и схемы

`database.sql` создаёт таблицы, ограничения, индексы, материализованное
представление `mv_errors_by_modules`, триггеры аудита, функции восстановления
и роль `app_user_role`.

### 4.4. Настройка `.env`

Создайте `.env` в корне проекта (файл добавлен в `.gitignore`):

```env
# Подключение приложения (минимальные привилегии)
DB_NAME=slovnicek
DB_USER=
DB_PASSWORD=
DB_HOST=localhost
DB_PORT=5432

# Владелец БД для seed/backup/миграций
BACKUP_DB_USER=
BACKUP_DB_PASSWORD=
BACKUP_RETENTION_DAYS=7

# Удалённый узел для бэкапа: sftp | local | none
BACKUP_REMOTE_METHOD=sftp
BACKUP_SFTP_HOST=localhost
BACKUP_SFTP_PORT=22
BACKUP_SFTP_USER=
BACKUP_SFTP_PASSWORD=Obtizny
BACKUP_SFTP_DIR=./backup_remote

# Восстановление в отдельную БД
BACKUP_RESTORE_DB=slovnicek_restore
```

Для SFTP подготовьте каталог удалённых копий:

```bash
mkdir -p ./backup_remote
```

### 4.5. Наполнение тестовыми данными

Запускается от владельца БД (сидер делает `TRUNCATE`):

```bash
source .venv/bin/activate
DB_USER=pluiek DB_PASSWORD=Obtizny python scripts/seed.py
```

После этого созданы демонстрационные пользователи, 15 словарей, 105 модулей,
1050 карточек, 1200 результатов/сессий, 1000 записей прогресса SRS.

### 4.6. Запуск приложения

```bash
python main.py
```

### 4.7. Резервное копирование по расписанию (опционально)

```bash
mkdir -p ~/Coursework_DB/logs
crontab -e
```

Добавьте строку:

```cron
0 3 * * * cd ./Coursework_DB && ./Coursework_DB/.venv/bin/python scripts/backup.py >> ./Coursework_DB/logs/backup_cron.log 2>&1
```

Ручной запуск и восстановление:

```bash
python scripts/backup.py     # создать копию (от владельца)
python scripts/restore.py    # восстановить последнюю копию и проверить целостность
```

---

## 5. Структура проекта

```
Coursework_DB/
├── main.py                     # точка входа (PySide6 + QML)
├── database.sql                # DDL: таблицы, индексы, MV, триггеры, роль
├── requirements.txt
├── .env                        # секреты (не коммитить)
├── app/
│   ├── config.py               # загрузка .env
│   ├── backend.py              # фасад QObject для QML
│   ├── database/               # db.py, models.py (Peewee)
│   └── services/               # auth, dictionary, srs, study,
│                               # reports, import_service, audit, backup
├── qml/
│   ├── main.qml
│   ├── components/             # Sidebar, диалоги, ImportDialog, AuditHistoryDialog…
│   └── views/                  # Login, Home, Profile, Dictionary, Module,
│                               # Exercise, Matching, Reports, Backup
├── scripts/                    # seed, backup, restore, generate_big_data,
│                               # explain_analyze, benchmark_queries
├── migrations/                 # add_perf_indexes, add_mv_errors_by_modules
├── samples/                    # примеры CSV/JSON для импорта
├── backups/ exports/ logs/ reports/   # не коммитятся
```

---

## 6. Возможности приложения

- Словари, модули, карточки, теги (M:N), поиск/сортировка/пагинация.
- Упражнения: прямой перевод, обратный перевод, сопоставление (раунды по 6 слов).
- SRS (SM-2) на главном экране, учебные сессии и прогресс по словарям.
- 5 отчётов с параметрами и экспортом в CSV/JSON/XLSX/PDF.
- Импорт CSV/JSON: валидация, dry-run, строгий режим с откатом, протокол отклонённых.
- Аудит через триггеры СУБД, просмотр истории и восстановление записи.
- Бэкапы: `pg_dump`, ротация 7 дней, SFTP, журнал `backup_log`, проверка восстановления.

---
