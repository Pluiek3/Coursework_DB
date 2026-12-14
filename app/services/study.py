import datetime
from app.database.db import db
from app.database.models import (
    StudySession, DictionaryProgress, Card, CardProgress, Dictionary
)


class StudyService:
    def __init__(self, backend):
        self.backend = backend

    def start_session(self, mode):
        try:
            session = StudySession.create(
                user=self.backend._current_user_id,
                module=self.backend._current_module_id if self.backend._current_module_id != -1 else None,
                dictionary=self.backend._current_dict_id if self.backend._current_dict_id != -1 else None,
                mode=mode
            )
            return session.id
        except Exception as e:
            print(f"Ошибка start_session: {e}")
            return -1

    def finish_session(self, session_id, cards_studied, correct_count, errors_count, duration_sec):
        if session_id == -1:
            return
        try:
            with db.atomic():
                session = StudySession.get_or_none(StudySession.id == session_id)
                if not session:
                    return

                session.finished_at = datetime.datetime.now()
                session.cards_studied = cards_studied
                session.correct_count = correct_count
                session.errors_count = errors_count
                session.duration_sec = duration_sec
                session.save()

                dict_id = None
                if session.dictionary:
                    dict_id = session.dictionary.id
                elif session.module:
                    dict_id = session.module.dictionary.id

                if dict_id:
                    self.update_dictionary_progress(dict_id)
        except Exception as e:
            print(f"Ошибка finish_session: {e}")

    def update_dictionary_progress(self, dict_id):
        try:
            user_id = self.backend._current_user_id
            total_cards = Card.select().where(Card.dictionary == dict_id).count()
            card_ids = [c.id for c in Card.select(Card.id).where(Card.dictionary == dict_id)]

            learned = 0
            mastered = 0
            if card_ids:
                learned = (CardProgress
                           .select()
                           .where(
                               (CardProgress.user == user_id) &
                               (CardProgress.card.in_(card_ids)) &
                               (CardProgress.repetitions >= 1)
                           ).count())
                mastered = (CardProgress
                            .select()
                            .where(
                                (CardProgress.user == user_id) &
                                (CardProgress.card.in_(card_ids)) &
                                (CardProgress.repetitions >= 3)
                            ).count())

            percent = round((learned / total_cards) * 100.0, 1) if total_cards > 0 else 0.0

            progress, _ = DictionaryProgress.get_or_create(
                user=user_id,
                dictionary=dict_id,
                defaults={
                    'learned_count': learned,
                    'mastered_count': mastered,
                    'completion_percent': percent,
                    'last_studied_at': datetime.datetime.now()
                }
            )
            progress.learned_count = learned
            progress.mastered_count = mastered
            progress.completion_percent = percent
            progress.last_studied_at = datetime.datetime.now()
            progress.save()

            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка update_dictionary_progress: {e}")

    def get_dictionary_progress_list(self):
        try:
            user_id = self.backend._current_user_id
            rows = (DictionaryProgress
                    .select(DictionaryProgress, Dictionary)
                    .join(Dictionary)
                    .where(DictionaryProgress.user == user_id))
            result = []
            for p in rows:
                result.append({
                    "dictionary_id": p.dictionary.id,
                    "dictionary_name": p.dictionary.name,
                    "learned_count": p.learned_count,
                    "mastered_count": p.mastered_count,
                    "completion_percent": p.completion_percent,
                    "last_studied_at": p.last_studied_at.strftime("%Y-%m-%d %H:%M") if p.last_studied_at else "-"
                })
            return result
        except Exception as e:
            print(f"Ошибка get_dictionary_progress_list: {e}")
            return []

    def get_recent_sessions(self, limit=10):
        try:
            user_id = self.backend._current_user_id
            rows = (StudySession
                    .select()
                    .where(StudySession.user == user_id)
                    .order_by(StudySession.started_at.desc())
                    .limit(limit))
            result = []
            for s in rows:
                result.append({
                    "id": s.id,
                    "mode": s.mode,
                    "started_at": s.started_at.strftime("%Y-%m-%d %H:%M") if s.started_at else "-",
                    "finished_at": s.finished_at.strftime("%Y-%m-%d %H:%M") if s.finished_at else "в процессе",
                    "cards_studied": s.cards_studied,
                    "correct_count": s.correct_count,
                    "errors_count": s.errors_count,
                    "duration_sec": s.duration_sec
                })
            return result
        except Exception as e:
            print(f"Ошибка get_recent_sessions: {e}")
            return []
