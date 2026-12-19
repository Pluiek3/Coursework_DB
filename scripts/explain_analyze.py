#!/usr/bin/env python3
import os
import sys
import re
import argparse

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.database.db import db

REPORTS_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "reports"
)

QUERIES = {
    "errors_by_modules": """
        SELECT d.name AS dictionary, u.name AS author, m.name AS module,
               COUNT(*) AS attempts, SUM(r.errors_count) AS total_errors,
               ROUND(AVG(r.errors_count)::numeric, 2) AS avg_errors
        FROM result r
        JOIN task t ON t.id = r.task_id
        JOIN module m ON m.id = t.module_id
        JOIN dictionary d ON d.id = m.dictionary_id
        JOIN app_user u ON u.id = d.author_id
        WHERE (0 = 0 OR d.author_id = 0)
        GROUP BY d.id, d.name, u.name, m.id, m.name
        HAVING SUM(r.errors_count) > 0
        ORDER BY total_errors DESC
        LIMIT 10
    """,

    "errors_by_modules_mv": """
        SELECT dictionary, author, module, attempts, total_errors, avg_errors
        FROM mv_errors_by_modules
        WHERE (0 = 0 OR author_id = 0)
        ORDER BY total_errors DESC
        LIMIT 10
    """,

    "dictionaries_stats": """
        WITH mod_agg AS (
            SELECT dictionary_id, COUNT(*) AS modules
            FROM module
            GROUP BY dictionary_id
        ),
        card_agg AS (
            SELECT dictionary_id, COUNT(*) AS cards
            FROM card
            GROUP BY dictionary_id
        ),
        dp_agg AS (
            SELECT dictionary_id,
                   SUM(learned_count) AS learned_total,
                   ROUND(AVG(learned_count)::numeric, 1) AS learned_avg,
                   ROUND(AVG(completion_percent)::numeric, 2) AS avg_percent
            FROM dictionary_progress
            GROUP BY dictionary_id
        )
        SELECT d.name AS dictionary,
               u.name AS author,
               COALESCE(mod_agg.modules, 0) AS modules,
               COALESCE(card_agg.cards, 0) AS cards,
               COALESCE(dp_agg.learned_total, 0) AS learned_total,
               COALESCE(dp_agg.learned_avg, 0) AS learned_avg,
               COALESCE(dp_agg.avg_percent, 0) AS avg_percent
        FROM dictionary d
        JOIN app_user u ON u.id = d.author_id
        LEFT JOIN mod_agg ON mod_agg.dictionary_id = d.id
        LEFT JOIN card_agg ON card_agg.dictionary_id = d.id
        LEFT JOIN dp_agg ON dp_agg.dictionary_id = d.id
        WHERE (0 = 0 OR d.author_id = 0)
          AND COALESCE(card_agg.cards, 0) >= 1
        ORDER BY cards DESC
    """,

    "activity_by_days": """
        SELECT ss.started_at::date AS day,
               COUNT(*) AS sessions,
               SUM(ss.cards_studied) AS cards,
               SUM(ss.correct_count) AS correct,
               SUM(ss.errors_count) AS errors
        FROM study_session ss
        WHERE ss.user_id = 1
          AND ss.started_at >= (CURRENT_DATE - INTERVAL '30 days')::date
          AND ss.started_at < (CURRENT_DATE + INTERVAL '1 day')::date
        GROUP BY ss.started_at::date
        HAVING COUNT(*) >= 1
        ORDER BY day DESC
    """,

    "srs_buckets": """
        SELECT interval_bucket,
               COUNT(*) AS cards,
               ROUND(AVG(ease_factor)::numeric, 2) AS avg_ease
        FROM (
            SELECT CASE
                       WHEN cp.interval_days = 0 THEN '0'
                       WHEN cp.interval_days <= 6 THEN '1-6'
                       WHEN cp.interval_days <= 30 THEN '7-30'
                       ELSE '30+'
                   END AS interval_bucket,
                   cp.ease_factor
            FROM card_progress cp
            JOIN card c ON c.id = cp.card_id
            JOIN dictionary d ON d.id = c.dictionary_id
            WHERE (0 = 0 OR d.author_id = 0)
        ) t
        GROUP BY interval_bucket
        HAVING COUNT(*) >= 1
        ORDER BY cards DESC
    """,

    "problem_words": """
        SELECT c.term, c.translation, cp.repetitions, cp.ease_factor,
               cp.interval_days, cp.next_review_date
        FROM card_progress cp
        JOIN card c ON c.id = cp.card_id
        JOIN dictionary d ON d.id = c.dictionary_id
        WHERE (0 = 0 OR d.author_id = 0)
        ORDER BY cp.ease_factor ASC, cp.repetitions ASC
        LIMIT 10
    """,

    "module_cards_with_tags": """
        SELECT c.id, c.term, c.translation,
               COALESCE(string_agg(t.name, ', '), '') AS tags
        FROM card c
        JOIN module_card mc ON mc.card_id = c.id
        LEFT JOIN card_tag ct ON ct.card_id = c.id
        LEFT JOIN tag t ON t.id = ct.tag_id
        WHERE mc.module_id = 1
        GROUP BY c.id
        ORDER BY LOWER(c.term)
        LIMIT 20
    """,
}


def explain(query):
    cursor = db.execute_sql(f"EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT) {query}")
    rows = cursor.fetchall()
    cursor.close()
    return "\n".join(r[0] for r in rows)


def summarize(plan_text):
    m_exec = re.search(r"Execution Time:\s*([\d\.]+)\s*ms", plan_text)
    exec_ms = float(m_exec.group(1)) if m_exec else None

    m_plan = re.search(r"Planning Time:\s*([\d\.]+)\s*ms", plan_text)
    plan_ms = float(m_plan.group(1)) if m_plan else None

    seq_scans = len(re.findall(r"Seq Scan", plan_text))
    idx_scans = len(re.findall(r"Index Scan", plan_text)) + len(re.findall(r"Bitmap", plan_text))
    return {
        "execution_ms": exec_ms,
        "planning_ms": plan_ms,
        "seq_scans": seq_scans,
        "index_scans": idx_scans,
    }


def main():
    parser = argparse.ArgumentParser(description="EXPLAIN ANALYZE по отчётам")
    parser.add_argument("--label", required=True, help="Метка (before/after/after_mv и т.п.)")
    parser.add_argument("--query", help="Выполнить только один запрос по ключу")
    args = parser.parse_args()

    db.connect(reuse_if_open=True)
    os.makedirs(REPORTS_DIR, exist_ok=True)

    items = QUERIES.items()
    if args.query:
        if args.query not in QUERIES:
            print(f"Неизвестный запрос: {args.query}")
            sys.exit(2)
        items = [(args.query, QUERIES[args.query])]

    summary_lines = []
    for name, sql in items:
        try:
            plan = explain(sql)
            info = summarize(plan)
            summary_lines.append((name, info))
            out_path = os.path.join(REPORTS_DIR, f"explain_{args.label}_{name}.txt")
            with open(out_path, "w", encoding="utf-8") as f:
                f.write(plan)
            print(f"[{args.label}] {name}: {info['execution_ms']} ms "
                  f"(seq={info['seq_scans']}, idx={info['index_scans']})")
        except Exception as e:
            print(f"[{args.label}] {name}: ошибка {e}")

    summary_path = os.path.join(REPORTS_DIR, f"explain_{args.label}_summary.txt")
    with open(summary_path, "w", encoding="utf-8") as f:
        f.write(f"Label: {args.label}\n")
        f.write(f"{'query':32s} {'exec_ms':>10s} {'plan_ms':>10s} {'seq':>5s} {'idx':>5s}\n")
        for name, info in summary_lines:
            f.write(f"{name:32s} {info['execution_ms']!s:>10s} {info['planning_ms']!s:>10s} "
                    f"{info['seq_scans']:>5d} {info['index_scans']:>5d}\n")

    print(f"Сводка сохранена: {summary_path}")

    if not db.is_closed():
        db.close()


if __name__ == "__main__":
    main()