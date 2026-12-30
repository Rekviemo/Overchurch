#!/usr/bin/env python3
"""Перебор зеркал в комнате: какие положения зажигают нужные приёмники.

python3 tools/beam_solve.py <room_id> [flag ...]   — флаги считаются поставленными
(для on_if лучей и open_if заслонок). Ящики стоят на стартовых местах, если не --nocrates.
"""
import itertools, json, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent


def cond(c, flags):
    for t in str(c or "").split():
        neg = t.startswith("!")
        t = t.lstrip("!")
        if (t in flags) == neg:
            return False
    return True


def trace(room, flags, states, crates=True):
    g = room["map"]
    H, W = len(g), len(g[0])
    ents = room["entities"]
    mirrors = {(e["x"], e["y"]): i for i, e in enumerate(ents) if e["type"] == "mirror"}
    targets = {(e["x"], e["y"]): e for e in ents if e["type"] == "beam_target"}
    block = set()
    if crates:
        for e in ents:
            if e["type"] == "crate":
                w, h = e.get("w", 2), e.get("h", 2)
                x0 = e["x"] - w // 2
                for dx in range(w):
                    for dy in range(h):
                        block.add((x0 + dx, e["y"] - dy))
    for e in ents:
        if e["type"] == "gate" and e.get("blocks_beam") and not cond(e.get("open_if"), flags):
            for dx in range(e.get("w", 1)):
                for dy in range(e.get("h", 3)):
                    block.add((e["x"] + dx, e["y"] + dy))
    D = {"right": (1, 0), "left": (-1, 0), "up": (0, -1), "down": (0, 1)}
    lit = set()
    paths = []
    for s in ents:
        if s["type"] != "light_beam" or not cond(s.get("on_if"), flags):
            continue
        c = (s["x"], s["y"])
        d = D[s.get("dir", "right")]
        path = [c]
        for _ in range(300):
            n = (c[0] + d[0], c[1] + d[1])
            if not (0 <= n[0] < W and 0 <= n[1] < H) or g[n[1]][n[0]] in "#B" or n in block:
                break
            c = n
            path.append(c)
            if c in targets:
                lit.add(targets[c]["flag"])
                break
            if c in mirrors:
                sl = states[mirrors[c]]
                d = (-d[1], -d[0]) if sl == "/" else (d[1], d[0])
        paths.append(path)
    return lit, paths


def main():
    rid = sys.argv[1]
    flags = set(a for a in sys.argv[2:] if not a.startswith("--"))
    room = json.load(open(ROOT / "data/rooms" / (rid + ".json")))
    ents = room["entities"]
    free = [i for i, e in enumerate(ents) if e["type"] == "mirror" and not e.get("fixed")]
    base = {i: e.get("slant", "/") for i, e in enumerate(ents) if e["type"] == "mirror"}
    lit0, _ = trace(room, flags, base, "--nocrates" not in sys.argv)
    print("старт:", sorted(lit0))
    res = {}
    for combo in itertools.product("/\\", repeat=len(free)):
        st = dict(base)
        for i, sl in zip(free, combo):
            st[i] = sl
        lit, _ = trace(room, flags, st, "--nocrates" not in sys.argv)
        key = tuple(sorted(lit))
        res.setdefault(key, []).append("".join(combo))
    for k, v in sorted(res.items()):
        print(k, len(v), v[:6])


if __name__ == "__main__":
    main()
