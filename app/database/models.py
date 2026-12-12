import datetime
from peewee import *
from app.database.db import db

class BaseModel(Model):
    class Meta:
        database = db

class Language(BaseModel):
    name = CharField(max_length=100, unique=True)

class AppUser(BaseModel):
    name = CharField(max_length=100, unique=True)
    password = CharField(max_length=255)
    
    class Meta:
        table_name = 'app_user' # Явно указываем имя таблицы

class Progress(BaseModel):
    user = ForeignKeyField(AppUser, backref='progress', unique=True, on_delete='CASCADE')

class Dictionary(BaseModel):
    name = CharField(max_length=255)
    author = ForeignKeyField(AppUser, backref='dictionaries', on_delete='CASCADE')
    source_language = ForeignKeyField(Language, backref='source_dicts', on_delete='RESTRICT')
    target_language = ForeignKeyField(Language, backref='target_dicts', on_delete='RESTRICT')

class Module(BaseModel):
    dictionary = ForeignKeyField(Dictionary, backref='modules', on_delete='CASCADE')
    name = CharField(max_length=255)

class Card(BaseModel):
    dictionary = ForeignKeyField(Dictionary, backref='cards', on_delete='CASCADE')
    term = CharField(max_length=255)
    translation = CharField(max_length=255)

class Tag(BaseModel):
    name = CharField(max_length=100, unique=True)

class CardTag(BaseModel):
    card = ForeignKeyField(Card, on_delete='CASCADE')
    tag = ForeignKeyField(Tag, on_delete='CASCADE')
    
    class Meta:
        primary_key = CompositeKey('card', 'tag')
        table_name = 'card_tag' # Явно указываем имя таблицы

class ModuleCard(BaseModel):
    module = ForeignKeyField(Module, on_delete='CASCADE')
    card = ForeignKeyField(Card, on_delete='CASCADE')
    
    class Meta:
        primary_key = CompositeKey('module', 'card')
        table_name = 'module_card' # Явно указываем имя таблицы

class Task(BaseModel):
    module = ForeignKeyField(Module, backref='tasks', on_delete='CASCADE')
    type = CharField(max_length=50)

class Result(BaseModel):
    task = ForeignKeyField(Task, backref='results', on_delete='CASCADE')
    user = ForeignKeyField(AppUser, backref='results', on_delete='CASCADE')
    errors_count = IntegerField(default=0)

class CardProgress(BaseModel):
    user = ForeignKeyField(AppUser, backref='card_progress', on_delete='CASCADE')
    card = ForeignKeyField(Card, backref='user_progress', on_delete='CASCADE')
    
    # Параметры алгоритма SM-2
    repetitions = IntegerField(default=0)
    ease_factor = FloatField(default=2.5)          # Фактор легкости (от 1.3 до 2.5+)
    interval_days = IntegerField(default=0)        
    next_review_date = DateField(default=datetime.date.today)
    
    class Meta:
        primary_key = CompositeKey('user', 'card')
        table_name = 'card_progress'