# Slovníček — приложение для изучения лексики иностранного языка

Настольное приложение (PySide6 + QML) для работы с базой данных PostgreSQL:
словари, модули, карточки, теги, упражнения, интервальное повторение (SRS, алгоритм SM-2),
отчёты с выгрузкой, импорт CSV/JSON, аудит изменений средствами СУБД
и автоматизированное резервное копирование.

Курсовая работа по дисциплине «Базы данных».

---

## 1. Назначение системы

Приложение автоматизирует индивидуальное изучение лексики иностранного языка.
Пользователь ведёт словари по языковым парам, разбивает их на тематические модули,
наполняет карточками «термин — перевод», тренируется в режимах прямого и обратного
перевода и сопоставления, а также повторяет материал по расписанию интервальных
повторений. Прогресс фиксируется по каждой карточке и по словарю в целом;
предусмотрены аналитические отчёты и экспорт результатов.

Категории пользователей: **администратор**, **преподаватель**, **обучающийся**.

---

## 2. Технологии и версии

| Технология | Версия | Назначение |
|---|---|---|
| Python | 3.11+ (проверено на 3.15) | язык приложения и скриптов |
| PostgreSQL | 14+ (проверено на 16/17) | клиент-серверная СУБД |
| PySide6 (Qt 6 / QML) | ≥ 6.6.0 | настольный интерфейс |
| Peewee | ≥ 3.17.0 | ORM, доступ к данным |
| psycopg2-binary | ≥ 2.9.9 | драйвер PostgreSQL |
| python-dotenv | ≥ 1.0.0 | загрузка конфигурации из `.env` |
| bcrypt | ≥ 4.1.0 (проверено на 5.1.0) | хеширование паролей с солью |
| Faker | ≥ 24.0.0 | генерация тестовых данных |
| openpyxl | ≥ 3.1.0 | экспорт отчётов в XLSX |
| reportlab | ≥ 4.0.0 | экспорт отчётов в PDF |
| paramiko | ≥ 3.4.0 | передача резервных копий по SFTP |

Системные компоненты:

- `pg_dump`, `pg_restore`, `createdb`, `dropdb`, `psql` — из состава PostgreSQL;
- `sshd` / `sftp` (OpenSSH) — удалённый узел для резервных копий;
- `crond` (cronie) — запуск копирования по расписанию;
- шрифт DejaVu Sans — корректное отображение кириллицы в PDF.

Установка системных компонентов (Fedora):

```bash
sudo dnf install postgresql postgresql-server openssh-server cronie dejavu-sans-fonts
sudo systemctl enable --now postgresql sshd crond
```

---

## 3. Роли и демонстрационные учётные записи

### 3.1. Роли приложения

| Роль | Полномочия |
|---|---|
| `admin` | управление пользователями (смена роли, блокировка); создание, изменение и удаление **любых** словарей, модулей и карточек; все отчёты; импорт; аудит и восстановление записей; резервное копирование и проверка восстановления |
| `teacher` | создание словарей; изменение и удаление **только своих** словарей, модулей и карточек; отчёты по своим данным; импорт; аудит и восстановление записей |
| `student` | просмотр словарей и карточек, поиск и постраничный просмотр; прохождение упражнений и интервальных повторений; просмотр личной статистики; смена своего пароля |

Полномочия проверяются в сервисном слое при каждой операции и дополнительно
управляют отображением элементов интерфейса. Первый зарегистрированный
пользователь получает роль `admin`, последующие — `student`.

### 3.2. Демонстрационные учётные записи стенда

Создаются скриптом `scripts/seed.py`:

| Логин | Пароль | Роль |
|---|---|---|
| `Pluiek` | `123` | admin |
| `Obi-wan` | `123` | teacher |
| `Podawan` | `123` | student |

> Это учётные записи **демонстрационного стенда**. Пароли хранятся в БД
> исключительно как bcrypt-хеши с солью. Для реальной эксплуатации пароли
> необходимо сменить через интерфейс (Профиль → Смена пароля).
> Пароли ролей PostgreSQL и доступа к удалённому узлу в репозитории
> **не публикуются** — см. раздел 4.5.

### 3.3. Роли на уровне СУБД

| Роль | Привилегии |
|---|---|
| `app_user_role` | `CONNECT` к БД, `USAGE` на схему, `SELECT/INSERT/UPDATE/DELETE` на таблицы, `USAGE/SELECT` на последовательности. **Нет** `CREATE` на схему, **нет** `TRUNCATE`. На `audit_log` — только `SELECT`. Обновление материализованного представления и восстановление записей аудита — только через функции с `GRANT EXECUTE` |
| владелец БД | используется **только** для обслуживания: создание схемы, миграции, наполнение тестовыми данными, резервное копирование и восстановление |

---

## 4. Развёртывание с нуля

### 4.1. Предварительные требования

- запущенный сервер PostgreSQL 14+;
- Python 3.11+;
- утилиты PostgreSQL в `PATH` (`which pg_dump pg_restore createdb dropdb`);
- для SFTP-копирования — запущенный `sshd`;
- для PDF с кириллицей — установленный шрифт DejaVu Sans.

### 4.2. Получение кода и подготовка окружения

```bash
git clone https://github.com/Pluiek3/Coursework_DB.git
cd Coursework_DB
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 4.3. Создание базы данных и схемы

Выполняется от имени суперпользователя PostgreSQL (например, `postgres`):

```bash
sudo -u postgres createdb slovnicek
sudo -u postgres psql -d slovnicek -c "CREATE ROLE pluiek LOGIN PASSWORD '<пароль_владельца>';"
sudo -u postgres psql -d slovnicek -c "GRANT ALL ON DATABASE slovnicek TO pluiek;"
sudo -u postgres psql -d slovnicek -c "GRANT ALL ON SCHEMA public TO pluiek;"

psql -U pluiek -h localhost -d slovnicek -f database/database.sql
```

Скрипт `database/database.sql` создаёт таблицы, ограничения целостности, индексы,
материализованное представление `mv_errors_by_modules`, триггеры аудита,
функции восстановления и прикладную роль `app_user_role`.

### 4.4. Установка пароля прикладной роли

Роль создаётся без пароля (пароль не должен попадать в репозиторий).
Задайте его отдельным скриптом, передав значение через переменную `psql`:

```bash
read -rsp "Пароль для app_user_role: " ROLE_PW; echo
psql -U pluiek -h localhost -d slovnicek \
     -v role_password="$ROLE_PW" -f scripts/setup_role_password.sql
unset ROLE_PW
```

### 4.5. Конфигурация `.env`

Скопируйте шаблон и заполните значения:

```bash
cp .env.example .env
chmod 600 .env
```

Ключевые параметры (полный перечень — в `.env.example`):

```env
# Подключение приложения — минимальные привилегии
DB_NAME=slovnicek
DB_USER=app_user_role
DB_PASSWORD=<пароль_прикладной_роли>
DB_HOST=localhost
DB_PORT=5432

# Владелец БД — только обслуживание (seed, backup, restore, миграции)
BACKUP_DB_USER=pluiek
BACKUP_DB_PASSWORD=<пароль_владельца>

# Резервное копирование
BACKUP_RETENTION_DAYS=7
BACKUP_REMOTE_METHOD=sftp
BACKUP_SFTP_HOST=localhost
BACKUP_SFTP_PORT=22
BACKUP_SFTP_USER=<пользователь_ssh>
BACKUP_SFTP_PASSWORD=<пароль_ssh>
BACKUP_SFTP_DIR=/home/<пользователь_ssh>/backup_remote
BACKUP_RESTORE_DB=slovnicek_restore
```

Файл `.env` исключён из системы контроля версий.
Для копирования по ключу вместо пароля задайте `BACKUP_SFTP_KEY` и оставьте
`BACKUP_SFTP_PASSWORD` пустым. Режим `BACKUP_REMOTE_METHOD=local` копирует
резервную копию в каталог `BACKUP_LOCAL_REMOTE_DIR` (удобно для демонстрации
без настроенного SSH).

Подготовка каталога удалённых копий:

```bash
mkdir -p ~/backup_remote
```

### 4.6. Применение миграций

Миграции в каталоге `migrations/` отражают развитие схемы.
Для БД, созданной актуальным `database/database.sql`, они уже учтены;
применяйте их только при обновлении ранее созданной схемы.

Миграция `fix_ease_factor_check.sql` идемпотентна и рекомендуется к применению
всегда — она устраняет дефект сравнения `REAL` с десятичным литералом:

```bash
psql -U pluiek -h localhost -d slovnicek -f migrations/fix_ease_factor_check.sql
```

### 4.7. Наполнение тестовыми данными

Скрипты наполнения выполняют `TRUNCATE`, поэтому запускаются **от владельца БД**,
а не от прикладной роли:

```bash
read -rsp "Пароль владельца БД: " PGPW; echo
DB_USER=pluiek DB_PASSWORD="$PGPW" python scripts/seed.py
```

Результат: 3 пользователя, 15 словарей, 105 модулей, 1050 карточек,
1200 результатов упражнений, 1200 учебных сессий, не менее 1000 записей
прогресса интервальных повторений.

Для исследования производительности (задание 8) — объём 10⁶ записей:

```bash
DB_USER=pluiek DB_PASSWORD="$PGPW" python scripts/generate_big_data.py
unset PGPW
```

### 4.8. Запуск приложения

```bash
python main.py
```

Приложение подключается от имени `app_user_role`. Проверить это можно так:

```bash
python -c "
from app.database.db import db; db.connect()
print(db.execute_sql('SELECT current_user').fetchone())"
```

---

## 5. Резервное копирование и восстановление

### 5.1. Из интерфейса

Раздел «Резервные копии» (доступен только администратору):

- **Создать копию** — `pg_dump` в формате custom, имя файла содержит дату и время;
- **Проверить восстановление** — разворачивание последней копии в отдельную БД
  с проверкой полноты и ссылочной целостности;
- журнал операций с результатом, размером файла и статусом доставки на удалённый узел.

### 5.2. Из командной строки

```bash
python scripts/backup.py     # создать копию и отправить на удалённый узел
python scripts/restore.py    # восстановить последнюю копию и проверить целостность
python scripts/restore.py --file backups/backup_2026-12-21_03-00-00.dump --target-db slovnicek_check
```

Копирование и восстановление используют учётные данные владельца БД
(`BACKUP_DB_USER` / `BACKUP_DB_PASSWORD`), восстановление — отдельную БД
`BACKUP_RESTORE_DB`, чтобы не затронуть рабочую.

### 5.3. По расписанию (cron)

```bash
mkdir -p ~/Coursework_DB/logs
crontab -e
```

Строка расписания — **с абсолютными путями** и явным `PATH`
(у cron урезанное окружение, `pg_dump` иначе не будет найден):

```cron
PATH=/usr/local/bin:/usr/bin:/bin
0 3 * * * cd /home/USER/Coursework_DB && /home/USER/Coursework_DB/.venv/bin/python /home/USER/Coursework_DB/scripts/backup.py >> /home/USER/Coursework_DB/logs/backup_cron.log 2>&1
```

Замените `USER` на имя своего пользователя. Проверка без ожидания 03:00:

```bash
env -i HOME=$HOME PATH=/usr/bin:/bin SHELL=/bin/sh /bin/sh -c \
  "cd $HOME/Coursework_DB && $HOME/Coursework_DB/.venv/bin/python $HOME/Coursework_DB/scripts/backup.py" \
  >> logs/backup_cron.log 2>&1
tail -n 20 logs/backup_cron.log
```

Политика хранения: копии старше `BACKUP_RETENTION_DAYS` (по умолчанию 7 суток)
удаляются как в локальном каталоге, так и на удалённом узле.

---

## 6. Проверка работоспособности

```bash
# Проверки на уровне СУБД: роли, привилегии, ограничения, аудит, объёмы данных
psql -U pluiek -d slovnicek -f scripts/verify_assignments.sql

# Проверки уровня приложения: отчёты, экспорт, утилиты, артефакты замеров
python scripts/acceptance_check.py

# Планы выполнения и замеры производительности (задание 8)
python scripts/explain_analyze.py --label after
python scripts/benchmark_queries.py
```

Протоколы проверок сохраняются в `docs/acceptance/`, планы выполнения и
сводки замеров — в `docs/perf/`.

---

## 7. Структура проекта

```
Coursework_DB/
├── main.py                       # точка входа (PySide6 + QML)
├── requirements.txt
├── .env.example                  # шаблон конфигурации (без секретов)
├── app/
│   ├── config.py                 # загрузка .env
│   ├── backend.py                # фасад QObject для QML
│   ├── database/
│   │   ├── db.py                 # подключение Peewee
│   │   └── models.py             # модели ORM
│   └── services/
│       ├── auth.py               # аутентификация, роли, блокировка
│       ├── dictionary.py         # словари, модули, карточки, поиск/пагинация
│       ├── srs.py                # интервальное повторение (SM-2)
│       ├── study.py              # учебные сессии и прогресс
│       ├── reports.py            # отчёты и экспорт
│       ├── import_service.py     # импорт CSV/JSON
│       ├── audit.py              # история изменений и восстановление
│       └── backup.py             # резервное копирование
├── database/
│   └── database.sql              # DDL: таблицы, ограничения, индексы, MV, триггеры, роль
├── migrations/                   # миграции схемы
├── scripts/
│   ├── setup_role_password.sql   # установка пароля прикладной роли
│   ├── seed.py                   # тестовые данные (Faker)
│   ├── generate_big_data.py      # 10^6 записей для задания 8
│   ├── backup.py / restore.py    # копирование и восстановление
│   ├── explain_analyze.py        # планы выполнения
│   ├── benchmark_queries.py      # замеры производительности и N+1
│   ├── verify_assignments.sql    # проверки на уровне СУБД
│   └── acceptance_check.py       # приёмочные проверки
├── qml/
│   ├── main.qml
│   ├── components/               # Sidebar, диалоги, ImportDialog, AuditHistoryDialog
│   └── views/                    # Login, Home, Profile, Dictionary, Module,
│                                 # Exercise, Matching, Reports, Backup
├── samples/                      # примеры CSV/JSON для импорта
├── docs/                         # ER-диаграмма, протоколы проверок, замеры
└── backups/ exports/ logs/       # рабочие каталоги, не коммитятся
```

---

## 8. Выполненные задания

| Задание | Реализация |
|---|---|
| **Базовое 1.** Разграничение доступа и аутентификация | Три роли с проверкой полномочий в сервисах и скрытием элементов UI; роль СУБД `app_user_role` с `GRANT`/`REVOKE`; bcrypt с солью; вход, выход, смена пароля, блокировка администратором — `app/services/auth.py`, `database/database.sql` |
| **Базовое 2.** Отчёты и выгрузка | Пять параметризованных отчётов (соединения 3+ таблиц, `GROUP BY`, `HAVING`, CTE); экспорт в CSV, JSON, XLSX, PDF с метаданными и UTF-8; доступ по ролям — `app/services/reports.py`, `qml/views/ReportsView.qml` |
| **Базовое 3.** Резервное копирование | `pg_dump` по расписанию и по команде администратора; доставка по SFTP; ротация 7 суток локально и на удалённом узле; журнал `backup_log`; восстановление на чистом экземпляре с проверкой полноты и целостности — `app/services/backup.py`, `scripts/restore.py` |
| **Вариативное 4.** Импорт данных | CSV/JSON, проверка структуры и корректности, предпросмотр (dry-run), строгий режим с откатом транзакции, протокол отклонённых записей — `app/services/import_service.py`, `samples/` |
| **Вариативное 5.** Аудит изменений | Триггеры СУБД на `card`, `module`, `dictionary`; журнал с прежними и новыми значениями (`JSONB`), пользователем и временем; журнал недоступен прикладной роли для изменения; просмотр истории и восстановление записи — `database/database.sql`, `app/services/audit.py` |
| **Вариативное 8.** Оптимизация производительности | Объём 10⁶ записей, `EXPLAIN (ANALYZE, BUFFERS)`, устранение проблемы «N+1», составные и частичные индексы, материализованное представление, замеры до и после — `scripts/generate_big_data.py`, `scripts/explain_analyze.py`, `scripts/benchmark_queries.py`, `migrations/` |

---
