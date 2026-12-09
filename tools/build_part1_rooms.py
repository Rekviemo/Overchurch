# Генерирует мирные области части I (тред интеграции): python3 tools/build_part1_rooms.py .
# Боевые области (lower_galleries, bell_tower) и босс — тред механик.
import json, sys
root = sys.argv[1]
H, GROUND, F = 23, 19, 18
S = "res://assets/sprites/"
T = S + "props/temple_hall/"
TEMPLE = {
 "background": "#1b1d26",
 "tileset": S + "tiles/temple_hall/tileset.json",
 "parallax": [
  {"texture": S + "backgrounds/temple_hall/far.png", "scroll": [0.0, 0.0]},
  {"texture": S + "backgrounds/temple_hall/mid.png", "scroll": [0.3, 0.0]},
  {"texture": S + "backgrounds/temple_hall/light_shafts.png", "scroll": [0.3, 0.0]}]}


def flat(w, open_left=False, open_right=False):
    rows = []
    for y in range(H):
        if y >= GROUND:
            rows.append("#" * w)
        else:
            l = ".." if open_left and y >= GROUND - 6 else "##"
            r = ".." if open_right and y >= GROUND - 6 else "##"
            rows.append(l + "." * (w - 4) + r)
    return rows


def save(room):
    room = {**room, **{k: v for k, v in TEMPLE.items() if k not in room}}
    with open(f"{root}/data/rooms/{room['id']}.json", "w", encoding="utf-8") as f:
        json.dump(room, f, ensure_ascii=False, indent=1)
        f.write("\n")


def npc(id, x, dialogue, cond=None, sprite=None, color=None):
    e = {"type": "npc", "id": id, "x": x, "y": F, "dialogue": dialogue}
    if cond:
        e["if"] = cond
    if sprite:
        e["sprite"] = sprite
    if color:
        e["color"] = color
    return e


def insp(id, x, key, prop=None, cond=None):
    e = {"type": "inspect", "id": id, "x": x, "y": F, "inspect": key}
    if prop:
        e["prop"] = prop
    if cond:
        e["if"] = cond
    return e


TESSA = S + "npc/tessa/tessa.json"
BROKEN = "seal_order_broken"

# --- Посёлок фонарщиков (хаб) ----------------------------------------------
save({
 "id": "lantern_village", "location": "lantern_village", "map_pos": [0, 0], "status": "draft",
 "note": "Часть I, хаб. Сцены 1, 5, 8-10 из docs/story/PART1_ORDER.md. Фоны пока temple_hall.",
 "map": flat(90, open_right=True),
 "exits": {"right": {"room": "church_court", "spawn": "from_village"}},
 "entities": [
  {"type": "spawn", "id": "default", "x": 5, "y": F},
  {"type": "spawn", "id": "from_court", "x": 86, "y": F},
  {"type": "spawn", "id": "from_galleries", "x": 62, "y": F},
  {"type": "spawn", "id": "from_cisterns", "x": 52, "y": F},
  {"type": "trigger", "id": "arrival", "x": 6, "y": F, "w": 4, "h": 4, "dialogue": "part1_01_village_arrival"},
  # Тесса в мастерской: разные разговоры по этапам части.
  npc("tessa_workshop_a", 14, "part1_02_tessa_workshop", "!knows_tower_path !" + BROKEN, TESSA),
  npc("tessa_climb", 14, "part1_07_tessa_before_climb", "knows_tower_path !got_tessa_lantern !" + BROKEN, TESSA),
  npc("tessa_workshop_b", 14, "part1_02_tessa_workshop", "got_tessa_lantern !" + BROKEN, TESSA),
  npc("tessa_after", 14, "part1_13_tessa_after", BROKEN + " !water_quest_started", TESSA),
  npc("tessa_workshop_c", 14, "part1_02_tessa_workshop", "water_quest_started", TESSA),
  {"type": "rest_point", "id": "workshop_bench", "x": 19, "y": F, "prop": T + "pew.png"},
  {"type": "prop", "x": 10, "y": F, "prop": T + "candle_stand.png"},
  insp("laundry", 24, "village_laundry", T + "banner.png"),
  npc("gash", 29, "part1_03_gash", "!" + BROKEN, color="#5a4a2e"),
  npc("gash_after", 29, "part1_10_gash_after", BROKEN, color="#5a4a2e"),
  insp("lanterns", 34, "village_lanterns", T + "candles_floor.png"),
  npc("villager_woman", 38, "part1_bark_woman", color="#4a3f5c"),
  insp("well", 43, "village_well"),
  npc("villager_child", 46, "part1_bark_child", color="#6a5a48"),
  # Цистерны: до Колокола обычный путь, после — обрушен; новый проход открывается с поиском воды.
  {"type": "use", "id": "to_cisterns", "x": 52, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "cistern_halls", "then_spawn": "from_village", "if": "!" + BROKEN},
  insp("cisterns_collapsed", 52, "village_well", S + "props/church/door_closed.png", BROKEN + " !water_quest_started"),
  {"type": "use", "id": "to_new_water", "x": 52, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_open.png",
   "then_room": "cistern_halls", "then_spawn": "from_new_passage", "if": "water_quest_started"},
  insp("song_board", 57, "village_song_board", T + "lectern.png"),
  # Спуск в Нижние галереи (комнаты делает тред механик).
  {"type": "use", "id": "to_galleries", "x": 62, "y": F, "prompt": "prompt_enter", "prop": S + "props/common/gate.png",
   "then_room": "lower_galleries", "then_spawn": "from_village"},
  npc("villager_old", 70, "part1_bark_old", color="#3e3a36"),
  {"type": "prop", "x": 78, "y": F, "prop": T + "candle_stand.png"},
 ]})

# --- Подворье --------------------------------------------------------------
save({
 "id": "church_court", "location": "church_court", "map_pos": [3, 0], "status": "draft",
 "note": "Часть I, сцены 2 и 9: настоятель, книга пришедших, ворота к колокольне.",
 "map": flat(60, open_left=True),
 "exits": {"left": {"room": "lantern_village", "spawn": "from_court"}},
 "entities": [
  {"type": "spawn", "id": "from_village", "x": 4, "y": F},
  {"type": "prop", "x": 10, "y": F, "prop": T + "banner.png", "oy": -60},
  insp("choir", 16, "court_choir", T + "candles_floor.png"),
  {"type": "prop", "x": 22, "y": F, "prop": T + "pew.png"},
  {"type": "prop", "x": 26, "y": F, "prop": T + "pew.png"},
  insp("book", 31, "court_book", T + "lectern.png"),
  npc("abbot", 35, "part1_04_abbot", "!" + BROKEN, color="#2e2a3e"),
  npc("abbot_after", 35, "part1_11_abbot_after", BROKEN, color="#2e2a3e"),
  {"type": "prop", "x": 40, "y": F, "prop": T + "candle_stand.png"},
  {"type": "prop", "x": 46, "y": F, "prop": T + "chandelier.png", "oy": -170},
  insp("gate", 54, "court_gate", S + "props/common/gate.png"),
 ]})

# --- Цистерны --------------------------------------------------------------
m = flat(60)
# Водоём: полоса шипов-заглушек нет, просто ниша в полу (вода — будущий эффект).
save({
 "id": "cistern_halls", "location": "cistern_halls", "map_pos": [-2, 1], "status": "draft",
 "note": "Часть I, сцены 3 и 10: тихий разговор у воды; позже — новый источник через открывшийся проход.",
 "background": "#14202a",
 "map": m,
 "entities": [
  {"type": "spawn", "id": "from_village", "x": 5, "y": F},
  {"type": "spawn", "id": "from_new_passage", "x": 54, "y": F},
  {"type": "use", "id": "back", "x": 3, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "lantern_village", "then_spawn": "from_cisterns", "if": "!" + BROKEN},
  {"type": "use", "id": "back_new", "x": 56, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_open.png",
   "then_room": "lantern_village", "then_spawn": "from_cisterns", "if": BROKEN},
  insp("water", 20, "cisterns_water", T + "candles_floor.png"),
  insp("boat", 28, "cisterns_boat"),
  {"type": "trigger", "id": "tessa_talk", "x": 16, "y": F, "w": 3, "h": 4, "dialogue": "part1_05_cisterns", "if": "!" + BROKEN},
  npc("tessa", 24, "part1_02_tessa_workshop", "!" + BROKEN, TESSA),
  {"type": "trigger", "id": "new_water", "x": 50, "y": F, "w": 3, "h": 4, "dialogue": "part1_14_new_water",
   "if": "water_quest_started !restored_village_water"},
  npc("tessa_new", 46, "part1_02_tessa_workshop", "water_quest_started", TESSA),
 ]})
print("ok")
