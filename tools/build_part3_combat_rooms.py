#!/usr/bin/env python3
"""Сборка комнат части III из зоны механик: Галерея без часов и Хоры.

Запуск из корня проекта:  python3 tools/build_part3_combat_rooms.py
Перезаписывает data/rooms/{hourless_gallery,singer_loft}.json.
Сады, неф и Выход собирает тред интеграции.
"""
import sys
import pathlib

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import Room, save, wisp, LECTERN, PEW  # noqa: E402
from build_part2_combat_rooms import ARCHIVE_BG, floater  # noqa: E402


def phase(id_, x, y, w, solid_when_after):
    # Плита «до/после»: gate открыт (пропал), когда условие истинно.
    return {"type": "gate", "id": id_, "x": x, "y": y, "w": w, "h": 1, "style": "phase",
            "open_if": "!clock_after" if solid_when_after else "clock_after"}


def clock(id_, x, y):
    return {"type": "switch", "id": id_, "x": x, "y": y, "flag": "clock_after", "mark": "XII"}


# ---------------------------------------------------------------- hourless_gallery
def hourless_gallery():
    r = Room(60, 46)
    r.box(28, 30, 35, 31)                        # уступ L1
    r.box(54, 12, 57, 13)                        # верхний уступ к нефу
    r.box(2, 30, 6, 31)                          # ниша Отзвука у левой стены
    entities = [
        {"type": "spawn", "id": "from_gardens", "x": 5, "y": 41},
        {"type": "spawn", "id": "from_nave", "x": 56, "y": 11},
        {"type": "door", "id": "to_gardens", "x": 2, "y": 41, "target_room": "still_gardens", "target_spawn": "from_gallery"},
        {"type": "door", "id": "to_nave", "x": 55, "y": 11, "target_room": "eternal_nave", "target_spawn": "from_gallery"},
        {"type": "rest_point", "id": "bench", "x": 10, "y": 41, "prop": PEW},
        {"type": "scripture", "id": "paradox_clock", "x": 25, "y": 41, "scripture": "scr_paradox_clock", "prop": LECTERN},
        {"type": "scripture", "id": "prophecy_dust", "x": 30, "y": 29, "scripture": "scr_prophecy_dust", "prop": LECTERN},
        # «До/после»: часы переключают, какие плиты есть. Начало — «до».
        clock("clock_floor", 16, 41),
        phase("p1", 20, 36, 6, solid_when_after=True),
        clock("clock_ledge", 34, 29),
        phase("p2", 38, 24, 6, solid_when_after=False),
        clock("clock_air", 45, 19),                  # бить в прыжке с p2
        phase("p3", 47, 18, 6, solid_when_after=True),
        {"type": "plate", "id": "hint", "x": 13, "y": 41, "text": "XII  ·  до  ·  после", "oy": -64},
        # Отзвук (после печати Времени): с уступа L1 к нише слева — 21 клетка,
        # не перепрыгнуть даже с рывком; мост вспоминается на 7 секунд.
        {"type": "echo_bridge", "id": "echo_l1", "x": 28, "y": 29, "dx": -21.5, "dy": 0, "w": 21},
        {"type": "pickup", "id": "echo_vessel", "x": 4, "y": 29, "max_health": 1, "message": "toast_health_up"},
        floater("dust_1", 40, 34), floater("dust_2", 20, 22), wisp("wisp_1", 30, 29),
    ]
    save("hourless_gallery", r, "hourless_gallery", [-4, -2], {}, entities,
         "Галерея без часов: часы (switch clock_after) переключают плиты «до/после». Путь наверх: часы на полу → "
         "плита p1 → уступ, часы на уступе → плита p2 → в прыжке ударить висящие часы → плита p3 → дверь в неф.",
         background="#18171d", parallax=ARCHIVE_BG)


# ---------------------------------------------------------------- singer_loft
def singer_loft():
    r = Room(40, 23)
    r.box(26, 13, 31, 14)                        # кафедра певчего
    r.plat(11, 16, 13)
    r.plat(34, 37, 13)
    entities = [
        {"type": "spawn", "id": "from_nave", "x": 4, "y": 18},
        {"type": "door", "id": "to_nave", "x": 2, "y": 18, "target_room": "eternal_nave", "target_spawn": "from_loft"},
        {"type": "gate", "id": "arena_gate", "x": 7, "y": 11, "w": 1, "h": 8, "open_if": "!singer_fight"},
        {"type": "boss_singer", "id": "singer", "x": 28, "y": 12, "flag": "singer", "hp": 22, "speaker": "singer",
         "sprite": "res://assets/sprites/enemies/singer/singer.json",
         "arena": [8, 37], "start_x": 10, "floor_dy": 6, "song_seconds": 8,
         "start_event": "boss_singer_start",
         "dialogue_before": "part3_03_singer", "dialogue_after": "part3_04_singer_after_fight",
         "dialogue_song_done": "part3_03b_singer_song_done", "vigil_seconds": 40,
         "choir": [[12, 13], [15, 13], [35, 13], [9, 19], [37, 19]]},
        # Закладки для Нити над хорами (этап 2): быстрый путь к кафедре во время вдоха.
        {"type": "anchor", "id": "loft_a1", "x": 13, "y": 7},
        {"type": "anchor", "id": "loft_a2", "x": 22, "y": 6},
        {"type": "anchor", "id": "loft_a3", "x": 35, "y": 7},
        {"type": "scripture", "id": "blank_dust", "x": 5, "y": 18, "scripture": "scr_blank_dust", "prop": LECTERN,
         "if": "seal:time"},
    ]
    save("singer_loft", r, "singer_loft", [-4, -4], {}, entities,
         "Хоры: Последний певчий на кафедре. Дослушать (выстоять его последнюю песню, не нанося ударов) или прервать (бой). После печати Времени "
         "появляется пустое писание о пыли.", background="#1a1820", parallax=ARCHIVE_BG)


if __name__ == "__main__":
    hourless_gallery()
    singer_loft()
    print("ok")
