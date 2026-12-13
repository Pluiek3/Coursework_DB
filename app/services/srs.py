from datetime import date, timedelta
from app.database.models import CardProgress, Card

class SrsService:
    def __init__(self, backend):
        self.backend = backend

    def get_due_cards_count(self):
        try:
            return CardProgress.select().where(
                (CardProgress.user == self.backend._current_user_id) & 
                (CardProgress.next_review_date <= date.today())
            ).count()
        except Exception as e:
            print(f"Ошибка (dueCardsCount): {e}")
            return 0

    def load_cards_for_review(self):
        try:
            query = (Card.select().join(CardProgress).where(
                (CardProgress.user == self.backend._current_user_id) & 
                (CardProgress.next_review_date <= date.today())
            ))
            self.backend._srs_cards = [{"id": c.id, "term": c.term, "translation": c.translation} for c in query]
            self.backend.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка (load_cards_for_review): {e}")

    def process_review(self, card_id, is_correct):
        try:
            progress, _ = CardProgress.get_or_create(
                user=self.backend._current_user_id, 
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
            print(f"Ошибка (process_review): {e}")
