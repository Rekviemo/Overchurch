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
from build_part1_combat_rooms import (Room, save, walker, wisp, fungus, prop, PEW, LECTERN, GATE,  # noqa: E402
                                      GAL_TILES, GAL_BG)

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
        fungus("f1", 4, 9), fungus("f2", 12, 41), fungus("f3", 31, 35), fungus("f4", 44, 25),
        prop("rubble_1", 22, 41, "rubble.png"),
        prop("cage", 30, 30, "cage.png", chain=40),
    ]
    save("drains_1", r, "drains", [1, 3],
         {"right": {"room": "drains_2", "spawn": "from_drains1"}}, entities,
         "Сток: спуск из Нижних галерей по уступам, внизу утопленники в воде, столб и полка со скамьёй. "
         "Тайник за треснувшей стеной справа вверху (воск).",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=DRAIN_BG, ledge_tile="ledge_broken")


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
        fungus("f1", 6, 18), fungus("f2", 33, 18), fungus("f3", 60, 10), fungus("f4", 92, 18),
        prop("rubble_1", 45, 18, "rubble.png"),
        prop("statue", 86, 18, "broken_statue.png", z=-1),
    ]
    save("drains_2", r, "drains", [3, 4],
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
    entities = [
        {"type": "spawn", "id": "from_drains2", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_deep", "x": 35, "y": 18},
        {"type": "gate", "id": "arena_gate", "x": 6, "y": 11, "w": 1, "h": 8, "open_if": "!hookman_fight"},
        {"type": "boss_hookman", "id": "hookman", "x": 28, "y": 18, "flag": "hookman", "hp": 24,
         "speaker": "hookman", "sprite": "res://assets/sprites/enemies/hookman/hookman.json",
         "arena": [7, 37], "start_x": 12, "start_event": "boss_hookman_start",
         "dialogue_before": "exp1_hookman_before", "dialogue_after": "exp1_hookman_after",
         "fade_event": "hookman_fades", "reward_flag": "drains_cleared"},
        {"type": "pickup", "id": "sluice_vessel", "x": 33, "y": 18, "max_health": 1, "message": "toast_health_up",
         "if": "hookman_defeated"},
        {"type": "use", "id": "to_deep", "x": 36, "y": 18, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "galleries_deep", "then_spawn": "from_drains", "if": "hookman_defeated"},
        prop("chain_l", 12, 11, "cage.png", chain=10),
    ]
    save("drains_3", r, "drains", [6, 4],
         {"left": {"room": "drains_2", "spawn": "from_drains3"}}, entities,
         "Шлюз: арена Багорщика (подбосс). После победы сосуд здоровья и проход наверх в Глубину галерей.",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=DRAIN_BG, ledge_tile="ledge_broken")


AREAS = {
    "drains": [drains_1, drains_2, drains_3],
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(AREAS)
    for n in names:
        for fn in AREAS[n]:
            fn()
    print("ok")
