from PySide6.QtCore import Slot
from app.database.db import db
from app.database.models import Dictionary, Module, Card, ModuleCard, Tag, CardTag

class DictionaryService:
    def __init__(self, backend):
        self.backend = backend

    def load_dictionaries(self):
        try:
            self.backend._dictionaries = []
            # Фильтруем по пользователю
            query = Dictionary.select().where(Dictionary.author == self.backend._current_user_id)
            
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

    def select_dictionary(self, dict_id):
        try:
            self.backend._current_dict_id = dict_id
            d = Dictionary.get_by_id(dict_id)
            self.backend._current_dict_name = d.name
            
            modules_query = Module.select().where(Module.dictionary == dict_id)
            self.backend._dictionary_modules = [{"id": m.id, "name": m.name} for m in modules_query]
            
            cards_query = Card.select().where(Card.dictionary == dict_id)
            self.backend._dictionary_cards = []
            for c in cards_query:
                tags_query = Tag.select().join(CardTag).where(CardTag.card == c.id)
                tags_str = ", ".join([t.name for t in tags_query])
                self.backend._dictionary_cards.append({
                    "id": c.id, "term": c.term, "translation": c.translation, "tags": tags_str
                })
            
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (select_dictionary): {e}")

    def select_module(self, module_id, module_name):
        self.backend._current_module_id = module_id
        self.backend._current_module_name = module_name
        try:
            module = Module.get_by_id(module_id)
            self.backend._current_dict_id = module.dictionary.id
            self.backend._current_dict_name = module.dictionary.name
        except Exception as e:
            print(f"Ошибка при получении словаря модуля: {e}")
            
        self.load_module_cards()

    def load_module_cards(self):
        try:
            query = (Card.select(Card).join(ModuleCard).where(ModuleCard.module == self.backend._current_module_id))
            cards_list = []
            for c in query:
                tags_query = Tag.select().join(CardTag).where(CardTag.card == c.id)
                tags_str = ", ".join([t.name for t in tags_query])
                cards_list.append({"id": c.id, "term": c.term, "translation": c.translation, "tags": tags_str})
            
            self.backend._module_cards = cards_list
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (load_module_cards): {e}")

    def create_card(self, term, translation, tag_name):
        try:
            with db.atomic():
                new_card = Card.create(dictionary=self.backend._current_dict_id, term=term, translation=translation)
                ModuleCard.create(module=self.backend._current_module_id, card=new_card.id)
                if tag_name.strip():
                    tag, _ = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=new_card.id, tag=tag.id)
            
            self.load_module_cards()
            self.select_dictionary(self.backend._current_dict_id)
        except Exception as e:
            print(f"Ошибка (create_card): {e}")

    def update_card(self, card_id, term, translation, tag_name):
        try:
            with db.atomic():
                Card.update(term=term, translation=translation).where(Card.id == card_id).execute()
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
            Card.delete_by_id(card_id)
            self.load_module_cards()
            self.select_dictionary(self.backend._current_dict_id)
        except Exception as e:
            print(f"Ошибка (delete_card): {e}")

    def prepare_dictionary_exercise(self):
        try:
            cards_query = Card.select().where(Card.dictionary == self.backend._current_dict_id)
            self.backend._module_cards = [
                {"id": c.id, "term": c.term, "translation": c.translation, "tags": ""} for c in cards_query
            ]
            self.backend._current_module_name = "Словарь: " + self.backend._current_dict_name
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (prepare_dictionary_exercise): {e}")
