from PySide6.QtCore import QObject, Signal, Property, Slot
from app.database.db import db
from datetime import date, timedelta
from app.database.models import Dictionary, Language, Module, Card, ModuleCard, Tag, CardTag, CardProgress

class Backend(QObject):
    dataChanged = Signal()

    def __init__(self):
        super().__init__()
        
        self._dictionaries = []
        self._dictionary_modules = []
        self._module_cards = []
        self._dictionary_cards = []
        self._srs_cards = []
        
        self._current_dict_name = ""
        self._current_dict_id = -1
        self._current_module_name = ""
        self._current_module_id = -1
        
        try:
            db.connect(reuse_if_open=True)
            self.load_dictionaries()
        except Exception as e:
            print(f"КРИТИЧЕСКАЯ ОШИБКА ПРИ ЗАПУСКЕ БД: {e}")
        
    def __del__(self):
        try:
            if not db.is_closed():
                db.close()
        except:
            pass

    def load_dictionaries(self):
        try:
            self._dictionaries = []
            query = Dictionary.select()
            
            for d in query:
                modules_query = Module.select().where(Module.dictionary == d.id)
                modules_list = [{"id": m.id, "name": m.name} for m in modules_query]
                
                self._dictionaries.append({
                    "id": d.id,
                    "name": d.name,
                    "language": f"{d.source_language.name} - {d.target_language.name}",
                    "modules": modules_list
                })
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка БД (load_dictionaries): {e}")

    @Property(list, notify=dataChanged)
    def dictionaries(self): 
        return self._dictionaries

    @Property(int, notify=dataChanged)
    def currentDictionaryId(self):
        return self._current_dict_id

    @Property(str, notify=dataChanged)
    def currentDictionaryName(self): 
        return self._current_dict_name

    @Property(list, notify=dataChanged)
    def dictionaryModules(self): 
        return self._dictionary_modules

    @Property(str, notify=dataChanged)
    def currentModuleName(self): 
        return self._current_module_name

    @Property(list, notify=dataChanged)
    def moduleCards(self): 
        return self._module_cards

    @Property(list, notify=dataChanged)
    def dictionaryCards(self):
        return self._dictionary_cards

    @Slot(int)
    def selectDictionary(self, dict_id):
        try:
            self._current_dict_id = dict_id
            d = Dictionary.get_by_id(dict_id)
            self._current_dict_name = d.name
            
            modules_query = Module.select().where(Module.dictionary == dict_id)
            self._dictionary_modules = [{"id": m.id, "name": m.name} for m in modules_query]
            
            cards_query = Card.select().where(Card.dictionary == dict_id)
            self._dictionary_cards = []
            for c in cards_query:
                tags_query = Tag.select().join(CardTag).where(CardTag.card == c.id)
                tags_str = ", ".join([t.name for t in tags_query])
                self._dictionary_cards.append({
                    "id": c.id, 
                    "term": c.term, 
                    "translation": c.translation,
                    "tags": tags_str
                }) 
            
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка selectDictionary: {e}")

    @Slot(int, str)
    def selectModule(self, module_id, module_name):
        self._current_module_id = module_id
        self._current_module_name = module_name
        
        try:
            module = Module.get_by_id(module_id)
            self._current_dict_id = module.dictionary.id
            self._current_dict_name = module.dictionary.name
        except Exception as e:
            print(f"Ошибка при получении словаря модуля: {e}")
            
        self.load_module_cards()

    def load_module_cards(self):
        try:
            query = (Card
                     .select(Card)
                     .join(ModuleCard)
                     .where(ModuleCard.module == self._current_module_id))
            
            cards_list = []
            for c in query:
                tags_query = (Tag
                              .select()
                              .join(CardTag)
                              .where(CardTag.card == c.id))
                tags_str = ", ".join([t.name for t in tags_query])
                
                cards_list.append({
                    "id": c.id, 
                    "term": c.term, 
                    "translation": c.translation, 
                    "tags": tags_str
                })
            
            self._module_cards = cards_list
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка load_module_cards: {e}")

    @Slot(str, str, str)
    def createCard(self, term, translation, tag_name):
        try:
            with db.atomic():
                new_card = Card.create(
                    dictionary=self._current_dict_id,
                    term=term,
                    translation=translation
                )
                ModuleCard.create(module=self._current_module_id, card=new_card.id)
                
                if tag_name.strip():
                    tag, created = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=new_card.id, tag=tag.id)
            
            self.load_module_cards()
        except Exception as e:
            print(f"Ошибка createCard: {e}")

    @Slot(int, str, str, str)
    def updateCard(self, card_id, term, translation, tag_name):
        try:
            with db.atomic():
                Card.update(term=term, translation=translation).where(Card.id == card_id).execute()
                CardTag.delete().where(CardTag.card == card_id).execute()
                
                if tag_name.strip():
                    tag, created = Tag.get_or_create(name=tag_name.strip())
                    CardTag.create(card=card_id, tag=tag.id)
            
            self.load_module_cards()
            self.selectDictionary(self._current_dict_id)
        except Exception as e:
            print(f"Ошибка updateCard: {e}")

    @Slot(int)
    def deleteCard(self, card_id):
        try:
            Card.delete_by_id(card_id)
            self.load_module_cards()
            self.selectDictionary(self._current_dict_id)
        except Exception as e:
            print(f"Ошибка deleteCard: {e}")

    @Slot()
    def prepareDictionaryExercise(self):
        try:
            dict_id = self._current_dict_id
            cards_query = Card.select().where(Card.dictionary == dict_id)
            self._module_cards = [
                {"id": c.id, "term": c.term, "translation": c.translation, "tags": ""} 
                for c in cards_query
            ]
            self._current_module_name = "Словарь: " + self._current_dict_name
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка prepareDictionaryExercise: {e}")

    @Property(list, notify=dataChanged)
    def srsCards(self):
        return self._srs_cards

    @Property(int, notify=dataChanged)
    def dueCardsCount(self):
        user_id = 1
        try:
            return (CardProgress
                    .select()
                    .where(
                        (CardProgress.user == user_id) & 
                        (CardProgress.next_review_date <= date.today())
                    ).count())
        except Exception as e:
            print(f"Ошибка dueCardsCount (возможно, нет таблицы card_progress): {e}")
            return 0

    @Slot()
    def load_srs_stats(self):
        self.dataChanged.emit()

    @Slot()
    def load_cards_for_review(self):
        user_id = 1
        try:
            query = (Card
                     .select()
                     .join(CardProgress)
                     .where(
                         (CardProgress.user == user_id) & 
                         (CardProgress.next_review_date <= date.today())
                     ))
            
            self._srs_cards = [
                {"id": c.id, "term": c.term, "translation": c.translation} 
                for c in query
            ]
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка load_cards_for_review: {e}")

    @Slot(int, bool)
    def processReview(self, card_id, is_correct):
        user_id = 1 
        try:
            progress, created = CardProgress.get_or_create(
                user=user_id, 
                card=card_id
            )
            
            if is_correct:
                progress.repetitions += 1
                if progress.repetitions == 1:
                    progress.interval_days = 1
                elif progress.repetitions == 2:
                    progress.interval_days = 6
                else:
                    progress.ease_factor += 0.1 
                    progress.interval_days = int(progress.interval_days * progress.ease_factor)
            else:
                progress.repetitions = 0
                progress.interval_days = 1
                progress.ease_factor = max(1.3, progress.ease_factor - 0.2)
            
            progress.next_review_date = date.today() + timedelta(days=progress.interval_days)
            progress.save()
            
        except Exception as e:
            print(f"Ошибка processReview: {e}")