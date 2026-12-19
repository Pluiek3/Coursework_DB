from PySide6.QtCore import Slot
from peewee import fn
from app.database.db import db
from app.database.models import (
    Dictionary, Module, Card, ModuleCard, Tag, CardTag, Language
)


class DictionaryService:
    def __init__(self, backend):
        self.backend = backend

        # Параметры карточек модуля
        self._mc_search = ""
        self._mc_sort = "term"
        self._mc_order = "asc"
        self._mc_page = 1
        self._mc_per_page = 20

        # Параметры карточек словаря
        self._dc_search = ""
        self._dc_sort = "term"
        self._dc_order = "asc"
        self._dc_page = 1
        self._dc_per_page = 20

        # Параметры модулей словаря
        self._dm_search = ""
        self._dm_sort = "name"
        self._dm_order = "asc"
        self._dm_page = 1
        self._dm_per_page = 12

    # ---------- Проверки прав ----------

    def _can_manage_dictionaries(self):
        return self.backend._current_user_role in ('admin', 'teacher')

    def _can_edit_current_dictionary(self):
        if self.backend._current_user_role == 'admin':
            return True
        if self.backend._current_user_role == 'teacher':
            return self.backend._current_dict_author_id == self.backend._current_user_id
        return False

    # ---------- Контекст аудита ----------

    def _set_audit_ctx(self):
        try:
            db.execute_sql(
                "SELECT set_config('app.audit_user_id', %s, true), "
                "set_config('app.audit_user_name', %s, true)",
                (str(self.backend._current_user_id),
                 self.backend._current_user_name or "")
            )
        except Exception as e:
            print(f"Ошибка установки контекста аудита: {e}")

    # ---------- Языки ----------

    def load_languages(self):
        try:
            self.backend._languages = [
                {"id": l.id, "name": l.name} for l in Language.select()
            ]
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка загрузки языков: {e}")

    # ---------- Словари ----------

    def load_dictionaries(self):
        try:
            dictionaries = list(Dictionary.select())
            if not dictionaries:
                self.backend._dictionaries = []
                self.backend.dataChanged.emit()
                return

            lang_ids = set()
            for d in dictionaries:
                lang_ids.add(d.source_language_id)
                lang_ids.add(d.target_language_id)
            languages = {
                l.id: l.name for l in Language.select().where(Language.id.in_(lang_ids))
            }

            modules_by_dict = {}
            for m in Module.select().where(
                Module.dictionary.in_([d.id for d in dictionaries])
            ):
                modules_by_dict.setdefault(m.dictionary_id, []).append(
                    {"id": m.id, "name": m.name}
                )

            self.backend._dictionaries = [
                {
                    "id": d.id,
                    "name": d.name,
                    "language": f"{languages.get(d.source_language_id, '')} - "
                                f"{languages.get(d.target_language_id, '')}",
                    "modules": modules_by_dict.get(d.id, []),
                }
                for d in dictionaries
            ]
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка загрузки словарей: {e}")

    def create_dictionary(self, name, source_language_name, target_language_name):
        try:
            if not self._can_manage_dictionaries():
                self.backend.set_error("Недостаточно прав для создания словаря")
                return

            name = name.strip()
            src_name = source_language_name.strip()
            tgt_name = target_language_name.strip()

            if not name or not src_name or not tgt_name:
                self.backend.set_error("Заполните все поля")
                return

            if self.backend._current_user_id == -1:
                self.backend.set_error("Пользователь не авторизован")
                return

            with db.atomic():
                self._set_audit_ctx()
                src, _ = Language.get_or_create(name=src_name)
                tgt, _ = Language.get_or_create(name=tgt_name)
                Dictionary.create(
                    name=name,
                    author=self.backend._current_user_id,
                    source_language=src.id,
                    target_language=tgt.id
                )

            self.backend.clear_error()
            self.load_dictionaries()
        except Exception as e:
            self.backend.set_error(f"Ошибка создания словаря: {e}")

    def delete_dictionary(self, dict_id):
        try:
            d = Dictionary.get_or_none(Dictionary.id == dict_id)
            if not d:
                return
            if (self.backend._current_user_role != 'admin' and
                    d.author.id != self.backend._current_user_id):
                self.backend.set_error("Можно удалять только свои словари")
                return

            with db.atomic():
                self._set_audit_ctx()
                Dictionary.delete_by_id(dict_id)

            if self.backend._current_dict_id == dict_id:
                self.backend._current_dict_id = -1
                self.backend._current_dict_name = ""
                self.backend._current_dict_author_id = -1
                self.backend._dictionary_modules = []
                self.backend._dictionary_cards = []
                self.backend._current_module_id = -1
                self.backend._current_module_name = ""
                self.backend._module_cards = []

            self.backend.clear_error()
            self.load_dictionaries()
        except Exception as e:
            self.backend.set_error(f"Ошибка удаления словаря: {e}")

    def select_dictionary(self, dict_id):
        try:
            self.backend._current_dict_id = dict_id
            d = Dictionary.get_by_id(dict_id)
            self.backend._current_dict_name = d.name
            self.backend._current_dict_author_id = d.author.id

            self._dc_search = ""
            self._dc_sort = "term"
            self._dc_order = "asc"
            self._dc_page = 1
            self._dm_search = ""
            self._dm_sort = "name"
            self._dm_order = "asc"
            self._dm_page = 1

            self.load_dictionary_modules()
            self.load_dictionary_cards()
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка выбора словаря: {e}")

    # ---------- Модули словаря (поиск/сортировка/пагинация) ----------

    def load_dictionary_modules(self):
        try:
            q = Module.select().where(Module.dictionary == self.backend._current_dict_id)

            if self._dm_search.strip():
                s = f"%{self._dm_search.strip().lower()}%"
                q = q.where(fn.LOWER(Module.name).like(s))

            if self._dm_sort == "name":
                col = fn.LOWER(Module.name)
            else:
                col = Module.id
            q = q.order_by(col.desc() if self._dm_order == "desc" else col.asc())

            total = q.count()
            total_pages = max(1, (total + self._dm_per_page - 1) // self._dm_per_page)
            if self._dm_page > total_pages:
                self._dm_page = total_pages

            q = q.paginate(self._dm_page, self._dm_per_page)

            self.backend._dictionary_modules = [
                {"id": m.id, "name": m.name} for m in q
            ]
            self.backend._dm_total_count = total
            self.backend._dm_total_pages = total_pages
            self.backend._dm_page = self._dm_page
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка загрузки модулей: {e}")

    def set_dictionary_modules_params(self, search, sort, order, page):
        self._dm_search = search or ""
        self._dm_sort = sort or "name"
        self._dm_order = order or "asc"
        self._dm_page = max(1, int(page) if page else 1)
        self.load_dictionary_modules()

    def create_module(self, dictionary_id, name):
        try:
            if not self._can_edit_current_dictionary():
                self.backend.set_error("Недостаточно прав для создания модуля")
                return

            name = name.strip()
            if not name:
                self.backend.set_error("Введите название модуля")
                return
            if not Dictionary.get_or_none(Dictionary.id == dictionary_id):
                self.backend.set_error("Словарь не найден")
                return

            with db.atomic():
                self._set_audit_ctx()
                Module.create(dictionary=dictionary_id, name=name)

            self.backend.clear_error()
            self.load_dictionaries()
            self._dm_page = 1
            self.load_dictionary_modules()
        except Exception as e:
            self.backend.set_error(f"Ошибка создания модуля: {e}")

    def delete_module(self, module_id):
        try:
            module = Module.get_or_none(Module.id == module_id)
            if not module:
                return
            if not self._can_edit_current_dictionary():
                self.backend.set_error("Недостаточно прав для удаления модуля")
                return

            dict_id = module.dictionary.id
            with db.atomic():
                self._set_audit_ctx()
                Module.delete_by_id(module_id)

            if self.backend._current_module_id == module_id:
                self.backend._current_module_id = -1
                self.backend._current_module_name = ""
                self.backend._module_cards = []

            self.backend.clear_error()
            self.load_dictionaries()
            if self.backend._current_dict_id == dict_id:
                self.load_dictionary_modules()
        except Exception as e:
            self.backend.set_error(f"Ошибка удаления модуля: {e}")

    # ---------- Карточки словаря (поиск/сортировка/пагинация) ----------

    def load_dictionary_cards(self):
        try:
            q = Card.select().where(Card.dictionary == self.backend._current_dict_id)

            if self._dc_search.strip():
                s = f"%{self._dc_search.strip().lower()}%"
                q = q.where(
                    (fn.LOWER(Card.term).like(s)) | (fn.LOWER(Card.translation).like(s))
                )

            if self._dc_sort == "term":
                col = fn.LOWER(Card.term)
            elif self._dc_sort == "translation":
                col = fn.LOWER(Card.translation)
            else:
                col = Card.id
            q = q.order_by(col.desc() if self._dc_order == "desc" else col.asc())

            total = q.count()
            total_pages = max(1, (total + self._dc_per_page - 1) // self._dc_per_page)
            if self._dc_page > total_pages:
                self._dc_page = total_pages

            page_cards = list(q.paginate(self._dc_page, self._dc_per_page))
            card_ids = [c.id for c in page_cards]

            tags_by_card = {}
            if card_ids:
                for name, card_id in (Tag
                                      .select(Tag.name, CardTag.card)
                                      .join(CardTag)
                                      .where(CardTag.card.in_(card_ids))
                                      .tuples()):
                    tags_by_card.setdefault(card_id, []).append(name)

            self.backend._dictionary_cards = [
                {
                    "id": c.id,
                    "term": c.term,
                    "translation": c.translation,
                    "tags": ", ".join(tags_by_card.get(c.id, [])),
                }
                for c in page_cards
            ]
            self.backend._dc_total_count = total
            self.backend._dc_total_pages = total_pages
            self.backend._dc_page = self._dc_page
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка загрузки карточек словаря: {e}")

    def set_dictionary_cards_params(self, search, sort, order, page):
        self._dc_search = search or ""
        self._dc_sort = sort or "term"
        self._dc_order = order or "asc"
        self._dc_page = max(1, int(page) if page else 1)
        self.load_dictionary_cards()

    # ---------- Модуль и карточки модуля ----------

    def select_module(self, module_id, module_name):
        self.backend._current_module_id = module_id
        self.backend._current_module_name = module_name
        try:
            module = Module.get_by_id(module_id)
            self.backend._current_dict_id = module.dictionary.id
            self.backend._current_dict_name = module.dictionary.name
            self.backend._current_dict_author_id = module.dictionary.author.id
        except Exception as e:
            self.backend.set_error(f"Ошибка выбора модуля: {e}")

        self._mc_search = ""
        self._mc_sort = "term"
        self._mc_order = "asc"
        self._mc_page = 1
        self.load_module_cards()

    def load_module_cards(self):
        try:
            q = (Card.select(Card)
                 .join(ModuleCard)
                 .where(ModuleCard.module == self.backend._current_module_id))

            if self._mc_search.strip():
                s = f"%{self._mc_search.strip().lower()}%"
                q = q.where(
                    (fn.LOWER(Card.term).like(s)) | (fn.LOWER(Card.translation).like(s))
                )

            if self._mc_sort == "term":
                col = fn.LOWER(Card.term)
            elif self._mc_sort == "translation":
                col = fn.LOWER(Card.translation)
            else:
                col = Card.id
            q = q.order_by(col.desc() if self._mc_order == "desc" else col.asc())

            total = q.count()
            total_pages = max(1, (total + self._mc_per_page - 1) // self._mc_per_page)
            if self._mc_page > total_pages:
                self._mc_page = total_pages

            page_cards = list(q.paginate(self._mc_page, self._mc_per_page))
            card_ids = [c.id for c in page_cards]

            tags_by_card = {}
            if card_ids:
                for name, card_id in (Tag
                                      .select(Tag.name, CardTag.card)
                                      .join(CardTag)
                                      .where(CardTag.card.in_(card_ids))
                                      .tuples()):
                    tags_by_card.setdefault(card_id, []).append(name)

            self.backend._module_cards = [
                {
                    "id": c.id,
                    "term": c.term,
                    "translation": c.translation,
                    "tags": ", ".join(tags_by_card.get(c.id, [])),
                }
                for c in page_cards
            ]
            self.backend._mc_total_count = total
            self.backend._mc_total_pages = total_pages
            self.backend._mc_page = self._mc_page
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка загрузки карточек модуля: {e}")

    def set_module_cards_params(self, search, sort, order, page):
        self._mc_search = search or ""
        self._mc_sort = sort or "term"
        self._mc_order = order or "asc"
        self._mc_page = max(1, int(page) if page else 1)
        self.load_module_cards()

    # ---------- CRUD карточек ----------

    def create_card(self, term, translation, tag_name):
        try:
            if not self._can_edit_current_dictionary():
                self.backend.set_error("Недостаточно прав для создания карточки")
                return

            term = term.strip()
            translation = translation.strip()
            if not term or not translation:
                self.backend.set_error("Термин и перевод не могут быть пустыми")
                return

            with db.atomic():
                self._set_audit_ctx()
                new_card = Card.create(
                    dictionary=self.backend._current_dict_id,
                    term=term,
                    translation=translation
                )
                ModuleCard.create(
                    module=self.backend._current_module_id,
                    card=new_card.id
                )
                if tag_name.strip():
                    tag, _ = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=new_card.id, tag=tag.id)

            self.backend.clear_error()
            self.load_module_cards()
            self.load_dictionary_cards()
        except Exception as e:
            self.backend.set_error(f"Ошибка создания карточки: {e}")

    def update_card(self, card_id, term, translation, tag_name):
        try:
            if not self._can_edit_current_dictionary():
                self.backend.set_error("Недостаточно прав для изменения карточки")
                return

            term = term.strip()
            translation = translation.strip()
            if not term or not translation:
                self.backend.set_error("Термин и перевод не могут быть пустыми")
                return

            with db.atomic():
                self._set_audit_ctx()
                Card.update(term=term, translation=translation) \
                    .where(Card.id == card_id).execute()
                CardTag.delete().where(CardTag.card == card_id).execute()
                if tag_name.strip():
                    tag, _ = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=card_id, tag=tag.id)

            self.backend.clear_error()
            self.load_module_cards()
            self.load_dictionary_cards()
        except Exception as e:
            self.backend.set_error(f"Ошибка изменения карточки: {e}")

    def delete_card(self, card_id):
        try:
            if not self._can_edit_current_dictionary():
                self.backend.set_error("Недостаточно прав для удаления карточки")
                return

            with db.atomic():
                self._set_audit_ctx()
                Card.delete_by_id(card_id)

            self.backend.clear_error()
            self.load_module_cards()
            self.load_dictionary_cards()
        except Exception as e:
            self.backend.set_error(f"Ошибка удаления карточки: {e}")

    # ---------- Упражнения по словарю ----------

    def prepare_dictionary_exercise(self):
        try:
            cards_query = Card.select().where(
                Card.dictionary == self.backend._current_dict_id
            )
            self.backend._module_cards = [
                {"id": c.id, "term": c.term, "translation": c.translation, "tags": ""}
                for c in cards_query
            ]
            self.backend._current_module_name = "Словарь: " + self.backend._current_dict_name
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend.set_error(f"Ошибка подготовки упражнения: {e}")