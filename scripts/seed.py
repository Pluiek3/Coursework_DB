#!/usr/bin/env python3
import os
import sys
import random
from datetime import timedelta

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from faker import Faker
import bcrypt

from app.database.db import db
from app.database.models import (
    Language, AppUser, Progress, Dictionary, Module, Card,
    Tag, CardTag, ModuleCard, Task, Result, CardProgress,
    StudySession, DictionaryProgress
)

fake = Faker()
Faker.seed(42)
random.seed(42)

USERS = [
    ("Pluiek", "admin", "123"),
    ("Podawan", "student", "123"),
    ("Obi-wan", "teacher", "123"),
]

DICTS_PER_USER = 5
MODULES_PER_DICT = 7
CARDS_PER_MODULE = 10

RESULTS_COUNT = 1200
SESSIONS_COUNT = 1200
PROGRESS_MIN = 1000

CATEGORIES = {
    "Фрукты": [
        ("apple", "яблоко", "jablko"),
        ("banana", "банан", "banán"),
        ("orange", "апельсин", "pomeranč"),
        ("pear", "груша", "hruška"),
        ("plum", "слиdiа", "švestka"),
        ("cherry", "вишня", "třešeň"),
        ("strawberry", "клубника", "jahoda"),
        ("raspberry", "малина", "malina"),
        ("grape", "виноград", "hrozno"),
        ("lemon", "лимон", "citron"),
        ("peach", "персик", "broskev"),
        ("apricot", "абрикос", "meruňka"),
    ],
    "Животные": [
        ("dog", "собака", "pes"),
        ("cat", "кошка", "kočka"),
        ("horse", "лошадь", "kůň"),
        ("cow", "корова", "kráva"),
        ("pig", "свинья", "prase"),
        ("sheep", "овца", "ovce"),
        ("goat", "коза", "koza"),
        ("rabbit", "кролик", "králík"),
        ("mouse", "мышь", "myš"),
        ("bear", "медведь", "medvěd"),
        ("wolf", "волк", "vlk"),
        ("fox", "лиса", "liška"),
        ("bird", "птица", "pták"),
        ("fish", "рыба", "ryba"),
        ("lion", "лев", "lev"),
    ],
    "Еда": [
        ("bread", "хлеб", "chléb"),
        ("milk", "молоко", "mléko"),
        ("cheese", "сыр", "sýr"),
        ("butter", "масло", "máslo"),
        ("meat", "мясо", "maso"),
        ("soup", "суп", "polévka"),
        ("rice", "рис", "rýže"),
        ("egg", "яйцо", "vejce"),
        ("sugar", "сахар", "cukr"),
        ("salt", "соль", "sůl"),
        ("tea", "чай", "čaj"),
        ("coffee", "кофе", "káva"),
        ("water", "вода", "voda"),
        ("juice", "сок", "džus"),
        ("salad", "салат", "salát"),
    ],
    "Глаголы": [
        ("go", "идти", "jít"),
        ("come", "приходить", "přicházet"),
        ("eat", "есть", "jíst"),
        ("drink", "пить", "pít"),
        ("sleep", "спать", "spát"),
        ("read", "читать", "číst"),
        ("write", "писать", "psát"),
        ("speak", "говорить", "mluvit"),
        ("listen", "слушать", "poslouchat"),
        ("see", "видеть", "vidět"),
        ("think", "думать", "myslet"),
        ("know", "знать", "znát"),
        ("want", "хотеть", "chtít"),
        ("work", "работать", "pracovat"),
        ("play", "играть", "hrát"),
        ("buy", "покупать", "kupovat"),
        ("sell", "продавать", "prodávat"),
        ("open", "открывать", "otevírat"),
        ("close", "закрывать", "zavírat"),
        ("help", "помогать", "pomáhat"),
    ],
    "Прилагательные": [
        ("big", "большой", "velký"),
        ("small", "маленький", "malý"),
        ("good", "хороший", "dobrý"),
        ("bad", "плохой", "špatný"),
        ("new", "новый", "nový"),
        ("old", "старый", "starý"),
        ("hot", "горячий", "horký"),
        ("cold", "холодный", "studený"),
        ("fast", "быстрый", "rychlý"),
        ("slow", "медленный", "pomalý"),
        ("beautiful", "красивый", "krásný"),
        ("strong", "сильный", "silný"),
        ("weak", "слабый", "slabý"),
        ("happy", "счастливый", "šťastný"),
        ("sad", "грустный", "smutný"),
    ],
    "Путешествия": [
        ("airport", "аэропорт", "letiště"),
        ("train", "поезд", "vlak"),
        ("bus", "автобус", "autobus"),
        ("ticket", "билет", "jízdenka"),
        ("hotel", "отель", "hotel"),
        ("map", "карта", "mapa"),
        ("city", "город", "město"),
        ("country", "страна", "země"),
        ("road", "дорога", "cesta"),
        ("station", "станция", "nádraží"),
        ("luggage", "багаж", "zavazadla"),
        ("passport", "паспорт", "pas"),
    ],
    "Погода": [
        ("sun", "солнце", "slunce"),
        ("rain", "дождь", "déšť"),
        ("snow", "снег", "sníh"),
        ("wind", "ветер", "vítr"),
        ("cloud", "облако", "oblak"),
        ("storm", "гроза", "bouře"),
        ("fog", "туман", "mlha"),
        ("ice", "лёд", "led"),
        ("heat", "жара", "horko"),
        ("frost", "мороз", "mráz"),
    ],
    "Тело": [
        ("head", "голова", "hlava"),
        ("hand", "рука", "ruka"),
        ("leg", "нога", "noha"),
        ("eye", "глаз", "oko"),
        ("ear", "ухо", "ucho"),
        ("nose", "нос", "nos"),
        ("mouth", "рот", "ústa"),
        ("finger", "палец", "prst"),
        ("back", "спина", "záda"),
        ("heart", "сердце", "srdce"),
    ],
    "Семья": [
        ("mother", "мать", "matka"),
        ("father", "отец", "otec"),
        ("sister", "сестра", "sestra"),
        ("brother", "брат", "bratr"),
        ("son", "сын", "syn"),
        ("daughter", "дочь", "dcera"),
        ("grandmother", "бабушка", "babička"),
        ("grandfather", "дедушка", "dědeček"),
        ("wife", "жена", "manželka"),
        ("husband", "муж", "manžel"),
    ],
    "Профессии": [
        ("teacher", "учитель", "učitel"),
        ("doctor", "врач", "lékař"),
        ("engineer", "инженер", "inženýr"),
        ("driver", "водитель", "řidič"),
        ("cook", "повар", "kuchař"),
        ("seller", "продавец", "prodavač"),
        ("student", "студент", "student"),
        ("worker", "рабочий", "dělník"),
        ("writer", "писатель", "spisovatel"),
        ("artist", "художник", "umělec"),
    ],
    "Цвета": [
        ("red", "красный", "červený"),
        ("blue", "синий", "modrý"),
        ("green", "зелёный", "zelený"),
        ("yellow", "жёлтый", "žlutý"),
        ("black", "чёрный", "černý"),
        ("white", "белый", "bílý"),
        ("brown", "коричневый", "hnědý"),
        ("grey", "серый", "šedý"),
        ("pink", "розовый", "růžový"),
        ("purple", "фиолетовый", "fialový"),
    ],
    "Числа": [
        ("one", "один", "jedna"),
        ("two", "два", "dva"),
        ("three", "три", "tři"),
        ("four", "четыре", "čtyři"),
        ("five", "пять", "pět"),
        ("six", "шесть", "šest"),
        ("seven", "семь", "sedm"),
        ("eight", "восемь", "osm"),
        ("nine", "девять", "devět"),
        ("ten", "десять", "deset"),
    ],
    "Время": [
        ("day", "день", "den"),
        ("night", "ночь", "noc"),
        ("morning", "утро", "ráno"),
        ("evening", "вечер", "večer"),
        ("hour", "час", "hodina"),
        ("minute", "минута", "minuta"),
        ("week", "неделя", "týden"),
        ("month", "месяц", "měsíc"),
        ("year", "год", "rok"),
        ("today", "сегодня", "dnes"),
    ],
    "Школа": [
        ("book", "книга", "kniha"),
        ("pen", "ручка", "pero"),
        ("pencil", "карандаш", "tužka"),
        ("table", "стол", "stůl"),
        ("chair", "стул", "židle"),
        ("board", "доска", "tabule"),
        ("lesson", "урок", "hodina"),
        ("task", "задача", "úloha"),
        ("question", "вопрос", "otázka"),
        ("answer", "ответ", "odpověď"),
    ],
    "Дом": [
        ("house", "дом", "dům"),
        ("room", "комната", "pokoj"),
        ("door", "дверь", "dveře"),
        ("window", "окно", "okno"),
        ("kitchen", "кухня", "kuchyně"),
        ("bed", "кровать", "postel"),
        ("lamp", "лампа", "lampa"),
        ("key", "ключ", "klíč"),
        ("floor", "пол", "podlaha"),
        ("wall", "стена", "zeď"),
    ],
    "Приветствия": [
        ("hello", "привет", "ahoj"),
        ("goodbye", "до свидания", "na shledanou"),
        ("please", "пожалуйста", "prosím"),
        ("thank you", "спасибо", "děkuji"),
        ("yes", "да", "ano"),
        ("no", "нет", "ne"),
        ("sorry", "извините", "promiňte"),
        ("welcome", "добро пожаловать", "vítejte"),
        ("good morning", "доброе утро", "dobré ráno"),
        ("good night", "спокойной ночи", "dobrou noc"),
    ],
    "Одежда": [
        ("shirt", "рубашка", "košile"),
        ("trousers", "брюки", "kalhoty"),
        ("shoes", "обувь", "boty"),
        ("hat", "шапка", "čepice"),
        ("coat", "пальто", "kabát"),
        ("dress", "платье", "šaty"),
        ("socks", "носки", "ponožky"),
        ("gloves", "перчатки", "rukavice"),
        ("scarf", "шарф", "šála"),
        ("jacket", "куртка", "bunda"),
    ],
    "Спорт": [
        ("football", "футбол", "fotbal"),
        ("hockey", "хоккей", "hokej"),
        ("tennis", "теннис", "tenis"),
        ("swimming", "плавание", "plavání"),
        ("running", "бег", "běh"),
        ("bike", "велосипед", "kolo"),
        ("ball", "мяч", "míč"),
        ("team", "команда", "tým"),
        ("player", "игрок", "hráč"),
        ("game", "игра", "hra"),
    ],
}

LANG_KEY = {"Русский": 1, "Чешский": 2, "Английский": 0}
LANG_PAIRS = [
    ("Русский", "Английский"),
    ("Русский", "Чешский"),
    ("Английский", "Чешский"),
]


def hash_pw(password="123"):
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=10)).decode("utf-8")


def clear_tables():
    tables = [
        "dictionary_progress", "study_session", "card_progress",
        "result", "task", "module_card", "card_tag", "card",
        "module", "dictionary", "tag", "progress", "app_user", "language",
    ]
    table_list = ", ".join(tables)
    try:
        db.execute_sql(f"TRUNCATE TABLE {table_list} RESTART IDENTITY CASCADE")
    except Exception as e:
        print(f"Ошибка очистки таблиц: {e}")
        print("Убедитесь, что схема создана скриптом database.sql")
        raise


def sample_words(cat_name, n):
    pool = list(CATEGORIES[cat_name])
    random.shuffle(pool)
    seen = set()
    result = []
    for w in pool:
        if w in seen:
            continue
        seen.add(w)
        result.append(w)
        if len(result) == n:
            break
    return result


def main():
    db.connect(reuse_if_open=True)
    try:
        clear_tables()

        with db.atomic():
            langs = {}
            for name in ["Русский", "Чешский", "Английский"]:
                lang, _ = Language.get_or_create(name=name)
                langs[name] = lang

            users = []
            for uname, role, pwd in USERS:
                u = AppUser.create(name=uname, password=hash_pw(pwd), role=role)
                Progress.create(user=u.id)
                users.append(u)

            dict_cards = {}
            dict_ids = []
            card_dict = {}
            module_card_rows = []
            card_tag_rows = []
            task_ids = []
            modules_info = []
            user_dicts = {u.id: [] for u in users}

            category_names = list(CATEGORIES.keys())

            for user in users:
                for d_idx in range(DICTS_PER_USER):
                    src, tgt = random.choice(LANG_PAIRS)
                    dict_name = f"{src}–{tgt}"

                    d = Dictionary.create(
                        name=dict_name,
                        author=user.id,
                        source_language=langs[src].id,
                        target_language=langs[tgt].id,
                    )
                    dict_ids.append(d.id)
                    dict_cards[d.id] = []
                    user_dicts[user.id].append(d.id)

                    cats = random.sample(category_names, min(MODULES_PER_DICT, len(category_names)))

                    for cat in cats:
                        m = Module.create(dictionary=d.id, name=cat)
                        modules_info.append({"id": m.id, "dictionary_id": d.id})

                        words = sample_words(cat, CARDS_PER_MODULE)
                        module_card_ids = []

                        for w in words:
                            term = w[LANG_KEY[tgt]]
                            translation = w[LANG_KEY[src]]
                            c = Card.create(
                                dictionary=d.id,
                                term=term,
                                translation=translation,
                            )
                            module_card_ids.append(c.id)
                            dict_cards[d.id].append(c.id)
                            card_dict[c.id] = d.id
                            module_card_rows.append({"module": m.id, "card": c.id})

                        tag, _ = Tag.get_or_create(name=cat)
                        for cid in module_card_ids:
                            card_tag_rows.append({"card": cid, "tag": tag.id})

                        t = Task.create(
                            module=m.id,
                            type=random.choice(["test", "matching", "direct", "back"]),
                        )
                        task_ids.append(t.id)

            if module_card_rows:
                ModuleCard.insert_many(module_card_rows).execute()
            if card_tag_rows:
                CardTag.insert_many(card_tag_rows).execute()

            result_rows = []
            for _ in range(RESULTS_COUNT):
                result_rows.append({
                    "task": random.choice(task_ids),
                    "user": random.choice(users).id,
                    "errors_count": random.randint(0, 10),
                })
            Result.insert_many(result_rows).execute()

            modes = ["srs", "direct", "back", "test", "match"]
            session_rows = []
            last_study = {}

            for _ in range(SESSIONS_COUNT):
                mod = random.choice(modules_info)
                user = random.choice(users)
                started = fake.date_time_between(start_date="-60d", end_date="now")
                minutes = random.randint(2, 30)
                finished = started + timedelta(minutes=minutes)
                cards_studied = random.randint(5, 30)
                correct = random.randint(0, cards_studied)
                errors = cards_studied - correct

                session_rows.append({
                    "user": user.id,
                    "module": mod["id"],
                    "dictionary": mod["dictionary_id"],
                    "mode": random.choice(modes),
                    "started_at": started,
                    "finished_at": finished,
                    "cards_studied": cards_studied,
                    "correct_count": correct,
                    "errors_count": errors,
                    "duration_sec": int((finished - started).total_seconds()),
                })

                key = (user.id, mod["dictionary_id"])
                prev = last_study.get(key)
                if prev is None or finished > prev:
                    last_study[key] = finished

            StudySession.insert_many(session_rows).execute()

            progress_pairs = set()
            for user in users:
                own = set(user_dicts[user.id])
                for d_id in own:
                    for cid in dict_cards[d_id]:
                        if random.random() < 0.5:
                            progress_pairs.add((user.id, cid))

                for d_id, cards in dict_cards.items():
                    if d_id in own:
                        continue
                    for cid in cards:
                        if random.random() < 0.04:
                            progress_pairs.add((user.id, cid))

            all_card_ids = list(card_dict.keys())
            while len(progress_pairs) < PROGRESS_MIN:
                progress_pairs.add((
                    random.choice(users).id,
                    random.choice(all_card_ids),
                ))

            progress_rows = []
            reps_map = {}

            for uid, cid in progress_pairs:
                reps = random.randint(0, 6)
                ease = round(random.uniform(1.3, 2.8), 2)
                interval = 0 if reps == 0 else random.randint(1, 60)
                next_date = fake.date_between(start_date="-10d", end_date="+30d")

                progress_rows.append({
                    "user": uid,
                    "card": cid,
                    "repetitions": reps,
                    "ease_factor": ease,
                    "interval_days": interval,
                    "next_review_date": next_date,
                })
                reps_map[(uid, cid)] = reps

            CardProgress.insert_many(progress_rows).execute()

            dict_progress_rows = []
            for user in users:
                for d_id in dict_ids:
                    cards = dict_cards[d_id]
                    learned = sum(1 for cid in cards if reps_map.get((user.id, cid), 0) >= 1)
                    mastered = sum(1 for cid in cards if reps_map.get((user.id, cid), 0) >= 3)
                    total = len(cards)
                    percent = round(learned / total * 100.0, 1) if total else 0.0

                    dict_progress_rows.append({
                        "user": user.id,
                        "dictionary": d_id,
                        "learned_count": learned,
                        "mastered_count": mastered,
                        "completion_percent": percent,
                        "last_studied_at": last_study.get((user.id, d_id)),
                    })

            DictionaryProgress.insert_many(dict_progress_rows).execute()

            counts = {
                "users": AppUser.select().count(),
                "languages": Language.select().count(),
                "dictionaries": Dictionary.select().count(),
                "modules": Module.select().count(),
                "cards": Card.select().count(),
                "tasks": Task.select().count(),
                "results": Result.select().count(),
                "study_sessions": StudySession.select().count(),
                "card_progress": CardProgress.select().count(),
                "dictionary_progress": DictionaryProgress.select().count(),
            }

            print("Seed завершён")
            for k, v in counts.items():
                print(f"{k}: {v}")

            print("\nУчётные записи (пароль: 123):")
            for uname, role, _ in USERS:
                print(f"  {uname:12} роль: {role}")

    finally:
        if not db.is_closed():
            db.close()


if __name__ == "__main__":
    main()