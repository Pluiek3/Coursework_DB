from PySide6.QtCore import Slot
from app.database.db import db
from app.database.models import (
    Dictionary, Module, Card, ModuleCard, Tag, CardTag, Language
)


class DictionaryService:
    def __init__(self, backend):
        self.backend = backend

    # ---------- Проверки прав ----------

    def _can_manage_dictionaries(self):
        return self.backend._current_user_role in ('admin', 'teacher')

    def _can_edit_current_dictionary(self):
        if self.backend._current_user_role == 'admin':
            return True
        if self.backend._current_user_role == 'teacher':
            return self.backend._current_dict_author_id == self.backend._current_user_id
        return False

    # ---------- Языки ----------

    def load_languages(self):
        try:
            self.backend._languages = [
                {"id": l.id, "name": l.name} for l in Language.select()
            ]
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (load_languages): {e}")

    # ---------- Словари ----------

    def load_dictionaries(self):
        try:
            self.backend._dictionaries = []
            query = Dictionary.select().where(
                Dictionary.author == self.backend._current_user_id
            )
            for d in query:
                modules_query = Module.select().where(Module.dictionary == d.id)
                modules_list = [{"id": m.id, "name": m.name} for m in modules_query]
                self.backend._dictionaries.append({
                    "id": d.id,
                    "name": d.name,
                    "language": f"{d.source_language.name} - {d.target_language.name}",
                    "modules": modules_list
                })
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (load_dictionaries): {e}")

    def create_dictionary(self, name, source_language_name, target_language_name):
        try:
            if not self._can_manage_dictionaries():
                print("Отказано: недостаточно прав для создания словаря")
                return

            name = name.strip()
            src_name = source_language_name.strip()
            tgt_name = target_language_name.strip()

            if not name or not src_name or not tgt_name:
                print("Ошибка create_dictionary: пустые поля")
                return

            if self.backend._current_user_id == -1:
                print("Ошибка create_dictionary: пользователь не авторизован")
                return

            with db.atomic():
                src, _ = Language.get_or_create(name=src_name)
                tgt, _ = Language.get_or_create(name=tgt_name)
                Dictionary.create(
                    name=name,
                    author=self.backend._current_user_id,
                    source_language=src.id,
                    target_language=tgt.id
                )

            self.load_dictionaries()
        except Exception as e:
            print(f"Ошибка create_dictionary: {e}")

    def delete_dictionary(self, dict_id):
        try:
            d = Dictionary.get_or_none(Dictionary.id == dict_id)
            if not d:
                return

            if (self.backend._current_user_role != 'admin' and
                    d.author.id != self.backend._current_user_id):
                print("Отказано: можно удалять только свои словари")
                return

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

            self.load_dictionaries()
        except Exception as e:
            print(f"Ошибка delete_dictionary: {e}")

    def select_dictionary(self, dict_id):
        try:
            self.backend._current_dict_id = dict_id
            d = Dictionary.get_by_id(dict_id)
            self.backend._current_dict_name = d.name
            self.backend._current_dict_author_id = d.author.id

            modules_query = Module.select().where(Module.dictionary == dict_id)
            self.backend._dictionary_modules = [
                {"id": m.id, "name": m.name} for m in modules_query
            ]

            cards_query = Card.select().where(Card.dictionary == dict_id)
            self.backend._dictionary_cards = []
            for c in cards_query:
                tags_query = Tag.select().join(CardTag).where(CardTag.card == c.id)
                tags_str = ", ".join([t.name for t in tags_query])
                self.backend._dictionary_cards.append({
                    "id": c.id,
                    "term": c.term,
                    "translation": c.translation,
                    "tags": tags_str
                })

            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (select_dictionary): {e}")

    # ---------- Модули ----------

    def create_module(self, dictionary_id, name):
        try:
            if not self._can_edit_current_dictionary():
                print("Отказано: недостаточно прав для создания модуля")
                return

            name = name.strip()
            if not name:
                return
            if not Dictionary.get_or_none(Dictionary.id == dictionary_id):
                return

            Module.create(dictionary=dictionary_id, name=name)
            self.load_dictionaries()
            self.select_dictionary(dictionary_id)
        except Exception as e:
            print(f"Ошибка create_module: {e}")

    def delete_module(self, module_id):
        try:
            module = Module.get_or_none(Module.id == module_id)
            if not module:
                return

            if not self._can_edit_current_dictionary():
                print("Отказано: недостаточно прав для удаления модуля")
                return

            dict_id = module.dictionary.id
            Module.delete_by_id(module_id)

            if self.backend._current_module_id == module_id:
                self.backend._current_module_id = -1
                self.backend._current_module_name = ""
                self.backend._module_cards = []

            self.load_dictionaries()
            if self.backend._current_dict_id == dict_id:
                self.select_dictionary(dict_id)
        except Exception as e:
            print(f"Ошибка delete_module: {e}")

    def select_module(self, module_id, module_name):
        self.backend._current_module_id = module_id
        self.backend._current_module_name = module_name
        try:
            module = Module.get_by_id(module_id)
            self.backend._current_dict_id = module.dictionary.id
            self.backend._current_dict_name = module.dictionary.name
            self.backend._current_dict_author_id = module.dictionary.author.id
        except Exception as e:
            print(f"Ошибка при получении словаря модуля: {e}")

        self.load_module_cards()

    def load_module_cards(self):
        try:
            query = (Card.select(Card)
                     .join(ModuleCard)
                     .where(ModuleCard.module == self.backend._current_module_id))
            cards_list = []
            for c in query:
                tags_query = Tag.select().join(CardTag).where(CardTag.card == c.id)
                tags_str = ", ".join([t.name for t in tags_query])
                cards_list.append({
                    "id": c.id,
                    "term": c.term,
                    "translation": c.translation,
                    "tags": tags_str
                })

            self.backend._module_cards = cards_list
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (load_module_cards): {e}")

    # ---------- Карточки ----------

    def create_card(self, term, translation, tag_name):
        try:
            if not self._can_edit_current_dictionary():
                print("Отказано: недостаточно прав для создания карточки")
                return

            with db.atomic():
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

            self.load_module_cards()
            self.select_dictionary(self.backend._current_dict_id)
        except Exception as e:
            print(f"Ошибка (create_card): {e}")

    def update_card(self, card_id, term, translation, tag_name):
        try:
            if not self._can_edit_current_dictionary():
                print("Отказано: недостаточно прав для изменения карточки")
                return

            with db.atomic():
                Card.update(term=term, translation=translation)\
                    .where(Card.id == card_id).execute()
                CardTag.delete().where(CardTag.card == card_id).execute()
                if tag_name.strip():
                    tag, _ = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=card_id, tag=tag.id)

            self.load_module_cards()
            self.select_dictionary(self.backend._current_dict_id)
        except Exception as e:
            print(f"Ошибка (update_card): {e}")

    def delete_card(self, card_id):
        try:
            if not self._can_edit_current_dictionary():
                print("Отказано: недостаточно прав для удаления карточки")
                return

            Card.delete_by_id(card_id)
            self.load_module_cards()
            self.select_dictionary(self.backend._current_dict_id)
        except Exception as e:
            print(f"Ошибка (delete_card): {e}")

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
            print(f"Ошибка (prepare_dictionary_exercise): {e}")