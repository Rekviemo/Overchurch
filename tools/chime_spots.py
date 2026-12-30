#!/usr/bin/env python3
"""Где путнику встать, чтобы Колокольный зов разбудил нужные колокольчики.
python3 tools/chime_spots.py <room_id> — для каждой клетки опоры: какие chime в радиусе."""
import json, math, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
T, R = 16, 3.5 * 32
room = json.load(open(ROOT / "data/rooms" / (sys.argv[1] + ".json")))
g = room["map"]
H, W = len(g), len(g[0])
ch = [(e["id"], (e["x"] + 0.5) * T, (e["y"] + 1) * T) for e in room["entities"] if e["type"] == "chime"]
res = {}
for y in range(1, H - 1):
    for x in range(1, W - 1):
        if g[y][x] != "." or g[y + 1][x] not in "#=B":
            continue
        ax, ay = (x + 0.5) * T, (y + 1) * T
        hit = []
        for cid, cx, cy in ch:
            if math.hypot(cx - ax, cy - ay) <= R + 12 or math.hypot(cx - ax, (cy - 30) - (ay - 24)) <= R:
                hit.append(cid)
        if hit:
            res.setdefault(tuple(sorted(hit)), []).append((x, y))
for k, v in sorted(res.items()):
    print(k, v[:12], "..." if len(v) > 12 else "")
