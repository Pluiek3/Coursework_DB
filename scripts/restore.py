#!/usr/bin/env python3
import os
import sys
import glob
import argparse

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.database.db import db
from app.services.backup import BackupService, BACKUP_DIR


def main():
    parser = argparse.ArgumentParser(description="Восстановление БД из резервной копии")
    parser.add_argument("--file", help="Путь к .dump файлу (по умолчанию последний в backups/)")
    parser.add_argument("--target-db", help="Имя тестовой БД (по умолчанию BACKUP_RESTORE_DB или slovnicek_restore)")
    args = parser.parse_args()

    file_path = args.file
    if not file_path:
        files = sorted(glob.glob(os.path.join(BACKUP_DIR, "backup_*.dump")))
        if not files:
            print("Резервные копии не найдены в", BACKUP_DIR)
            sys.exit(2)
        file_path = files[-1]

    db.connect(reuse_if_open=True)
    try:
        svc = BackupService()
        res = svc.restore_backup(file_path, target_db=args.target_db)
        print(res["message"])
        sys.exit(0 if res["status"] == "success" else 1)
    finally:
        try:
            if not db.is_closed():
                db.close()
        except Exception:
            pass


if __name__ == "__main__":
    main()
