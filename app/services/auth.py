import hashlib
from app.database.models import AppUser

class AuthService:
    def __init__(self, backend):
        self.backend = backend

    def login(self, username, password):
        self.backend._auth_error = "" # Очищаем прошлые ошибки
        try:
            hashed_pw = hashlib.sha256(password.encode()).hexdigest()
            user = AppUser.get_or_none(AppUser.name == username)
            
            if user and user.password == hashed_pw:
                self.backend._current_user_id = user.id
                self.backend._current_user_name = user.name
                self.backend._is_logged_in = True
                self.backend.authChanged.emit()
                self.backend.dict_service.load_dictionaries()
                print(f"Успешный вход: {username}")
            else:
                # Записываем ошибку для QML
                self.backend._auth_error = "Неверное имя пользователя или пароль"
                self.backend.authChanged.emit()
        except Exception as e:
            print(f"Ошибка БД (login): {e}")

    def register(self, username, password):
        self.backend._auth_error = "" # Очищаем прошлые ошибки
        try:
            hashed_pw = hashlib.sha256(password.encode()).hexdigest()
            user, created = AppUser.get_or_create(
                name=username, 
                defaults={'password': hashed_pw}
            )
            
            if created:
                print(f"Пользователь {username} зарегистрирован!")
                self.login(username, password)
            else:
                # Записываем ошибку для QML
                self.backend._auth_error = "Пользователь с таким именем уже существует"
                self.backend.authChanged.emit()
        except Exception as e:
            print(f"Ошибка БД (register): {e}")

    def logout(self):
        self.backend._current_user_id = -1
        self.backend._current_user_name = ""
        self.backend._is_logged_in = False
        
        # Очищаем данные
        self.backend._dictionaries = []
        self.backend._dictionary_modules = []
        self.backend._module_cards = []
        self.backend._dictionary_cards = []
        self.backend._srs_cards = []
        self.backend._dictionary_progress = []
        self.backend._study_sessions = []
        
        self.backend.authChanged.emit()
        self.backend.dataChanged.emit()
