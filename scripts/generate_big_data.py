#!/usr/bin/env python3
import os
import sys
import io
import time
import random

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.database.db import db
from app.database.models import Task, AppUser, Result

TARGET_ROWS = int(os.getenv("BIGDATA_RESULTS", "1000000"))


def generate_results(n):
    tasks = [t.id for t in Task.select(Task.id)]
    users = [u.id for u in AppUser.select(AppUser.id)]
    if not tasks or not users:
        raise RuntimeError("Нет данных в task/app_user. Сначала выполните scripts/seed.py")

    print(f"Генерация {n:,} строк в result...")
    t0 = time.perf_counter()

    buf = io.StringIO()
    for _ in range(n):
        buf.write(f"{random.choice(tasks)}\t{random.choice(users)}\t{random.randint(0, 10)}\n")
    buf.seek(0)

    raw_conn = db.connection()
    with raw_conn.cursor() as cur:
        cur.copy_expert(
            "COPY result (task_id, user_id, errors_count) FROM STDIN WITH (FORMAT text)",
            buf
        )
    raw_conn.commit()

    dt = time.perf_counter() - t0
    print(f"Готово за {dt:.2f} сек ({n / dt:,.0f} строк/сек)")
    return dt


def main():
    db.connect(reuse_if_open=True)
    try:
        with db.atomic():
            db.execute_sql("TRUNCATE TABLE result RESTART IDENTITY")
            dt = generate_results(TARGET_ROWS)
            db.execute_sql("ANALYZE result")

        total = Result.select().count()
        print(f"Всего строк в result: {total:,}")
        print(f"Время вставки: {dt:.2f} сек")
    finally:
        if not db.is_closed():
            db.close()


if __name__ == "__main__":
    main()
