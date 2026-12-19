import json
from app.database.db import db
from app.database.models import AuditLog


class AuditService:
    def __init__(self, backend):
        self.backend = backend

    def _rows(self, sql, params=()):
        cursor = db.execute_sql(sql, params)
        columns = [d[0] for d in cursor.description]
        raw = cursor.fetchall()
        cursor.close()
        return columns, raw

    def get_card_history(self, card_id, limit=100):
        cursor = db.execute_sql(
            """
            SELECT id, table_name, record_id, operation, old_data, new_data,
                   changed_by, changed_at, app_user_id, app_user_name
            FROM audit_log
            WHERE table_name = 'card' AND record_id = %s
            ORDER BY id DESC
            LIMIT %s
            """,
            (card_id, limit)
        )
        rows = []
        for r in cursor.fetchall():
            old_data = r[4]
            new_data = r[5]
            rows.append({
                "id": r[0],
                "table_name": r[1],
                "record_id": r[2],
                "operation": r[3],
                "old_term": (old_data or {}).get("term", "") if isinstance(old_data, dict) else "",
                "old_translation": (old_data or {}).get("translation", "") if isinstance(old_data, dict) else "",
                "new_term": (new_data or {}).get("term", "") if isinstance(new_data, dict) else "",
                "new_translation": (new_data or {}).get("translation", "") if isinstance(new_data, dict) else "",
                "changed_by": r[6],
                "changed_at": r[7].strftime("%Y-%m-%d %H:%M:%S") if r[7] else "",
                "app_user_id": r[8],
                "app_user_name": r[9] or ""
            })
        cursor.close()
        return rows

    def restore_record(self, audit_id):
        if self.backend._current_user_role not in ('admin', 'teacher'):
            return False, "Недостаточно прав для восстановления"

        try:
            cursor = db.execute_sql(
                "SELECT restore_audit_record(%s)",
                (audit_id,)
            )
            res = cursor.fetchone()
            cursor.close()
            data = res[0] if res else None
            if isinstance(data, str):
                try:
                    data = json.loads(data)
                except Exception:
                    pass
            if not isinstance(data, dict):
                return False, "Пустой ответ от функции восстановления"

            ok = bool(data.get("ok"))
            msg = data.get("message") or data.get("action") or ""
            if not ok:
                self.backend.set_error(msg)
                return False, msg

            self.backend.clear_error()
            self.backend.dict_service.load_module_cards()
            self.backend.dict_service.load_dictionary_cards()
            return True, msg
        except Exception as e:
            self.backend.set_error(f"Ошибка восстановления: {e}")
            return False, str(e)
