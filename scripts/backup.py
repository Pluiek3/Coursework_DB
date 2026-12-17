#!/usr/bin/env python3
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.database.db import db
from app.services.backup import BackupService


def main():
    db.connect(reuse_if_open=True)
    try:
        svc = BackupService()
        ok = svc.run_backup(user_id=None)
        sys.exit(0 if ok else 1)
    finally:
        try:
            if not db.is_closed():
                db.close()
        except Exception:
            pass


if __name__ == "__main__":
    main()
