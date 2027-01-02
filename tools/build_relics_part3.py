#!/usr/bin/env python3
"""Часть III расширения «реликвии»: три гири часов для хоров Певчего.

Запуск из корня проекта:  python3 tools/build_relics_part3.py
Пишет: aq_anchors (водовод с часовыми закладками, из Акведука), chapel_phases (часовня
трёх часов, из Часовни), orangery_1..2 (Оранжерея с камнем Отзвука, из Тихих садов).
Входы — в сборщиках старых комнат. Способности к этому времени: рывок, Зов, Нить.
"""
import json
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import Room, save, LECTERN, PEW, GATE, TILESET  # noqa: E402
from build_part2_combat_rooms import ARCHIVE_BG  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
GARDEN_BG = json.load(open(ROOT / "data/rooms/still_gardens.json"))["parallax"]
DOOR = "res://assets/sprites/props/church/door_closed.png"
SG = "res://assets/sprites/props/still_gardens/"
DARK = "#121118"


def weight(id_, x, y, flag, **kw):
    d = {"type": "pickup", "id": id_, "x": x, "y": y, "flag": flag, "relic": "weight", "message": "toast_" + flag}
    d.update(kw)
    return d


def sign(id_, x, y, key, **kw):
    d = {"type": "inspect", "id": id_, "x": x, "y": y, "inspect": key}
    d.update(kw)
    return d


def phase(id_, x, y, w, h, hour):
    """Плита, которая есть только в свой час (часовня трёх часов)."""
    return {"type": "gate", "id": id_, "x": x, "y": y, "w": w, "h": h, "style": "phase", "open_if": "!ch_%d" % hour,
            "one_way": h == 1}


# ================================================================ Водовод
def aq_anchors():
    """Водовод: колодец в три яруса, на каждый следующий — только Нитью, а закладки
    держат лишь в свой час. Луна (внизу) правит закладками к первому ярусу, глаз (на
    первом ярусе) — ко второму. Последняя закладка к гире требует обоих: луна на
    девяти, глаз на трёх. «Короткие» закладки (луна 3, глаз 6) уводят не туда."""
    r = Room(48, 46)
    r.box(13, 30, 34, 31)                # первый ярус (ноги 29)
    r.box(22, 18, 31, 19)                # второй ярус (ноги 17)
    r.plat(3, 10, 17)                    # полка за «глазом на шести»: семя (поручение Ивель)
    r.box(4, 6, 15, 7)                   # верхний уступ с гирей (ноги 5)
    ents = [
        {"type": "spawn", "id": "from_aq1", "x": 5, "y": 41},
        {"type": "use", "id": "to_aq1", "x": 3, "y": 41, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "aqueduct_1", "then_spawn": "from_anchors"},
        {"type": "spawn", "id": "from_ledge", "x": 10, "y": 5},
        {"type": "use", "id": "ledge_out", "x": 12, "y": 5, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "aqueduct_1", "then_spawn": "from_anchors"},
        {"type": "dial", "id": "d_moon", "x": 8, "y": 41, "icon": "moon", "start": 0,
         "hours": {"3": "aq1_h3", "9": "aq1_h9"}},
        {"type": "dial", "id": "d_eye", "x": 31, "y": 29, "icon": "eye", "start": 0,
         "hours": {"3": "aq2_h3", "6": "aq2_h6"}},
        {"type": "anchor", "id": "a_moon3", "x": 39, "y": 25, "on_if": "aq1_h3", "hint": [[3, 1]]},
        {"type": "anchor", "id": "a_moon9", "x": 10, "y": 25, "on_if": "aq1_h9", "hint": [[9, 1]]},
        {"type": "anchor", "id": "a_eye6", "x": 12, "y": 13, "on_if": "aq2_h6", "hint": [[6, 2]]},
        {"type": "anchor", "id": "a_eye3", "x": 35, "y": 13, "on_if": "aq2_h3", "hint": [[3, 2]]},
        {"type": "anchor", "id": "a_last", "x": 16, "y": 2, "on_if": "aq1_h9 aq2_h3", "hint": [[9, 1], [3, 2]]},
        sign("aq_note", 11, 41, "insp_aq_anchors"),
        weight("weight", 6, 5, "weight_aqueduct"),
        {"type": "pickup", "id": "seed_aq", "x": 6, "y": 16, "icon": "seed", "item": "ivel_seed", "message": "toast_seed", "reach_with": "dash,bell_call,thread", "if": "seal:time", "reach_flags": "aq2_h6"},
    ]
    save("aq_anchors", r, "aqueduct", [-12, -2], {}, ents,
         "Водовод: три яруса, на каждый — Нитью по часовым закладкам. Луна (пол) 3/9, глаз (первый ярус) 6/3; "
         "к гире — луна 9 и глаз 3. Выход с верхнего уступа — в Акведук.",
         background="#141619", parallax=ARCHIVE_BG)


# ================================================================ Часовня трёх часов
def chapel_phases():
    """Часовня трёх часов: плиты есть только в свой час (12, 4, 8). Все циферблаты
    связаны — одна стрелка на всех. Подъём к гире: решить, на каком уступе какой час."""
    r = Room(48, 46)
    r.box(2, 41, 6, 41)                  # приступок у двери
    r.box(24, 28, 31, 29)                # каменный уступ посередине (ноги 27)
    r.box(40, 16, 45, 17)                # каменный уступ справа (ноги 15)
    r.box(2, 8, 12, 9)                   # верхний уступ с гирей (ноги 7)
    ents = [
        {"type": "spawn", "id": "from_chapel", "x": 4, "y": 40},
        {"type": "use", "id": "to_chapel", "x": 3, "y": 40, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "chapel_1", "then_spawn": "from_phases"},
        {"type": "dial", "id": "d_floor", "x": 9, "y": 41, "group": "ch", "start": 1, "icon": "candle",
         "hours": {"0": "ch_0", "4": "ch_4", "8": "ch_8"}},
        {"type": "dial", "id": "d_mid", "x": 28, "y": 27, "group": "ch", "start": 1, "icon": "candle",
         "hours": {"0": "ch_0", "4": "ch_4", "8": "ch_8"}},
        {"type": "dial", "id": "d_right", "x": 43, "y": 15, "group": "ch", "start": 1, "icon": "candle",
         "hours": {"0": "ch_0", "4": "ch_4", "8": "ch_8"}},
        # С пола к среднему уступу: четыре часа.
        phase("p4_a", 13, 37, 5, 1, 4),
        phase("p4_b", 18, 32, 5, 1, 4),
        # Ложная дорога двенадцати: в тупик под потолком слева.
        phase("p0_a", 14, 30, 4, 1, 0),
        phase("p0_b", 6, 24, 5, 1, 0),
        # Со среднего вправо-вверх: восемь часов.
        phase("p8_a", 33, 23, 3, 1, 8),
        phase("p8_b", 37, 19, 3, 1, 8),
        # С правого уступа налево к гире: двенадцать.
        phase("p0_c", 32, 12, 5, 1, 0),
        phase("p0_d", 24, 10, 5, 1, 0),
        phase("p0_e", 15, 9, 5, 1, 0),
        sign("phases_note", 5, 40, "insp_chapel_phases"),
        {"type": "scripture", "id": "phases_rule", "x": 26, "y": 27, "scripture": "scr_chapel_hours", "prop": LECTERN},
        weight("weight", 4, 7, "weight_chapel"),
        {"type": "use", "id": "top_out", "x": 7, "y": 7, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "chapel_1", "then_spawn": "from_phases"},
    ]
    save("chapel_phases", r, "chapel", [-12, -6], {}, ents,
         "Часовня трёх часов: плиты фаз 12/4/8, связанные циферблаты на полу, среднем и правом уступах. "
         "Пол → 4 → средний уступ → 8 → правый уступ → 12 (и 4 у края) → гиря. Выход сверху — в Часовню.",
         background="#141218", parallax=ARCHIVE_BG)


# ================================================================ Оранжерея
def orangery_1():
    """Теплица: камень Отзвука. Решётку держит плита в другом конце — запиши, как
    встаёшь на плиту, и иди к решётке, пока призрак стоит."""
    r = Room(56, 23)
    r.clear(0, 14, 1, 18)                # вход слева
    r.clear(54, 14, 55, 18)              # выход справа
    r.box(20, 12, 34, 18)                # грядка-стена посередине: обход поверху
    r.plat(14, 19, 13)
    r.plat(35, 40, 13)
    r.plat(23, 31, 6)                    # подвесная полка над грядкой: семя (поручение Ивель)
    ents = [
        {"type": "spawn", "id": "from_gardens", "x": 3, "y": 18},
        {"type": "spawn", "id": "from_orangery2", "x": 52, "y": 18},
        {"type": "use", "id": "to_gardens", "x": 4, "y": 18, "prompt": "prompt_enter", "prop": DOOR,
         "then_room": "still_gardens", "then_spawn": "from_orangery"},
        {"type": "pickup", "id": "seed_orangery1", "x": 27, "y": 5, "icon": "seed", "item": "ivel_seed", "message": "toast_seed", "reach_with": "dash,bell_call,thread,echo", "if": "seal:time"},
        {"type": "echo_stone", "id": "stone", "x": 8, "y": 18},
        {"type": "weight_plate", "id": "plate", "x": 12, "y": 18, "flag": "or1_plate", "w": 2},
        {"type": "gate", "id": "door", "x": 50, "y": 13, "w": 1, "h": 6, "open_if": "or1_plate", "solve_flag": "orangery1_solved"},
        sign("stone_note", 6, 18, "insp_echo_stone"),
        {"type": "scripture", "id": "gardener", "x": 44, "y": 18, "scripture": "scr_orangery_gardener", "prop": LECTERN},
    ]
    save("orangery_1", r, "orangery", [-10, 1],
         {"right": {"room": "orangery_2", "spawn": "from_orangery1"}}, ents,
         "Оранжерея, теплица: камень Отзвука у входа, плита рядом, решётка в другом конце за грядкой. "
         "Записать шаг на плиту — призрак держит её 12 с, пока путник идёт к решётке.",
         background=DARK, tileset=TILESET, parallax=GARDEN_BG)


def orangery_2():
    """Оранжерея: решётку к гире держат две плиты — тяжёлая (ящик или призрак) и
    любая. Ящик наверху, на балконе; на балкон везёт подъёмник с плитой-противовесом.
    Порядок: призрак держит плиту подъёмника → наверх → столкнуть ящик на плиту
    внизу → новая запись: призрак встаёт на вторую плиту → пройти."""
    r = Room(56, 30)
    r.clear(0, 21, 1, 25)                # вход слева
    r.box(2, 25, 4, 25)                  # приступок
    r.box(24, 13, 53, 14)                # балкон (ноги 12)
    r.clear(24, 13, 27, 14)              # проём у края балкона: ящик падает вниз
    r.box(51, 15, 53, 25)                # стена ниши с гирей
    r.clear(51, 21, 53, 25)
    r.box(54, 25, 55, 25)
    r.plat(3, 9, 8)                      # полка под стеклом слева: семя, Нитью с подъёмника
    ents = [
        {"type": "spawn", "id": "from_orangery1", "x": 3, "y": 24},
        {"type": "anchor", "id": "a_glass", "x": 12, "y": 3},
        {"type": "pickup", "id": "seed_orangery2", "x": 5, "y": 7, "icon": "seed", "item": "ivel_seed", "message": "toast_seed", "reach_with": "dash,bell_call,thread,echo", "if": "seal:time"},
        {"type": "echo_stone", "id": "stone", "x": 8, "y": 25},
        {"type": "weight_plate", "id": "plate_lift", "x": 15, "y": 25, "flag": "or2_lift", "w": 2},
        {"type": "lift", "id": "lift", "x": 21, "y": 25, "w": 3, "to_y": 12, "mode": "ride", "speed": 3.5,
         "on_if": "or2_lift"},
        {"type": "crate", "id": "crate", "x": 40, "y": 12},
        {"type": "weight_plate", "id": "plate_heavy", "x": 26, "y": 25, "flag": "or2_heavy", "who": "weight", "w": 4},
        {"type": "weight_plate", "id": "plate_any", "x": 34, "y": 25, "flag": "or2_any", "w": 2},
        {"type": "gate", "id": "door", "x": 46, "y": 19, "w": 1, "h": 7, "open_if": "or2_heavy or2_any",
         "solve_flag": "orangery2_solved"},
        weight("weight", 52, 25, "weight_orangery"),
        sign("lift_note", 11, 25, "insp_orangery_lift"),
    ]
    save("orangery_2", r, "orangery", [-12, 1],
         {"left": {"room": "orangery_1", "spawn": "from_orangery2"}}, ents,
         "Оранжерея: плита подъёмника держит призрак, наверху ящик — столкнуть в проём на тяжёлую плиту, потом "
         "призрак на вторую плиту — решётка к гире.",
         background=DARK, tileset=TILESET, parallax=GARDEN_BG)


ALL = {"aq_anchors": aq_anchors, "chapel_phases": chapel_phases, "orangery_1": orangery_1, "orangery_2": orangery_2}

if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        ALL[name]()
    print("ok")
