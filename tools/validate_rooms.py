#!/usr/bin/env python3
"""Проверка раскладок data/rooms/*.json без запуска Godot.

Запуск из корня проекта:  python3 tools/validate_rooms.py
Проверяет: одинаковую длину строк, допустимые символы, что сущности стоят
на опоре и внутри комнаты, что выходы и двери ведут в существующие комнаты
и точки появления, что упомянутые диалоги/писания/картинки существуют.
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ROOMS = ROOT / "data" / "rooms"
TEXT = ROOT / "data" / "text" / "ru"
ALLOWED = set("#=^BP. ")
STANDING = {"npc", "scripture", "door", "rest_point", "pickup", "enemy_walker", "acolyte", "drowned", "bell_bearer", "spawn", "inspect", "shortcut"}


def res(path: str) -> pathlib.Path:
    return ROOT / path.replace("res://", "", 1)


def main() -> int:
    errors: list[str] = []
    rooms = {p.stem: json.loads(p.read_text(encoding="utf-8")) for p in sorted(ROOMS.glob("*.json"))}
    spawns: dict[str, set[str]] = {}
    for rid, r in rooms.items():
        m = r.get("map", [])
        s = {"default"} if any("P" in line for line in m) else set()
        for e in r.get("entities", []):
            if e.get("type") == "spawn":
                s.add(e["id"])
            if e.get("type") == "rest_point":
                s.add("rest_" + e.get("id", ""))
        spawns[rid] = s

    for rid, r in rooms.items():
        def err(msg: str) -> None:
            errors.append(f"{rid}: {msg}")

        m = r.get("map", [])
        if not m:
            err("пустая карта")
            continue
        w = len(m[0])
        for y, line in enumerate(m):
            if len(line) != w:
                err(f"строка {y}: длина {len(line)} вместо {w}")
            bad = set(line) - ALLOWED
            if bad:
                err(f"строка {y}: неизвестные символы {bad}")
        if w * 16 < 640 or len(m) * 16 < 360:
            err(f"комната {w}x{len(m)} клеток меньше экрана 40x23")

        def cell(x: int, y: int) -> str:
            if y < 0 or y >= len(m) or x < 0:
                return "#"
            return m[y][x] if x < len(m[y]) else "."

        for side, ex in r.get("exits", {}).items():
            if ex.get("room") not in rooms:
                err(f"выход {side} ведёт в несуществующую комнату {ex.get('room')}")
            elif ex.get("spawn", "default") not in spawns[ex["room"]]:
                err(f"выход {side}: нет точки {ex.get('spawn')} в {ex['room']}")

        for e in r.get("entities", []):
            t, x, y = e.get("type"), e.get("x", 0), e.get("y", 0)
            tag = f"{t} '{e.get('id', '?')}' ({x},{y})"
            if not (0 <= x < w and 0 <= y < len(m)):
                err(f"{tag} вне комнаты")
                continue
            if t in STANDING:
                if cell(x, y) not in ".P ":
                    err(f"{tag} стоит внутри стены")
                if cell(x, y + 1) not in "#=":
                    err(f"{tag} висит в воздухе (под ним '{cell(x, y + 1)}')")
            if t == "door":
                tr = e.get("target_room")
                if tr not in rooms:
                    err(f"{tag}: нет комнаты {tr}")
                elif e.get("target_spawn", "default") not in spawns[tr]:
                    err(f"{tag}: нет точки {e.get('target_spawn')} в {tr}")
            if "dialogue" in e and not (TEXT / "dialogues" / f"{e['dialogue']}.json").exists():
                err(f"{tag}: нет диалога {e['dialogue']}")
            if "scripture" in e and not (TEXT / "scriptures" / f"{e['scripture']}.json").exists():
                err(f"{tag}: нет писания {e['scripture']}")
            for key in ("prop", "sprite"):
                if key in e and not res(e[key]).exists():
                    err(f"{tag}: нет файла {e[key]}")
        for key in ("tileset",):
            if key in r and not res(r[key]).exists():
                err(f"нет файла {r[key]}")
        for layer in r.get("parallax", []):
            if not res(layer["texture"]).exists():
                err(f"нет фона {layer['texture']}")

    for e in errors:
        print("ОШИБКА:", e)
    print(f"Комнат: {len(rooms)}, ошибок: {len(errors)}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
