import os
import csv
import json
import datetime

from app.database.db import db
from app.database.models import (
    Card, ModuleCard, Tag, CardTag, Module, ImportLog
)


class ImportService:
    MAX_FILE_SIZE = 5 * 1024 * 1024
    MAX_ROWS = 5000
    MAX_LEN = 255

    def __init__(self, backend):
        self.backend = backend

    # ---------- Права ----------

    def _can_edit(self):
        if self.backend._current_user_role == 'admin':
            return True
        if self.backend._current_user_role == 'teacher':
            return self.backend._current_dict_author_id == self.backend._current_user_id
        return False

    def _to_local_path(self, value):
        if not value:
            return ""
        if value.startswith("file://"):
            try:
                from PySide6.QtCore import QUrl
                return QUrl(value).toLocalFile()
            except Exception:
                return value.replace("file://", "")
        return value

    # ---------- Парсинг ----------

    def _parse_csv(self, path):
        with open(path, "r", encoding="utf-8-sig", newline="") as f:
            sample = f.read(4096)
            f.seek(0)
            delim = ","
            try:
                dialect = csv.Sniffer().sniff(sample, delimiters=",;|\t")
                delim = dialect.delimiter
            except csv.Error:
                pass

            reader = csv.DictReader(f, delimiter=delim)
            if not reader.fieldnames:
                raise ValueError("CSV-файл пуст или не содержит заголовков")

            field_map = {name.strip().lower(): name for name in reader.fieldnames}
            if "term" not in field_map or "translation" not in field_map:
                raise ValueError(
                    "CSV должен содержать столбцы term и translation в первой строке (заголовок)"
                )

            term_key = field_map["term"]
            trans_key = field_map["translation"]
            tag_key = field_map.get("tag")

            rows = []
            for r in reader:
                rows.append({
                    "term": (r.get(term_key) or "").strip(),
                    "translation": (r.get(trans_key) or "").strip(),
                    "tag": (r.get(tag_key) or "").strip() if tag_key else "",
                })
            return rows

    def _parse_json(self, path):
        with open(path, "r", encoding="utf-8-sig") as f:
            data = json.load(f)
        if isinstance(data, dict) and "cards" in data:
            data = data["cards"]
        if not isinstance(data, list):
            raise ValueError(
                "JSON должен быть массивом объектов или объектом с полем 'cards'"
            )
        rows = []
        for i, item in enumerate(data, start=1):
            if not isinstance(item, dict):
                raise ValueError(f"Элемент #{i} не является объектом")
            rows.append({
                "term": str(item.get("term", "")).strip(),
                "translation": str(item.get("translation", "")).strip(),
                "tag": str(item.get("tag", "")).strip() if item.get("tag") is not None else "",
            })
        return rows

    def parse_file(self, path, fmt):
        fmt = (fmt or "auto").lower()
        if fmt == "csv":
            return self._parse_csv(path)
        if fmt == "json":
            return self._parse_json(path)
        ext = os.path.splitext(path)[1].lower()
        if ext == ".json":
            return self._parse_json(path)
        return self._parse_csv(path)

    # ---------- Валидация ----------

    def validate(self, rows, module_id):
        rejected = []
        valid = []
        seen_in_file = set()

        existing = set()
        try:
            for c in (Card.select(Card.term)
                       .join(ModuleCard)
                       .where(ModuleCard.module == module_id)):
                existing.add(c.term.strip().lower())
        except Exception:
            pass

        for idx, row in enumerate(rows, start=1):
            term = row.get("term", "").strip()
            trans = row.get("translation", "").strip()
            tag = row.get("tag", "").strip()

            reasons = []
            if not term:
                reasons.append("пустой term")
            elif len(term) > self.MAX_LEN:
                reasons.append(f"term длиннее {self.MAX_LEN} символов")
            if not trans:
                reasons.append("пустой translation")
            elif len(trans) > self.MAX_LEN:
                reasons.append(f"translation длиннее {self.MAX_LEN} символов")
            if tag and len(tag) > 100:
                reasons.append("tag длиннее 100 символов")

            key = term.lower()
            if key and key in seen_in_file:
                reasons.append("дубликат term в файле")
            if key and key in existing:
                reasons.append("карточка с таким term уже есть в модуле")

            if reasons:
                rejected.append({
                    "row": idx,
                    "term": term,
                    "translation": trans,
                    "tag": tag,
                    "reasons": "; ".join(reasons),
                })
            else:
                seen_in_file.add(key)
                valid.append({"term": term, "translation": trans, "tag": tag})

        return valid, rejected

    # ---------- Импорт ----------

    def import_file(self, url_or_path, fmt, module_id, strict=False, dry_run=False):
        self.backend._last_import_status = ""
        self.backend._last_import_message = ""
        self.backend._last_import_rejected = []

        if not self._can_edit():
            self._finish_error("Недостаточно прав для импорта в этот словарь")
            return

        path = self._to_local_path(url_or_path)
        if not path or not os.path.isfile(path):
            self._finish_error(f"Файл не найден: {path}")
            return

        try:
            size = os.path.getsize(path)
        except OSError as e:
            self._finish_error(f"Ошибка доступа к файлу: {e}")
            return

        if size > self.MAX_FILE_SIZE:
            self._finish_error(
                f"Файл слишком большой ({size} байт, максимум {self.MAX_FILE_SIZE})"
            )
            return

        module = Module.get_or_none(Module.id == module_id)
        if not module:
            self._finish_error("Модуль не найден")
            return

        file_name = os.path.basename(path)
        fmt_ext = os.path.splitext(path)[1].lstrip(".").lower() or "csv"
        fmt_db = fmt_ext if fmt_ext in ("csv", "json") else (
            fmt if fmt in ("csv", "json") else "csv"
        )

        log = ImportLog.create(
            user=self.backend._current_user_id,
            module=module_id,
            dictionary=module.dictionary.id,
            file_name=file_name,
            format=fmt_db,
            status='running',
            started_at=datetime.datetime.now(),
        )

        try:
            rows = self.parse_file(path, fmt)
            if not rows:
                raise ValueError("Файл не содержит строк с данными")
            if len(rows) > self.MAX_ROWS:
                raise ValueError(f"Слишком много строк ({len(rows)}), максимум {self.MAX_ROWS}")

            valid, rejected = self.validate(rows, module_id)

            imported = 0
            status = 'success'
            message = ""

            if strict and rejected:
                status = 'error'
                message = f"Строгий режим: отклонено {len(rejected)}, импорт отменён"
            elif not valid:
                status = 'error'
                message = "Нет корректных строк для импорта"
            elif dry_run:
                status = 'dry_run'
                message = (
                    f"Проверка: будет импортировано {len(valid)}, "
                    f"отклонено {len(rejected)}"
                )
            else:
                try:
                    with db.atomic():
                        for row in valid:
                            card = Card.create(
                                dictionary=module.dictionary.id,
                                term=row["term"],
                                translation=row["translation"],
                            )
                            ModuleCard.create(module=module_id, card=card.id)
                            if row["tag"]:
                                tag, _ = Tag.get_or_create(name=row["tag"])
                                CardTag.get_or_create(card=card.id, tag=tag.id)
                            imported += 1
                    status = 'partial' if rejected else 'success'
                    message = f"Импортировано {imported}; отклонено {len(rejected)}"
                except Exception as e:
                    imported = 0
                    status = 'error'
                    message = f"Ошибка БД, транзакция откатана: {e}"

            log.finished_at = datetime.datetime.now()
            log.total_rows = len(rows)
            log.imported_count = imported
            log.rejected_count = len(rejected)
            log.status = status
            log.message = message
            log.rejected_json = json.dumps(rejected, ensure_ascii=False)
            log.save()

            self.backend._last_import_status = status
            self.backend._last_import_message = message
            self.backend._last_import_rejected = rejected
            self.backend.clear_error()
            self.backend.dataChanged.emit()

            if status in ('success', 'partial'):
                self.backend.dict_service.load_module_cards()
                self.backend.dict_service.load_dictionary_cards()
        except Exception as e:
            log.finished_at = datetime.datetime.now()
            log.status = 'error'
            log.message = str(e)
            log.save()
            self._finish_error(f"Ошибка импорта: {e}")

    def _finish_error(self, msg):
        self.backend._last_import_status = "error"
        self.backend._last_import_message = msg
        self.backend._last_import_rejected = []
        self.backend.set_error(msg)
