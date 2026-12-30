#!/usr/bin/env python3
"""Сборка комнат части I из зоны механик: нижние галереи, колокольня, вершина.

Запуск из корня проекта:  python3 tools/build_part1_combat_rooms.py
Перезаписывает data/rooms/{lower_galleries,galleries_deep,bell_tower,bell_top}.json.
После правок запускать tools/validate_rooms.py.

Клетка 16 px. Прыжок героя ~7 клеток вверх, поэтому уступы для подъёма
стоят через 6 рядов. Комната не меньше экрана 40x23.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "rooms"

TILESET = "res://assets/sprites/tiles/temple_hall/tileset.json"
BG = [
    {"texture": "res://assets/sprites/backgrounds/temple_hall/far.png", "scroll": [0.0, 0.0], "alpha": 0.55},
    {"texture": "res://assets/sprites/backgrounds/temple_hall/mid.png", "scroll": [0.3, 0.0], "alpha": 0.5},
]
GATE = "res://assets/sprites/props/common/gate.png"
LECTERN = "res://assets/sprites/props/temple_hall/lectern.png"
PEW = "res://assets/sprites/props/temple_hall/pew.png"
ACOLYTE = "res://assets/sprites/enemies/acolyte/acolyte.json"
GAL = "res://assets/sprites/props/lower_galleries/"
BT = "res://assets/sprites/props/bell_tower/"
GAL_TILES = "res://assets/sprites/tiles/lower_galleries/tileset.json"
GAL_BG = [
    {"texture": "res://assets/sprites/backgrounds/lower_galleries/far.png", "scroll": [0.0, 0.0]},
    {"texture": "res://assets/sprites/backgrounds/lower_galleries/mid.png", "scroll": [0.3, 0.0]},
    {"texture": "res://assets/sprites/backgrounds/lower_galleries/near.png", "scroll": [0.85, 0.0]},
    {"texture": "res://assets/sprites/backgrounds/lower_galleries/fg.png", "scroll": [1.25, 0.0], "z": 10},
]
TOWER_BG = [
    {"texture": "res://assets/sprites/backgrounds/bell_tower/far.png", "scroll": [0.1, 0.4]},
    {"texture": "res://assets/sprites/backgrounds/bell_tower/mid.png", "scroll": [0.3, 0.45]},
    {"texture": "res://assets/sprites/backgrounds/bell_tower/near.png", "scroll": [0.85, 0.6]},
    {"texture": "res://assets/sprites/backgrounds/bell_tower/fg.png", "scroll": [1.25, 0.7], "z": 10},
]


def prop(id_, x, y, png, **kw):
    d = {"type": "prop", "id": id_, "x": x, "y": y, "prop": GAL + png if not png.startswith("res://") else png}
    d.update(kw)
    return d


def fungus(id_, x, y):
    return {"type": "prop", "id": id_, "x": x, "y": y, "sprite": GAL + "glow_fungus.json"}


def gear(id_, x, y, big=True):
    return {"type": "prop", "id": id_, "x": x, "y": y, "sprite": BT + ("gear_big.json" if big else "gear_small.json"),
            "anim": "spin", "z": -2}


class Room:
    def __init__(self, w: int, h: int):
        self.w, self.h = w, h
        self.g = [["." for _ in range(w)] for _ in range(h)]
        self.box(0, 0, w - 1, 1)            # потолок
        self.box(0, h - 4, w - 1, h - 1)    # пол
        self.box(0, 0, 1, h - 1)            # левая стена
        self.box(w - 2, 0, w - 1, h - 1)    # правая стена

    def box(self, x0, y0, x1, y1, c="#"):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.g[y][x] = c

    def clear(self, x0, y0, x1, y1):
        self.box(x0, y0, x1, y1, ".")

    def plat(self, x0, x1, y):
        self.box(x0, y, x1, y, "=")

    def lines(self):
        return ["".join(r) for r in self.g]


def walker(id_, x, y, hp=None, speed=None, kind="acolyte", **kw):
    """Наземный враг (enemy_foe.gd): acolyte, drowned, bell_bearer. Без hp/speed — по виду."""
    e = {"type": kind, "id": id_, "x": x, "y": y}
    if hp is not None:
        e["hp"] = hp
    if speed is not None:
        e["speed"] = speed
    e.update(kw)
    return e


def wisp(id_, x, y, **kw):
    """Восковой огонёк: x,y — клетка под ним, сам парит на 2U выше."""
    e = {"type": "candle_wisp", "id": id_, "x": x, "y": y}
    e.update(kw)
    return e


def save(rid, room, location, map_pos, exits, entities, note, background="#101118",
         tileset=TILESET, parallax=BG, ledge_tile=None, hollow=None):
    data = {
        "id": rid,
        "status": "draft",
        "note": note,
        "location": location,
        "map_pos": map_pos,
        "background": background,
        "tileset": tileset,
        "parallax": parallax,
        "map": room.lines(),
        "exits": exits,
        "entities": entities,
    }
    if ledge_tile:
        data["ledge_tile"] = ledge_tile
    if hollow:
        data["hollow"] = hollow
    (OUT / f"{rid}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


# ---------------------------------------------------------------- lower_galleries
def lower_galleries():
    r = Room(100, 46)
    r.box(0, 24, 20, 25)                     # входной уступ
    r.plat(22, 28, 30)
    r.plat(24, 31, 36)
    # Подъём в верхний зал (раньше — пустота): уступы к каменной полке слева,
    # на ней «Лёгкий шаг» (рывок). Справа — карниз и низкий лаз в толщу.
    r.plat(16, 22, 19)
    r.box(2, 14, 12, 15)
    r.plat(23, 28, 14)
    r.box(40, 14, 47, 15)
    r.plat(30, 37, 8)                        # верхний уступ: огонёк и вид на зал
    # Тайник под уступом: стена 'B' (3 удара).
    r.box(2, 26, 10, 33)
    r.box(10, 26, 10, 35)
    r.box(10, 36, 10, 41, "B")
    # Каменная толща, под ней низкий коридор.
    r.box(48, 2, 72, 33)
    # Лаз в толще: высота 4 клетки — дугой не перепрыгнуть, шипы на 6 клеток;
    # проходится только рывком. В конце — оплывшая свеча.
    r.clear(48, 10, 61, 13)
    r.box(51, 14, 56, 14, "^")
    r.box(40, 41, 44, 41, "^")
    # Расширение, тайник с возвратом: в толще камера за полой кладкой (Колокольный зов, часть II).
    r.plat(36, 47, 32)
    r.clear(50, 27, 60, 31)
    r.box(48, 27, 49, 31, "B")
    # Правый колодец: подъём к проходу, который откроется после Колокола.
    r.plat(76, 82, 36)
    r.plat(86, 92, 30)
    r.plat(78, 84, 24)
    r.plat(73, 97, 18)
    r.clear(98, 36, 99, 41)                  # выход вправо внизу
    entities = [
        {"type": "spawn", "id": "from_village", "x": 6, "y": 23},
        {"type": "spawn", "id": "from_deep", "x": 95, "y": 41},
        {"type": "spawn", "id": "from_deep_upper", "x": 93, "y": 17},
        {"type": "use", "id": "to_village", "x": 3, "y": 23, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "lantern_village", "then_spawn": "from_galleries"},
        {"type": "rest_point", "id": "bench", "x": 13, "y": 23, "prop": PEW},
        # Расширение: решётка стока вниз, в Сточные ходы (tools/build_expansion_rooms.py).
        {"type": "spawn", "id": "from_drains", "x": 21, "y": 41},
        {"type": "use", "id": "to_drains", "x": 19, "y": 41, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "drains_1", "then_spawn": "from_galleries"},
        walker("acolyte_1", 34, 41),
        walker("acolyte_2", 58, 41),
        walker("bearer_1", 84, 41, kind="bell_bearer"),
        {"type": "pickup", "id": "vessel", "x": 5, "y": 41, "max_health": 1, "message": "toast_health_up"},
        {"type": "pickup", "id": "light_step", "x": 6, "y": 13, "ability": "dash", "message": "toast_dash"},
        {"type": "pickup", "id": "wax_candle", "x": 59, "y": 13, "wax_max": 3, "message": "toast_wax_up"},
        {"type": "pickup", "id": "hollow_vessel", "x": 57, "y": 31, "max_health": 1, "message": "toast_health_up"},
        {"type": "scripture", "id": "quarry_tally", "x": 53, "y": 31, "scripture": "scr_quarry_tally", "prop": LECTERN},
        wisp("wisp_1", 34, 5),
        # Поручение ребёнка: бубенец на верхних мостках, рядом со свечным огоньком.
        {"type": "pickup", "id": "bub_galleries", "x": 33, "y": 7, "icon": "bubenets", "item": "bubenets", "message": "toast_bubenets", "reach_with": "-"},
        fungus("fungus_6", 10, 13), fungus("fungus_7", 42, 13),
        {"type": "gate", "id": "order_gate", "x": 80, "y": 14, "w": 2, "h": 4, "open_if": "seal:order"},
        {"type": "door", "id": "upper_passage", "x": 76, "y": 17, "target_room": "galleries_deep",
         "target_spawn": "from_upper", "if": "seal:order"},
        prop("rubble_1", 30, 41, "rubble.png"),
        prop("statue", 56, 41, "broken_statue.png", z=-1),
        prop("cage", 66, 37, "cage.png", chain=24),
        prop("rubble_2", 92, 41, "rubble.png", flip=True),
        fungus("fungus_1", 8, 23), fungus("fungus_2", 16, 41), fungus("fungus_3", 46, 41), fungus("fungus_4", 88, 41),
        fungus("fungus_5", 4, 41),
    ]
    save("lower_galleries", r, "lower_galleries", [0, 1],
         {"right": {"room": "galleries_deep", "spawn": "from_galleries"}}, entities,
         "Нижние галереи, вход из посёлка. Спуск, коридор со Служителями, тайник за стеной 'B' под уступом, "
         "подъём к «Лёгкому шагу» (рывок) и низкий лаз с шипами (только рывком) к оплывшей свече, "
         "наверху справа проход, который открывается после разрушения Колокола (печать Порядка).",
         tileset=GAL_TILES, parallax=GAL_BG, ledge_tile="ledge_broken",
         hollow=[[x, y] for x in (48, 49) for y in range(27, 32)])


# ---------------------------------------------------------------- galleries_deep
def galleries_deep():
    r = Room(80, 46)
    r.clear(0, 36, 1, 41)                    # выход влево внизу
    # Верхний ярус: логово Ведрана слева, дыра для подъёмника.
    r.box(2, 18, 16, 19)
    r.box(23, 18, 50, 19)
    r.box(54, 12, 79, 13)
    r.clear(78, 6, 79, 11)                   # выход вправо к колокольне
    r.box(50, 41, 54, 41, "^")
    r.plat(30, 36, 36)
    r.plat(40, 46, 30)
    # Звонница Ведрана (после печати Порядка): замурованная келья в верхнем углу,
    # решётку открывает немой колокольчик на ярусе — только Колокольным зовом.
    r.box(2, 2, 14, 11)
    r.clear(4, 6, 13, 9)
    r.clear(14, 6, 14, 9)
    r.plat(16, 22, 14)
    entities = [
        # Расширение: лестница из Шлюза (после Багорщика).
        {"type": "spawn", "id": "from_drains", "x": 64, "y": 41},
        {"type": "use", "id": "to_drains", "x": 62, "y": 41, "prompt": "prompt_enter", "prop": GATE,
         "then_room": "drains_3", "then_spawn": "from_deep", "if": "hookman_defeated"},
        {"type": "chime", "id": "chime_deep", "x": 30, "y": 17, "flag": "chime_deep", "hang": 2},
        {"type": "gate", "id": "vault_gate", "x": 14, "y": 6, "w": 1, "h": 4, "open_if": "chime_deep"},
        {"type": "pickup", "id": "vault_vessel", "x": 8, "y": 9, "max_health": 1, "message": "toast_health_up"},
        {"type": "spawn", "id": "from_galleries", "x": 3, "y": 41},
        {"type": "spawn", "id": "from_upper", "x": 62, "y": 11},
        {"type": "spawn", "id": "from_tower", "x": 76, "y": 11},
        {"type": "lift", "id": "lift", "x": 20, "y": 41, "w": 4, "to_y": 17, "mode": "ride", "speed": 3.5},
        {"type": "npc", "id": "vedran", "x": 8, "y": 17, "dialogue": "part1_06_vedran", "if": "!seal:order",
         "sprite": "res://assets/sprites/npc/vedran/vedran.json"},
        {"type": "npc", "id": "vedran_after", "x": 8, "y": 17, "dialogue": "part1_12_vedran_after", "if": "seal:order",
         "sprite": "res://assets/sprites/npc/vedran/vedran.json"},
        prop("notes_board", 11, 17, "notes_board.png", z=-2),
        prop("bedroll", 4, 17, "bedroll.png", z=-1),
        {"type": "scripture", "id": "vedran_notes", "x": 14, "y": 17, "scripture": "scr_apocrypha_vedran_seals",
         "prop": GAL + "camp_desk.png"},
        prop("rubble", 45, 41, "rubble.png"),
        prop("statue", 26, 17, "broken_statue.png", z=-1, flip=True),
        fungus("fungus_1", 10, 41), fungus("fungus_2", 60, 41), fungus("fungus_3", 36, 17), fungus("fungus_4", 74, 41),
        walker("acolyte_1", 34, 41),
        walker("bearer_1", 64, 41, kind="bell_bearer"),
        walker("acolyte_3", 40, 17),
        wisp("wisp_1", 50, 30),
        {"type": "door", "id": "back_upper", "x": 58, "y": 11, "target_room": "lower_galleries",
         "target_spawn": "from_deep_upper", "if": "seal:order"},
        {"type": "gate", "id": "tower_gate", "x": 70, "y": 8, "w": 2, "h": 4, "open_if": "knows_tower_path"},
    ]
    save("galleries_deep", r, "lower_galleries", [3, 1],
         {"left": {"room": "lower_galleries", "spawn": "from_deep"},
          "right": {"room": "counterweights_1", "spawn": "from_deep"}}, entities,
         "Глубина галерей: подъёмник на верхний ярус, логово Ведрана, решётка к колокольне "
         "(открывается после разговора с Ведраном, флаг knows_tower_path).",
         tileset=GAL_TILES, parallax=GAL_BG, ledge_tile="ledge_broken")


# ---------------------------------------------------------------- bell_tower
def bell_tower():
    r = Room(48, 115)
    r.clear(0, 104, 1, 110)                  # выход влево внизу
    r.box(31, 110, 35, 110, "^")
    # Средний ярус: сплошной пол с проёмом для подъёма и шахтой справа.
    r.box(2, 74, 19, 75)
    r.box(26, 74, 41, 75)
    # Шахта с подъёмником (короткий путь), засов внизу открывается изнутри.
    r.box(40, 76, 41, 106)
    # Нижняя половина: зигзаг уступов.
    for y, (a, b) in zip(range(104, 85, -6), [(6, 14), (18, 26), (28, 36), (16, 24)]):
        r.plat(a, b, y)
    # Подъём к проёму в среднем ярусе — под самим проёмом, где нет потолка.
    # Раньше последний уступ (4..12, y=80) был под низким потолком: прыжок
    # к площадке под проёмом упирался головой в пол яруса и не долетал.
    r.plat(19, 25, 81)
    r.plat(20, 25, 77)                       # под проёмом в среднем ярусе
    # Верхняя половина: зигзаг, два каменных уступа со Служителями.
    ups = [(30, 38, "="), (16, 26, "#"), (4, 12, "="), (16, 24, "="), (28, 40, "#"), (16, 24, "="), (4, 12, "="),
           (18, 26, "=")]
    for y, (a, b, c) in zip(range(68, 20, -6), ups):
        r.box(a, y, b, y, c)
    r.plat(20, 27, 20)
    # Вершина: пол с проёмом, тайник слева за стеной 'B'.
    r.box(2, 14, 19, 15)
    r.box(28, 14, 45, 15)
    r.plat(20, 27, 14)
    r.box(2, 7, 8, 7)
    r.box(8, 8, 8, 13, "B")
    # Полая кладка у правой стены над каменным уступом (y=44): ниша, которую
    # открывает только Колокольный зов (этап 2). Снаружи — обычный камень.
    r.box(41, 38, 45, 39)
    r.box(41, 40, 41, 43, "B")
    r.box(41, 44, 45, 44)
    hollow = [[41, y] for y in range(40, 44)]
    entities = [
        {"type": "spawn", "id": "from_galleries", "x": 4, "y": 110},
        {"type": "spawn", "id": "from_top", "x": 36, "y": 13},
        {"type": "scripture", "id": "ringers", "x": 12, "y": 110, "scripture": "scr_chronicle_ringers", "prop": LECTERN},
        {"type": "shortcut", "id": "shaft_gate", "x": 41, "y": 110, "h": 4, "open_side": "right"},
        {"type": "lift", "id": "shaft_lift", "x": 44, "y": 110, "w": 4, "to_y": 73, "mode": "ride", "speed": 4.5},
        {"type": "rest_point", "id": "bench", "x": 8, "y": 73, "prop": PEW},
        {"type": "scripture", "id": "tongueless", "x": 34, "y": 73, "scripture": "scr_paradox_tongueless_bell",
         "prop": LECTERN},
        walker("acolyte_1", 20, 61, hp=3, speed=1.2),
        walker("acolyte_2", 34, 43, hp=3, speed=1.4),
        walker("acolyte_3", 22, 97, hp=3, speed=1.4),
        wisp("wisp_1", 24, 80), wisp("wisp_2", 26, 32),
        {"type": "scripture", "id": "notes", "x": 14, "y": 13, "scripture": "scr_cipher_bell_notes", "prop": LECTERN},
        {"type": "pickup", "id": "vessel", "x": 4, "y": 13, "max_health": 1, "message": "toast_health_up"},
        {"type": "door", "id": "to_top", "x": 41, "y": 13, "target_room": "bell_top", "target_spawn": "from_tower"},
        # Люк к Колоколу: три языка малых колоколов (Дом фонарщиков, шлюз, весовая).
        {"type": "relic_door", "id": "hatch", "x": 37, "y": 2, "w": 2, "h": 12, "relic": "tongue",
         "need": ["tongue_lamp", "tongue_drains", "tongue_weights"], "hint": "tongue_door_hint",
         "seen_flag": "saw_tongue_door", "open_if": "seal_order_broken"},
        {"type": "scripture", "id": "hatch_order", "x": 33, "y": 13, "scripture": "scr_bell_hatch", "prop": LECTERN},
        gear("gear_1", 36, 58), gear("gear_2", 8, 40, big=False), gear("gear_3", 30, 92, big=False),
        gear("gear_4", 12, 24),
        {"type": "pickup", "id": "hollow_wax", "x": 44, "y": 43, "wax_max": 3, "message": "toast_wax_up"},
    ]
    save("bell_tower", r, "bell_tower", [5, -4],
         {"left": {"room": "counterweights_2", "spawn": "from_tower"}}, entities,
         "Колокольня: подъём, Служители на уступах, скамья на среднем ярусе, шахта с подъёмником и засовом "
         "(короткий путь вниз), тайник наверху за стеной 'B', писания звонарей, полая ниша у правой стены "
         "(Колокольный зов).", background="#131420",
         parallax=TOWER_BG, hollow=hollow)


# ---------------------------------------------------------------- bell_top
def bell_top():
    r = Room(40, 23)
    r.plat(13, 17, 15)
    r.plat(28, 32, 15)
    entities = [
        {"type": "spawn", "id": "from_tower", "x": 5, "y": 18},
        {"type": "door", "id": "down", "x": 3, "y": 18, "target_room": "bell_tower", "target_spawn": "from_top"},
        {"type": "gate", "id": "arena_gate", "x": 8, "y": 11, "w": 1, "h": 8, "open_if": "!bell_warden_fight"},
        {"type": "bell_warden", "id": "warden", "x": 30, "y": 18, "arena": [9, 37], "start_x": 13,
         "ceiling": 16, "bell_x": 22, "bell_y": 6, "hp": 36,
         "sprite": "res://assets/sprites/enemies/bell_warden/bell_warden.json",
         "bell_prop": BT + "great_bell.png",
         "dialogue_before": "part1_08_bell_warden_before", "dialogue_after": "part1_09_bell_warden_after",
         "chimes": [12, 17, 27, 33], "chime_drop": 10},
        # Механизм Колокола за ареной: шестерни крутятся весь бой (этап 2).
        gear("top_gear_1", 5, 9), gear("top_gear_2", 35, 7), gear("top_gear_3", 38, 12, big=False),
    ]
    save("bell_top", r, "bell_tower", [5, -5], {}, entities,
         "Вершина колокольни: Колокол и Хранитель. Решётка закрывает арену на время боя.", background="#15161f",
         parallax=TOWER_BG)


if __name__ == "__main__":
    lower_galleries()
    galleries_deep()
    bell_tower()
    bell_top()
    print("ok")
