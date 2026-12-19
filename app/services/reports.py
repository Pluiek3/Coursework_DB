import os
import csv
import json
import datetime

from app.database.db import db


EXPORT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "exports"
)

REPORTS = {
    "errors_by_modules": {
        "title": "Ошибки по модулям",
        "fields": ["limit"],
    },
    "dictionaries_stats": {
        "title": "Статистика по словарям",
        "fields": ["min_cards"],
    },
    "activity_by_days": {
        "title": "Активность по дням",
        "fields": ["date_from", "date_to", "min_sessions"],
    },
    "srs_buckets": {
        "title": "Распределение SRS по интервалам",
        "fields": ["min_cards"],
    },
    "problem_words": {
        "title": "Топ проблемных слов",
        "fields": ["limit"],
    },
}


class ReportsService:
    def __init__(self, backend):
        self.backend = backend
        self._last_report_key = None
        self._last_params = {}
        self._last_columns = []
        self._last_rows = []

    def _is_allowed(self):
        return self.backend._current_user_role in ('admin', 'teacher')

    def _owner_id(self):
        if self.backend._current_user_role == 'admin':
            return 0
        return self.backend._current_user_id

    def list_reports(self):
        return [
            {"key": k, "title": v["title"], "fields": v["fields"]}
            for k, v in REPORTS.items()
        ]

    def generate(self, report_key, params):
        if not self._is_allowed():
            self.backend.set_error("Доступ к отчётам запрещён для вашей роли")
            return

        if report_key not in REPORTS:
            self.backend.set_error("Неизвестный отчёт")
            return

        try:
            owner_id = self._owner_id()
            columns, rows = self._run_report(report_key, params or {}, owner_id)

            self._last_report_key = report_key
            self._last_params = params or {}
            self._last_columns = columns
            self._last_rows = rows

            self.backend._report_columns = columns
            self.backend._report_rows = rows
            self.backend._report_title = REPORTS[report_key]["title"]
            self.backend._report_message = f"Сформировано строк: {len(rows)}"
            self.backend.clear_error()
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка формирования отчёта: {e}")

    def refresh_mv(self):
        try:
            db.execute_sql("SELECT refresh_mv_errors_by_modules()")
            self.backend._report_message = "Агрегаты отчётов обновлены"
            self.backend.clear_error()
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка обновления агрегатов: {e}")

    def _run_report(self, key, p, owner_id):
        if key == "errors_by_modules":
            limit = int(p.get("limit") or 10)

            sql_mv = """
                SELECT dictionary,
                       author,
                       module,
                       attempts,
                       total_errors,
                       avg_errors
                FROM mv_errors_by_modules
                WHERE (%s = 0 OR author_id = %s)
                ORDER BY total_errors DESC
                LIMIT %s
            """
            try:
                return self._query(sql_mv, (owner_id, owner_id, limit))
            except Exception as e:
                print(f"MV недоступна ({e}), fallback на исходный запрос")

            sql = """
                SELECT d.name AS dictionary,
                       u.name AS author,
                       m.name AS module,
                       COUNT(*) AS attempts,
                       SUM(r.errors_count) AS total_errors,
                       ROUND(AVG(r.errors_count)::numeric, 2) AS avg_errors
                FROM result r
                JOIN task t ON t.id = r.task_id
                JOIN module m ON m.id = t.module_id
                JOIN dictionary d ON d.id = m.dictionary_id
                JOIN app_user u ON u.id = d.author_id
                WHERE (%s = 0 OR d.author_id = %s)
                GROUP BY d.id, d.name, u.name, m.id, m.name
                HAVING SUM(r.errors_count) > 0
                ORDER BY total_errors DESC
                LIMIT %s
            """
            return self._query(sql, (owner_id, owner_id, limit))

        if key == "dictionaries_stats":
            min_cards = int(p.get("min_cards") or 1)
            sql = """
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
                WHERE (%s = 0 OR d.author_id = %s)
                  AND COALESCE(card_agg.cards, 0) >= %s
                ORDER BY cards DESC
            """
            return self._query(sql, (owner_id, owner_id, min_cards))

        if key == "activity_by_days":
            date_from = p.get("date_from") or (
                datetime.date.today() - datetime.timedelta(days=30)
            ).isoformat()
            date_to = p.get("date_to") or (
                datetime.date.today() + datetime.timedelta(days=1)
            ).isoformat()
            min_sessions = int(p.get("min_sessions") or 1)
            uid = self.backend._current_user_id
            sql = """
                SELECT ss.started_at::date AS day,
                       COUNT(*) AS sessions,
                       SUM(ss.cards_studied) AS cards,
                       SUM(ss.correct_count) AS correct,
                       SUM(ss.errors_count) AS errors
                FROM study_session ss
                WHERE ss.user_id = %s
                  AND ss.started_at >= %s::date
                  AND ss.started_at < %s::date
                GROUP BY ss.started_at::date
                HAVING COUNT(*) >= %s
                ORDER BY day DESC
            """
            return self._query(sql, (uid, date_from, date_to, min_sessions))

        if key == "srs_buckets":
            min_cards = int(p.get("min_cards") or 1)
            sql = """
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
                    WHERE (%s = 0 OR d.author_id = %s)
                ) t
                GROUP BY interval_bucket
                HAVING COUNT(*) >= %s
                ORDER BY cards DESC
            """
            return self._query(sql, (owner_id, owner_id, min_cards))

        if key == "problem_words":
            limit = int(p.get("limit") or 10)
            sql = """
                SELECT c.term,
                       c.translation,
                       cp.repetitions,
                       cp.ease_factor,
                       cp.interval_days,
                       cp.next_review_date
                FROM card_progress cp
                JOIN card c ON c.id = cp.card_id
                JOIN dictionary d ON d.id = c.dictionary_id
                WHERE (%s = 0 OR d.author_id = %s)
                ORDER BY cp.ease_factor ASC, cp.repetitions ASC
                LIMIT %s
            """
            return self._query(sql, (owner_id, owner_id, limit))

        raise ValueError("Неизвестный отчёт")

    def _query(self, sql, params):
        cursor = db.execute_sql(sql, params)
        columns = [d[0] for d in cursor.description]
        raw = cursor.fetchall()
        cursor.close()
        rows = [[str(v) if v is not None else "" for v in row] for row in raw]
        return columns, rows

    def export(self, fmt):
        if not self._is_allowed():
            self.backend.set_error("Доступ к экспорту отчётов запрещён")
            return

        if not self._last_report_key:
            self.backend.set_error("Сначала сформируйте отчёт")
            return

        fmt = (fmt or "").lower()
        if fmt not in ("csv", "json", "xlsx", "pdf"):
            self.backend.set_error("Неизвестный формат экспорта")
            return

        try:
            os.makedirs(EXPORT_DIR, exist_ok=True)
            ts = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
            base = f"report_{self._last_report_key}_{ts}"
            meta = {
                "report": self._last_report_key,
                "title": REPORTS[self._last_report_key]["title"],
                "params": self._last_params,
                "generated_at": datetime.datetime.now().isoformat(timespec="seconds"),
                "user": self.backend._current_user_name,
                "rows": len(self._last_rows),
            }

            if fmt == "csv":
                path = os.path.join(EXPORT_DIR, base + ".csv")
                self._export_csv(path, meta)
            elif fmt == "json":
                path = os.path.join(EXPORT_DIR, base + ".json")
                self._export_json(path, meta)
            elif fmt == "xlsx":
                path = os.path.join(EXPORT_DIR, base + ".xlsx")
                self._export_xlsx(path, meta)
            else:
                path = os.path.join(EXPORT_DIR, base + ".pdf")
                self._export_pdf(path, meta)

            self.backend._report_message = f"Экспортировано: {path}"
            self.backend.clear_error()
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка экспорта: {e}")

    def _export_csv(self, path, meta):
        with open(path, "w", encoding="utf-8-sig", newline="") as f:
            w = csv.writer(f, delimiter=";")
            w.writerow(["Отчёт", meta["title"]])
            for k, v in meta["params"].items():
                w.writerow([f"Параметр {k}", v])
            w.writerow(["Сформировал", meta["user"]])
            w.writerow(["Дата", meta["generated_at"]])
            w.writerow([])
            w.writerow(self._last_columns)
            for row in self._last_rows:
                w.writerow(row)

    def _export_json(self, path, meta):
        data = {
            "meta": meta,
            "columns": self._last_columns,
            "rows": [dict(zip(self._last_columns, row)) for row in self._last_rows],
        }
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)

    def _export_xlsx(self, path, meta):
        from openpyxl import Workbook
        wb = Workbook()
        ws = wb.active
        ws.title = "Report"
        ws.append(["Отчёт", meta["title"]])
        for k, v in meta["params"].items():
            ws.append([f"Параметр {k}", str(v)])
        ws.append(["Сформировал", meta["user"]])
        ws.append(["Дата", meta["generated_at"]])
        ws.append([])
        ws.append(self._last_columns)
        for row in self._last_rows:
            ws.append(row)
        wb.save(path)

    def _export_pdf(self, path, meta):
        from reportlab.lib.pagesizes import A4
        from reportlab.lib import colors
        from reportlab.lib.styles import getSampleStyleSheet
        from reportlab.pdfbase import pdfmetrics
        from reportlab.pdfbase.ttfonts import TTFont
        from reportlab.platypus import SimpleDocTemplate, Paragraph, Table, TableStyle, Spacer

        font_name = "Helvetica"
        candidates = [
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        ]
        for cand in candidates:
            if os.path.exists(cand):
                try:
                    pdfmetrics.registerFont(TTFont("CyrFont", cand))
                    font_name = "CyrFont"
                    break
                except Exception:
                    pass

        styles = getSampleStyleSheet()
        title_style = styles["Title"]
        title_style.fontName = font_name
        normal = styles["Normal"]
        normal.fontName = font_name

        doc = SimpleDocTemplate(path, pagesize=A4)
        story = []
        story.append(Paragraph(meta["title"], title_style))
        story.append(Spacer(1, 8))
        story.append(Paragraph(f"Пользователь: {meta['user']}", normal))
        story.append(Paragraph(f"Дата: {meta['generated_at']}", normal))
        params_str = ", ".join(f"{k}={v}" for k, v in meta["params"].items())
        story.append(Paragraph(f"Параметры: {params_str or '-'}", normal))
        story.append(Spacer(1, 12))

        table_data = [self._last_columns] + self._last_rows
        t = Table(table_data, repeatRows=1)
        t.setStyle(TableStyle([
            ("FONTNAME", (0, 0), (-1, -1), font_name),
            ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#3EB489")),
            ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
            ("GRID", (0, 0), (-1, -1), 0.5, colors.grey),
            ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
            ("FONTSIZE", (0, 0), (-1, -1), 8),
        ]))
        story.append(t)

        doc.build(story)