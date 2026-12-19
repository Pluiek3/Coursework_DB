#!/usr/bin/env python3
import os
import sys
import time
import statistics

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app.database.db import db
from app.database.models import Dictionary, Module, Card, ModuleCard, Tag, CardTag
from app.services.reports import ReportsService


class _FakeBackend:
    def __init__(self):
        self._current_user_role = "admin"
        self._current_user_id = 1
        self._current_user_name = "bench"
        self._report_columns = []
        self._report_rows = []
        self._report_title = ""
        self._report_message = ""
        self._last_error = ""

    def set_error(self, msg):
        self._last_error = msg

    def clear_error(self):
        self._last_error = ""

    def dataChanged(self):
        pass


class _DummySignal:
    def emit(self):
        pass


def time_call(fn, n=5):
    times = []
    for _ in range(n):
        t0 = time.perf_counter()
        fn()
        times.append((time.perf_counter() - t0) * 1000)
    return {"median_ms": round(statistics.median(times), 2),
            "min_ms": round(min(times), 2),
            "max_ms": round(max(times), 2)}


def benchmark_reports():
    backend = _FakeBackend()
    svc = ReportsService(backend)
    params_by_report = {
        "errors_by_modules": {"limit": 10},
        "dictionaries_stats": {"min_cards": 1},
        "activity_by_days": {"date_from": "", "date_to": "", "min_sessions": 1},
        "srs_buckets": {"min_cards": 1},
        "problem_words": {"limit": 10},
    }
    print("\n=== Отчёты (медиана по 5 запускам) ===")
    for key, params in params_by_report.items():
        res = time_call(lambda k=key, p=params: svc.generate(k, p), n=5)
        print(f"{key:25s} median={res['median_ms']} ms "
              f"min={res['min_ms']} ms max={res['max_ms']} ms")


def benchmark_n_plus_one():
    print("\nN+1: загрузка карточек модуля (20 карточек)")

    module_id = (Module.select(Module.id).limit(1).scalar())
    if not module_id:
        print("Нет модулей")
        return

    def naive():
        cards = list(Card.select(Card)
                     .join(ModuleCard)
                     .where(ModuleCard.module == module_id)
                     .limit(20))
        result = []
        for c in cards:
            tags = [t.name for t in Tag.select().join(CardTag)
                    .where(CardTag.card == c.id)]
            result.append((c.id, c.term, tags))
        return result

    def optimized():
        cards = list(Card.select(Card)
                     .join(ModuleCard)
                     .where(ModuleCard.module == module_id)
                     .limit(20))
        card_ids = [c.id for c in cards]
        tags_by_card = {}
        if card_ids:
            for name, card_id in (Tag
                                  .select(Tag.name, CardTag.card)
                                  .join(CardTag)
                                  .where(CardTag.card.in_(card_ids))
                                  .tuples()):
                tags_by_card.setdefault(card_id, []).append(name)
        return [(c.id, c.term, tags_by_card.get(c.id, [])) for c in cards]

    n_res = time_call(naive, n=5)
    o_res = time_call(optimized, n=5)
    print(f"naive    median={n_res['median_ms']} ms")
    print(f"optimized median={o_res['median_ms']} ms")
    if o_res["median_ms"] > 0:
        print(f"Ускорение: {n_res['median_ms'] / o_res['median_ms']:.2f}x")


def benchmark_dict_load():
    print("\nN+1: load_dictionaries (все словари + модули + языки)")

    from app.database.models import Language

    def naive():
        result = []
        for d in Dictionary.select():
            mods = [m.name for m in Module.select().where(Module.dictionary == d.id)]
            result.append((d.id, d.name,
                           d.source_language.name,
                           d.target_language.name,
                           mods))
        return result

    def optimized():
        dictionaries = list(Dictionary.select())
        if not dictionaries:
            return []
        lang_ids = set()
        for d in dictionaries:
            lang_ids.add(d.source_language_id)
            lang_ids.add(d.target_language_id)
        languages = {l.id: l.name for l in
                     Language.select().where(Language.id.in_(lang_ids))}
        modules_by_dict = {}
        for m in Module.select().where(
                Module.dictionary.in_([d.id for d in dictionaries])):
            modules_by_dict.setdefault(m.dictionary_id, []).append(m.name)
        return [
            (d.id, d.name,
             languages.get(d.source_language_id, ""),
             languages.get(d.target_language_id, ""),
             modules_by_dict.get(d.id, []))
            for d in dictionaries
        ]

    n_res = time_call(naive, n=5)
    o_res = time_call(optimized, n=5)
    print(f"naive    median={n_res['median_ms']} ms")
    print(f"optimized median={o_res['median_ms']} ms")
    if o_res["median_ms"] > 0:
        print(f"Ускорение: {n_res['median_ms'] / o_res['median_ms']:.2f}x")


def main():
    db.connect(reuse_if_open=True)
    try:
        benchmark_reports()
        benchmark_n_plus_one()
        benchmark_dict_load()
    finally:
        if not db.is_closed():
            db.close()


if __name__ == "__main__":
    main()
