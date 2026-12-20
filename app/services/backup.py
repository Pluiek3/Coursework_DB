import os
import glob
import time
import shutil
import datetime
import subprocess

import psycopg2

from app.config import DB_NAME, DB_USER, DB_PASSWORD, DB_HOST, DB_PORT
from app.database.models import BackupLog

try:
    import paramiko
except ImportError:
    paramiko = None

BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BACKUP_DIR = os.path.join(BASE_DIR, "backups")

RESTORE_TABLES = [
    "language", "app_user", "progress", "dictionary", "module", "card",
    "tag", "card_tag", "module_card", "task", "result", "card_progress",
    "study_session", "dictionary_progress", "backup_log", "audit_log", 
    "import_log"
]

ORPHAN_CHECKS = [
    ("card->dictionary", "SELECT count(*) FROM card c LEFT JOIN dictionary d ON c.dictionary_id=d.id WHERE d.id IS NULL"),
    ("module->dictionary", "SELECT count(*) FROM module m LEFT JOIN dictionary d ON m.dictionary_id=d.id WHERE d.id IS NULL"),
    ("result->task", "SELECT count(*) FROM result r LEFT JOIN task t ON r.task_id=t.id WHERE t.id IS NULL"),
    ("result->user", "SELECT count(*) FROM result r LEFT JOIN app_user u ON r.user_id=u.id WHERE u.id IS NULL"),
    ("study_session->user", "SELECT count(*) FROM study_session ss LEFT JOIN app_user u ON ss.user_id=u.id WHERE u.id IS NULL"),
    ("card_progress->user", "SELECT count(*) FROM card_progress cp LEFT JOIN app_user u ON cp.user_id=u.id WHERE u.id IS NULL"),
    ("card_progress->card", "SELECT count(*) FROM card_progress cp LEFT JOIN card c ON cp.card_id=c.id WHERE c.id IS NULL"),
    ("dict_progress->user", "SELECT count(*) FROM dictionary_progress dp LEFT JOIN app_user u ON dp.user_id=u.id WHERE u.id IS NULL"),
    ("dict_progress->dict", "SELECT count(*) FROM dictionary_progress dp LEFT JOIN dictionary d ON dp.dictionary_id=d.id WHERE d.id IS NULL"),
]


class BackupService:
    def __init__(self, backend=None):
        self.backend = backend
        self.retention_days = int(os.getenv("BACKUP_RETENTION_DAYS", "7"))
        os.makedirs(BACKUP_DIR, exist_ok=True)

    # ---------- Конфигурация ----------

    def _pg_user(self):
        return os.getenv("BACKUP_DB_USER") or DB_USER

    def _pg_password(self):
        return os.getenv("BACKUP_DB_PASSWORD") or DB_PASSWORD

    def _pg_env(self):
        env = os.environ.copy()
        env["PGPASSWORD"] = self._pg_password()
        return env

    def _restore_params(self):
        host = os.getenv("RESTORE_DB_HOST") or DB_HOST
        port = os.getenv("RESTORE_DB_PORT") or str(DB_PORT)
        user = os.getenv("RESTORE_DB_USER") or self._pg_user()
        password = os.getenv("RESTORE_DB_PASSWORD") or self._pg_password()
        return host, port, user, password

    def _check_tool(self, name):
        if shutil.which(name) is None:
            raise RuntimeError(f"Утилита {name} не найдена в PATH")

    def _notify(self, ok, msg):
        print(msg)
        if self.backend is not None:
            self.backend._backup_message = msg
            if ok:
                self.backend._last_error = ""
            else:
                self.backend._last_error = msg
            self.backend.dataChanged.emit()

    # ---------- Журнал ----------

    def _log_start(self, operation, user_id=None, file_name=None, file_size=None):
        return BackupLog.create(
            operation=operation,
            status='running',
            user=user_id,
            started_at=datetime.datetime.now(),
            file_name=file_name,
            file_size=file_size,
        )

    def _log_finish(self, log, status, message=None, file_name=None,
                    file_size=None, remote_target=None, remote_status=None):
        log.finished_at = datetime.datetime.now()
        log.status = status
        if message is not None:
            log.message = message[:4000]
        if file_name is not None:
            log.file_name = file_name
        if file_size is not None:
            log.file_size = file_size
        if remote_target is not None:
            log.remote_target = remote_target
        if remote_status is not None:
            log.remote_status = remote_status
        log.save()

    # ---------- Резервное копирование ----------

    def run_backup(self, user_id=None):
        log = self._log_start('backup', user_id)
        try:
            self._check_tool("pg_dump")

            ts = datetime.datetime.now().strftime("%Y-%m-%d_%H-%M-%S")
            file_name = f"backup_{ts}.dump"
            file_path = os.path.join(BACKUP_DIR, file_name)

            cmd = [
                "pg_dump",
                "-h", DB_HOST, "-p", str(DB_PORT),
                "-U", self._pg_user(),
                "-Fc", "-f", file_path, DB_NAME
            ]
            res = subprocess.run(cmd, env=self._pg_env(),
                                 capture_output=True, text=True, timeout=600)
            if res.returncode != 0:
                msg = (res.stderr or "pg_dump завершился с ошибкой").strip()
                self._log_finish(log, 'error', message=msg)
                self._notify(False, f"Ошибка резервного копирования: {msg}")
                return False

            file_size = os.path.getsize(file_path) if os.path.exists(file_path) else 0
            rotated_local = self.rotate_dir(BACKUP_DIR)

            remote_ok, remote_target, remote_status, remote_msg = self.send_remote(file_path, file_name)

            status = 'success' if remote_ok else 'error'
            message = f"Локальная ротация: удалено {rotated_local}. {remote_msg}"
            self._log_finish(
                log, status, message=message,
                file_name=file_name, file_size=file_size,
                remote_target=remote_target, remote_status=remote_status
            )

            if status == 'success':
                self._notify(True, f"Копия создана: {file_name} ({file_size} байт). {remote_msg}")
            else:
                self._notify(False, f"Локальная копия {file_name} создана, но отправка не удалась: {remote_msg}")
            return status == 'success'
        except Exception as e:
            self._log_finish(log, 'error', message=str(e))
            self._notify(False, f"Ошибка резервного копирования: {e}")
            return False

    # ---------- Ротация ----------

    def rotate_dir(self, dir_path):
        cutoff = time.time() - self.retention_days * 86400
        removed = 0
        for path in glob.glob(os.path.join(dir_path, "backup_*.dump")):
            try:
                if os.path.getmtime(path) < cutoff:
                    os.remove(path)
                    removed += 1
            except OSError:
                pass
        return removed

    # ---------- Удалённый узел ----------

    def send_remote(self, file_path, file_name):
        method = (os.getenv("BACKUP_REMOTE_METHOD") or "none").strip().lower()

        if method in ("", "none"):
            return False, None, "skipped", "Удалённый узел не настроен (BACKUP_REMOTE_METHOD=none)"

        if method == "local":
            remote_dir = (os.getenv("BACKUP_LOCAL_REMOTE_DIR") or "").strip()
            if not remote_dir:
                return False, None, "error", "Не задан BACKUP_LOCAL_REMOTE_DIR"
            try:
                os.makedirs(remote_dir, exist_ok=True)
                shutil.copy2(file_path, os.path.join(remote_dir, file_name))
                removed = self.rotate_dir(remote_dir)
                return True, remote_dir, "success", f"Скопировано в {remote_dir}; удалено старых: {removed}"
            except Exception as e:
                return False, remote_dir, "error", f"Ошибка локальной отправки: {e}"

        if method == "sftp":
            if paramiko is None:
                return False, None, "error", "paramiko не установлен (pip install paramiko)"
            host = os.getenv("BACKUP_SFTP_HOST")
            user = os.getenv("BACKUP_SFTP_USER")
            if not host or not user:
                return False, None, "error", "Не заданы BACKUP_SFTP_HOST / BACKUP_SFTP_USER"
            port = int(os.getenv("BACKUP_SFTP_PORT") or "22")
            password = os.getenv("BACKUP_SFTP_PASSWORD") or None
            key_path = os.getenv("BACKUP_SFTP_KEY") or None
            remote_dir = os.getenv("BACKUP_SFTP_DIR") or "/backups"
            target_str = f"{user}@{host}:{remote_dir}"

            client = None
            try:
                client = paramiko.SSHClient()
                client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
                kwargs = {"hostname": host, "port": port, "username": user}
                if key_path:
                    kwargs["key_filename"] = key_path
                elif password:
                    kwargs["password"] = password
                client.connect(**kwargs)

                sftp = client.open_sftp()
                self._sftp_mkdir_p(sftp, remote_dir)
                remote_path = remote_dir.rstrip("/") + "/" + file_name
                sftp.put(file_path, remote_path)
                removed = self._sftp_rotate(sftp, remote_dir)
                sftp.close()
                return True, target_str, "success", f"Отправлено по SFTP в {target_str}; удалено старых: {removed}"
            except Exception as e:
                return False, target_str, "error", f"Ошибка SFTP: {e}"
            finally:
                if client:
                    try:
                        client.close()
                    except Exception:
                        pass

        return False, None, "error", f"Неизвестный BACKUP_REMOTE_METHOD={method}"

    def _sftp_mkdir_p(self, sftp, path):
        parts = [p for p in path.split("/") if p]
        current = "/" if path.startswith("/") else ""
        for p in parts:
            current = (current.rstrip("/") + "/" + p) if current else p
            try:
                sftp.stat(current)
            except IOError:
                sftp.mkdir(current)

    def _sftp_rotate(self, sftp, remote_dir):
        cutoff = time.time() - self.retention_days * 86400
        removed = 0
        try:
            for attr in sftp.listdir_attr(remote_dir):
                if attr.filename.startswith("backup_") and attr.filename.endswith(".dump"):
                    if attr.st_mtime and attr.st_mtime < cutoff:
                        sftp.remove(remote_dir.rstrip("/") + "/" + attr.filename)
                        removed += 1
        except IOError:
            pass
        return removed

    # ---------- Восстановление и проверка ----------

    def verify_last_backup(self, user_id=None, target_db=None):
        last = (BackupLog
                .select()
                .where((BackupLog.operation == 'backup') & (BackupLog.file_name.is_null(False)))
                .order_by(BackupLog.started_at.desc())
                .first())
        if not last:
            msg = "Резервные копии не найдены"
            self._notify(False, msg)
            return {"status": "error", "message": msg}

        file_path = os.path.join(BACKUP_DIR, last.file_name)
        if not os.path.exists(file_path):
            msg = f"Файл копии не найден: {last.file_name}"
            self._notify(False, msg)
            return {"status": "error", "message": msg}

        return self.restore_backup(file_path, target_db=target_db, user_id=user_id)

    def restore_backup(self, file_path, target_db=None, user_id=None):
        target_db = target_db or os.getenv("BACKUP_RESTORE_DB") or "slovnicek_restore"
        file_size = os.path.getsize(file_path) if os.path.exists(file_path) else None
        log = self._log_start('restore', user_id,
                              file_name=os.path.basename(file_path),
                              file_size=file_size)
        try:
            self._check_tool("dropdb")
            self._check_tool("createdb")
            self._check_tool("pg_restore")

            host, port, user, password = self._restore_params()
            env = os.environ.copy()
            env["PGPASSWORD"] = password

            drop_cmd = ["dropdb", "--if-exists", "--force", "-h", host, "-p", str(port), "-U", user, target_db]
            res = subprocess.run(drop_cmd, env=env, capture_output=True, text=True)
            if res.returncode != 0:
                subprocess.run(
                    ["dropdb", "--if-exists", "-h", host, "-p", str(port), "-U", user, target_db],
                    env=env, capture_output=True, text=True
                )

            res = subprocess.run(
                ["createdb", "-h", host, "-p", str(port), "-U", user, target_db],
                env=env, capture_output=True, text=True
            )
            if res.returncode != 0:
                raise RuntimeError(f"createdb: {res.stderr.strip()}")

            res = subprocess.run(
                ["pg_restore", "-h", host, "-p", str(port), "-U", user, "-d", target_db, file_path],
                env=env, capture_output=True, text=True
            )
            if res.returncode != 0:
                raise RuntimeError(f"pg_restore: {res.stderr.strip()}")

            counts, orphans, missing = self._check_restored_db(host, port, user, password, target_db)
            ok = (len(missing) == 0 and orphans == 0)
            summary = ", ".join(f"{k}={v}" for k, v in counts.items())
            msg = f"БД {target_db}: {summary}; нарушений FK: {orphans}"
            if missing:
                msg += f"; отсутствуют таблицы: {', '.join(missing)}"

            self._log_finish(log, 'success' if ok else 'error', message=msg)
            self._notify(ok, ("Восстановление OK. " if ok else "Восстановление с ошибками. ") + msg)
            return {"status": "success" if ok else "error", "message": msg,
                    "counts": counts, "orphans": orphans, "missing": missing}
        except Exception as e:
            msg = f"Ошибка восстановления: {e}"
            self._log_finish(log, 'error', message=msg)
            self._notify(False, msg)
            return {"status": "error", "message": msg}

    def _check_restored_db(self, host, port, user, password, target_db):
        conn = psycopg2.connect(dbname=target_db, user=user, password=password,
                                host=host, port=port)
        try:
            cur = conn.cursor()
            cur.execute("SELECT tablename FROM pg_tables WHERE schemaname='public'")
            existing = {r[0] for r in cur.fetchall()}
            missing = [t for t in RESTORE_TABLES if t not in existing]

            counts = {}
            for t in RESTORE_TABLES:
                if t in existing:
                    cur.execute(f'SELECT count(*) FROM "{t}"')
                    counts[t] = cur.fetchone()[0]

            orphans = 0
            for _, sql in ORPHAN_CHECKS:
                try:
                    cur.execute(sql)
                    orphans += cur.fetchone()[0]
                except Exception:
                    pass

            cur.close()
            return counts, orphans, missing
        finally:
            conn.close()
