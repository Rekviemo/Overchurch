#!/usr/bin/env python3
"""Сквозная проверка связности сюжета (без Godot). Запуск: python3 tools/check_story.py
Ищет: флаги, которые читаются, но нигде не ставятся; ссылки на несуществующие диалоги,
осмотры, писания, комнаты, точки появления; события сцены, которые никто не ловит;
wait until без Dialogue.notify; комнаты, недостижимые из пустоши."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TXT = ROOT / "data/text/ru"
errors, warns = [], []

dialogues = {f.stem: json.loads(f.read_text("utf-8")) for f in (TXT / "dialogues").glob("*.json")}
scriptures = {f.stem for f in (TXT / "scriptures").glob("*.json")}
inspects = json.loads((TXT / "inspect.json").read_text("utf-8"))
rooms = {f.stem: json.loads(f.read_text("utf-8")) for f in (ROOT / "data/rooms").glob("*.json")}
code = {p: p.read_text("utf-8") for p in (ROOT / "scripts").rglob("*.gd")}
allcode = "\n".join(code.values())

set_flags, read_flags = set(), {}

def read(flag, where):
    read_flags.setdefault(flag, where)

def cond(expr, where):
    """Условие Game.check_condition: flag, !flag, ability:x, item:x, seal:x; через пробел/запятую — несколько."""
    for part in re.split(r"[,\s&]+", str(expr)):
        part = part.strip().lstrip("!")
        if not part or ":" in part:
            continue
        read(part, where)

def as_list(v):
    return v if isinstance(v, list) else ([] if v is None else [v])

# --- диалоги
scene_events, waits = {}, {}
for did, d in dialogues.items():
    for i, l in enumerate(d["lines"]):
        w = f"dialogue {did}[{i}]"
        for f in as_list(l.get("set_flag")):
            set_flags.add(str(f).lstrip("!"))
        for k in ("if_flag", "if_not_flag"):
            for f in as_list(l.get(k)):
                read(f, w)
        if "if" in l:
            cond(l["if"], w)
        for c in l.get("choices", []):
            for f in as_list(c.get("set_flag")):
                set_flags.add(str(f).lstrip("!"))
            for k in ("if_flag", "if_not_flag"):
                for f in as_list(c.get(k)):
                    read(f, w)
        for e in l.get("events", []):
            t = e.get("type")
            if t == "scene":
                scene_events.setdefault(e.get("id"), w)
            if t == "wait" and "until" in e:
                waits[e["until"]] = w
            if t == "break_seal":
                set_flags.add("seal_" + str(e.get("id")))

# --- дневник: условия целей и комнаты
jpath = TXT / "journal.json"
if jpath.exists():
    for g in json.loads(jpath.read_text("utf-8")).get("goals", []):
        for k in ("when", "done"):
            for c in as_list(g.get(k)):
                cond(c, f"journal {g['id']}.{k}")
        if "room" in g and g["room"] not in rooms:
            errors.append(f"journal {g['id']}: нет комнаты '{g['room']}'")

# --- писания, осмотры с переопределениями _after_<flag>
for k in inspects:
    m = re.match(r".+_after_(.+)$", k)
    if m:
        read(m.group(1), f"inspect {k}")

# --- комнаты
graph = {r: set() for r in rooms}
def spawns(rid):
    d = rooms[rid]
    s = {str(e["id"]) for e in d.get("entities", []) if e.get("type") == "spawn"}
    if any("P" in row for row in d.get("map", [])):
        s.add("default")
    return s

for rid, d in rooms.items():
    for e in d.get("entities", []):
        t = e.get("type")
        w = f"room {rid}/{e.get('id', t)}"
        for k in ("if", "open_if", "lock_if", "on_if", "at_b_if"):
            if k in e:
                cond(e[k], w)
        for fl in (e.get("hours") or {}).values():
            set_flags.add(str(fl))
        for k in ("flag", "solve_flag", "set_flag", "seen_flag"):
            if k in e and not t.startswith("boss_") and t != "ambush":
                set_flags.add(str(e[k]))
        if t.startswith("boss_") or t == "ambush":
            for suf in ("_met", "_fight", "_defeated"):
                set_flags.add(str(e.get("flag")) + suf)
        if "dialogue" in e and e["dialogue"] not in dialogues:
            errors.append(f"{w}: нет диалога '{e['dialogue']}'")
        for k in ("dialogue_before", "dialogue_after"):
            if k in e and e[k] not in dialogues:
                errors.append(f"{w}: нет диалога '{e[k]}'")
        if "inspect" in e and e["inspect"] not in inspects:
            errors.append(f"{w}: нет осмотра '{e['inspect']}'")
        if "scripture" in e and e["scripture"] not in scriptures:
            errors.append(f"{w}: нет писания '{e['scripture']}'")
        for k in ("prop", "sprite", "texture", "bell_prop"):
            if k in e and str(e[k]).startswith("res://"):
                p = ROOT / str(e[k])[6:]
                if not p.exists():
                    errors.append(f"{w}: нет файла {e[k]}")
        tr, ts = None, None
        if t == "door":
            tr, ts = e.get("target_room"), e.get("target_spawn", "default")
        elif t == "use" and "then_room" in e:
            tr, ts = e["then_room"], e.get("then_spawn", "default")
        if tr:
            if tr not in rooms:
                warns.append(f"{w}: дверь в несуществующую комнату '{tr}'")
            else:
                graph[rid].add(tr)
                if ts not in spawns(tr):
                    errors.append(f"{w}: в '{tr}' нет точки '{ts}'")
    for side, ex in (d.get("exits") or {}).items():
        tr = ex.get("room")
        if tr not in rooms:
            errors.append(f"room {rid}: выход {side} в несуществующую '{tr}'")
            continue
        graph[rid].add(tr)
        if ex.get("spawn", "default") not in spawns(tr):
            errors.append(f"room {rid}: выход {side}: в '{tr}' нет точки '{ex.get('spawn')}'")
    for layer in d.get("parallax", []):
        p = ROOT / str(layer.get("texture", "res://"))[6:]
        if not p.exists():
            errors.append(f"room {rid}: нет фона {layer.get('texture')}")
        if "if" in layer:
            cond(layer["if"], f"room {rid} parallax")

# --- код: флаги, которые ставят скрипты
for m in re.finditer(r'set_flag\(\s*(?:&|StringName\()?\s*"([^"]+)"', allcode):
    set_flags.add(m.group(1))
for m in re.finditer(r'"(ending_[a-z_]+|seal_[a-z]+)"', allcode):
    set_flags.add(m.group(1))
set_flags.add("found_all_blank_pages")
for s in ("order", "memory", "time"):
    set_flags.add("seal_" + s)

# Стартовые комнаты этапов Flow (в сценах).
starts = set()
for p in (ROOT / "scenes/rooms").glob("*.tscn"):
    for m in re.finditer(r'start_room\s*=\s*"([^"]+)"', p.read_text("utf-8")):
        starts.add(m.group(1))
# then_flow переходит к следующему этапу: добавим рёбра от комнат с then_flow ко всем стартам.
for rid, d in rooms.items():
    if any(e.get("then_flow") for e in d.get("entities", [])):
        graph[rid] |= starts

for f, w in sorted(read_flags.items()):
    if f not in set_flags and not re.search(r'["&]' + re.escape(f) + r'"', allcode):
        errors.append(f"флаг '{f}' читается ({w}), но нигде не ставится")

for ev, w in sorted(scene_events.items()):
    if f'"{ev}"' not in allcode:
        if not any(str(e.get("start_event")) == ev or str(e.get("fade_event")) == ev
                   for d in rooms.values() for e in d.get("entities", [])):
            errors.append(f"событие сцены '{ev}' ({w}) никто не ловит")

for u, w in waits.items():
    dyn = u.endswith("_done") and '+ "_done")' in allcode and f'"{u[:-5]}"' in allcode
    if not dyn and f'notify("{u}")' not in allcode and f"notify(\"{u}\")" not in allcode:
        errors.append(f"wait until '{u}' ({w}): никто не зовёт Dialogue.notify")

# --- достижимость
seen, stack = set(), ["wasteland"] + sorted(starts)
while stack:
    r = stack.pop()
    if r in seen or r not in rooms:
        continue
    seen.add(r)
    stack += graph[r]
for r in sorted(set(rooms) - seen):
    if r != "test_room":
        warns.append(f"комната '{r}' недостижима из пустоши (стартовые: {sorted(starts)})")

unused = sorted(set(dialogues) - {e.get(k) for d in rooms.values() for e in d.get("entities", [])
                                   for k in ("dialogue", "dialogue_before", "dialogue_after")})
unused = [u for u in unused if f'"{u}"' not in allcode]
for u in unused:
    warns.append(f"диалог '{u}' нигде не запускается")

print("\n".join("ОШИБКА: " + e for e in errors))
print("\n".join("внимание: " + w for w in warns))
print(f"Итого: ошибок {len(errors)}, предупреждений {len(warns)}")
sys.exit(1 if errors else 0)
