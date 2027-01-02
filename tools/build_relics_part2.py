#!/usr/bin/env python3
"""Часть II расширения «реликвии»: три индекса для двери Сердца Архива.

Запуск из корня проекта:  python3 tools/build_relics_part2.py
Пишет: bindery_pages (подшивка страниц, из Переплётной), copyists_choir (певческая,
из квартала переписчиков), forgotten_1..3 (крыло «Забытые комнаты», из низа Архива).
Входы — в сборщиках старых комнат. Головоломки без врагов; для Колокольного зова
в комнате стоит свечник (wax_font): воск до полного.
"""
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import Room, save, LECTERN, PEW, GATE, TILESET  # noqa: E402
from build_part2_combat_rooms import ARCHIVE_BG  # noqa: E402

BOOKS = "res://assets/sprites/props/temple_hall/books.png"
CQ = "res://assets/sprites/props/copyists_quarter/"
CQ_TILES = "res://assets/sprites/tiles/copyists_quarter/tileset.json"
DARK = "#0f0e14"


def index(id_, x, y, flag, **kw):
    d = {"type": "pickup", "id": id_, "x": x, "y": y, "flag": flag, "relic": "index", "message": "toast_" + flag}
    d.update(kw)
    return d


def sign(id_, x, y, key, **kw):
    d = {"type": "inspect", "id": id_, "x": x, "y": y, "inspect": key}
    d.update(kw)
    return d


# ================================================================ Подшивочная
def bindery_pages():
    """Подшивка: четыре циферблата со значками — порядок страниц. Порядок выводится
    из трёх обрывков (один на полке, один за полой кладкой, один у входа)."""
    r = Room(56, 30)
    r.box(2, 25, 5, 25)                  # приступок у входа
    r.box(40, 22, 53, 25)                # помост с циферблатами (ноги 21)
    r.plat(34, 39, 23)                   # ступень на помост
    r.plat(8, 14, 20)                    # полки слева: к обрывку наверху
    r.plat(16, 22, 14)
    r.box(24, 8, 33, 9)                  # верхняя полка (ноги 7)
    # Тайник за полой кладкой справа вверху: третий обрывок.
    r.box(44, 2, 53, 12)
    r.clear(45, 7, 52, 11)
    r.box(44, 7, 44, 11, "B")
    r.plat(36, 43, 12)                   # карниз перед кладкой (ноги 11)
    r.plat(30, 35, 16)                   # ступень с пола к карнизу
    r.box(54, 14, 55, 21)                # стена у ниши индекса
    ents = [
        {"type": "spawn", "id": "from_bindery", "x": 4, "y": 24},
        {"type": "use", "id": "to_bindery", "x": 3, "y": 24, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "bindery_2", "then_spawn": "from_pages"},
        sign("page_a", 9, 25, "insp_page_a"),
        sign("page_b", 28, 7, "insp_page_b"),
        sign("page_c", 49, 11, "insp_page_c"),
        sign("pages_rule", 41, 21, "insp_pages_rule"),
        {"type": "wax_font", "id": "candles", "x": 18, "y": 25},
        {"type": "dial", "id": "d_fish", "x": 43, "y": 21, "flag": "pg_fish", "target": 1, "start": 6, "icon": "fish"},
        {"type": "dial", "id": "d_candle", "x": 45, "y": 21, "flag": "pg_candle", "target": 2, "start": 9, "icon": "candle"},
        {"type": "dial", "id": "d_key", "x": 47, "y": 21, "flag": "pg_key", "target": 3, "start": 0, "icon": "key"},
        {"type": "dial", "id": "d_bell", "x": 49, "y": 21, "flag": "pg_bell", "target": 4, "start": 11, "icon": "bell"},
        {"type": "gate", "id": "bars", "x": 51, "y": 16, "w": 1, "h": 6, "open_if": "pg_fish pg_candle pg_key pg_bell",
         "solve_flag": "pages_solved"},
        index("index", 53, 21, "index_pages"),
        {"type": "prop", "id": "books_1", "x": 26, "y": 7, "prop": BOOKS},
        {"type": "prop", "id": "books_2", "x": 12, "y": 25, "prop": BOOKS},
    ]
    save("bindery_pages", r, "bindery", [15, -4], {}, ents,
         "Подшивочная: четыре циферблата-страницы (рыба 1, свеча 2, ключ 3, колокол 4); три обрывка "
         "с условиями порядка — у входа, на верхней полке, за полой кладкой. Свечник для Зова.",
         background=DARK, tileset=TILESET, parallax=ARCHIVE_BG, hollow=[[44, y] for y in range(7, 12)])


# ================================================================ Певческая
def copyists_choir():
    """Певческая переписчиков: шкатулка играет пять нот, колокольчики развешаны
    вразнобой по ярусам. Повторить мелодию — откроется шкаф с индексом.
    Шестой колокольчик лишний."""
    r = Room(48, 30)
    r.plat(8, 14, 20)
    r.plat(18, 24, 15)
    r.plat(28, 34, 20)
    r.plat(30, 37, 10)
    r.plat(38, 44, 16)
    r.box(2, 9, 10, 10)                  # верхняя галерея слева (ноги 8)
    r.plat(12, 16, 11)
    r.plat(40, 45, 6)                    # полка под сводом: перо Мирона (поручение старика)
    ents = [
        {"type": "spawn", "id": "from_quarter", "x": 42, "y": 25},
        {"type": "use", "id": "to_quarter", "x": 44, "y": 25, "prompt": "prompt_enter",
         "prop": "res://assets/sprites/props/church/door_closed.png",
         "then_room": "copyists_quarter", "then_spawn": "from_choir"},
        {"type": "music_box", "id": "box", "x": 38, "y": 25, "melody": "hymn"},
        {"type": "pickup", "id": "miron_pen", "x": 43, "y": 5, "icon": "book", "item": "miron_pen", "message": "toast_miron_pen", "reach_with": "dash,bell_call", "if": "q_miron_noema"},
        {"type": "melody", "id": "hymn", "x": 24, "y": 25, "sequence": [4, 1, 3, 0, 2], "flag": "choir_hymn"},
        {"type": "tone_bell", "id": "b0", "x": 11, "y": 19, "note": 0, "melody": "hymn", "hang": 1},
        {"type": "tone_bell", "id": "b1", "x": 33, "y": 9, "note": 1, "melody": "hymn", "hang": 1},
        {"type": "tone_bell", "id": "b2", "x": 5, "y": 8, "note": 2, "melody": "hymn", "hang": 1},
        {"type": "tone_bell", "id": "b3", "x": 41, "y": 15, "note": 3, "melody": "hymn", "hang": 1},
        {"type": "tone_bell", "id": "b4", "x": 21, "y": 14, "note": 4, "melody": "hymn", "hang": 1},
        {"type": "tone_bell", "id": "b5", "x": 31, "y": 19, "note": 5, "melody": "hymn", "hang": 1},
        sign("choir_note", 35, 25, "insp_choir_note"),
        {"type": "gate", "id": "case", "x": 5, "y": 21, "w": 1, "h": 5, "open_if": "choir_hymn", "solve_flag": "choir_solved"},
        index("index", 3, 25, "index_choir"),
        {"type": "scripture", "id": "choir_rule", "x": 15, "y": 25, "scripture": "scr_choir_rule", "prop": LECTERN},
        {"type": "prop", "id": "desk", "x": 28, "y": 25, "prop": CQ + "copy_desk.png"},
    ]
    save("copyists_choir", r, "copyists_quarter", [2, 6], {}, ents,
         "Певческая переписчиков: шкатулка играет 5 нот, 6 колокольчиков на ярусах (размер = высота ноты). "
         "Мелодия 4-1-3-0-2 открывает шкаф с индексом.",
         background=DARK, tileset=CQ_TILES, parallax=ARCHIVE_BG)


# ================================================================ Забытые комнаты
def forgotten_1():
    """Немая: три медных колокольчика в стенах звенят от Зова по 10 секунд — нужно,
    чтобы звенели все три разом. Рядом с каждым — красный, его будить нельзя.
    Рычаг сбрасывает красные, свечник даёт воск."""
    r = Room(56, 23)
    r.box(2, 18, 5, 18)                  # приступок у входа
    r.clear(54, 14, 55, 18)              # выход вправо
    # Колокольчики в нишах: в потолке слева, в столбе посередине, в стене справа.
    r.box(14, 2, 24, 6)
    r.clear(16, 4, 17, 6)                # ниша медного A (видно снизу)
    r.clear(22, 4, 23, 6)                # ниша красного
    r.plat(6, 10, 15)                    # ступени к полке под медным A
    r.plat(11, 17, 11)
    r.box(30, 8, 33, 18)                 # столб
    r.clear(31, 11, 32, 13)              # ниша медного B
    r.plat(26, 29, 13)
    r.plat(34, 37, 13)
    r.box(44, 2, 53, 9)
    r.clear(48, 6, 49, 9)                # ниша медного C
    r.clear(52, 6, 53, 9)                # ниша красного
    r.plat(40, 47, 13)
    ents = [
        {"type": "spawn", "id": "from_halls", "x": 4, "y": 17},
        {"type": "spawn", "id": "from_forgotten2", "x": 52, "y": 18},
        {"type": "use", "id": "to_halls", "x": 3, "y": 17, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "archive_halls", "then_spawn": "from_forgotten"},
        {"type": "chime", "id": "c_a", "x": 16, "y": 7, "flag": "fg_a", "ring_time": 10},
        {"type": "chime", "id": "c_a_bad", "x": 22, "y": 7, "flag": "fg_bad", "bad": True},
        {"type": "chime", "id": "c_b", "x": 31, "y": 14, "flag": "fg_b", "ring_time": 10},
        {"type": "chime", "id": "c_b_bad", "x": 31, "y": 6, "flag": "fg_bad", "bad": True},
        {"type": "chime", "id": "c_c", "x": 48, "y": 10, "flag": "fg_c", "ring_time": 10},
        {"type": "chime", "id": "c_c_bad", "x": 52, "y": 10, "flag": "fg_bad", "bad": True},
        {"type": "wax_font", "id": "candles", "x": 8, "y": 18},
        {"type": "reset_lever", "id": "reset", "x": 11, "y": 18, "flags": ["fg_bad"], "lock_if": "forgotten1_solved"},
        sign("mute_note", 6, 18, "insp_forgotten_mute"),
        {"type": "gate", "id": "door", "x": 52, "y": 13, "w": 1, "h": 6, "open_if": "fg_a fg_b fg_c !fg_bad",
         "solve_flag": "forgotten1_solved"},
        {"type": "dial", "id": "stopped_clock", "x": 38, "y": 18, "flag": "fg_clock_unused", "target": 99,
         "start": 4, "icon": "moon", "fixed": True},
    ]
    save("forgotten_1", r, "forgotten", [9, 6], {"right": {"room": "forgotten_2", "spawn": "from_forgotten1"}}, ents,
         "Забытые комнаты, «Немая»: три медных колокольчика в нишах звенят от Зова по 10 с, нужны разом; "
         "красные будить нельзя (рычаг сброса). Остановленные часы «луна — четыре» — подсказка для третьей комнаты.",
         background=DARK, tileset=TILESET, parallax=ARCHIVE_BG)


def forgotten_2():
    """Перестановка: две плиты за ямой. Ящиков внизу два, но один уйдёт в яму, чтобы
    по ней прошёл второй. Третий ящик — на полке за полой кладкой (Колокольный зов)."""
    r = Room(48, 23)
    r.clear(0, 14, 1, 18)                # вход слева
    r.clear(46, 14, 47, 18)              # выход справа
    r.box(2, 18, 3, 18)                  # приступок
    r.clear(20, 19, 22, 20)              # яма 3×2: ящик проваливается, второй проходит сверху
    r.box(4, 11, 15, 12)                 # полка над входом (ноги 10)
    r.box(15, 5, 15, 10, "B")            # полая кладка: за ней ящик (ниша 6 рядов — ящик можно перепрыгнуть)
    r.box(4, 2, 15, 4)
    r.plat(19, 23, 14)                   # ступень к полке (ящик с полки падает мимо неё)
    ents = [
        {"type": "spawn", "id": "from_forgotten1", "x": 3, "y": 17},
        {"type": "spawn", "id": "from_forgotten3", "x": 44, "y": 18},
        {"type": "crate", "id": "crate_a", "x": 9, "y": 18},
        {"type": "crate", "id": "crate_b", "x": 14, "y": 18},
        {"type": "crate", "id": "crate_c", "x": 8, "y": 10},
        {"type": "weight_plate", "id": "plate_a", "x": 30, "y": 18, "flag": "fg2_a", "who": "weight", "w": 3},
        {"type": "weight_plate", "id": "plate_b", "x": 38, "y": 18, "flag": "fg2_b", "who": "weight", "w": 3},
        {"type": "wax_font", "id": "candles", "x": 26, "y": 18},
        sign("shift_note", 18, 18, "insp_forgotten_shift"),
        {"type": "gate", "id": "door", "x": 44, "y": 13, "w": 1, "h": 6, "open_if": "fg2_a fg2_b", "solve_flag": "forgotten2_solved"},
        {"type": "dial", "id": "stopped_clock", "x": 34, "y": 18, "flag": "fg_clock_unused2", "target": 99,
         "start": 9, "icon": "eye", "fixed": True},
    ]
    save("forgotten_2", r, "forgotten", [11, 6],
         {"left": {"room": "forgotten_1", "spawn": "from_forgotten2"},
          "right": {"room": "forgotten_3", "spawn": "from_forgotten2"}}, ents,
         "Забытые комнаты, «Перестановка»: яма 3×2 съедает один ящик, две плиты ждут двух других; третий ящик "
         "на полке за полой кладкой. Остановленные часы «глаз — девять».",
         background=DARK, tileset=TILESET, parallax=ARCHIVE_BG, hollow=[[15, y] for y in range(5, 11)])


def forgotten_3():
    """Указатель: три циферблата (луна, глаз, ключ). Время луны и глаза — на
    остановленных часах прежних комнат, время ключа — в записке здесь же."""
    r = Room(40, 23)
    r.clear(0, 14, 1, 18)
    r.box(26, 15, 37, 18)                # помост (ноги 14)
    r.plat(20, 25, 16)
    ents = [
        {"type": "spawn", "id": "from_forgotten2", "x": 3, "y": 18},
        {"type": "dial", "id": "d_moon", "x": 27, "y": 14, "flag": "fg3_moon", "target": 4, "start": 0, "icon": "moon"},
        {"type": "dial", "id": "d_eye", "x": 29, "y": 14, "flag": "fg3_eye", "target": 9, "start": 0, "icon": "eye"},
        {"type": "dial", "id": "d_key", "x": 31, "y": 14, "flag": "fg3_key", "target": 7, "start": 0, "icon": "key"},
        {"type": "scripture", "id": "closing_note", "x": 10, "y": 18, "scripture": "scr_forgotten_closing", "prop": LECTERN},
        sign("index_note", 24, 15, "insp_forgotten_index"),
        {"type": "gate", "id": "case", "x": 33, "y": 10, "w": 1, "h": 5, "open_if": "fg3_moon fg3_eye fg3_key",
         "solve_flag": "forgotten3_solved"},
        index("index", 35, 14, "index_forgotten"),
        {"type": "prop", "id": "books", "x": 16, "y": 18, "prop": BOOKS},
    ]
    save("forgotten_3", r, "forgotten", [13, 6], {"left": {"room": "forgotten_2", "spawn": "from_forgotten3"}}, ents,
         "Забытые комнаты, «Указатель»: циферблаты луна 4, глаз 9 (часы прежних комнат), ключ 7 (записка).",
         background=DARK, tileset=TILESET, parallax=ARCHIVE_BG)


ALL = {"bindery_pages": bindery_pages, "copyists_choir": copyists_choir,
       "forgotten_1": forgotten_1, "forgotten_2": forgotten_2, "forgotten_3": forgotten_3}

if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        ALL[name]()
    print("ok")
