#!/usr/bin/env python3
"""Часть I расширения «реликвии»: три языка колокола для люка колокольни.

Запуск из корня проекта:  python3 tools/build_relics_part1.py
Пишет: lamp_1..3 (крыло «Дом фонарщиков» под посёлком), drains_sluice (шлюзовая камера
за Багорщиком), cw_scales (весовая за Звонарями). Входы — в сборщиках старых комнат.

Головоломки без врагов. Ящики после выхода из комнаты встают на место: если ящик
застрял, достаточно выйти и вернуться (так и сказано на табличке у входа).
Проверка зеркал: python3 tools/beam_solve.py lamp_N [флаги].
"""
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import (Room, save, prop, fungus, gear, PEW, LECTERN, GATE,  # noqa: E402
                                      GAL_TILES, GAL_BG, TOWER_BG, BT, TILESET, BG)

LV = "res://assets/sprites/props/lantern_village/"
LV_TILES = "res://assets/sprites/tiles/lantern_village/tileset.json"
LAMP_BG = [
    {"texture": "res://assets/sprites/backgrounds/lantern_village/far.png", "scroll": [0.0, 0.0], "alpha": 0.35},
    {"texture": "res://assets/sprites/backgrounds/lower_galleries/mid.png", "scroll": [0.3, 0.0], "alpha": 0.6},
]
LAMP_DARK = "#0d0c10"
DRAIN_DARK = "#0c1116"


def tongue(id_, x, y, flag, **kw):
    d = {"type": "pickup", "id": id_, "x": x, "y": y, "flag": flag, "relic": "tongue", "message": "toast_" + flag}
    d.update(kw)
    return d


def sign(id_, x, y, key):
    return {"type": "inspect", "id": id_, "x": x, "y": y, "inspect": key}


# ================================================================ Дом фонарщиков
def lamp_1():
    """Сени: луч, два зеркала и ящик, который гасит свет."""
    r = Room(48, 23)
    r.clear(46, 14, 47, 18)              # выход вправо (за решёткой)
    r.box(2, 18, 6, 18)                  # приступок у входа: ящик не прижать к стене
    r.plat(13, 20, 13)                   # ступень к зеркалу наверху
    r.plat(14, 19, 9)                    # площадка у верхнего зеркала
    r.box(32, 19, 35, 20)                # яма под ящик (2 в глубину)
    r.clear(32, 19, 35, 20)
    r.box(36, 8, 45, 9)                  # высокий уступ с бубенцом (Нитью, после печати Памяти)
    ents = [
        {"type": "spawn", "id": "from_village", "x": 4, "y": 17},
        {"type": "spawn", "id": "from_lamp2", "x": 44, "y": 18},
        {"type": "use", "id": "to_village", "x": 3, "y": 17, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "lantern_village", "then_spawn": "from_lamphouse"},
        sign("lamp_rules", 8, 18, "insp_lamp_rules"),
        {"type": "light_beam", "id": "lamp", "x": 3, "y": 7, "dir": "right"},
        {"type": "mirror", "id": "m_top", "x": 16, "y": 7, "slant": "/"},
        {"type": "mirror", "id": "m_low", "x": 16, "y": 17, "slant": "/"},
        {"type": "crate", "id": "crate", "x": 26, "y": 18},
        {"type": "beam_target", "id": "eye", "x": 41, "y": 17, "flag": "lamp1_lit", "mode": "latch"},
        {"type": "gate", "id": "door", "x": 44, "y": 14, "w": 1, "h": 5, "open_if": "lamp1_lit", "solve_flag": "lamp1_solved"},
        {"type": "anchor", "id": "a_ledge", "x": 33, "y": 3},
        {"type": "pickup", "id": "bub_lamp1", "x": 42, "y": 7, "icon": "bubenets", "item": "bubenets", "message": "toast_bubenets", "reach_with": "dash,bell_call,thread"},
        {"type": "scripture", "id": "lamp_ledger", "x": 18, "y": 8, "scripture": "scr_lamp_ledger", "prop": LECTERN},
        prop("crate_a", 38, 18, LV + "crate.png"),
        prop("barrel", 10, 18, LV + "barrel.png"),
        {"type": "prop", "id": "lantern", "x": 24, "y": 4, "sprite": LV + "lantern_small.json", "oy": -10, "chain": 40},
    ]
    save("lamp_1", r, "lamphouse", [-6, 4],
         {"right": {"room": "lamp_2", "spawn": "from_lamp1"}}, ents,
         "Дом фонарщиков, сени. Луч из стены: верхнее зеркало вниз, нижнее вправо; ящик на полу "
         "гасит луч — столкнуть в яму. Приёмник открывает дверь.",
         background=LAMP_DARK, tileset=LV_TILES, parallax=LAMP_BG)


def lamp_2():
    """Стекольная: заслонка открывается одним приёмником и пропускает луч ко второму.
    Наверх к главному зеркалу везёт только противовес — ящик на плите, а ящик
    стоит прямо в нижнем луче. Порядок: ящик на плиту → наверх → зеркало на
    верхний глаз (заслонка) → зеркало вниз → спуститься → убрать ящик с луча →
    нижнее зеркало вправо."""
    r = Room(56, 30)
    r.clear(0, 21, 1, 25)                # вход слева
    r.clear(54, 21, 55, 25)              # выход справа
    r.box(2, 25, 8, 25)                  # приступок: ящик не упрётся в стену
    r.box(47, 25, 53, 25)                # приступок справа
    r.plat(15, 25, 14)                   # полка главного зеркала (ноги 13)
    r.box(2, 13, 4, 13)                  # кронштейн фонаря
    r.plat(35, 39, 11)                   # полка над подъёмником (бубенец)
    ents = [
        {"type": "spawn", "id": "from_lamp1", "x": 3, "y": 24},
        {"type": "spawn", "id": "from_lamp3", "x": 51, "y": 24},
        {"type": "light_beam", "id": "lamp", "x": 3, "y": 12, "dir": "right"},
        {"type": "mirror", "id": "m_main", "x": 20, "y": 12, "slant": "\\"},
        {"type": "mirror", "id": "m_floor", "x": 20, "y": 24, "slant": "/"},
        {"type": "beam_target", "id": "eye_top", "x": 20, "y": 3, "flag": "lamp2_shutter", "mode": "latch"},
        {"type": "beam_target", "id": "eye_far", "x": 50, "y": 24, "flag": "lamp2_lit", "mode": "latch"},
        {"type": "gate", "id": "shutter", "x": 36, "y": 19, "w": 1, "h": 7, "open_if": "lamp2_shutter",
         "blocks_beam": True},
        {"type": "gate", "id": "door", "x": 53, "y": 21, "w": 1, "h": 5, "open_if": "lamp2_lit", "solve_flag": "lamp2_solved"},
        {"type": "crate", "id": "crate", "x": 12, "y": 25},
        {"type": "weight_plate", "id": "plate", "x": 28, "y": 25, "flag": "lamp2_plate", "who": "weight"},
        {"type": "lift", "id": "counter", "x": 32, "y": 25, "w": 4, "to_y": 16, "mode": "ride",
         "on_if": "lamp2_plate", "speed": 3.0},
        sign("glass_note", 44, 25, "insp_lamp_glass"),
        {"type": "pickup", "id": "bub_lamp2", "x": 37, "y": 10, "icon": "bubenets", "item": "bubenets", "message": "toast_bubenets", "reach_with": "dash"},
        prop("bench", 46, 25, LV + "workbench.png"),
        {"type": "prop", "id": "lantern", "x": 28, "y": 4, "sprite": LV + "lantern_small.json", "oy": -10, "chain": 40},
    ]
    save("lamp_2", r, "lamphouse", [-4, 4],
         {"left": {"room": "lamp_1", "spawn": "from_lamp2"}, "right": {"room": "lamp_3", "spawn": "from_lamp2"}},
         ents,
         "Дом фонарщиков, стекольная. Заслонка с верхним глазом, противовес (ящик на плите) — "
         "подъёмник к главному зеркалу; ящик сам стоит в нижнем луче.",
         background=LAMP_DARK, tileset=LV_TILES, parallax=LAMP_BG)


def lamp_3():
    """Фонарная башенка: два фонаря, два глаза, общие зеркала. Дверь к языку открыта,
    пока горят оба глаза сразу и тёмен красный глаз под сводом. Прямой путь второго
    фонаря упирается в зеркало, нужное первому, — его ведут в обход, через верх."""
    r = Room(48, 30)
    r.clear(0, 21, 1, 25)                # вход слева
    r.box(2, 25, 6, 25)                  # приступок
    r.box(2, 15, 30, 16)                 # средний ярус (ноги 14)
    r.clear(17, 15, 20, 16)
    r.box(17, 15, 20, 15, "=")           # мостки над проёмом: луч проходит, путник стоит
    r.plat(13, 22, 20)                   # ступень с пола на мостки
    r.plat(33, 36, 14)                   # площадка у зеркала над правым краем яруса
    r.plat(33, 36, 8)                    # площадка у верхнего зеркала
    r.plat(38, 44, 8)                    # площадка у дальнего верхнего зеркала
    r.plat(37, 44, 14)                   # полка правого глаза
    r.plat(36, 42, 20)                   # ступень с пола справа
    r.box(2, 7, 9, 8)                    # ниша с языком (ноги 6), за дверью
    r.plat(11, 15, 11)                   # уступ перед нишей
    r.box(42, 3, 45, 3)                  # шкафчик над дальней площадкой: открыт, пока горит красный
    ents = [
        {"type": "spawn", "id": "from_lamp2", "x": 3, "y": 24},
        {"type": "light_beam", "id": "lamp_a", "x": 3, "y": 12, "dir": "right"},
        {"type": "light_beam", "id": "lamp_b", "x": 25, "y": 2, "dir": "down"},
        {"type": "mirror", "id": "m1", "x": 18, "y": 12, "slant": "/"},
        {"type": "mirror", "id": "m2", "x": 25, "y": 12, "slant": "/"},
        {"type": "mirror", "id": "m3", "x": 18, "y": 24, "slant": "/"},
        {"type": "mirror", "id": "m4", "x": 32, "y": 24, "slant": "\\"},
        {"type": "mirror", "id": "m5", "x": 32, "y": 12, "slant": "\\"},
        {"type": "mirror", "id": "m6", "x": 32, "y": 6, "slant": "\\"},
        {"type": "mirror", "id": "m7", "x": 41, "y": 6, "slant": "/"},
        {"type": "mirror", "id": "m8", "x": 41, "y": 24, "slant": "/"},
        {"type": "beam_target", "id": "eye_a", "x": 44, "y": 12, "flag": "lamp3_a", "mode": "hold"},
        {"type": "beam_target", "id": "eye_b", "x": 44, "y": 24, "flag": "lamp3_b", "mode": "hold"},
        {"type": "beam_target", "id": "eye_red", "x": 18, "y": 3, "flag": "lamp3_red", "mode": "hold", "red": True},
        {"type": "gate", "id": "door", "x": 10, "y": 3, "w": 1, "h": 4, "open_if": "lamp3_a lamp3_b !lamp3_red",
         "solve_flag": "lamp3_solved"},
        tongue("tongue", 4, 6, "tongue_lamp"),
        {"type": "gate", "id": "cupboard", "x": 42, "y": 4, "w": 1, "h": 4, "open_if": "lamp3_red"},
        {"type": "pickup", "id": "bub_lamp3", "x": 44, "y": 7, "icon": "bubenets", "item": "bubenets", "message": "toast_bubenets", "reach_with": "dash"},
        {"type": "scripture", "id": "lamp_last", "x": 8, "y": 25, "scripture": "scr_lamp_last", "prop": LECTERN},
        sign("tower_note", 26, 14, "insp_lamp_tower"),
    ]
    save("lamp_3", r, "lamphouse", [-2, 4],
         {"left": {"room": "lamp_2", "spawn": "from_lamp3"}}, ents,
         "Дом фонарщиков, башенка: два фонаря и восемь зеркал; дверь к языку открыта, пока горят оба "
         "глаза и тёмен красный.",
         background=LAMP_DARK, tileset=LV_TILES, parallax=LAMP_BG)


# ================================================================ Шлюзовая камера
def drains_sluice():
    """Шлюз: высокий колодец с водой. Верхний затвор (наверху) пускает воду, нижний
    (на полке над дном) её спускает. Язык висит под сводом — только с доски при
    полной воде, а полная — когда верхний открыт И нижний закрыт. Нижний вентиль
    уходит под воду, если верхний открыть раньше времени."""
    r = Room(60, 46)
    r.box(2, 10, 12, 11)                 # верхняя полка у входа (ноги 9)
    # Левая лестница уступов: обратный путь наверх при любой воде.
    for a, b, y in [(4, 10, 36), (8, 14, 31), (3, 9, 26), (8, 14, 21), (13, 18, 16)]:
        r.plat(a, b, y)
    r.box(44, 32, 57, 33)                # полка нижнего вентиля (ноги 31)
    r.plat(40, 44, 37)                   # ступень с дна к полке
    r.plat(34, 38, 31)                   # мостик посреди колодца
    r.box(31, 8, 37, 8)                  # карниз под сводом: язык
    r.box(20, 2, 26, 5)                  # свод с решётками (декор)
    r.box(48, 8, 57, 9)                  # дальний карниз (бубенец): с карниза языка — Нитью
    ents = [
        {"type": "spawn", "id": "from_drains3", "x": 5, "y": 9},
        {"type": "use", "id": "to_drains3", "x": 3, "y": 9, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "drains_3", "then_spawn": "from_sluice"},
        {"type": "water", "id": "pool", "x0": 2, "x1": 57, "bottom": 41,
         "levels": [["sluice_top sluice_shut", 14], ["sluice_top", 26], ["sluice_shut", 34], ["", 42]]},
        {"type": "float_plank", "id": "plank", "x": 21, "w": 6, "water": "pool"},
        {"type": "switch", "id": "valve_top", "x": 10, "y": 9, "flag": "sluice_top", "mark": "▲"},
        {"type": "switch", "id": "valve_low", "x": 52, "y": 31, "flag": "sluice_shut", "mark": "▼"},
        sign("sluice_board", 7, 9, "insp_sluice_board"),
        tongue("tongue", 34, 7, "tongue_drains"),
        {"type": "anchor", "id": "a_far", "x": 46, "y": 3},
        {"type": "pickup", "id": "bub_sluice", "x": 55, "y": 7, "icon": "bubenets", "item": "bubenets", "message": "toast_bubenets", "reach_with": "dash,bell_call,thread"},
        fungus("f1", 4, 9), fungus("f2", 55, 31), fungus("f3", 8, 35),
        prop("cage", 23, 6, "cage.png", chain=30),
    ]
    save("drains_sluice", r, "drains", [7, 5], {}, ents,
         "Шлюзовая камера за Багорщиком: вода на четырёх уровнях от двух вентилей, доска всплывает; "
         "язык под сводом достаётся только при полной воде.",
         background=DRAIN_DARK, tileset=GAL_TILES, parallax=[dict(l) for l in GAL_BG], ledge_tile="ledge_broken")


# ================================================================ Весовая
def cw_scales():
    """Весовая Противовесов: подъёмник к языку поедет только с тремя гирями-ящиками
    на трёх плитах. Два ящика на галерее (столкнуть в люки), третий внизу — он же
    ступенька на галерею, поэтому его ставят последним."""
    r = Room(64, 30)
    r.box(20, 18, 55, 19)                # галерея (ноги 17): с пола 8 рядов — только с ящика
    r.clear(25, 18, 27, 19)              # люк над плитой «запад» (3 клетки: ящику 2 — с запасом)
    r.clear(37, 18, 39, 19)              # люк над плитой «середина»
    r.box(2, 6, 12, 7)                   # ниша языка вверху слева (ноги 5)
    r.clear(5, 6, 9, 7)                  # в ней шахта подъёмника
    r.box(2, 25, 3, 25)                  # приступок у левой стены
    r.box(58, 25, 61, 25)                # приступок справа: ящик встаёт под край галереи
    ents = [
        {"type": "spawn", "id": "from_cw2", "x": 16, "y": 25},
        {"type": "use", "id": "to_cw2", "x": 14, "y": 25, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "counterweights_2", "then_spawn": "from_scales"},
        {"type": "crate", "id": "crate_floor", "x": 32, "y": 25},
        {"type": "crate", "id": "crate_w", "x": 31, "y": 17},
        {"type": "crate", "id": "crate_e", "x": 46, "y": 17},
        {"type": "weight_plate", "id": "plate_w", "x": 26, "y": 25, "w": 3, "flag": "cw_w_a", "who": "weight"},
        {"type": "weight_plate", "id": "plate_m", "x": 38, "y": 25, "w": 3, "flag": "cw_w_b", "who": "weight"},
        {"type": "weight_plate", "id": "plate_e", "x": 50, "y": 25, "flag": "cw_w_c", "who": "weight"},
        {"type": "lift", "id": "lift", "x": 7, "y": 25, "w": 4, "to_y": 5, "mode": "ride", "speed": 3.0,
         "on_if": "cw_w_a cw_w_b cw_w_c"},
        sign("scales_note", 18, 25, "insp_cw_scales"),
        tongue("tongue", 4, 5, "tongue_weights"),
        gear("g1", 58, 12), gear("g2", 22, 10, False), gear("g3", 44, 8),
    ]
    save("cw_scales", r, "counterweights", [1, -5], {}, ents,
         "Весовая: три плиты, три ящика (два на галерее над люками, один внизу — ступенька "
         "на галерею), подъёмник к нише с языком едет только с тремя гирями.",
         background="#0f0e12", tileset=TILESET, parallax=TOWER_BG)


ALL = {"lamp_1": lamp_1, "lamp_2": lamp_2, "lamp_3": lamp_3, "drains_sluice": drains_sluice, "cw_scales": cw_scales}

if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        ALL[name]()
    print("ok")
