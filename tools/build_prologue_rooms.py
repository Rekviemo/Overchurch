# Генерирует сюжетные комнаты пролога (тред интеграции): python3 tools/build_prologue_rooms.py .
import json, os, sys
root = sys.argv[1]
H = 23
GROUND = 19  # первая строка земли; ноги на строке 18

def flat(w, walls=True, ground=GROUND):
    rows = []
    for y in range(H):
        if y >= ground:
            rows.append("#" * w)
        else:
            row = "." * w
            if walls:
                row = "##" + row[2:-2] + "##"
            rows.append(row)
    return rows

def put(rows, x, y, ch):
    r = list(rows[y]); r[x] = ch; rows[y] = "".join(r)

S = "res://assets/sprites/"

def depth(name):
    """near (за героем) и fg (перед героем), если тред спрайтов их нарисовал."""
    out = []
    if os.path.exists(f"{root}/assets/sprites/backgrounds/{name}/near.png"):
        out.append({"texture": S + f"backgrounds/{name}/near.png", "scroll": [0.85, 0.0]})
    if os.path.exists(f"{root}/assets/sprites/backgrounds/{name}/fg.png"):
        out.append({"texture": S + f"backgrounds/{name}/fg.png", "scroll": [1.25, 0.0], "z": 10})
    return out

F = 18  # строка ног

def save(room):
    with open(f"{root}/data/rooms/{room['id']}.json", "w", encoding="utf-8") as f:
        json.dump(room, f, ensure_ascii=False, indent=1)
        f.write("\n")

# --- Пустошь ---------------------------------------------------------------
# Земля ниже обычного: большая церковь (330 px) целиком влезает в экран высотой 360.
WGROUND = 21
WF = WGROUND - 1
w = 120
m = flat(w, ground=WGROUND)
put(m, 4, WF, "P")
save({
 "id": "wasteland", "location": "wasteland", "status": "draft",
 "note": "Пролог, этап 1: путник идёт по пустоши к церкви (GDD 12.1). Сюжетная комната интеграции.",
 "background": "#2a1f24",
 "tileset": S + "tiles/wasteland/tileset.json", "tile_prefix": "ground",
 "parallax": [
  {"texture": S + "backgrounds/wasteland/sky.png", "scroll": [0.0, 0.0]},
  {"texture": S + "backgrounds/wasteland/far.png", "scroll": [0.1, 0.0]},
  {"texture": S + "backgrounds/wasteland/mid.png", "scroll": [0.3, 0.0]}] + depth("wasteland"),
 "map": m,
 "entities": [
  {"type": "trigger", "id": "start_thoughts", "x": 4, "y": WF, "w": 4, "h": 4, "dialogue": "prologue_01_wasteland"},
  {"type": "prop", "x": 12, "y": WF, "prop": S + "props/wasteland/dry_grass.png"},
  {"type": "inspect", "id": "signpost", "x": 20, "y": WF, "inspect": "wasteland_signpost", "prop": S + "props/wasteland/signpost.png"},
  {"type": "prop", "x": 28, "y": WF, "prop": S + "props/wasteland/dead_tree.png"},
  {"type": "inspect", "id": "bones", "x": 36, "y": WF, "inspect": "wasteland_bones", "prop": S + "props/wasteland/rock_small.png"},
  {"type": "prop", "x": 44, "y": WF, "prop": S + "props/wasteland/rock_big.png"},
  {"type": "inspect", "id": "dry_well", "x": 52, "y": WF, "inspect": "wasteland_dry_well", "prop": S + "props/wasteland/rock_big.png"},
  {"type": "prop", "x": 60, "y": WF, "prop": S + "props/wasteland/dry_grass.png"},
  {"type": "trigger", "id": "church_sighted", "x": 66, "y": WF, "w": 2, "h": 6, "dialogue": "prologue_01b_church_sighted"},
  {"type": "inspect", "id": "footprints", "x": 78, "y": WF, "inspect": "wasteland_footprints"},
  {"type": "prop", "x": 84, "y": WF, "prop": S + "props/wasteland/dry_grass.png"},
  {"type": "prop", "id": "church", "x": 100, "y": WF, "prop": S + "props/wasteland/church_exterior.png", "z": -2},
  {"type": "use", "id": "church_door", "x": 100, "y": WF, "prompt": "prompt_knock", "dialogue": "prologue_02_door", "then_room": "church_evening", "then_spawn": "door"},
  {"type": "inspect", "id": "church_windows", "x": 108, "y": WF, "inspect": "church_windows_outside"},
  {"type": "inspect", "id": "church_door_look", "x": 94, "y": WF, "inspect": "church_door_outside"}
 ]})

# --- Церковь вечером -------------------------------------------------------
def church(room_id, bg, note, entities):
    m = flat(40)
    save({"id": room_id, "location": "little_church", "status": "draft", "note": note, "background": "#1a1410",
          "tileset": S + "tiles/church/tileset.json", "tile_prefix": "wood",
          "parallax": [{"texture": S + "backgrounds/church/" + bg, "scroll": [0.0, 0.0]}] + depth("church"),
          "map": m, "entities": entities})

P = S + "props/church/"
church("church_evening", "room_evening.png",
 "Пролог, этапы 2-3: ужин со служителем, осмотр, сон на скамье (GDD 12.2-12.3).", [
  {"type": "spawn", "id": "door", "x": 6, "y": F},
  {"type": "prop", "x": 4, "y": F, "prop": P + "door_closed.png", "z": -2},
  {"type": "inspect", "id": "window", "x": 10, "y": F, "inspect": "church_window"},
  {"type": "prop", "id": "table", "x": 18, "y": F, "prop": P + "table.png"},
  {"type": "prop", "x": 16, "y": F, "oy": -26, "prop": P + "bread.png", "if": "!supper_done"},
  {"type": "prop", "x": 20, "y": F, "oy": -26, "prop": P + "jug.png"},
  {"type": "npc", "id": "keeper", "x": 22, "y": F, "sprite": S + "npc/keeper/keeper.json", "dialogue": "prologue_03_supper", "if": "!supper_done"},
  {"type": "prop", "id": "keeper_after", "x": 22, "y": F, "sprite": S + "npc/keeper/keeper.json", "flip": True, "if": "supper_done"},
  {"type": "inspect", "id": "book", "x": 26, "y": F, "inspect": "church_book"},
  {"type": "inspect", "id": "candle", "x": 29, "y": F, "inspect": "church_candle", "prop": P + "candle_single.png"},
  {"type": "inspect", "id": "bench_look", "x": 33, "y": F, "inspect": "church_bench", "prop": P + "bench_blanket.png", "if": "!supper_done"},
  {"type": "use", "id": "bench_sleep", "x": 33, "y": F, "prompt": "prompt_rest", "prop": P + "bench_blanket.png", "dialogue": "prologue_04_night", "then_room": "church_morning", "then_spawn": "bench", "if": "supper_done"},
  {"type": "inspect", "id": "icons", "x": 36, "y": F, "inspect": "church_icons"},
  {"type": "scripture", "id": "parable", "x": 13, "y": F, "scripture": "scr_parable_traveler"}
 ])

church("church_morning", "room_evening.png",
 "Пролог, этап 4: утро, хлеб в дорогу, дверь (GDD 12.4). Фон пока вечерний: утреннего фона ещё нет.", [
  {"type": "spawn", "id": "bench", "x": 31, "y": F},
  {"type": "trigger", "id": "morning_thoughts", "x": 31, "y": F, "w": 4, "h": 4, "dialogue": "prologue_05_morning"},
  {"type": "use", "id": "front_door", "x": 4, "y": F, "prompt": "prompt_open", "prop": P + "door_closed.png", "then_flow": True},
  {"type": "inspect", "id": "windows_count", "x": 10, "y": F, "inspect": "church_windows_count"},
  {"type": "prop", "id": "table", "x": 18, "y": F, "prop": P + "table.png"},
  {"type": "prop", "x": 20, "y": F, "oy": -26, "prop": P + "jug.png"},
  {"type": "use", "id": "take_bread", "x": 17, "y": F, "prompt": "prompt_take", "prop": P + "bread_wrapped.png", "oy": -26, "dialogue": "prologue_05b_take_bread", "if": "!item:travel_bread"},
  {"type": "inspect", "id": "table_look", "x": 17, "y": F, "inspect": "church_table_morning", "if": "item:travel_bread"},
  {"type": "inspect", "id": "book", "x": 26, "y": F, "inspect": "church_book"},
  {"type": "inspect", "id": "candle", "x": 29, "y": F, "inspect": "church_candle", "prop": P + "candle_single.png"},
  {"type": "prop", "x": 33, "y": F, "prop": P + "bench_blanket.png"},
  {"type": "inspect", "id": "icons", "x": 36, "y": F, "inspect": "church_icons"}
 ])

# --- Порог Храма -----------------------------------------------------------
w = 80
m = flat(w)
T = S + "props/temple_hall/"
save({
 "id": "threshold", "location": "threshold", "status": "draft",
 "note": "Пролог, этапы 6-7: первая область Храма, дверь назад, встреча с Тессой (GDD 12.6-12.7).",
 "background": "#1b1d26",
 "tileset": S + "tiles/temple_hall/tileset.json",
 "parallax": [
  {"texture": S + "backgrounds/temple_hall/far.png", "scroll": [0.0, 0.0]},
  {"texture": S + "backgrounds/temple_hall/mid.png", "scroll": [0.3, 0.0]},
  {"texture": S + "backgrounds/temple_hall/light_shafts.png", "scroll": [0.3, 0.0]}] + depth("temple_hall"),
 "map": m,
 "entities": [
  {"type": "spawn", "id": "default", "x": 7, "y": F},
  {"type": "use", "id": "door_back", "x": 4, "y": F, "prompt": "prompt_open", "prop": S + "props/church/door_closed.png", "dialogue": "prologue_06_no_way_back", "if": "!learned_no_way_back"},
  {"type": "inspect", "id": "door_back_after", "x": 4, "y": F, "inspect": "threshold_door_back", "prop": S + "props/church/door_closed.png", "if": "learned_no_way_back"},
  {"type": "inspect", "id": "view", "x": 12, "y": F, "inspect": "threshold_view"},
  {"type": "inspect", "id": "names_wall", "x": 18, "y": F, "inspect": "threshold_names_wall"},
  {"type": "prop", "x": 22, "y": F, "prop": T + "candle_stand.png"},
  {"type": "scripture", "id": "scr_blank", "x": 25, "y": F, "scripture": "scr_blank_morning", "prop": T + "lectern.png"},
  {"type": "inspect", "id": "fountain", "x": 30, "y": F, "inspect": "threshold_fountain"},
  {"type": "rest_point", "id": "pew", "x": 34, "y": F, "prop": T + "pew.png"},
  {"type": "inspect", "id": "lantern", "x": 38, "y": F, "inspect": "threshold_lantern", "prop": T + "candles_floor.png"},
  {"type": "scripture", "id": "scr_chronicle", "x": 42, "y": F, "scripture": "scr_chronicle_thirty_one", "prop": T + "books.png"},
  {"type": "inspect", "id": "shrine", "x": 46, "y": F, "inspect": "threshold_shrine", "prop": T + "candle_stand.png"},
  {"type": "scripture", "id": "scr_revelation", "x": 50, "y": F, "scripture": "scr_revelation_preserved", "prop": T + "lectern.png"},
  {"type": "trigger", "id": "tessa_meet", "x": 56, "y": F, "w": 2, "h": 6, "dialogue": "prologue_07_tessa"},
  {"type": "npc", "id": "tessa", "x": 62, "y": F, "sprite": S + "npc/tessa/tessa.json", "dialogue": "prologue_07_tessa", "if": "!tessa_guides"},
  # Тесса всегда здесь (раньше ждала попытки выйти назад, и без неё дальше было не пройти).
  # После разговора она ждёт у прохода в посёлок.
  {"type": "prop", "id": "tessa_waits", "x": 74, "y": F, "sprite": S + "npc/tessa/tessa.json", "flip": True, "if": "tessa_guides"},
  {"type": "inspect", "id": "far_tower", "x": 66, "y": F, "inspect": "threshold_far_tower"},
  {"type": "scripture", "id": "scr_prophecy", "x": 16, "y": F, "scripture": "scr_prophecy_4113", "prop": T + "books.png"},
  {"type": "scripture", "id": "scr_paradox", "x": 59, "y": F, "scripture": "scr_paradox_end", "prop": T + "lectern.png"},
  {"type": "scripture", "id": "scr_apocrypha", "x": 70, "y": F, "scripture": "scr_apocrypha_first_guests", "prop": T + "books.png"},
  {"type": "use", "id": "to_village", "x": 76, "y": F, "prompt": "prompt_enter", "then_flow": True, "if": "tessa_guides"}
 ]})
print("ok")
