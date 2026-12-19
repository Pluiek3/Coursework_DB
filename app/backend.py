import json
from peewee import JOIN
from app.services.backup import BackupService
from app.database.models import BackupLog, AppUser
from app.services.audit import AuditService

from PySide6.QtCore import QObject, Signal, Property, Slot
from app.database.db import db

from app.services.auth import AuthService
from app.services.dictionary import DictionaryService
from app.services.srs import SrsService
from app.services.study import StudyService
from app.services.reports import ReportsService, REPORTS
from app.services.import_service import ImportService


class Backend(QObject):
    dataChanged = Signal()
    authChanged = Signal()

    def __init__(self):
        super().__init__()

        self._dictionaries = []
        self._languages = []
        self._dictionary_modules = []
        self._module_cards = []
        self._dictionary_cards = []
        self._srs_cards = []
        self._dictionary_progress = []
        self._study_sessions = []
        self._admin_users = []
        self._report_columns = []
        self._report_rows = []
        self._report_title = ""
        self._report_message = ""
        self._last_import_status = ""
        self._last_import_message = ""
        self._last_import_rejected = []
        self._audit_history = []
        self._audit_message = ""
        self._audit_card_id = -1

        # Пагинация/счётчики
        self._mc_page = 1
        self._mc_total_pages = 1
        self._mc_total_count = 0
        self._dc_page = 1
        self._dc_total_pages = 1
        self._dc_total_count = 0
        self._dm_page = 1
        self._dm_total_pages = 1
        self._dm_total_count = 0

        self._current_dict_name = ""
        self._current_dict_id = -1
        self._current_dict_author_id = -1
        self._current_module_name = ""
        self._current_module_id = -1

        self._current_user_id = -1
        self._current_user_name = ""
        self._current_user_role = ""
        self._is_logged_in = False
        self._auth_error = ""
        self._profile_message = ""
        self._last_error = ""

        self._backup_logs = []
        self._backup_message = ""

        self.auth_service = AuthService(self)
        self.dict_service = DictionaryService(self)
        self.srs_service = SrsService(self)
        self.study_service = StudyService(self)
        self.reports_service = ReportsService(self)
        self.backup_service = BackupService(self)
        self.import_service = ImportService(self)
        self.audit_service = AuditService(self)

        try:
            db.connect(reuse_if_open=True)
            self.dict_service.load_languages()
        except Exception as e:
            print(f"КРИТИЧЕСКАЯ ОШИБКА ПРИ ЗАПУСКЕ БД: {e}")

    def __del__(self):
        try:
            if not db.is_closed():
                db.close()
        except:
            pass

    # ---------- Ошибки ----------

    def set_error(self, msg):
        self._last_error = msg
        print(msg)
        self.dataChanged.emit()

    def clear_error(self):
        if self._last_error:
            self._last_error = ""
            self.dataChanged.emit()

    @Property(str, notify=dataChanged)
    def lastError(self): return self._last_error

    @Slot()
    def clearError(self): self.clear_error()

    # ---------- Авторизация ----------

    @Property(bool, notify=authChanged)
    def isLoggedIn(self): return self._is_logged_in

    @Property(str, notify=authChanged)
    def currentUserName(self): return self._current_user_name

    @Property(int, notify=authChanged)
    def currentUserId(self): return self._current_user_id

    @Property(str, notify=authChanged)
    def currentUserRole(self): return self._current_user_role

    @Property(bool, notify=authChanged)
    def isAdmin(self): return self._current_user_role == 'admin'

    @Property(bool, notify=authChanged)
    def isTeacher(self): return self._current_user_role == 'teacher'

    @Property(bool, notify=authChanged)
    def canManageDictionaries(self):
        return self._current_user_role in ('admin', 'teacher')

    @Property(str, notify=authChanged)
    def authError(self): return self._auth_error

    @Property(str, notify=dataChanged)
    def profileMessage(self): return self._profile_message

    # ---------- Данные ----------

    @Property(list, notify=dataChanged)
    def languages(self): return self._languages

    @Property(list, notify=dataChanged)
    def dictionaries(self): return self._dictionaries

    @Property(int, notify=dataChanged)
    def currentDictionaryId(self): return self._current_dict_id

    @Property(str, notify=dataChanged)
    def currentDictionaryName(self): return self._current_dict_name

    @Property(bool, notify=dataChanged)
    def canEditCurrentDictionary(self):
        if self._current_user_role == 'admin':
            return True
        if self._current_user_role == 'teacher':
            return self._current_dict_author_id == self._current_user_id
        return False

    @Property(list, notify=dataChanged)
    def dictionaryModules(self): return self._dictionary_modules

    @Property(str, notify=dataChanged)
    def currentModuleName(self): return self._current_module_name

    @Property(int, notify=dataChanged)
    def currentModuleId(self): return self._current_module_id

    @Property(list, notify=dataChanged)
    def moduleCards(self): return self._module_cards

    @Property(list, notify=dataChanged)
    def dictionaryCards(self): return self._dictionary_cards

    @Property(list, notify=dataChanged)
    def srsCards(self): return self._srs_cards

    @Property(int, notify=dataChanged)
    def dueCardsCount(self): return self.srs_service.get_due_cards_count()

    @Property(list, notify=dataChanged)
    def dictionaryProgress(self): return self._dictionary_progress

    @Property(list, notify=dataChanged)
    def studySessions(self): return self._study_sessions

    @Property(list, notify=dataChanged)
    def adminUsers(self): return self._admin_users

    # ---------- Пагинация ----------

    @Property(int, notify=dataChanged)
    def mcPage(self): return self._mc_page

    @Property(int, notify=dataChanged)
    def mcTotalPages(self): return self._mc_total_pages

    @Property(int, notify=dataChanged)
    def mcTotalCount(self): return self._mc_total_count

    @Property(int, notify=dataChanged)
    def dcPage(self): return self._dc_page

    @Property(int, notify=dataChanged)
    def dcTotalPages(self): return self._dc_total_pages

    @Property(int, notify=dataChanged)
    def dcTotalCount(self): return self._dc_total_count

    @Property(int, notify=dataChanged)
    def dmPage(self): return self._dm_page

    @Property(int, notify=dataChanged)
    def dmTotalPages(self): return self._dm_total_pages

    @Property(int, notify=dataChanged)
    def dmTotalCount(self): return self._dm_total_count

    @Property(bool, notify=authChanged)
    def isReportsAllowed(self):
        return self._current_user_role in ('admin', 'teacher')

    @Property(list, notify=dataChanged)
    def reportColumns(self): return self._report_columns

    @Property(list, notify=dataChanged)
    def reportRows(self): return self._report_rows

    @Property(str, notify=dataChanged)
    def reportTitle(self): return self._report_title

    @Property(str, notify=dataChanged)
    def reportMessage(self): return self._report_message

    @Property(bool, notify=authChanged)
    def isBackupAllowed(self):
        return self._current_user_role == 'admin'

    @Property(list, notify=dataChanged)
    def backupLogs(self): return self._backup_logs

    @Property(str, notify=dataChanged)
    def backupMessage(self): return self._backup_message

    @Property(str, notify=dataChanged)
    def lastImportStatus(self): return self._last_import_status

    @Property(str, notify=dataChanged)
    def lastImportMessage(self): return self._last_import_message

    @Property(list, notify=dataChanged)
    def lastImportRejected(self): return self._last_import_rejected

    @Property(list, notify=dataChanged)
    def auditHistory(self): return self._audit_history

    @Property(str, notify=dataChanged)
    def auditMessage(self): return self._audit_message

    # ---------- Слоты авторизации ----------

    @Slot(str, str)
    def login(self, u, p): self.auth_service.login(u, p)

    @Slot(str, str)
    def register(self, u, p): self.auth_service.register(u, p)

    @Slot()
    def logout(self): self.auth_service.logout()

    @Slot(str, str)
    def changePassword(self, old_pw, new_pw):
        self._profile_message = ""
        self.auth_service.change_password(old_pw, new_pw)

    @Slot()
    def loadAdminUsers(self):
        self._admin_users = self.auth_service.admin_get_users()
        self.dataChanged.emit()

    @Slot(int, bool)
    def adminSetBlocked(self, user_id, blocked):
        self.auth_service.admin_set_blocked(user_id, blocked)

    @Slot(int, str)
    def adminSetRole(self, user_id, role):
        self.auth_service.admin_set_role(user_id, role)

    # ---------- Слоты словарей и карточек ----------

    @Slot()
    def loadLanguages(self): self.dict_service.load_languages()

    @Slot(int)
    def selectDictionary(self, dict_id): self.dict_service.select_dictionary(dict_id)

    @Slot(str, str, str)
    def createDictionary(self, name, src_name, tgt_name):
        self.dict_service.create_dictionary(name, src_name, tgt_name)

    @Slot(int)
    def deleteDictionary(self, dict_id):
        self.dict_service.delete_dictionary(dict_id)

    @Slot(int, str)
    def createModule(self, dict_id, name):
        self.dict_service.create_module(dict_id, name)

    @Slot(int)
    def deleteModule(self, module_id):
        self.dict_service.delete_module(module_id)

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

    # ---------- Слоты поиска/сортировки/пагинации ----------

    @Slot(str, str, str, int)
    def setModuleCardsParams(self, search, sort, order, page):
        self.dict_service.set_module_cards_params(search, sort, order, page)

    @Slot(str, str, str, int)
    def setDictionaryCardsParams(self, search, sort, order, page):
        self.dict_service.set_dictionary_cards_params(search, sort, order, page)

    @Slot(str, str, str, int)
    def setDictionaryModulesParams(self, search, sort, order, page):
        self.dict_service.set_dictionary_modules_params(search, sort, order, page)

    # ---------- SRS и сессии ----------

    @Slot()
    def load_cards_for_review(self): self.srs_service.load_cards_for_review()

    @Slot(int, bool)
    def processReview(self, c_id, is_corr): self.srs_service.process_review(c_id, is_corr)

    @Slot()
    def load_srs_stats(self): self.dataChanged.emit()

    @Slot(str, result=int)
    def startStudySession(self, mode):
        return self.study_service.start_session(mode)

    @Slot(int, int, int, int, int)
    def finishStudySession(self, session_id, cards_studied, correct_count, errors_count, duration_sec):
        self.study_service.finish_session(
            session_id, cards_studied, correct_count, errors_count, duration_sec
        )

    @Slot()
    def loadProfileStats(self):
        self._dictionary_progress = self.study_service.get_dictionary_progress_list()
        self._study_sessions = self.study_service.get_recent_sessions()
        self.dataChanged.emit()

    @Slot(str, str)
    def generateReport(self, report_key, params_json):
        try:
            params = json.loads(params_json) if params_json else {}
        except Exception:
            params = {}
        self.reports_service.generate(report_key, params)

    @Slot(str)
    def exportReport(self, fmt):
        self.reports_service.export(fmt)

    @Slot(result=list)
    def listReports(self):
        return self.reports_service.list_reports()

    @Slot()
    def runBackup(self):
        if self._current_user_role != 'admin':
            self.set_error("Резервное копирование доступно только администратору")
            return
        self._backup_message = "Выполняется резервное копирование..."
        self.clear_error()
        self.dataChanged.emit()
        self.backup_service.run_backup(self._current_user_id)
        self.loadBackupLogs()

    @Slot()
    def verifyLastBackup(self):
        if self._current_user_role != 'admin':
            self.set_error("Проверка восстановления доступна только администратору")
            return
        self._backup_message = "Проверка восстановления последней копии..."
        self.clear_error()
        self.dataChanged.emit()
        self.backup_service.verify_last_backup(user_id=self._current_user_id)
        self.loadBackupLogs()

    @Slot()
    def loadBackupLogs(self):
        try:
            rows = (BackupLog
                    .select(BackupLog, AppUser)
                    .join(AppUser, JOIN.LEFT_OUTER, on=(BackupLog.user == AppUser.id))
                    .order_by(BackupLog.started_at.desc())
                    .limit(100))
            logs = []
            for b in rows:
                logs.append({
                    "id": b.id,
                    "operation": b.operation,
                    "started_at": b.started_at.strftime("%Y-%m-%d %H:%M:%S") if b.started_at else "",
                    "finished_at": b.finished_at.strftime("%Y-%m-%d %H:%M:%S") if b.finished_at else "",
                    "file_name": b.file_name or "",
                    "file_size": b.file_size or 0,
                    "status": b.status,
                    "message": b.message or "",
                    "user": b.user.name if b.user else "cron",
                    "remote_status": b.remote_status or "",
                })
            self._backup_logs = logs
            self.dataChanged.emit()
        except Exception as e:
            self.set_error(f"Ошибка загрузки журнала бэкапов: {e}")

    @Slot(str, str, int, bool)
    def previewImportFromFile(self, path, fmt, module_id, strict):
        self.import_service.import_file(path, fmt, module_id, strict=strict, dry_run=True)

    @Slot(str, str, int, bool)
    def importCardsFromFile(self, path, fmt, module_id, strict):
        self.import_service.import_file(path, fmt, module_id, strict=strict, dry_run=False)

    @Slot()
    def clearImportResult(self):
        self._last_import_status = ""
        self._last_import_message = ""
        self._last_import_rejected = []
        self.dataChanged.emit()

    @Slot(int)
    def loadCardHistory(self, card_id):
        try:
            self._audit_card_id = card_id
            self._audit_history = self.audit_service.get_card_history(card_id)
            self._audit_message = ""
            self.dataChanged.emit()
        except Exception as e:
            self.set_error(f"Ошибка загрузки истории: {e}")

    @Slot(int)
    def restoreAuditRecord(self, audit_id):
        ok, msg = self.audit_service.restore_record(audit_id)
        self._audit_message = msg
        if ok and self._audit_card_id > 0:
            self._audit_history = self.audit_service.get_card_history(self._audit_card_id)
        self.dataChanged.emit()

    @Slot()
    def refreshReportsMV(self):
        if self._current_user_role not in ('admin', 'teacher'):
            self.set_error("Доступ к обновлению отчётов запрещён")
            return
        self.reports_service.refresh_mv()