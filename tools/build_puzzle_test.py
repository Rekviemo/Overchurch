#!/usr/bin/env python3
"""Тестовая комната механик головоломок (data/rooms/test_puzzles.json). Не в игре."""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from build_part1_combat_rooms import Room, save  # noqa: E402

r = Room(120, 23)
r.clear(60, 19, 75, 22)            # бассейн под воду
ents = [
    {"type": "spawn", "id": "default", "x": 4, "y": 18},
    {"type": "crate", "id": "crate_a", "x": 10, "y": 18},
    {"type": "weight_plate", "id": "plate_a", "x": 18, "y": 18, "flag": "t_plate", "who": "weight"},
    {"type": "gate", "id": "gate_a", "x": 22, "y": 14, "w": 1, "h": 5, "open_if": "t_plate"},
    {"type": "light_beam", "id": "beam", "x": 26, "y": 10, "dir": "right"},
    {"type": "mirror", "id": "mir", "x": 34, "y": 10, "slant": "\\"},
    {"type": "beam_target", "id": "tgt", "x": 34, "y": 4, "flag": "t_lit"},
    {"type": "dial", "id": "dial", "x": 40, "y": 18, "flag": "t_dial", "target": 3},
    {"type": "melody", "id": "mel", "x": 48, "y": 18, "sequence": [2, 0, 1], "flag": "t_melody", "hint": "··· · ··"},
    {"type": "tone_bell", "id": "tb0", "x": 46, "y": 18, "note": 0, "melody": "mel"},
    {"type": "tone_bell", "id": "tb1", "x": 48, "y": 18, "note": 1, "melody": "mel"},
    {"type": "tone_bell", "id": "tb2", "x": 50, "y": 18, "note": 2, "melody": "mel"},
    {"type": "echo_stone", "id": "stone", "x": 54, "y": 18},
    {"type": "weight_plate", "id": "plate_b", "x": 57, "y": 18, "flag": "t_plate_b", "who": "weight"},
    {"type": "water", "id": "pool", "x0": 60, "x1": 75, "bottom": 22, "levels": [["t_valve", 17], ["", 21]]},
    {"type": "float_plank", "id": "plank", "x": 64, "w": 5, "water": "pool"},
    {"type": "switch", "id": "valve", "x": 78, "y": 18, "flag": "t_valve"},
]
save("test_puzzles", r, "test", [40, 40], {}, ents, "Тест механик головоломок (не в игре).")
print("ok")
