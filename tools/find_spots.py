#!/usr/bin/env python3
"""Ищет места для тайников: клетки, куда путник встаёт только с новыми способностями.
Usage: tools/find_spots.py <godot> <room> <base_abil> <more_abil>   (способности через запятую, '-' = нет)
Печатает карту комнаты: '+' — стоит только с more, 'o' — стоит и с base."""
import json, re, subprocess, sys, ast
from pathlib import Path

godot, room, base, more = sys.argv[1:5]

def places(abil):
    a = "" if abil == "-" else abil
    out = subprocess.run(["timeout", "1500", godot, "--headless", "--path", ".", "--fixed-fps", "60",
                          "res://scenes/debug/reach_check.tscn", "--", room, "verbose=1", "abil=" + a],
                         capture_output=True, text=True).stdout
    s = set()
    for line in out.splitlines():
        if line.strip().startswith("места:"):
            for x, y in re.findall(r"\((-?\d+), (-?\d+)\)", line):
                s.add((int(x), int(y)))
    return s

b, m = places(base), places(more)
d = json.loads(Path(f"data/rooms/{room}.json").read_text())
rows = [list(r) for r in d["map"]]
for (x, y) in m:
    yy = y - 1  # ключ — ступни (клетка над полом +1)
    if 0 <= yy < len(rows) and 0 <= x < len(rows[0]) and rows[yy][x] in " .":
        rows[yy][x] = "o" if (x, y) in b else "+"
print(f"{room}: base={len(b)} more={len(m)} new={len(m - b)}")
for i, r in enumerate(rows):
    print(f"{i:3d} " + "".join(r))
