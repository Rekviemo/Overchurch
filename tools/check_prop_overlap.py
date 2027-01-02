#!/usr/bin/env python3
"""Ищет крупные декорации, налезающие друг на друга (дома, проёмы дверей, ворота).
Считает ширину по PNG; дверь в зале получает проём (как room_entity._add_doorway).
Запуск: python3 tools/check_prop_overlap.py  — печатает пересечения, код 1 если есть."""
import json, glob, os, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 16
DOOR = {"door_closed.png", "door_open.png", "gate.png"}
BIG = 56  # px: что шире — считаем постройкой


def png_w(res):
    p = os.path.join(ROOT, res.replace("res://", ""))
    if not os.path.exists(p):
        return 0
    with open(p, "rb") as f:
        f.read(16)
        return struct.unpack(">I", f.read(4))[0]


def cond_sets(e):
    return e.get("if", "")


def exclusive(a, b):
    """Грубо: условия взаимоисключают, если одно содержит X, а другое !X."""
    ta, tb = set(a.split()), set(b.split())
    for t in ta:
        if (t.startswith("!") and t[1:] in tb) or ("!" + t) in tb:
            return True
    return False


bad = 0
for f in sorted(glob.glob(os.path.join(ROOT, "data/rooms/*.json"))):
    d = json.load(open(f, encoding="utf-8"))
    loc = d.get("location", "")
    spans = []
    for e in d.get("entities", []):
        res = e.get("prop", "")
        if not res.endswith(".png"):
            continue
        x = float(e.get("x", 0)) * T + T / 2 + float(e.get("ox", 0))
        name = os.path.basename(res)
        w = png_w(res)
        if name in DOOR and e.get("doorway", True) and loc not in ("little_church", "wasteland"):
            dw = "res://assets/sprites/props/lantern_village/doorway_village.png" if loc == "lantern_village" \
                else "res://assets/sprites/props/common/doorway_temple.png"
            w = max(w, png_w(dw))
            name = "проём:" + e.get("id", name)
        if w < BIG:
            continue
        spans.append((x - w / 2, x + w / 2, name, e.get("x"), cond_sets(e), float(e.get("y", 0))))
    for i in range(len(spans)):
        for j in range(i + 1, len(spans)):
            a, b = spans[i], spans[j]
            if a[3] == b[3] or abs(a[5] - b[5]) > 3 or exclusive(a[4], b[4]):
                continue  # одно место (смена по условию) или разные этажи
            ov = min(a[1], b[1]) - max(a[0], b[0])
            if ov > 0:
                bad += 1
                print("%s: %s (x%s) и %s (x%s) пересекаются на %d px" % (
                    os.path.basename(f), a[2], a[3], b[2], b[3], ov))
print("пересечений:", bad)
sys.exit(1 if bad else 0)
