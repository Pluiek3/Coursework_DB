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
    role = CharField(
        max_length=20,
        default='student',
        constraints=[Check("role IN ('admin', 'teacher', 'student')")]
    )
    is_blocked = BooleanField(default=False)

    class Meta:
        table_name = 'app_user'


class Progress(BaseModel):
    user = ForeignKeyField(AppUser, backref='progress', unique=True, on_delete='CASCADE')


class Dictionary(BaseModel):
    name = CharField(max_length=255)
    author = ForeignKeyField(AppUser, backref='dictionaries', on_delete='CASCADE')
    source_language = ForeignKeyField(Language, backref='source_dicts', on_delete='RESTRICT')
    target_language = ForeignKeyField(Language, backref='target_dicts', on_delete='RESTRICT')

    class Meta:
        indexes = (
            (('author',), False),
            (('source_language',), False),
            (('target_language',), False),
        )


class Module(BaseModel):
    dictionary = ForeignKeyField(Dictionary, backref='modules', on_delete='CASCADE')
    name = CharField(max_length=255)

    class Meta:
        indexes = (
            (('dictionary',), False),
        )


class Card(BaseModel):
    dictionary = ForeignKeyField(Dictionary, backref='cards', on_delete='CASCADE')
    term = CharField(max_length=255)
    translation = CharField(max_length=255)

    class Meta:
        indexes = (
            (('dictionary',), False),
        )


class Tag(BaseModel):
    name = CharField(max_length=100, unique=True)


class CardTag(BaseModel):
    card = ForeignKeyField(Card, on_delete='CASCADE')
    tag = ForeignKeyField(Tag, on_delete='CASCADE')

    class Meta:
        primary_key = CompositeKey('card', 'tag')
        table_name = 'card_tag'
        indexes = (
            (('tag',), False),
        )


class ModuleCard(BaseModel):
    module = ForeignKeyField(Module, on_delete='CASCADE')
    card = ForeignKeyField(Card, on_delete='CASCADE')

    class Meta:
        primary_key = CompositeKey('module', 'card')
        table_name = 'module_card'
        indexes = (
            (('card',), False),
        )


class Task(BaseModel):
    module = ForeignKeyField(Module, backref='tasks', on_delete='CASCADE')
    type = CharField(max_length=50)

    class Meta:
        indexes = (
            (('module',), False),
        )


class Result(BaseModel):
    task = ForeignKeyField(Task, backref='results', on_delete='CASCADE')
    user = ForeignKeyField(AppUser, backref='results', on_delete='CASCADE')
    errors_count = IntegerField(default=0)

    class Meta:
        indexes = (
            (('task',), False),
            (('user',), False),
        )


class CardProgress(BaseModel):
    user = ForeignKeyField(AppUser, backref='card_progress', on_delete='CASCADE')
    card = ForeignKeyField(Card, backref='user_progress', on_delete='CASCADE')
    repetitions = IntegerField(default=0)
    ease_factor = DoubleField(default=2.5)
    interval_days = IntegerField(default=0)
    next_review_date = DateField(default=datetime.date.today)

    class Meta:
        primary_key = CompositeKey('user', 'card')
        table_name = 'card_progress'
        indexes = (
            (('card',), False),
            (('user', 'next_review_date'), False),
        )


class StudySession(BaseModel):
    user = ForeignKeyField(AppUser, backref='study_sessions', on_delete='CASCADE')
    module = ForeignKeyField(Module, backref='study_sessions', null=True, on_delete='SET NULL')
    dictionary = ForeignKeyField(Dictionary, backref='study_sessions', null=True, on_delete='SET NULL')
    mode = CharField(max_length=50)
    started_at = DateTimeField(default=datetime.datetime.now)
    finished_at = DateTimeField(null=True)
    cards_studied = IntegerField(default=0, constraints=[Check('cards_studied >= 0')])
    correct_count = IntegerField(default=0, constraints=[Check('correct_count >= 0')])
    errors_count = IntegerField(default=0, constraints=[Check('errors_count >= 0')])
    duration_sec = IntegerField(default=0, constraints=[Check('duration_sec >= 0')])

    class Meta:
        table_name = 'study_session'
        indexes = (
            (('user',), False),
            (('started_at',), False),
            (('user', 'started_at'), False),
            (('module',), False),
            (('dictionary',), False),
        )


class DictionaryProgress(BaseModel):
    user = ForeignKeyField(AppUser, backref='dictionary_progress', on_delete='CASCADE')
    dictionary = ForeignKeyField(Dictionary, backref='user_progress', on_delete='CASCADE')
    learned_count = IntegerField(default=0, constraints=[Check('learned_count >= 0')])
    mastered_count = IntegerField(default=0, constraints=[Check('mastered_count >= 0')])
    completion_percent = FloatField(
        default=0.0,
        constraints=[Check('completion_percent >= 0 AND completion_percent <= 100')]
    )
    last_studied_at = DateTimeField(null=True)

    class Meta:
        table_name = 'dictionary_progress'
        indexes = (
            (('user', 'dictionary'), True),
            (('dictionary',), False),
        )

class BackupLog(BaseModel):
    operation = CharField(
        max_length=20, default='backup',
        constraints=[Check("operation IN ('backup', 'restore')")]
    )
    started_at = DateTimeField(default=datetime.datetime.now)
    finished_at = DateTimeField(null=True)
    file_name = CharField(max_length=255, null=True)
    file_size = BigIntegerField(null=True)
    status = CharField(
        max_length=20, default='running',
        constraints=[Check("status IN ('running', 'success', 'error')")]
    )
    message = TextField(null=True)
    user = ForeignKeyField(AppUser, backref='backup_logs', null=True, on_delete='SET NULL')
    remote_target = CharField(max_length=255, null=True)
    remote_status = CharField(max_length=20, null=True)

    class Meta:
        table_name = 'backup_log'
        indexes = (
            (('started_at',), False),
        )

class ImportLog(BaseModel):
    user = ForeignKeyField(AppUser, backref='import_logs', null=True, on_delete='SET NULL')
    module = ForeignKeyField(Module, backref='import_logs', null=True, on_delete='SET NULL')
    dictionary = ForeignKeyField(Dictionary, backref='import_logs', null=True, on_delete='SET NULL')
    file_name = CharField(max_length=255)
    format = CharField(max_length=10, default='csv',
                       constraints=[Check("format IN ('csv', 'json')")])
    total_rows = IntegerField(default=0)
    imported_count = IntegerField(default=0)
    rejected_count = IntegerField(default=0)
    status = CharField(
        max_length=20, default='running',
        constraints=[Check("status IN ('running', 'success', 'partial', 'dry_run', 'error')")]
    )
    message = TextField(null=True)
    rejected_json = TextField(null=True)
    started_at = DateTimeField(default=datetime.datetime.now)
    finished_at = DateTimeField(null=True)

    class Meta:
        table_name = 'import_log'
        indexes = (
            (('module',), False),
            (('user',), False),
            (('started_at',), False),
        )

class AuditLog(BaseModel):
    table_name = CharField(max_length=64)
    record_id = IntegerField()
    operation = CharField(max_length=10,
                          constraints=[Check("operation IN ('INSERT', 'UPDATE', 'DELETE')")])
    old_data = TextField(null=True)
    new_data = TextField(null=True)
    changed_by = CharField(max_length=128)
    changed_at = DateTimeField(default=datetime.datetime.now)
    app_user_id = IntegerField(null=True)
    app_user_name = CharField(max_length=100, null=True)

    class Meta:
        table_name = 'audit_log'
        indexes = (
            (('table_name', 'record_id'), False),
            (('changed_at',), False),
        )