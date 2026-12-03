from PySide6.QtCore import QObject, Signal, Property, Slot
import psycopg2

class Backend(QObject):
    dataChanged = Signal()

    def __init__(self):
        super().__init__()
        self.db_config = {
            "dbname": "slovnicek",       
            "user": "pluiek",         
            "password": "Obtizny", 
            "host": "localhost",
            "port": "5432"
        }
        self._dictionaries = []
        self._dictionary_modules = [] # Оставляем для DictionaryView
        self._module_cards = []
        self._current_dict_name = ""
        self._current_dict_id = -1
        self._current_module_name = ""
        self._current_module_id = -1
        self.load_dictionaries()
        
    def get_connection(self):
        return psycopg2.connect(**self.db_config)

    def load_dictionaries(self):
        try:
            conn = self.get_connection()
            cur = conn.cursor()
            cur.execute("""
                SELECT d.id, d.name, l1.name as src_lang, l2.name as tgt_lang 
                FROM dictionary d
                JOIN language l1 ON d.source_language_id = l1.id
                JOIN language l2 ON d.target_language_id = l2.id
            """)
            rows = cur.fetchall()
            self._dictionaries = []
            
            for row in rows:
                dict_id = row[0]
                cur.execute("SELECT id, name FROM module WHERE dictionary_id = %s", (dict_id,))
                modules = [{"id": m[0], "name": m[1]} for m in cur.fetchall()]
                
                self._dictionaries.append({
                    "id": dict_id, 
                    "name": row[1], 
                    "language": f"{row[2]} ➔ {row[3]}",
                    "modules": modules
                })
                
            cur.close()
            conn.close()
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка БД (load_dictionaries): {e}")

    @Property(list, notify=dataChanged)
    def dictionaries(self): return self._dictionaries

    @Property(str, notify=dataChanged)
    def currentDictionaryName(self): return self._current_dict_name

    @Property(list, notify=dataChanged)
    def dictionaryModules(self): return self._dictionary_modules

    @Property(str, notify=dataChanged)
    def currentModuleName(self): return self._current_module_name

    @Property(list, notify=dataChanged)
    def moduleCards(self): return self._module_cards

    @Slot(int)
    def selectDictionary(self, dict_id):
        try:
            self._current_dict_id = dict_id
            conn = self.get_connection()
            cur = conn.cursor()
            cur.execute("SELECT name FROM dictionary WHERE id = %s", (dict_id,))
            self._current_dict_name = cur.fetchone()[0]
            
            cur.execute("SELECT id, name FROM module WHERE dictionary_id = %s", (dict_id,))
            self._dictionary_modules = [{"id": r[0], "name": r[1]} for r in cur.fetchall()]
            
            self._module_cards = []
            cur.close()
            conn.close()
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка selectDictionary: {e}")

    @Slot(int, str)
    def selectModule(self, module_id, module_name):
        self._current_module_id = module_id
        self._current_module_name = module_name
        self.load_module_cards()

    def load_module_cards(self):
        try:
            conn = self.get_connection()
            cur = conn.cursor()
            cur.execute("""
                SELECT c.id, c.term, c.translation, COALESCE(string_agg(t.name, ', '), '') as tags
                FROM card c
                JOIN module_card mc ON c.id = mc.card_id
                LEFT JOIN card_tag ct ON c.id = ct.card_id
                LEFT JOIN tag t ON ct.tag_id = t.id
                WHERE mc.module_id = %s
                GROUP BY c.id, c.term, c.translation
                ORDER BY c.id DESC
            """, (self._current_module_id,))
            self._module_cards = [{"id": r[0], "term": r[1], "translation": r[2], "tags": r[3]} for r in cur.fetchall()]
            cur.close()
            conn.close()
            self.dataChanged.emit()
        except Exception as e:
            print(f"Ошибка load_module_cards: {e}")

    @Slot(str, str, str)
    def createCard(self, term, translation, tag_name):
        conn = self.get_connection()
        try:
            cur = conn.cursor()
            cur.execute("INSERT INTO card (dictionary_id, term, translation) VALUES (%s, %s, %s) RETURNING id", 
                        (self._current_dict_id, term, translation))
            new_card_id = cur.fetchone()[0]
            
            cur.execute("INSERT INTO module_card (module_id, card_id) VALUES (%s, %s)", 
                        (self._current_module_id, new_card_id))
            
            if tag_name.strip():
                cur.execute("INSERT INTO tag (name) VALUES (%s) ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name RETURNING id", 
                            (tag_name.strip(),))
                tag_id = cur.fetchone()[0]
                cur.execute("INSERT INTO card_tag (card_id, tag_id) VALUES (%s, %s)", (new_card_id, tag_id))
            
            conn.commit()
            cur.close()
            self.load_module_cards()
        except Exception as e:
            conn.rollback()
            print(f"Ошибка createCard: {e}")
        finally:
            conn.close()

    @Slot(int, str, str, str)
    def updateCard(self, card_id, term, translation, tag_name):
        conn = self.get_connection()
        try:
            cur = conn.cursor()
            cur.execute("UPDATE card SET term=%s, translation=%s WHERE id=%s", (term, translation, card_id))
            cur.execute("DELETE FROM card_tag WHERE card_id=%s", (card_id,))
            
            if tag_name.strip():
                cur.execute("INSERT INTO tag (name) VALUES (%s) ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name RETURNING id", 
                            (tag_name.strip(),))
                tag_id = cur.fetchone()[0]
                cur.execute("INSERT INTO card_tag (card_id, tag_id) VALUES (%s, %s)", (card_id, tag_id))
            
            conn.commit()
            cur.close()
            self.load_module_cards()
        except Exception as e:
            conn.rollback()
            print(f"Ошибка updateCard: {e}")
        finally:
            conn.close()

    @Slot(int)
    def deleteCard(self, card_id):
        conn = self.get_connection()
        try:
            cur = conn.cursor()
            cur.execute("DELETE FROM card WHERE id=%s", (card_id,))
            conn.commit()
            cur.close()
            self.load_module_cards()
        except Exception as e:
            conn.rollback()
            print(f"Ошибка deleteCard: {e}")
        finally:
            conn.close()
