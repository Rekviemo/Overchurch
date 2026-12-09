#!/usr/bin/env python3
"""Читаемый сценарий из JSON-диалогов: python3 tools/export_script.py ru prologue > docs/story/script_prologue.md"""
import json, sys
from pathlib import Path

lang, prefix = (sys.argv[1:] + ["ru", ""])[:2]
base = Path(__file__).resolve().parent.parent / "data" / "text" / lang
speakers = json.loads((base / "speakers.json").read_text("utf-8"))

def who(s):
    if s == "traveler_thought": return "*(мысли Путника)*"
    return f"**{speakers[s]['name']}:**" if s else ""

def cond(x):
    parts = []
    for k, neg in (("if_flag", ""), ("if_not_flag", "не ")):
        v = x.get(k)
        if v: parts += [neg + f for f in (v if isinstance(v, list) else [v])]
    return f" _(если {', '.join(parts)})_" if parts else ""

out = [f"# Сценарий: {prefix or 'все сцены'}", "", "_Собрано автоматически из data/text — правьте JSON, а не этот файл._", ""]
for f in sorted((base / "dialogues").glob(f"{prefix}*.json")):
    d = json.loads(f.read_text("utf-8"))
    out += [f"## {d['id']}", "", f"> {d.get('note','')}", ""]
    for l in d["lines"]:
        lab = f"`{l['label']}` " if "label" in l else ""
        ev = ", ".join(e["type"] + (":" + str(e["id"]) if e.get("id") else "") for e in l.get("events", []))
        txt = l.get("text", "").replace("\n", " / ")
        s = f"- {lab}{who(l.get('speaker',''))} {txt}".rstrip() + cond(l)
        if ev: s += f" _[{ev}]_"
        if "goto" in l: s += f" → `{l['goto']}`"
        if l.get("end"): s += " **[конец]**"
        if txt or ev or lab or "goto" in l: out.append(s)
        for c in l.get("choices", []):
            out.append(f"  - ▸ «{c['text']}»" + (f" → `{c['goto']}`" if "goto" in c else "") + cond(c))
    out.append("")
print("\n".join(out))
