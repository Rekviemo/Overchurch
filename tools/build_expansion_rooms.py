#!/usr/bin/env python3
"""Комнаты расширения (план: docs/EXPANSION.md).

Запуск из корня проекта:  python3 tools/build_expansion_rooms.py [область ...]
Пишет data/rooms/<id>.json для новых областей. Старые комнаты не трогает:
входы в новые области добавляются в их собственных сборщиках.

Клетка 16 px. Пол стандартной комнаты: ряды h-4..h-1, ноги на h-5.
Прыжок ~7 клеток вверх, ~8 клеток в длину с разбега; рывок +7 клеток.
"""
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part2_combat_rooms import ARCHIVE_BG, floater  # noqa: E402
from build_part1_combat_rooms import (Room, save, walker, wisp, fungus, prop, gear, PEW, LECTERN, GATE,  # noqa: E402
                                      GAL_TILES, GAL_BG, TOWER_BG, BT)

DRAIN_BG = [dict(l) for l in GAL_BG]
DRAIN_DARK = "#0c1116"


def drowned(id_, x, y, lurk=True, **kw):
    return walker(id_, x, y, kind="drowned", lurk=lurk, **kw)


# ================================================================ 1. Сточные ходы
def drains_1():
    """Сток: шахта вниз из Нижних галерей, на дне — коридор с утопленниками."""
    r = Room(60, 46)
    r.box(2, 10, 14, 11)                 # входная полка (ноги y=9)
    r.plat(16, 21, 15)
    r.plat(8, 13, 21)
    r.plat(17, 23, 27)
    r.plat(8, 14, 33)
    r.plat(8, 14, 37)                    # ступень с пола обратно наверх
    r.box(24, 41, 28, 41, "^")           # обломки решёток
    r.plat(29, 33, 36)
    r.box(34, 32, 37, 41)                # столб
    r.box(44, 41, 47, 41, "^")
    r.box(40, 26, 51, 27)                # верхняя полка справа: скамья
    r.plat(53, 57, 36)                   # с правого пола обратно к полке
    r.plat(52, 57, 31)
    r.plat(37, 40, 30)
    r.clear(58, 37, 59, 41)              # выход вправо внизу
    # Тайник: за треснувшей стеной в правом верхнем углу ниша с воском.
    r.box(46, 2, 57, 19)
    r.clear(47, 14, 56, 18)
    r.box(46, 14, 46, 18, "B")
    r.box(40, 19, 45, 19)                # карниз перед стеной (ноги y=18)
    r.plat(36, 39, 22)                   # ступень с полки к карнизу
    # Поручение Гаша: бочонок за полой кладкой внизу слева (после печати Порядка галереи съехали).
    r.box(2, 37, 7, 37)
    r.box(7, 38, 7, 41, "B")
    entities = [
        {"type": "spawn", "id": "from_galleries", "x": 7, "y": 9},
        {"type": "spawn", "id": "from_drains2", "x": 56, "y": 41},
        {"type": "use", "id": "to_galleries", "x": 3, "y": 9, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "lower_galleries", "then_spawn": "from_drains"},
        {"type": "rest_point", "id": "bench", "x": 47, "y": 25, "prop": PEW},
        {"type": "inspect", "id": "drain_marks", "x": 11, "y": 9, "inspect": "insp_drain_marks"},
        drowned("drowned_1", 20, 41),
        drowned("drowned_2", 40, 41),
        drowned("drowned_3", 52, 41, lurk=False),
        wisp("wisp_1", 18, 21),
        {"type": "pickup", "id": "drain_wax", "x": 53, "y": 18, "wax_max": 3, "message": "toast_wax_up"},
        {"type": "pickup", "id": "barrel_drains1", "x": 4, "y": 41, "icon": "barrel", "item": "gash_barrel", "message": "toast_barrel", "reach_with": "dash,bell_call", "if": "seal:order"},
        fungus("f1", 4, 9), fungus("f2", 12, 41), fungus("f3", 31, 35), fungus("f4", 44, 25),
        prop("rubble_1", 22, 41, "rubble.png"),
        prop("cage", 30, 30, "cage.png", chain=40),
    ]
    save("drains_1", r, "drains", [1, 3],
         {"right": {"room": "drains_2", "spawn": "from_drains1"}}, entities,
         "Сток: спуск из Нижних галерей по уступам, внизу утопленники в воде, столб и полка со скамьёй. "
         "Тайник за треснувшей стеной справа вверху (воск).",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=DRAIN_BG, ledge_tile="ledge_broken",
         hollow=[[7, y] for y in range(38, 42)])


def drains_2():
    """Затопленный коридор: длинный, низкий; ямы с обломками через рывок."""
    r = Room(100, 23)
    r.clear(0, 14, 1, 18)                # вход слева
    r.clear(98, 14, 99, 18)              # выход справа
    # Низкий свод над первой ямой: дугой не перелететь, только рывком.
    r.box(18, 2, 31, 10)
    r.box(21, 18, 27, 18, "^")
    # Мостки над водой, утопленники внизу.
    r.plat(36, 42, 13)
    r.plat(46, 52, 10)
    r.box(55, 11, 62, 12)               # каменный выступ
    r.box(40, 18, 44, 18, "^")
    r.box(66, 18, 71, 18, "^")
    r.box(76, 2, 84, 10)                 # второй низкий свод
    r.box(78, 18, 82, 18, "^")
    # Полая кладка (Колокольный зов): ниша сбоку от выступа.
    r.box(63, 2, 70, 12)
    r.clear(64, 7, 69, 10)
    r.box(63, 7, 63, 10, "B")
    r.plat(71, 75, 6)                    # полка в колодце между сводами (бочонок Гаша, Нитью)
    entities = [
        {"type": "spawn", "id": "from_drains1", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_drains3", "x": 96, "y": 18},
        {"type": "rest_point", "id": "bench", "x": 9, "y": 18, "prop": PEW},
        {"type": "scripture", "id": "sluice_log", "x": 13, "y": 18, "scripture": "scr_sluice_log", "prop": LECTERN},
        drowned("drowned_1", 35, 18),
        drowned("drowned_2", 50, 18),
        drowned("drowned_3", 64, 18),
        drowned("drowned_4", 88, 18, lurk=False),
        walker("acolyte_1", 58, 10),
        wisp("wisp_1", 48, 7),
        wisp("wisp_2", 70, 12),
        {"type": "pickup", "id": "hollow_wax", "x": 67, "y": 10, "wax_max": 3, "message": "toast_wax_up"},
        {"type": "anchor", "id": "a_shaft", "x": 73, "y": 2},
        {"type": "pickup", "id": "barrel_drains2", "x": 73, "y": 5, "icon": "barrel", "item": "gash_barrel", "message": "toast_barrel", "reach_with": "dash,bell_call,thread", "if": "seal:order"},
        fungus("f1", 6, 18), fungus("f2", 33, 18), fungus("f3", 60, 10), fungus("f4", 92, 18),
        prop("rubble_1", 45, 18, "rubble.png"),
        prop("statue", 86, 18, "broken_statue.png", z=-1),
    ]
    save("drains_2", r, "drains", [3, 5],
         {"left": {"room": "drains_1", "spawn": "from_drains2"},
          "right": {"room": "drains_3", "spawn": "from_drains2"}}, entities,
         "Затопленный коридор: два низких свода над ямами с обломками (только рывком), мостки, утопленники. "
         "Над каменным выступом — полая кладка (Колокольный зов), за ней воск.",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=DRAIN_BG, ledge_tile="ledge_broken",
         hollow=[[63, y] for y in range(7, 11)])


def drains_3():
    """Шлюз: арена Багорщика. После победы — лестница наверх в Глубину галерей."""
    r = Room(40, 23)
    r.clear(0, 14, 1, 18)
    r.plat(10, 14, 12)
    r.plat(26, 30, 12)
    r.box(34, 2, 37, 8)                  # шлюзовой затвор
    r.plat(4, 8, 6)                      # полка под сводом (бочонок Гаша)
    entities = [
        {"type": "spawn", "id": "from_drains2", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_deep", "x": 35, "y": 18},
        {"type": "spawn", "id": "from_sluice", "x": 22, "y": 18},
        {"type": "use", "id": "to_sluice", "x": 22, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "drains_sluice", "then_spawn": "from_drains3", "if": "hookman_defeated"},
        {"type": "gate", "id": "arena_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!hookman_fight"},
        {"type": "boss_hookman", "id": "hookman", "x": 28, "y": 18, "flag": "hookman", "hp": 32,
         "speaker": "hookman", "sprite": "res://assets/sprites/enemies/hookman/hookman.json",
         "arena": [7, 37], "start_x": 12, "start_event": "boss_hookman_start",
         "dialogue_before": "exp1_hookman_before", "dialogue_after": "exp1_hookman_after",
         "fade_event": "hookman_fades", "reward_flag": "drains_cleared"},
        {"type": "pickup", "id": "sluice_vessel", "x": 33, "y": 18, "max_health": 1, "message": "toast_health_up",
         "if": "hookman_defeated"},
        {"type": "use", "id": "to_deep", "x": 36, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "galleries_deep", "then_spawn": "from_drains", "if": "hookman_defeated"},
        prop("chain_l", 12, 11, "cage.png", chain=10),
        {"type": "pickup", "id": "barrel_drains3", "x": 6, "y": 5, "icon": "barrel", "item": "gash_barrel", "message": "toast_barrel", "reach_with": "dash", "if": "seal:order"},
    ]
    save("drains_3", r, "drains", [6, 5],
         {"left": {"room": "drains_2", "spawn": "from_drains3"}}, entities,
         "Шлюз: арена Багорщика (подбосс). После победы сосуд здоровья и проход наверх в Глубину галерей.",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=DRAIN_BG, ledge_tile="ledge_broken")


# ================================================================ 2. Противовесы
def counterweights_1():
    """Шахта противовесов: подъём к залу звонарей. Слева уступы, справа подъёмник."""
    r = Room(48, 69)
    r.clear(0, 60, 1, 64)                # вход слева внизу (из Глубины галерей)
    r.clear(46, 7, 47, 11)               # выход справа вверху
    # Левый подъём уступами.
    r.plat(4, 10, 59)
    r.plat(12, 18, 53)
    r.plat(4, 10, 47)
    r.plat(12, 18, 41)
    r.plat(4, 10, 35)
    r.plat(20, 26, 59)
    r.box(30, 54, 45, 55)                # площадка A (подъёмник)
    r.box(11, 30, 34, 31)                # площадка B: скамья
    r.box(40, 64, 44, 64, "^")
    # Верх: к выходу.
    r.plat(36, 42, 24)
    r.plat(26, 32, 18)
    r.plat(14, 20, 14)
    r.box(36, 12, 45, 13)                # площадка C у выхода
    # Келья противовесов: решётку открывает немой колокольчик (Колокольный зов).
    r.box(2, 2, 12, 11)
    r.clear(3, 6, 11, 10)
    entities = [
        {"type": "spawn", "id": "from_deep", "x": 4, "y": 64},
        {"type": "spawn", "id": "from_hall", "x": 43, "y": 11},
        {"type": "rest_point", "id": "bench", "x": 22, "y": 29, "prop": PEW},
        {"type": "lift", "id": "lift", "x": 36, "y": 53, "to_y": 29, "w": 3, "mode": "ride", "speed": 3.0},
        {"type": "gate", "id": "cell_gate", "x": 12, "y": 7, "w": 1, "h": 4, "open_if": "chime_cw"},
        {"type": "chime", "id": "chime_cw", "x": 22, "y": 6, "flag": "chime_cw", "hang": 2},
        {"type": "pickup", "id": "cw_vessel", "x": 6, "y": 10, "max_health": 1, "message": "toast_health_up"},
        {"type": "scripture", "id": "weights_note", "x": 28, "y": 29, "scripture": "scr_counterweights", "prop": LECTERN},
        walker("bearer_1", 30, 64, kind="bell_bearer"),
        walker("acolyte_1", 16, 29),
        walker("acolyte_2", 40, 53),
        wisp("wisp_1", 30, 15),
        wisp("wisp_2", 8, 40),
        gear("gear_1", 24, 50), gear("gear_2", 30, 24, big=False), gear("gear_3", 8, 22),
    ]
    save("counterweights_1", r, "counterweights", [1, -3],
         {"left": {"room": "galleries_deep", "spawn": "from_tower"},
          "right": {"room": "counterweights_2", "spawn": "from_shaft"}}, entities,
         "Шахта противовесов: два пути наверх (уступы слева, подъёмник справа), колокононосец внизу, скамья на "
         "средней площадке. Келья с сосудом за решёткой — немой колокольчик, только Колокольным зовом.",
         background="#14121a", parallax=TOWER_BG)


def counterweights_2():
    """Зал звонарей: арена «Двое звонарей», за ней проход в колокольню."""
    r = Room(60, 23)
    r.clear(0, 14, 1, 18)
    r.clear(58, 14, 59, 18)
    r.plat(14, 19, 12)
    r.plat(40, 45, 12)
    entities = [
        {"type": "spawn", "id": "from_shaft", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_tower", "x": 56, "y": 18},
        {"type": "spawn", "id": "from_scales", "x": 44, "y": 18},
        {"type": "use", "id": "to_scales", "x": 44, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "cw_scales", "then_spawn": "from_cw2", "if": "ringers_defeated"},
        {"type": "gate", "id": "arena_gate", "x": 7, "y": 11, "w": 1, "h": 8, "open_if": "!ringers_fight"},
        {"type": "gate", "id": "tower_gate", "x": 52, "y": 11, "w": 1, "h": 8, "open_if": "ringers_defeated"},
        {"type": "boss_ringers", "id": "ringers", "x": 34, "y": 18, "x2": 24, "flag": "ringers", "hp": 36,
         "speaker": "ringers", "arena": [8, 51], "start_x": 12, "start_event": "boss_ringers_start",
         "sprites": ["res://assets/sprites/enemies/ringer_elder/ringer_elder.json",
                     "res://assets/sprites/enemies/ringer_younger/ringer_younger.json"],
         "dialogue_before": "exp2_ringers_before", "dialogue_after": "exp2_ringers_after",
         "fade_event": "ringers_fade"},
        {"type": "scripture", "id": "ringers_pair", "x": 55, "y": 18, "scripture": "scr_ringers_pair", "prop": LECTERN,
         "if": "ringers_defeated"},
        gear("gear_1", 10, 8), gear("gear_2", 48, 8), gear("gear_3", 30, 6, big=False),
    ]
    save("counterweights_2", r, "counterweights", [3, -3],
         {"left": {"room": "counterweights_1", "spawn": "from_hall"},
          "right": {"room": "bell_tower", "spawn": "from_galleries"}}, entities,
         "Зал звонарей: подбосс «Двое звонарей». Решётка к колокольне открывается после победы.",
         background="#14121a", parallax=TOWER_BG)


# ================================================================ 3. Переплётная
BOOKS = "res://assets/sprites/props/temple_hall/books.png"


def press(id_, x, y, mark):
    return {"type": "switch", "id": id_, "x": x, "y": y, "flag": id_, "mark": mark, "lock_if": "press_solved"}


def bindery_1():
    """Переплётная: нижний цех, полая стена (Колокольный зов) и головоломка прессов."""
    r = Room(90, 46)
    r.clear(0, 36, 1, 41)                # вход слева (из Архива)
    r.clear(88, 6, 89, 11)               # выход справа вверху
    # Левый цех: стеллажи и полка с писанием.
    r.plat(12, 18, 36)
    r.plat(22, 28, 30)
    r.box(30, 24, 44, 25)                # полка: писание, воск
    r.plat(46, 52, 30)
    r.box(36, 41, 40, 41, "^")
    # Тайник за треснувшей стеной (мечом) в левом верхнем углу.
    r.box(2, 2, 12, 20)
    r.clear(3, 16, 11, 19)
    r.box(12, 16, 12, 19, "B")
    r.plat(13, 18, 24)
    # Перегородка: внизу полая кладка, только Колокольным зовом.
    r.box(60, 2, 61, 41)
    r.box(60, 36, 61, 41, "B")
    # Правый цех: прессы, решётка, подъём к выходу.
    r.plat(78, 84, 36)
    r.plat(80, 86, 30)
    r.plat(76, 81, 24)
    r.plat(76, 81, 18)
    r.box(82, 12, 87, 13)
    entities = [
        {"type": "spawn", "id": "from_halls", "x": 3, "y": 41},
        {"type": "spawn", "id": "from_loft", "x": 85, "y": 11},
        {"type": "rest_point", "id": "bench", "x": 8, "y": 41, "prop": PEW},
        {"type": "scripture", "id": "binders_rule", "x": 34, "y": 23, "scripture": "scr_binders_rule", "prop": LECTERN},
        {"type": "pickup", "id": "shelf_wax", "x": 42, "y": 23, "wax_max": 3, "message": "toast_wax_up"},
        {"type": "pickup", "id": "corner_vessel", "x": 6, "y": 19, "max_health": 1, "message": "toast_health_up"},
        press("press_i", 64, 41, "I"), press("press_ii", 68, 41, "II"), press("press_iii", 72, 41, "III"),
        {"type": "plate", "id": "press_hint", "x": 66, "y": 41, "text": "I · · III", "oy": -64},
        {"type": "gate", "id": "press_gate", "x": 75, "y": 34, "w": 1, "h": 8,
         "open_if": "press_i !press_ii press_iii", "solve_flag": "press_solved"},
        {"type": "prop", "id": "books_1", "x": 20, "y": 41, "prop": BOOKS},
        {"type": "prop", "id": "books_2", "x": 50, "y": 41, "prop": BOOKS},
        walker("scribe_1", 26, 41, kind="scribe"),
        walker("scribe_2", 48, 41, kind="scribe", dir=-1),
        walker("acolyte_1", 70, 41, hp=4),
        floater("pages_1", 34, 32), floater("pages_2", 54, 20, hp=3), floater("pages_3", 82, 22),
        wisp("wisp_1", 40, 18),
    ]
    save("bindery_1", r, "bindery", [10, 0],
         {"left": {"room": "archive_halls", "spawn": "from_heart"},
          "right": {"room": "bindery_2", "spawn": "from_press"}}, entities,
         "Переплётная: левый цех (переписчики, полка с писанием и воском, тайник за стеной B вверху слева), "
         "перегородка с полой кладкой внизу — только Колокольным зовом. Справа прессы: I и III нажать, II нет; "
         "решётка открывает подъём к выходу.",
         background="#16151b", parallax=ARCHIVE_BG, hollow=[[x, y] for x in (60, 61) for y in range(36, 42)])


def bindery_2():
    """Сушильня: высокий зал с развешанными листами; пол в шипах, подвижная площадка."""
    r = Room(48, 69)
    r.clear(0, 60, 1, 64)                # вход слева внизу
    r.clear(46, 7, 47, 11)               # выход справа вверху
    r.box(14, 64, 45, 64, "^")
    r.plat(6, 12, 59)
    r.box(36, 53, 45, 54)                # площадка со скамьёй
    r.plat(28, 34, 47)
    r.plat(18, 24, 41)
    r.plat(8, 14, 35)
    r.plat(18, 24, 29)
    r.plat(28, 34, 23)
    r.plat(36, 42, 17)
    r.box(38, 12, 45, 13)
    r.box(2, 14, 10, 15)                 # высокая ниша слева: дверь в Стеллажи (Нить)
    r.plat(14, 20, 24)
    entities = [
        {"type": "spawn", "id": "from_stacks", "x": 7, "y": 13},
        {"type": "door", "id": "to_stacks", "x": 4, "y": 13, "target_room": "stacks_1", "target_spawn": "from_bindery"},
        {"type": "anchor", "id": "sb_2", "x": 10, "y": 10},
        {"type": "spawn", "id": "from_press", "x": 4, "y": 64},
        {"type": "spawn", "id": "from_pages", "x": 37, "y": 52},
        {"type": "use", "id": "to_pages", "x": 37, "y": 52, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "bindery_pages", "then_spawn": "from_bindery"},
        {"type": "spawn", "id": "from_arena", "x": 43, "y": 11},
        {"type": "lift", "id": "drift", "x": 16, "y": 54, "to_x": 32, "w": 3, "mode": "loop", "speed": 2.4, "wait": 0.6},
        {"type": "rest_point", "id": "bench", "x": 41, "y": 52, "prop": PEW},
        {"type": "scripture", "id": "drying_list", "x": 38, "y": 52, "scripture": "scr_drying_list", "prop": LECTERN},
        walker("scribe_1", 44, 52, kind="scribe", dir=-1),
        floater("pages_1", 24, 44), floater("pages_2", 12, 30, hp=3), floater("pages_3", 34, 20),
        wisp("wisp_1", 20, 36), wisp("wisp_2", 38, 12),
    ]
    save("bindery_2", r, "bindery", [13, 0],
         {"left": {"room": "bindery_1", "spawn": "from_loft"},
          "right": {"room": "bindery_3", "spawn": "from_loft"}}, entities,
         "Сушильня: пол в шипах, через него — подвижная площадка к скамье; дальше зигзаг уступов наверх.",
         background="#16151b", parallax=ARCHIVE_BG)


def bindery_3():
    """Пресс: арена Переплётчика, дальше Сердце Архива."""
    r = Room(40, 23)
    r.clear(0, 14, 1, 18)
    r.clear(38, 14, 39, 18)
    r.plat(10, 15, 12)
    r.plat(26, 31, 12)
    entities = [
        {"type": "spawn", "id": "from_loft", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_heart", "x": 36, "y": 18},
        {"type": "gate", "id": "arena_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!binder_fight"},
        {"type": "gate", "id": "heart_gate", "x": 34, "y": 11, "w": 1, "h": 8, "open_if": "binder_defeated"},
        {"type": "boss_binder", "id": "binder", "x": 26, "y": 18, "flag": "binder", "hp": 34, "speaker": "binder",
         "sprite": "res://assets/sprites/enemies/binder/binder.json",
         "arena": [7, 33], "start_x": 12, "start_event": "boss_binder_start",
         "dialogue_before": "exp3_binder_before", "dialogue_after": "exp3_binder_after",
         "fade_event": "binder_fades"},
        {"type": "use", "id": "to_halls", "x": 36, "y": 18, "prompt": "prompt_enter",
         "prop": GATE,
         "then_room": "archive_halls", "then_spawn": "from_heart", "if": "binder_defeated"},
        # Дверь Сердца Архива: три индекса (Подшивочная, Певческая, Забытые комнаты).
        {"type": "relic_door", "id": "heart_door", "x": 37, "y": 2, "w": 2, "h": 17, "relic": "index",
         "need": ["index_pages", "index_choir", "index_forgotten"], "hint": "index_door_hint",
         "seen_flag": "saw_index_door", "open_if": "seal_memory_broken"},
        {"type": "scripture", "id": "heart_order", "x": 35, "y": 18, "scripture": "scr_heart_door", "prop": LECTERN,
         "if": "binder_defeated"},
    ]
    save("bindery_3", r, "bindery", [13, 3],
         {"left": {"room": "bindery_2", "spawn": "from_arena"},
          "right": {"room": "archive_heart", "spawn": "from_halls"}}, entities,
         "Пресс: подбосс Переплётчик. После победы открыта решётка к Сердцу Архива и дверь обратно в Архив.",
         background="#16151b", parallax=ARCHIVE_BG)


# ================================================================ 4. Стеллажи (после печати Памяти, Нить)
def stacks_1():
    """Стеллажи: левая шахта — только Нитью (закладки над каждым ярусом), внизу зал с тайником."""
    r = Room(60, 69)
    r.clear(58, 15, 59, 19)              # выход справа вверху
    for y in (55, 46, 37, 28, 19):
        r.plat(4, 11, y)
    r.box(12, 20, 57, 21)                # верхняя галерея
    r.box(12, 22, 13, 58)                # перегородка шахты (снизу проход)
    r.box(24, 64, 33, 64, "^")
    r.box(40, 40, 50, 41)                # высокая полка с сосудом
    r.plat(16, 22, 56)
    entities = [
        {"type": "spawn", "id": "from_bindery", "x": 6, "y": 64},
        {"type": "spawn", "id": "from_stacks2", "x": 55, "y": 19},
        {"type": "door", "id": "to_bindery", "x": 3, "y": 64, "target_room": "bindery_2", "target_spawn": "from_stacks"},
        {"type": "rest_point", "id": "bench", "x": 9, "y": 64, "prop": PEW},
        {"type": "anchor", "id": "s_1", "x": 8, "y": 44},
        {"type": "anchor", "id": "s_2", "x": 8, "y": 35},
        {"type": "anchor", "id": "s_3", "x": 8, "y": 26},
        {"type": "anchor", "id": "s_4", "x": 8, "y": 17},
        {"type": "anchor", "id": "s_5", "x": 8, "y": 53},
        {"type": "anchor", "id": "s_6", "x": 30, "y": 46},
        {"type": "anchor", "id": "s_7", "x": 38, "y": 36},
        {"type": "pickup", "id": "stacks_vessel", "x": 46, "y": 39, "max_health": 1, "message": "toast_health_up"},
        {"type": "scripture", "id": "shelf_marks", "x": 44, "y": 39, "scripture": "scr_shelf_marks", "prop": LECTERN},
        {"type": "prop", "id": "books_1", "x": 20, "y": 64, "prop": BOOKS},
        {"type": "prop", "id": "books_2", "x": 52, "y": 64, "prop": BOOKS},
        walker("scribe_1", 40, 64, kind="scribe"),
        floater("pages_1", 30, 56, hp=3), floater("pages_2", 26, 14), floater("pages_3", 46, 14, hp=3),
        wisp("wisp_1", 50, 52),
    ]
    save("stacks_1", r, "stacks", [11, -3],
         {"right": {"room": "stacks_2", "spawn": "from_stacks1"}}, entities,
         "Стеллажи: шахта слева — ярусы через 9 рядов, наверх только Нитью по закладкам. Внизу зал с "
         "переписчиком и высокой полкой (сосуд, писание) — тоже Нитью. Вверху галерея к выходу.",
         background="#141318", parallax=ARCHIVE_BG)


def stacks_2():
    """Провал между стеллажами: пол в шипах, через него — по закладкам. В конце читальня и спуск."""
    r = Room(80, 23)
    r.clear(0, 14, 1, 18)
    r.box(10, 18, 70, 18, "^")
    r.box(32, 14, 34, 18)
    r.box(56, 14, 58, 18)
    entities = [
        {"type": "spawn", "id": "from_stacks1", "x": 4, "y": 18},
        {"type": "spawn", "id": "from_reading", "x": 75, "y": 18},
        {"type": "anchor", "id": "g_1", "x": 15, "y": 8},
        {"type": "anchor", "id": "g_2", "x": 25, "y": 7},
        {"type": "anchor", "id": "g_3", "x": 42, "y": 8},
        {"type": "anchor", "id": "g_4", "x": 50, "y": 7},
        {"type": "anchor", "id": "g_5", "x": 64, "y": 8},
        floater("pages_1", 40, 12), floater("pages_2", 62, 12, hp=3),
        {"type": "pickup", "id": "reader_wax", "x": 72, "y": 18, "wax_max": 3, "message": "toast_wax_up"},
        {"type": "pickup", "id": "miron_book", "x": 57, "y": 13, "icon": "book", "item": "miron_book", "message": "toast_miron_book", "reach_with": "dash,bell_call,thread", "if": "q_miron_noema"},
        {"type": "scripture", "id": "last_reader", "x": 74, "y": 18, "scripture": "scr_last_reader", "prop": LECTERN},
        {"type": "use", "id": "to_reading", "x": 77, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "reading_rooms", "then_spawn": "from_halls"},
    ]
    save("stacks_2", r, "stacks", [13, -2],
         {"left": {"room": "stacks_1", "spawn": "from_stacks2"}}, entities,
         "Провал между стеллажами: шипы по всему полу, два каменных столба для передышки, через провал — Нитью. "
         "В конце воск, писание и спуск в Читальни (короткий путь).",
         background="#141318", parallax=ARCHIVE_BG)


# ================================================================ 5. Висячий акведук
GARDEN_DOOR = "res://assets/sprites/props/church/door_closed.png"


def aq_plate(id_, x, y, w, solid_after):
    return {"type": "gate", "id": id_, "x": x, "y": y, "w": w, "h": 1, "style": "phase",
            "open_if": "!aq_after" if solid_after else "aq_after"}


def aq_clock(id_, x, y):
    return {"type": "switch", "id": id_, "x": x, "y": y, "flag": "aq_after", "mark": "XII"}


def aqueduct_1():
    """Висячий акведук: длинный жёлоб с провалами в пустоту."""
    r = Room(100, 23)
    r.clear(98, 14, 99, 18)              # выход справа
    r.clear(20, 19, 25, 22)              # провал 6: прыжок
    r.clear(38, 19, 47, 22)              # провал 10: прыжок с рывком
    r.clear(60, 19, 73, 22)              # провал 14: только Нитью
    r.clear(84, 19, 88, 22)
    r.box(28, 8, 31, 9)                  # обломок свода
    # Ниша над последним пролётом: мост Отзвука (после печати Времени).
    r.box(91, 9, 97, 10)
    entities = [
        {"type": "spawn", "id": "from_gardens", "x": 5, "y": 18},
        {"type": "spawn", "id": "from_aq2", "x": 95, "y": 18},
        # Водовод: часовые закладки для Нити, гиря часов (хоры Певчего).
        {"type": "spawn", "id": "from_anchors", "x": 16, "y": 18},
        {"type": "use", "id": "to_anchors", "x": 16, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "aq_anchors", "then_spawn": "from_aq1"},
        {"type": "use", "id": "to_gardens", "x": 3, "y": 18, "prompt": "prompt_enter", "prop": GARDEN_DOOR,
         "then_room": "still_gardens", "then_spawn": "from_gallery"},
        {"type": "rest_point", "id": "bench", "x": 10, "y": 18, "prop": PEW},
        {"type": "anchor", "id": "aq_a1", "x": 66, "y": 9},
        {"type": "echo_bridge", "id": "aq_echo", "x": 80, "y": 18, "dx": 2, "dy": -9, "w": 10},
        {"type": "pickup", "id": "aq_vessel", "x": 94, "y": 8, "max_health": 1, "message": "toast_health_up"},
        {"type": "scripture", "id": "aq_flow", "x": 14, "y": 18, "scripture": "scr_aqueduct_flow", "prop": LECTERN},
        walker("acolyte_1", 33, 18, hp=4),
        walker("acolyte_2", 54, 18, hp=4),
        walker("acolyte_3", 78, 18, hp=4),
        floater("dust_1", 42, 12, hp=3), floater("dust_2", 66, 14, hp=3),
        wisp("wisp_1", 24, 12), wisp("wisp_2", 86, 12),
    ]
    save("aqueduct_1", r, "aqueduct", [-9, 0],
         {"right": {"room": "aqueduct_2", "spawn": "from_aq1"}}, entities,
         "Висячий акведук: провалы 6 (прыжок), 10 (рывок), 14 (только Нитью — закладка над провалом), 5. "
         "Ниша над последним пролётом — мост Отзвука (после печати Времени), сосуд.",
         background="#18171d", parallax=ARCHIVE_BG)


def aqueduct_2():
    """Водоподъём: часы переключают плиты «до/после», подъём к Галерее без часов."""
    r = Room(60, 46)
    r.clear(0, 37, 1, 41)                # вход слева внизу
    r.box(30, 30, 40, 31)                # средний уступ
    r.box(48, 12, 57, 13)                # верхний уступ: дверь в галерею
    r.plat(4, 10, 30)
    r.box(44, 41, 52, 41, "^")
    entities = [
        {"type": "spawn", "id": "from_aq1", "x": 3, "y": 41},
        {"type": "spawn", "id": "from_gallery", "x": 54, "y": 11},
        {"type": "use", "id": "to_gallery", "x": 56, "y": 11, "prompt": "prompt_enter", "prop": GARDEN_DOOR,
         "then_room": "hourless_gallery", "then_spawn": "from_gardens"},
        {"type": "rest_point", "id": "bench", "x": 8, "y": 41, "prop": PEW},
        aq_clock("aq_floor", 16, 41),
        aq_plate("ap1", 20, 36, 6, solid_after=False),
        aq_clock("aq_ledge", 38, 29),
        aq_plate("ap2", 42, 24, 6, solid_after=True),
        aq_plate("ap3", 34, 18, 6, solid_after=False),
        {"type": "anchor", "id": "aq_a2", "x": 44, "y": 10},
        {"type": "plate", "id": "aq_hint", "x": 13, "y": 41, "text": "после · до · после", "oy": -64},
        walker("acolyte_1", 34, 29, hp=4),
        floater("dust_1", 26, 20, hp=3),
        wisp("wisp_1", 12, 26),
    ]
    save("aqueduct_2", r, "aqueduct", [-8, -2],
         {"left": {"room": "aqueduct_1", "spawn": "from_aq2"}}, entities,
         "Водоподъём: часы (switch aq_after) переключают плиты. Внизу часы → плита ap1 (есть «после») → уступ, "
         "часы на уступе → ap2 («до») → ap3 («после», ударить часы ещё раз) → Нитью к верхнему уступу.",
         background="#18171d", parallax=ARCHIVE_BG)


# ================================================================ 6. Часовня маятников
NAVE_DOOR = "res://assets/sprites/props/church/door_closed.png"


def blade(id_, x, y, ln, phase=0.0, period=2.4, amp=0.9):
    return {"type": "pendulum_trap", "id": id_, "x": x, "y": y, "len": ln, "phase": phase, "period": period, "amp": amp}


def chapel_1():
    """Часовня маятников: длинный проход под качающимися грузами."""
    r = Room(100, 23)
    r.clear(98, 14, 99, 18)
    r.box(24, 18, 30, 18, "^")
    r.box(52, 18, 60, 18, "^")
    r.plat(52, 60, 12)                   # мостки над шипами
    r.box(70, 14, 73, 18)                # тумба
    r.box(84, 18, 89, 18, "^")
    # Ниша наверху справа: мост Отзвука (после печати Времени) — воск.
    r.box(88, 6, 97, 7)
    entities = [
        {"type": "spawn", "id": "from_nave", "x": 5, "y": 18},
        {"type": "spawn", "id": "from_arena", "x": 95, "y": 18},
        {"type": "use", "id": "to_nave", "x": 3, "y": 18, "prompt": "prompt_enter", "prop": NAVE_DOOR,
         "then_room": "eternal_nave", "then_spawn": "from_loft"},
        {"type": "rest_point", "id": "bench", "x": 10, "y": 18, "prop": PEW},
        # Часовня трёх часов: плиты по часам, гиря часов.
        {"type": "spawn", "id": "from_phases", "x": 16, "y": 18},
        {"type": "use", "id": "to_phases", "x": 16, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "chapel_phases", "then_spawn": "from_chapel"},
        {"type": "scripture", "id": "winders", "x": 14, "y": 18, "scripture": "scr_clock_winders", "prop": LECTERN},
        blade("b1", 20, 3, 13, 0.0),
        blade("b2", 34, 3, 13, 0.5),
        blade("b3", 44, 3, 13, 0.25, period=2.0),
        blade("b4", 56, 2, 8, 0.0, period=1.8, amp=1.1),
        blade("b5", 66, 3, 13, 0.6),
        blade("b6", 80, 3, 13, 0.1, period=2.0),
        {"type": "echo_bridge", "id": "ch_echo", "x": 73, "y": 13, "dx": 2, "dy": -7, "w": 12},
        {"type": "pickup", "id": "ch_wax", "x": 93, "y": 5, "wax_max": 3, "message": "toast_wax_up"},
        walker("acolyte_1", 40, 18, hp=4),
        walker("acolyte_2", 78, 18, hp=4),
        floater("dust_1", 58, 8, hp=3),
        wisp("wisp_1", 30, 10),
    ]
    save("chapel_1", r, "chapel", [-9, -4],
         {"right": {"room": "chapel_2", "spawn": "from_chapel"}}, entities,
         "Часовня маятников: шесть качающихся грузов над проходом, шипы, мостки, тумба. "
         "Наверху справа ниша — мост Отзвука с тумбы (после печати Времени), воск.",
         background="#18171d", parallax=ARCHIVE_BG)


def chapel_2():
    """Часы: арена Часового хода — машины во всю стену, которая держит время Храма.
    После победы — дверь на хоры к Певчему."""
    r = Room(56, 30)
    r.clear(0, 21, 1, 25)
    r.plat(7, 13, 21)                    # мостки со стопором слева (ноги y=20)
    r.plat(43, 49, 21)                   # и справа
    entities = [
        {"type": "spawn", "id": "from_chapel", "x": 3, "y": 25},
        {"type": "spawn", "id": "from_loft", "x": 52, "y": 25},
        {"type": "gate", "id": "arena_gate", "x": 2, "y": 18, "w": 1, "h": 8, "open_if": "!pendulum_fight"},
        {"type": "boss_clockwork", "id": "pendulum", "x": 28, "y": 25, "flag": "pendulum", "hp": 42,
         "speaker": "pendulum", "pins": [[-18, -6], [18, -6], [0, 0]],
         "arena": [3, 52], "start_x": 8, "start_event": "boss_pendulum_start",
         "dialogue_before": "exp6_pendulum_before", "dialogue_after": "exp6_pendulum_after",
         "fade_event": "pendulum_stops"},
        # Хоры Певчего: три гири часов (Водовод, Часовня трёх часов, Оранжерея).
        {"type": "relic_door", "id": "loft_door", "x": 50, "y": 2, "w": 2, "h": 24, "relic": "weight",
         "need": ["weight_aqueduct", "weight_chapel", "weight_orangery"], "hint": "weight_door_hint",
         "seen_flag": "saw_weight_door", "open_if": "seal_time_broken"},
        {"type": "scripture", "id": "loft_order", "x": 47, "y": 25, "scripture": "scr_loft_door", "prop": LECTERN,
         "if": "pendulum_defeated"},
        {"type": "use", "id": "to_loft", "x": 53, "y": 25, "prompt": "prompt_enter", "prop": NAVE_DOOR,
         "then_room": "singer_loft", "then_spawn": "from_nave", "if": "pendulum_defeated"},
    ]
    save("chapel_2", r, "chapel", [-9, -6],
         {"left": {"room": "chapel_1", "spawn": "from_arena"}}, entities,
         "Часы: подбосс Часовой ход (машина во всю стену: маятник-лезвие, зубья из пола, молоты, стрелка). "
         "Уязвим, только когда все три стопора (мостки слева и справа, пол под маятником) поставлены разом. "
         "После победы дверь на хоры.",
         background="#18171d", parallax=ARCHIVE_BG)


# ================================================================ 7. Ступени Выхода
EXIT_DOOR = "res://assets/sprites/props/church/door_open.png"


def exit_steps_1():
    """Ступени: всё, чему научился путник, по очереди. Рывок, зов, отзвук, Нить, затем бой."""
    r = Room(120, 23)
    r.clear(118, 14, 119, 18)
    # 1. Низкий свод над шипами — рывок.
    r.box(12, 2, 24, 13)
    r.box(15, 18, 21, 18, "^")
    # 2. Полая кладка во всю высоту — Колокольный зов.
    r.box(30, 2, 31, 18, "B")
    # 3. Провал 21 клетка — только мост Отзвука.
    r.clear(37, 19, 57, 22)
    # 4. Стена в 11 рядов — Нитью через верх.
    r.box(64, 8, 70, 18)
    # 5. Зал испытания: маятники и враги.
    r.box(96, 13, 100, 18)
    entities = [
        {"type": "spawn", "id": "from_nave", "x": 5, "y": 18},
        {"type": "spawn", "id": "from_arena", "x": 115, "y": 18},
        {"type": "use", "id": "to_nave", "x": 3, "y": 18, "prompt": "prompt_enter", "prop": EXIT_DOOR,
         "then_room": "eternal_nave", "then_spawn": "from_exit"},
        {"type": "rest_point", "id": "bench", "x": 8, "y": 18, "prop": PEW},
        {"type": "plate", "id": "steps_hint", "x": 27, "y": 18, "text": "·  ·  ·", "oy": -64},
        {"type": "echo_bridge", "id": "steps_echo", "x": 36, "y": 18, "dx": 0.5, "dy": 0, "w": 22},
        {"type": "anchor", "id": "steps_a", "x": 67, "y": 4},
        {"type": "rest_point", "id": "bench_2", "x": 76, "y": 18, "prop": PEW},
        blade("b1", 86, 3, 13, 0.0, period=2.0),
        blade("b2", 106, 3, 13, 0.5, period=2.0),
        walker("acolyte_1", 90, 18, hp=4),
        walker("bearer_1", 110, 18, kind="bell_bearer"),
        walker("scribe_1", 103, 12, kind="scribe"),
        floater("dust_1", 94, 8, hp=3),
        wisp("wisp_1", 84, 10), wisp("wisp_2", 112, 10),
        {"type": "scripture", "id": "steps_names", "x": 79, "y": 18, "scripture": "scr_steps_names", "prop": LECTERN},
    ]
    save("exit_steps_1", r, "exit_steps", [-9, -7],
         {"right": {"room": "exit_steps_2", "spawn": "from_steps"}}, entities,
         "Ступени Выхода: пять испытаний подряд — низкий свод с шипами (рывок), полая кладка во всю высоту "
         "(зов), провал 21 клетка (мост Отзвука), стена 11 рядов (Нить), зал с маятниками и врагами.",
         background="#141318", parallax=ARCHIVE_BG, hollow=[[x, y] for x in (30, 31) for y in range(2, 19)])


def exit_steps_2():
    """Порог: арена Стража порога. За ним — Выход."""
    r = Room(40, 23)
    r.clear(0, 14, 1, 18)
    r.plat(8, 13, 12)
    r.plat(26, 31, 12)
    entities = [
        {"type": "spawn", "id": "from_steps", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_exit", "x": 35, "y": 18},
        {"type": "gate", "id": "arena_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!threshold_fight"},
        {"type": "boss_threshold", "id": "threshold", "x": 28, "y": 18, "flag": "threshold", "hp": 40,
         "speaker": "threshold", "sprite": "res://assets/sprites/hero/hero.json",
         "arena": [7, 37], "start_x": 12, "start_event": "boss_threshold_start",
         "anchors": [[12, 6], [20, 5], [28, 6]],
         "dialogue_before": "exp7_threshold_before", "dialogue_after": "exp7_threshold_after",
         "fade_event": "threshold_fades"},
        {"type": "anchor", "id": "t_a1", "x": 12, "y": 6},
        {"type": "anchor", "id": "t_a2", "x": 20, "y": 5},
        {"type": "anchor", "id": "t_a3", "x": 28, "y": 6},
        {"type": "use", "id": "to_exit", "x": 36, "y": 18, "prompt": "prompt_enter", "prop": EXIT_DOOR,
         "then_room": "the_exit", "then_spawn": "from_nave", "if": "threshold_defeated"},
    ]
    save("exit_steps_2", r, "exit_steps", [-6, -7],
         {"left": {"room": "exit_steps_1", "spawn": "from_arena"}}, entities,
         "Порог: подбосс Страж порога (двойник путника). После победы — дверь к Выходу.",
         background="#141318", parallax=ARCHIVE_BG)


# ================================================================ 8. Затворённый город (секрет)
CITY_TILES = "res://assets/sprites/tiles/lantern_village/tileset.json"
CITY_BG = [
    {"texture": "res://assets/sprites/backgrounds/lantern_village/far.png", "scroll": [0.0, 0.0], "alpha": 0.35},
    {"texture": "res://assets/sprites/backgrounds/lantern_village/mid.png", "scroll": [0.3, 0.0], "alpha": 0.4},
]
LV = "res://assets/sprites/props/lantern_village/"


def house(id_, x, y):
    return {"type": "prop", "id": id_, "x": x, "y": y, "prop": LV + "house.png", "z": -2, "modulate": [0.55, 0.55, 0.65]}


def city_1():
    """Улица: дома с заколоченными окнами, утопленники-горожане. По крышам — тайник за кладкой."""
    r = Room(110, 23)
    r.clear(108, 14, 109, 18)            # выход вправо
    r.box(28, 15, 29, 18)                # завал на улице
    r.box(78, 18, 84, 18, "^")           # битое стекло
    r.plat(34, 40, 13)                   # на крыши
    r.plat(44, 52, 9)
    r.box(54, 9, 63, 10)                 # карниз
    r.box(64, 2, 76, 10)                 # чердак над улицей
    r.clear(66, 4, 75, 8)
    r.box(65, 4, 65, 8, "B")             # треснувшая кладка
    entities = [
        {"type": "spawn", "id": "from_cisterns", "x": 5, "y": 18},
        {"type": "spawn", "id": "from_city2", "x": 105, "y": 18},
        {"type": "use", "id": "to_cisterns", "x": 3, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "cistern_halls", "then_spawn": "from_city"},
        {"type": "rest_point", "id": "bench", "x": 9, "y": 18, "prop": PEW},
        house("house_1", 18, 18), house("house_2", 42, 18), house("house_3", 66, 18), house("house_4", 92, 18),
        {"type": "scripture", "id": "city_doors", "x": 46, "y": 18, "scripture": "scr_city_doors", "prop": LECTERN},
        {"type": "pickup", "id": "city_attic_wax", "x": 72, "y": 8, "wax_max": 3, "message": "toast_wax_up"},
        drowned("drowned_1", 24, 18), drowned("drowned_2", 52, 18),
        walker("acolyte_1", 70, 18, hp=5),
        walker("bearer_1", 96, 18, kind="bell_bearer"),
        wisp("wisp_1", 36, 10), wisp("wisp_2", 88, 12),
        floater("dust_1", 60, 13, hp=3),
        {"type": "prop", "id": "barrel_1", "x": 31, "y": 18, "prop": LV + "barrel.png"},
        {"type": "prop", "id": "crate_1", "x": 86, "y": 18, "prop": LV + "crate.png"},
    ]
    save("city_1", r, "sealed_city", [-5, 2],
         {"right": {"room": "city_2", "spawn": "from_city1"}}, entities,
         "Затворённый город, улица (секрет после трёх печатей, вход из Цистерн). Завал, битое стекло, "
         "утопленники-горожане. По крышам — чердак за треснувшей кладкой (зов): воск.",
         background="#0f1016", tileset=CITY_TILES, parallax=CITY_BG,
         hollow=[[65, y] for y in range(4, 9)])


def city_2():
    """Колодец и площадь: спуск по срубу колодца, внизу площадь — засада в три волны."""
    r = Room(84, 46)
    r.clear(0, 10, 1, 14)                # вход слева сверху
    r.box(2, 15, 8, 16)                  # входная полка (ноги y=14)
    r.plat(10, 15, 20)                   # уступы сруба лесенкой вправо-вниз,
    r.plat(18, 23, 26)                   # ни один не висит над другим
    r.plat(26, 31, 32)
    r.plat(34, 37, 37)
    r.box(20, 12, 28, 13)                # высокая полка с сосудом (рывком с входной)
    r.clear(82, 37, 83, 41)              # выход вправо внизу
    entities = [
        {"type": "spawn", "id": "from_city1", "x": 4, "y": 14},
        {"type": "spawn", "id": "from_city3", "x": 81, "y": 41},
        {"type": "rest_point", "id": "bench", "x": 30, "y": 41, "prop": PEW},
        {"type": "pickup", "id": "well_vessel", "x": 26, "y": 11, "max_health": 1, "message": "toast_health_up"},
        {"type": "scripture", "id": "well_names", "x": 22, "y": 11, "scripture": "scr_well_names", "prop": LECTERN},
        {"type": "gate", "id": "square_gate_l", "x": 40, "y": 34, "w": 1, "h": 8, "open_if": "!town_square_fight"},
        {"type": "gate", "id": "square_gate_r", "x": 80, "y": 34, "w": 1, "h": 8, "open_if": "!town_square_fight"},
        {"type": "ambush", "id": "town_square", "x": 60, "y": 41, "flag": "town_square", "start_x": 45,
         "title": "ambush_square_title", "done": "ambush_square_done",
         "waves": [
             [{"type": "acolyte", "x": 52, "y": 41, "hp": 4}, {"type": "acolyte", "x": 72, "y": 41, "hp": 4}],
             [{"type": "drowned", "x": 48, "y": 41}, {"type": "drowned", "x": 74, "y": 41},
              {"type": "candle_wisp", "x": 60, "y": 36}],
             [{"type": "bell_bearer", "x": 70, "y": 41}, {"type": "scribe", "x": 50, "y": 41},
              {"type": "enemy_floater", "x": 60, "y": 34, "hp": 3}],
         ]},
        house("house_1", 56, 41), house("house_2", 68, 41),
        wisp("wisp_1", 14, 22),
    ]
    save("city_2", r, "sealed_city", [-8, 2],
         {"left": {"room": "city_1", "spawn": "from_city2"}, "right": {"room": "city_3", "spawn": "from_square"}},
         entities,
         "Колодец и площадь: спуск по уступам сруба лесенкой; высокая полка с сосудом — рывком со входной полки. "
         "Внизу площадь за решётками: засада в три волны.",
         background="#0f1016", tileset=CITY_TILES, parallax=CITY_BG)


def city_3():
    """Ратуша: Безымянный. После победы — сосуд, писание и короткий путь в Цистерны."""
    r = Room(44, 23)
    r.clear(0, 14, 1, 18)
    r.plat(11, 16, 12)
    r.plat(28, 33, 12)
    entities = [
        {"type": "spawn", "id": "from_square", "x": 3, "y": 18},
        {"type": "gate", "id": "hall_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!nameless_fight"},
        {"type": "boss_nameless", "id": "nameless", "x": 33, "y": 18, "flag": "nameless", "hp": 44,
         "speaker": "nameless", "sprite": "res://assets/sprites/enemies/nameless/nameless.json",
         "arena": [7, 42], "start_x": 13, "start_event": "boss_nameless_start",
         "dialogue_before": "exp8_nameless_before", "dialogue_after": "exp8_nameless_after",
         "fade_event": "nameless_fades"},
        {"type": "pickup", "id": "hall_vessel", "x": 30, "y": 18, "max_health": 1, "message": "toast_health_up",
         "if": "nameless_defeated"},
        {"type": "scripture", "id": "city_hall", "x": 36, "y": 18, "scripture": "scr_city_hall", "prop": LECTERN,
         "if": "nameless_defeated"},
        {"type": "use", "id": "to_cisterns", "x": 40, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "cistern_halls", "then_spawn": "from_city", "if": "nameless_defeated"},
    ]
    save("city_3", r, "sealed_city", [-10, 3],
         {"left": {"room": "city_2", "spawn": "from_city3"}}, entities,
         "Ратуша: необязательный подбосс Безымянный. После победы — сосуд, писание и проход обратно в Цистерны.",
         background="#0f1016", tileset=CITY_TILES, parallax=CITY_BG)


AREAS = {
    "drains": [drains_1, drains_2, drains_3],
    "counterweights": [counterweights_1, counterweights_2],
    "bindery": [bindery_1, bindery_2, bindery_3],
    "stacks": [stacks_1, stacks_2],
    "aqueduct": [aqueduct_1, aqueduct_2],
    "chapel": [chapel_1, chapel_2],
    "exit_steps": [exit_steps_1, exit_steps_2],
    "city": [city_1, city_2, city_3],
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(AREAS)
    for n in names:
        for fn in AREAS[n]:
            fn()
    print("ok")
