#!/usr/bin/env python3
"""Проверка data/text: JSON читается, goto ведут на существующие label, speaker есть в speakers.json,
предметы в events есть в items.json, у писаний известная категория. Запуск: python3 tools/validate_text.py"""
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "data" / "text"
CATS = {"chronicle", "revelation", "prophecy", "apocrypha", "paradox", "cipher", "blank"}
errors = []

for lang in sorted(p for p in ROOT.iterdir() if p.is_dir()):
    for f in lang.glob("*.json"):
        json.loads(f.read_text("utf-8"))
    speakers = json.loads((lang / "speakers.json").read_text("utf-8"))
    items = json.loads((lang / "items.json").read_text("utf-8"))
    for f in sorted((lang / "dialogues").glob("*.json")):
        d = json.loads(f.read_text("utf-8"))
        if d.get("id") != f.stem:
            errors.append(f"{f.name}: id не совпадает с именем файла")
        lines = d["lines"]
        labels = [l["label"] for l in lines if "label" in l]
        if len(labels) != len(set(labels)):
            errors.append(f"{f.name}: повторяются label")
        for i, l in enumerate(lines):
            sp = l.get("speaker", "")
            if sp and sp not in speakers:
                errors.append(f"{f.name}[{i}]: неизвестный speaker '{sp}'")
            targets = [l["goto"]] if "goto" in l else []
            targets += [c["goto"] for c in l.get("choices", []) if "goto" in c]
            for t in targets:
                if t not in labels:
                    errors.append(f"{f.name}[{i}]: goto на несуществующую метку '{t}'")
            for e in l.get("events", []):
                if e["type"] in ("give_item", "take_item") and e["id"] not in items:
                    errors.append(f"{f.name}[{i}]: неизвестный предмет '{e['id']}'")
    for f in sorted((lang / "scriptures").glob("*.json")):
        s = json.loads(f.read_text("utf-8"))
        if s.get("id") != f.stem:
            errors.append(f"{f.name}: id не совпадает с именем файла")
        if s["category"] not in CATS:
            errors.append(f"{f.name}: неизвестная категория '{s['category']}'")

print("\n".join(errors) if errors else "OK: ошибок нет")
sys.exit(1 if errors else 0)
