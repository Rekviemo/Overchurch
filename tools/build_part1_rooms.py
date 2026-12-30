# Генерирует мирные области части I (тред интеграции): python3 tools/build_part1_rooms.py .
# Боевые области (lower_galleries, bell_tower) и босс — тред механик.
import json, os, sys
root = sys.argv[1]
H, GROUND, F = 23, 19, 18
S = "res://assets/sprites/"

def depth(name):
    """near (за героем) и fg (перед героем), если тред спрайтов их нарисовал."""
    out = []
    if os.path.exists(f"{root}/assets/sprites/backgrounds/{name}/near.png"):
        out.append({"texture": S + f"backgrounds/{name}/near.png", "scroll": [0.85, 0.0]})
    if os.path.exists(f"{root}/assets/sprites/backgrounds/{name}/fg.png"):
        out.append({"texture": S + f"backgrounds/{name}/fg.png", "scroll": [1.25, 0.0], "z": 10})
    return out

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


def area(name, tiles="temple_hall"):
    return {"tileset": S + f"tiles/{tiles}/tileset.json",
            "parallax": [{"texture": S + f"backgrounds/{name}/far.png", "scroll": [0.0, 0.0]},
                         {"texture": S + f"backgrounds/{name}/mid.png", "scroll": [0.3, 0.0]}] + depth(name)}


def prop(x, path, **kw):
    e = {"type": "prop", "x": x, "y": F}
    e["sprite" if path.endswith(".json") else "prop"] = path
    e.update(kw)
    return e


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


def insp(id, x, key, prop=None, cond=None, **kw):
    e = {"type": "inspect", "id": id, "x": x, "y": F, "inspect": key, **kw}
    if prop:
        e["prop"] = prop
    if cond:
        e["if"] = cond
    return e


TESSA = S + "npc/tessa/tessa.json"
LV = S + "props/lantern_village/"
CC = S + "props/church_court/"
CH = S + "props/cistern_halls/"
BROKEN = "seal_order_broken"

# --- Посёлок фонарщиков (хаб) ----------------------------------------------
save({
 "id": "lantern_village", "location": "lantern_village", "map_pos": [0, 0], "status": "draft",
 "note": "Часть I, хаб. Сцены 1, 5, 8-10 из docs/story/PART1_ORDER.md. Фоны пока temple_hall.",
 **area("lantern_village", "lantern_village"),
 "map": flat(90, open_right=True),
 "exits": {"right": {"room": "church_court", "spawn": "from_village"}},
 "entities": [
  {"type": "spawn", "id": "default", "x": 5, "y": F},
  {"type": "spawn", "id": "from_court", "x": 86, "y": F},
  {"type": "spawn", "id": "from_galleries", "x": 62, "y": F},
  {"type": "spawn", "id": "from_cisterns", "x": 52, "y": F},
  {"type": "spawn", "id": "from_lamphouse", "x": 67, "y": F},
  {"type": "trigger", "id": "arrival", "x": 6, "y": F, "w": 4, "h": 4, "dialogue": "part1_01_village_arrival"},
  # Тесса в мастерской: разные разговоры по этапам части.
  npc("tessa_workshop_a", 14, "part1_02_tessa_workshop", "!knows_tower_path !" + BROKEN, TESSA),
  npc("tessa_climb", 14, "part1_07_tessa_before_climb", "knows_tower_path !got_tessa_lantern !" + BROKEN, TESSA),
  npc("tessa_workshop_b", 14, "part1_02_tessa_workshop", "got_tessa_lantern !" + BROKEN, TESSA),
  npc("tessa_after", 14, "part1_13_tessa_after", BROKEN + " !water_quest_started", TESSA),
  npc("tessa_workshop_c", 14, "part1_02_tessa_workshop", "water_quest_started !seal_memory_broken", TESSA),
  npc("tessa_remembers", 14, "part2_09_tessa_remembers", "water_quest_started seal_memory_broken !tessa_remembered", TESSA),
  npc("tessa_workshop_d", 14, "part1_02_tessa_workshop", "water_quest_started tessa_remembered !seal_time_broken", TESSA),
  npc("tessa_time", 14, "part3_06_tessa_lantern", "water_quest_started tessa_remembered seal_time_broken", TESSA),
  {"type": "scripture", "id": "ansel", "x": 22, "y": F, "scripture": "scr_chronicle_ansel", "if": "seal_memory_broken"},
  {"type": "scripture", "id": "silent_hour_village", "x": 54, "y": F, "scripture": "scr_chronicle_silent_hour_village"},
  {"type": "rest_point", "id": "workshop_bench", "x": 21, "y": F, "prop": LV + "crate.png"},
  prop(14, LV + "lantern_big.json", oy=-120, chain=260),
  insp("laundry", 25, "village_laundry"),
  prop(25, LV + "chimes.json", oy=-150, chain=240),
  prop(33, LV + "house.png", z=-2),
  prop(36, LV + "barrel.png"),
  npc("gash", 29, "part1_03_gash", "!" + BROKEN, S + "npc/gash/gash.json"),
  npc("gash_after", 29, "part1_10_gash_after", BROKEN, S + "npc/gash/gash.json"),
  insp("lanterns", 40, "village_lanterns"),
  prop(40, LV + "lantern_small.json", oy=-100, chain=280),
  prop(48, LV + "lantern_small.json", oy=-130, chain=250),
  npc("villager_woman", 31, "part1_bark_woman", sprite=S + "npc/villager_woman/villager_woman.json"),
  insp("well", 43, "village_well"),
  npc("villager_child", 46, "part1_bark_child", sprite=S + "npc/villager_child/villager_child.json"),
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
  # Дом фонарщиков: подвал под посёлком (головоломки с лучом, язык колокола).
  {"type": "use", "id": "to_lamphouse", "x": 67, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "lamp_1", "then_spawn": "from_village"},
  prop(70, LV + "house.png", z=-2),
  npc("villager_old", 75, "part1_bark_old", "!seal_time_broken", sprite=S + "npc/villager_old/villager_old.json"),
  npc("villager_old_after", 75, "part3_08_bark_old_after", "seal_time_broken", sprite=S + "npc/villager_old/villager_old.json"),
  prop(78, LV + "crate.png"), prop(79, LV + "barrel.png"),
  prop(82, LV + "lantern_big.json", oy=-110, chain=270),
 ]})

# --- Подворье --------------------------------------------------------------
# Расширение, тайник с возвратом: галерея над двором, только Нитью (часть III).
cc_map = flat(60, open_left=True)
cc_map[8] = cc_map[8][:20] + "=" * 8 + cc_map[8][28:]
save({
 "id": "church_court", "location": "church_court", "map_pos": [3, 0], "status": "draft",
 "note": "Часть I, сцены 2 и 9: настоятель, книга пришедших, ворота к колокольне.",
 **area("church_court"),
 "map": cc_map,
 "exits": {"left": {"room": "lantern_village", "spawn": "from_court"}},
 "entities": [
  {"type": "spawn", "id": "from_village", "x": 4, "y": F},
  {"type": "anchor", "id": "gallery_anchor", "x": 31, "y": 4},
  {"type": "pickup", "id": "gallery_wax", "x": 22, "y": 7, "wax_max": 3, "message": "toast_wax_up"},
  {"type": "scripture", "id": "gallery_bellrope", "x": 25, "y": 7, "scripture": "scr_court_gallery",
   "prop": S + "props/temple_hall/lectern.png"},
  prop(9, CC + "brazier.png"),
  insp("choir", 16, "court_choir", CC + "choir_bench.png"),
  prop(21, CC + "choir_bench.png"),
  insp("names_wall", 26, "threshold_names_wall", CC + "names_wall.png"),
  insp("book", 31, "court_book", CC + "book_of_arrivals.png"),
  npc("abbot", 35, "part1_04_abbot", "!" + BROKEN, S + "npc/abbot/abbot.json"),
  npc("abbot_after", 35, "part1_11_abbot_after", BROKEN + " !seal_memory_broken", S + "npc/abbot/abbot.json"),
  npc("abbot_vedran", 35, "part2_10_abbot_vedran", "seal_memory_broken !abbot_vedran_reconciled", S + "npc/abbot/abbot.json"),
  prop(37, S + "npc/vedran/vedran.json", flip=True, **{"if": "seal_memory_broken !abbot_vedran_reconciled"}),
  npc("abbot_late", 35, "part1_11_abbot_after", "abbot_vedran_reconciled", S + "npc/abbot/abbot.json"),
  {"type": "scripture", "id": "silent_hour_court", "x": 12, "y": F, "scripture": "scr_chronicle_silent_hour_court"},
  {"type": "scripture", "id": "bell_voice", "x": 19, "y": F, "scripture": "scr_revelation_bell_voice"},
  {"type": "scripture", "id": "blank_after_bell", "x": 44, "y": F, "scripture": "scr_blank_after_bell", "if": "seal:order"},
  prop(40, CC + "brazier.png"),
  {"type": "prop", "id": "guard", "x": 43, "y": F, "sprite": S + "npc/court_guard/court_guard.json", "flip": True},
  insp("gate", 48, "court_gate", CC + "court_gates.png"),
  {"type": "spawn", "id": "from_archive", "x": 56, "y": F},
  {"type": "use", "id": "to_archive", "x": 56, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "archive_stairs", "then_spawn": "from_court", "if": "seal:order"},
 ]})

# --- Цистерны --------------------------------------------------------------
m = flat(60)
# Водоём: полоса шипов-заглушек нет, просто ниша в полу (вода — будущий эффект).
save({
 "id": "cistern_halls", "location": "cistern_halls", "map_pos": [-2, 1], "status": "draft",
 "note": "Часть I, сцены 3 и 10: тихий разговор у воды; позже — новый источник через открывшийся проход.",
 "background": "#14202a",
 **area("cistern_halls"),
 "map": m,
 "entities": [
  {"type": "spawn", "id": "from_village", "x": 5, "y": F},
  {"type": "spawn", "id": "from_new_passage", "x": 54, "y": F},
  {"type": "use", "id": "back", "x": 3, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "lantern_village", "then_spawn": "from_cisterns", "if": "!" + BROKEN},
  {"type": "use", "id": "back_new", "x": 56, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_open.png",
   "then_room": "lantern_village", "then_spawn": "from_cisterns", "if": BROKEN},
  # Затворённый город (секрет расширения): дверь в нише слева, открыта после всех трёх печатей.
  {"type": "spawn", "id": "from_city", "x": 11, "y": F},
  {"type": "use", "id": "to_city", "x": 10, "y": F, "prompt": "prompt_enter", "prop": S + "props/common/gate.png",
   "then_room": "city_1", "then_spawn": "from_cisterns", "if": "seal:order seal:memory seal:time"},
  {"type": "inspect", "id": "sealed_door", "x": 10, "y": F, "inspect": "insp_cistern_sealed", "prop": S + "props/common/gate.png",
   "if": "!seal:time"},
  prop(12, CH + "mooring_post.png"),
  insp("water", 20, "cisterns_water", CH + "steps_into_water.png"),
  insp("boat", 30, "cisterns_boat", CH + "boat.png", oy=-40),
  prop(36, CH + "floating_candle.json", oy=-45, z=-1),
  prop(42, CH + "floating_candle.json", oy=-45, z=-1),
  # Цистерны — мирное место (здесь Тесса), врагов нет: утопленники живут в Нижних галереях.
  {"type": "trigger", "id": "tessa_talk", "x": 16, "y": F, "w": 3, "h": 4, "dialogue": "part1_05_cisterns", "if": "!" + BROKEN},
  npc("tessa", 24, "part1_02_tessa_workshop", "!" + BROKEN, TESSA),
  {"type": "trigger", "id": "new_water", "x": 50, "y": F, "w": 3, "h": 4, "dialogue": "part1_14_new_water",
   "if": "water_quest_started !restored_village_water"},
  npc("tessa_new", 46, "part1_02_tessa_workshop", "water_quest_started", TESSA),
 ]})
print("ok")
