#!/usr/bin/env python3
"""Сборка комнат части II из зоны механик: Лестница писцов, Архив, Сердце Архива.

Запуск из корня проекта:  python3 tools/build_part2_combat_rooms.py
Перезаписывает data/rooms/{archive_stairs,archive_halls,archive_heart}.json.
Хабы (copyists_quarter, reading_rooms) собирает тред интеграции.
"""
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import Room, save, walker, wisp, LECTERN, PEW, GATE  # noqa: E402

ARCHIVE_BG = [
    {"texture": "res://assets/sprites/backgrounds/temple_hall/far.png", "scroll": [0.0, 0.0], "alpha": 0.6},
    {"texture": "res://assets/sprites/backgrounds/temple_hall/mid.png", "scroll": [0.3, 0.0], "alpha": 0.6},
    {"texture": "res://assets/sprites/backgrounds/temple_hall/near.png", "scroll": [0.85, 0.0], "alpha": 0.8},
    {"texture": "res://assets/sprites/backgrounds/temple_hall/fg.png", "scroll": [1.25, 0.0], "z": 10},
]


def floater(id_, x, y, hp=2, speed=1.6):
    return {"type": "enemy_floater", "id": id_, "x": x, "y": y, "hp": hp, "speed": speed}


# ---------------------------------------------------------------- archive_stairs
def archive_stairs():
    r = Room(40, 46)
    r.box(0, 10, 14, 11)                         # верхняя площадка от Подворья
    # Ступени вправо-вниз. Последней (у площадки) нет: под пролётом
    # должен оставаться проход к нижнему маршу (раньше там был тупик).
    for i in range(7):
        r.box(15 + 2 * i, 12 + 2 * i, 16 + 2 * i, 13 + 2 * i)
    r.box(31, 28, 37, 29)                        # площадка
    # Нижний марш влево-вниз — деревянные ступени ('='): по ним спускаются,
    # а внизу под ними проходят вправо к выходу.
    for i in range(5):
        r.box(29 - 2 * i, 30 + 2 * i, 30 - 2 * i, 30 + 2 * i, "=")
    r.clear(38, 36, 39, 41)                      # выход вправо внизу
    entities = [
        {"type": "spawn", "id": "from_court", "x": 5, "y": 9},
        {"type": "spawn", "id": "from_halls", "x": 36, "y": 41},
        {"type": "door", "id": "to_court", "x": 2, "y": 9, "target_room": "church_court", "target_spawn": "from_archive"},
        {"type": "trigger", "id": "descent", "x": 10, "y": 9, "w": 1, "h": 3, "dialogue": "part2_01_archive_stairs"},
        floater("pages_1", 24, 20),
        floater("pages_2", 12, 36),
        floater("pages_3", 33, 38),
        walker("scribe_1", 34, 27, kind="scribe"),
    ]
    save("archive_stairs", r, "archive_stairs", [7, 0],
         {"right": {"room": "archive_halls", "spawn": "from_stairs"}}, entities,
         "Лестница писцов: спуск из архива Подворья в Архив, вихри страниц.",
         background="#17161c", parallax=ARCHIVE_BG)


# ---------------------------------------------------------------- archive_halls
def archive_halls():
    r = Room(120, 69)
    r.clear(0, 8, 1, 13)                         # выход влево к лестнице
    r.box(0, 14, 50, 15)                         # верхняя галерея
    r.plat(52, 57, 30)
    r.plat(58, 63, 24)
    r.plat(52, 57, 18)
    r.box(106, 9, 117, 10)                       # верхний карниз (Нить)
    # Средний ярус: пол с проёмом под подъёмник, низкие стеллажи.
    r.box(2, 36, 58, 37)
    r.box(63, 36, 117, 37)
    for x in (70, 86, 100):
        r.box(x, 32, x + 1, 35)
    r.clear(118, 30, 119, 35)                    # выход вправо к Сердцу
    # Тайник за стеной 'B' на среднем ярусе слева.
    r.box(2, 29, 8, 29)
    r.box(8, 30, 8, 35, "B")
    # Нижний ярус: головоломка каталога и ниша с книгой героя.
    r.box(13, 57, 14, 57)
    r.box(2, 56, 14, 56)
    entities = [
        {"type": "spawn", "id": "from_stairs", "x": 4, "y": 13},
        {"type": "spawn", "id": "from_quarter", "x": 22, "y": 13},
        {"type": "spawn", "id": "from_reading", "x": 34, "y": 13},
        {"type": "spawn", "id": "from_heart", "x": 115, "y": 35},
        # Забытые комнаты: крыло головоломок (индекс для двери Сердца Архива).
        {"type": "spawn", "id": "from_forgotten", "x": 112, "y": 64},
        {"type": "use", "id": "to_forgotten", "x": 112, "y": 64, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "forgotten_1", "then_spawn": "from_halls"},
        {"type": "rest_point", "id": "bench", "x": 10, "y": 13, "prop": PEW},
        {"type": "door", "id": "to_quarter", "x": 20, "y": 13, "target_room": "copyists_quarter", "target_spawn": "from_halls"},
        {"type": "door", "id": "to_reading", "x": 32, "y": 13, "target_room": "reading_rooms", "target_spawn": "from_halls"},
        floater("pages_1", 40, 26), floater("pages_2", 78, 28), floater("pages_3", 95, 50, hp=3),
        floater("pages_4", 30, 50),
        walker("acolyte_1", 92, 35, hp=3), walker("acolyte_2", 80, 64, hp=4),
        # Колокононосец здесь был не к месту (Архив — не колокольня): переписчики с чернилами.
        walker("scribe_1", 104, 64, kind="scribe"), walker("scribe_2", 66, 35, kind="scribe", dir=1),
        wisp("wisp_1", 60, 40),
        {"type": "pickup", "id": "vessel", "x": 4, "y": 35, "max_health": 1, "message": "toast_health_up"},
        # Нить (после печати Памяти): закладки ведут по воздуху зала к верхнему
        # карнизу у правой стены — с яруса его видно с самого начала.
        {"type": "anchor", "id": "bm_1", "x": 66, "y": 14},
        {"type": "anchor", "id": "bm_2", "x": 80, "y": 11},
        {"type": "anchor", "id": "bm_3", "x": 94, "y": 8},
        {"type": "anchor", "id": "bm_4", "x": 103, "y": 6},
        {"type": "pickup", "id": "high_wax", "x": 110, "y": 8, "wax_max": 3, "message": "toast_wax_up"},
        # Писания Архива, которые были написаны, но не стояли ни в одной комнате.
        {"type": "scripture", "id": "keeper_portrait", "x": 44, "y": 13, "scripture": "scr_chronicle_keeper_portrait",
         "prop": "res://assets/sprites/props/temple_hall/books.png"},
        {"type": "scripture", "id": "babel", "x": 60, "y": 23, "scripture": "scr_babel_nonsense",
         "prop": "res://assets/sprites/props/temple_hall/lectern.png"},
        {"type": "scripture", "id": "catalogue", "x": 42, "y": 64, "scripture": "scr_cipher_catalogue",
         "prop": "res://assets/sprites/props/temple_hall/lectern.png"},
        {"type": "npc", "id": "vedran", "x": 78, "y": 35, "dialogue": "part2_05_vedran_archive",
         "sprite": "res://assets/sprites/npc/vedran/vedran.json", "if": "!seal:memory"},
        {"type": "lift", "id": "lift", "x": 61, "y": 64, "w": 4, "to_y": 35, "mode": "ride", "speed": 3.5},
        # Головоломка каталога: выдвинуть книги II и III, не трогая I.
        {"type": "switch", "id": "cat_i", "x": 22, "y": 64, "flag": "cat_i", "mark": "I", "lock_if": "catalog_solved"},
        {"type": "switch", "id": "cat_ii", "x": 28, "y": 64, "flag": "cat_ii", "mark": "II", "lock_if": "catalog_solved"},
        {"type": "switch", "id": "cat_iii", "x": 34, "y": 64, "flag": "cat_iii", "mark": "III", "lock_if": "catalog_solved"},
        {"type": "plate", "id": "catalog_hint", "x": 18, "y": 64, "text": "· II · III ·", "oy": -60},
        {"type": "gate", "id": "catalog_gate", "x": 13, "y": 58, "w": 2, "h": 7,
         "open_if": "cat_ii cat_iii !cat_i", "solve_flag": "catalog_solved"},
        {"type": "use", "id": "own_book", "x": 6, "y": 64, "prompt": "prompt_read", "dialogue": "part2_04_own_book",
         "prop": LECTERN},
    ]
    save("archive_halls", r, "archive_halls", [7, 2],
         {"left": {"room": "archive_stairs", "spawn": "from_halls"},
          "right": {"room": "bindery_1", "spawn": "from_halls"}}, entities,
         "Архив: верхняя галерея с дверями в Квартал и Читальни, средний ярус со стеллажами и Ведраном, "
         "подъёмник, внизу головоломка каталога (книги II и III выдвинуть, I нет) и ниша с книгой героя.",
         background="#16151b", parallax=ARCHIVE_BG)


# ---------------------------------------------------------------- archive_heart
def archive_heart():
    r = Room(40, 23)
    r.clear(0, 13, 1, 18)                        # выход влево
    r.plat(10, 15, 13)
    r.plat(26, 31, 13)
    entities = [
        {"type": "spawn", "id": "from_halls", "x": 3, "y": 18},
        {"type": "gate", "id": "arena_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!archivist_fight"},
        {"type": "boss_archivist", "id": "archivist", "x": 30, "y": 18, "flag": "archivist", "hp": 38,
         "arena": [7, 37], "start_x": 9, "speaker": "archivist",
         "sprite": "res://assets/sprites/enemies/archivist/archivist.json",
         "anchors": [[12, 18], [22, 18], [34, 18], [12, 12], [28, 12]],
         "start_event": "boss_archivist_start",
         "dialogue_before": "part2_06_archivist_before", "dialogue_after": "part2_07_archivist_after"},
    ]
    save("archive_heart", r, "archive_heart", [15, 3],
         {"left": {"room": "bindery_3", "spawn": "from_heart"}}, entities,
         "Сердце Архива: Безликий архивариус. Решётка закрывает арену на время боя.",
         background="#141319", parallax=ARCHIVE_BG)


if __name__ == "__main__":
    archive_stairs()
    archive_halls()
    archive_heart()
    print("ok")
