from PySide6.QtCore import QObject, Signal, Property, Slot
from app.database.db import db

from app.services.auth import AuthService
from app.services.dictionary import DictionaryService
from app.services.srs import SrsService

class Backend(QObject):
    dataChanged = Signal()
    authChanged = Signal()

    def __init__(self):
        super().__init__()
        
        # Инициализация состояний
        self._dictionaries = []
        self._dictionary_modules = []
        self._module_cards = []
        self._dictionary_cards = []
        self._srs_cards = []
        
        self._current_dict_name = ""
        self._current_dict_id = -1
        self._current_module_name = ""
        self._current_module_id = -1
        
        self._current_user_id = -1
        self._current_user_name = ""
        self._is_logged_in = False
        self._auth_error = ""
        
        # Инициализация сервисов
        self.auth_service = AuthService(self)
        self.dict_service = DictionaryService(self)
        self.srs_service = SrsService(self)
        
        try:
            db.connect(reuse_if_open=True)
        except Exception as e:
            print(f"Ошибка при загрузке БД: {e}")

    def __del__(self):
        try:
            if not db.is_closed(): db.close()
        except: pass

    
    @Property(bool, notify=authChanged)
    def isLoggedIn(self): return self._is_logged_in

    @Property(str, notify=authChanged)
    def currentUserName(self): return self._current_user_name

    @Property(list, notify=dataChanged)
    def dictionaries(self): return self._dictionaries

    @Property(int, notify=dataChanged)
    def currentDictionaryId(self): return self._current_dict_id

    @Property(str, notify=dataChanged)
    def currentDictionaryName(self): return self._current_dict_name

    @Property(list, notify=dataChanged)
    def dictionaryModules(self): return self._dictionary_modules

    @Property(str, notify=dataChanged)
    def currentModuleName(self): return self._current_module_name

    @Property(list, notify=dataChanged)
    def moduleCards(self): return self._module_cards

    @Property(list, notify=dataChanged)
    def dictionaryCards(self): return self._dictionary_cards

    @Property(list, notify=dataChanged)
    def srsCards(self): return self._srs_cards

    @Property(int, notify=dataChanged)
    def dueCardsCount(self): return self.srs_service.get_due_cards_count()

    @Property(str, notify=authChanged)
    def authError(self): return self._auth_error


    @Slot(str, str)
    def login(self, u, p): self.auth_service.login(u, p)

    @Slot(str, str)
    def register(self, u, p): self.auth_service.register(u, p)

    @Slot()
    def logout(self): self.auth_service.logout()

    @Slot(int)
    def selectDictionary(self, dict_id): self.dict_service.select_dictionary(dict_id)

    @Slot(int, str)
    def selectModule(self, m_id, m_name): self.dict_service.select_module(m_id, m_name)

    @Slot(str, str, str)
    def createCard(self, t, tr, tag): self.dict_service.create_card(t, tr, tag)

    @Slot(int, str, str, str)
    def updateCard(self, c_id, t, tr, tag): self.dict_service.update_card(c_id, t, tr, tag)

    @Slot(int)
    def deleteCard(self, c_id): self.dict_service.delete_card(c_id)

    @Slot()
    def prepareDictionaryExercise(self): self.dict_service.prepare_dictionary_exercise()

    @Slot()
    def load_cards_for_review(self): self.srs_service.load_cards_for_review()

    @Slot(int, bool)
    def processReview(self, c_id, is_corr): self.srs_service.process_review(c_id, is_corr)
    
    @Slot()
    def load_srs_stats(self): self.dataChanged.emit()