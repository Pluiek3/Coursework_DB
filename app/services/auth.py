import bcrypt
from app.database.models import AppUser


class AuthService:
    def __init__(self, backend):
        self.backend = backend

    @staticmethod
    def hash_password(password: str) -> str:
        return bcrypt.hashpw(password.encode('utf-8'), bcrypt.gensalt()).decode('utf-8')

    @staticmethod
    def verify_password(password: str, stored_hash: str) -> tuple[bool, bool]:
        """Возвращает (совпадает_ли, нужно_ли_перехешировать_из_sha256)."""
        if stored_hash.startswith('$2'):
            return bcrypt.checkpw(password.encode('utf-8'), stored_hash.encode('utf-8')), False

        # Обратная совместимость со старыми SHA-256 хэшами
        import hashlib
        if len(stored_hash) == 64 and all(c in '0123456789abcdef' for c in stored_hash.lower()):
            sha = hashlib.sha256(password.encode('utf-8')).hexdigest()
            return sha == stored_hash, True

        return False, False

    def _apply_user(self, user):
        self.backend._current_user_id = user.id
        self.backend._current_user_name = user.name
        self.backend._current_user_role = user.role
        self.backend._is_logged_in = True
        self.backend._auth_error = ""
        self.backend.authChanged.emit()
        self.backend.dict_service.load_dictionaries()
        print(f"Успешный вход: {user.name} ({user.role})")

    def login(self, username, password):
        self.backend._auth_error = ""
        try:
            user = AppUser.get_or_none(AppUser.name == username.strip())
            if not user:
                self.backend._auth_error = "Неверное имя пользователя или пароль"
                self.backend.authChanged.emit()
                return

            if user.is_blocked:
                self.backend._auth_error = "Учётная запись заблокирована администратором"
                self.backend.authChanged.emit()
                return

            ok, need_rehash = self.verify_password(password, user.password)
            if not ok:
                self.backend._auth_error = "Неверное имя пользователя или пароль"
                self.backend.authChanged.emit()
                return

            if need_rehash:
                user.password = self.hash_password(password)
                user.save()

            self._apply_user(user)
        except Exception as e:
            self.backend._auth_error = "Ошибка авторизации"
            self.backend.authChanged.emit()
            print(f"Ошибка БД (login): {e}")

    def register(self, username, password):
        self.backend._auth_error = ""
        username = username.strip()
        if not username or not password:
            self.backend._auth_error = "Введите имя и пароль"
            self.backend.authChanged.emit()
            return

        try:
            if AppUser.get_or_none(AppUser.name == username):
                self.backend._auth_error = "Пользователь с таким именем уже существует"
                self.backend.authChanged.emit()
                return

            # Первый зарегистрированный пользователь становится администратором
            role = 'admin' if AppUser.select().count() == 0 else 'student'

            user = AppUser.create(
                name=username,
                password=self.hash_password(password),
                role=role,
                is_blocked=False
            )
            print(f"Зарегистрирован пользователь {user.name} с ролью {role}")
            self._apply_user(user)
        except Exception as e:
            self.backend._auth_error = "Ошибка регистрации"
            self.backend.authChanged.emit()
            print(f"Ошибка БД (register): {e}")

    def logout(self):
        self.backend._current_user_id = -1
        self.backend._current_user_name = ""
        self.backend._current_user_role = ""
        self.backend._is_logged_in = False
        self.backend._auth_error = ""
        self.backend._profile_message = ""

        self.backend._dictionaries = []
        self.backend._dictionary_modules = []
        self.backend._module_cards = []
        self.backend._dictionary_cards = []
        self.backend._srs_cards = []
        self.backend._dictionary_progress = []
        self.backend._study_sessions = []
        self.backend._admin_users = []

        self.backend.authChanged.emit()
        self.backend.dataChanged.emit()

    def change_password(self, old_password, new_password):
        try:
            user = AppUser.get_or_none(AppUser.id == self.backend._current_user_id)
            if not user:
                self.backend._profile_message = "Пользователь не найден"
                self.backend.dataChanged.emit()
                return

            ok, _ = self.verify_password(old_password, user.password)
            if not ok:
                self.backend._profile_message = "Неверный текущий пароль"
                self.backend.dataChanged.emit()
                return

            if len(new_password) < 4:
                self.backend._profile_message = "Пароль слишком короткий (минимум 4 символа)"
                self.backend.dataChanged.emit()
                return

            user.password = self.hash_password(new_password)
            user.save()
            self.backend._profile_message = "Пароль успешно изменён"
            self.backend.dataChanged.emit()
        except Exception as e:
            self.backend._profile_message = "Ошибка смены пароля"
            self.backend.dataChanged.emit()
            print(f"Ошибка change_password: {e}")


    def admin_get_users(self):
        if self.backend._current_user_role != 'admin':
            return []
        try:
            return [
                {
                    "id": u.id,
                    "name": u.name,
                    "role": u.role,
                    "is_blocked": u.is_blocked
                }
                for u in AppUser.select().order_by(AppUser.id)
            ]
        except Exception as e:
            print(f"Ошибка admin_get_users: {e}")
            return []

    def admin_set_blocked(self, user_id, blocked):
        if self.backend._current_user_role != 'admin':
            print("Отказано: недостаточно прав")
            return
        try:
            if user_id == self.backend._current_user_id:
                self.backend._profile_message = "Нельзя заблокировать самого себя"
                self.backend.dataChanged.emit()
                return

            user = AppUser.get_or_none(AppUser.id == user_id)
            if not user:
                return
            user.is_blocked = bool(blocked)
            user.save()
            self.backend._profile_message = (
                f"Пользователь {user.name} " +
                ("заблокирован" if blocked else "разблокирован")
            )
            self.backend.load_admin_users()
        except Exception as e:
            print(f"Ошибка admin_set_blocked: {e}")

    def admin_set_role(self, user_id, role):
        if self.backend._current_user_role != 'admin':
            print("Отказано: недостаточно прав")
            return
        if role not in ('admin', 'teacher', 'student'):
            return
        try:
            if user_id == self.backend._current_user_id and role != 'admin':
                self.backend._profile_message = "Нельзя снять роль администратора с самого себя"
                self.backend.dataChanged.emit()
                return

            user = AppUser.get_or_none(AppUser.id == user_id)
            if not user:
                return
            user.role = role
            user.save()
            self.backend._profile_message = f"Роль {user.name} изменена на {role}"
            self.backend.load_admin_users()
        except Exception as e:
            print(f"Ошибка admin_set_role: {e}")