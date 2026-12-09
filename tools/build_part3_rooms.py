# Мирные области частей III–IV (тред интеграции): python3 tools/build_part3_rooms.py .
# hourless_gallery, singer_loft (Последний певчий) и финальное испытание — тред механик.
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
DOOR = S + "props/church/door_closed.png"


def flat(w, open_right=False):
    rows = []
    for y in range(H):
        if y >= GROUND:
            rows.append("#" * w)
        else:
            r = ".." if open_right and y >= GROUND - 6 else "##"
            rows.append("##" + "." * (w - 4) + r)
    return rows


def area(name, tiles=None):
    tiles = tiles or name
    bg = name if os.path.exists(f"{root}/assets/sprites/backgrounds/{name}/far.png") else "temple_hall"
    if not os.path.exists(f"{root}/assets/sprites/tiles/{tiles}/tileset.json"):
        tiles = "temple_hall"
    return {"background": "#16151c", "tileset": S + f"tiles/{tiles}/tileset.json",
            "parallax": [{"texture": S + f"backgrounds/{bg}/far.png", "scroll": [0.0, 0.0]},
                         {"texture": S + f"backgrounds/{bg}/mid.png", "scroll": [0.3, 0.0]}]
            + ([{"texture": S + f"backgrounds/{bg}/light_shafts.png", "scroll": [0.3, 0.0]}]
               if os.path.exists(f"{root}/assets/sprites/backgrounds/{bg}/light_shafts.png") else [])
            + depth(bg)}


def who(sid, color):
    p = f"assets/sprites/npc/{sid}/{sid}.json"
    return {"sprite": "res://" + p} if os.path.exists(f"{root}/{p}") else {"color": color}


def scr(id, x, prop=T + "lectern.png", cond=None):
    e = {"type": "scripture", "id": id, "x": x, "y": F, "scripture": id, "prop": prop}
    if cond:
        e["if"] = cond
    return e


def save(room):
    with open(f"{root}/data/rooms/{room['id']}.json", "w", encoding="utf-8") as f:
        json.dump(room, f, ensure_ascii=False, indent=1)
        f.write("\n")


TIME = "seal:time"

save({
 "id": "still_gardens", "location": "still_gardens", "map_pos": [-6, 0], "status": "draft",
 "note": "Часть III, сцены 1 и 6: сады, листья которых не падают; после печати Времени — первая осень.",
 **area("still_gardens"), "map": flat(70),
 "entities": [
  {"type": "spawn", "id": "from_reading", "x": 6, "y": F},
  {"type": "spawn", "id": "from_gallery", "x": 66, "y": F},
  {"type": "use", "id": "to_reading", "x": 3, "y": F, "prompt": "prompt_enter", "prop": DOOR,
   "then_room": "reading_rooms", "then_spawn": "from_gardens"},
  {"type": "inspect", "id": "tree1", "x": 14, "y": F, "inspect": "garden_tree"},
  {"type": "rest_point", "id": "bench", "x": 20, "y": F, "prop": T + "pew.png"},
  {"type": "npc", "id": "ivel", "x": 30, "y": F, "dialogue": "part3_01_ivel", "if": "!" + TIME, **who("ivel", "#4e5e3a")},
  {"type": "npc", "id": "ivel_autumn", "x": 30, "y": F, "dialogue": "part3_05_ivel_autumn", "if": TIME, **who("ivel", "#4e5e3a")},
  {"type": "inspect", "id": "tree2", "x": 40, "y": F, "inspect": "garden_tree"},
  {"type": "inspect", "id": "tree3", "x": 56, "y": F, "inspect": "garden_tree"},
  {"type": "use", "id": "to_gallery", "x": 67, "y": F, "prompt": "prompt_enter", "prop": DOOR,
   "then_room": "hourless_gallery", "then_spawn": "from_gardens"},
 ]})

save({
 "id": "eternal_nave", "location": "eternal_nave", "map_pos": [-6, -3], "status": "draft",
 "note": "Часть III, сцены 3 и 6: огромный неф; служитель в последнем ряду; после печати — Ведран и путь к Выходу.",
 **area("eternal_nave"), "map": flat(80),
 "entities": [
  {"type": "spawn", "id": "from_gallery", "x": 5, "y": F},
  {"type": "spawn", "id": "from_loft", "x": 74, "y": F},
  {"type": "spawn", "id": "from_exit", "x": 40, "y": F},
  {"type": "use", "id": "to_gallery", "x": 3, "y": F, "prompt": "prompt_enter", "prop": DOOR,
   "then_room": "hourless_gallery", "then_spawn": "from_nave"},
  {"type": "inspect", "id": "pews1", "x": 12, "y": F, "inspect": "nave_pews", "prop": T + "pew.png"},
  {"type": "prop", "x": 17, "y": F, "prop": T + "pew.png"},
  {"type": "prop", "x": 22, "y": F, "prop": T + "pew.png"},
  {"type": "trigger", "id": "keeper_seen", "x": 26, "y": F, "w": 2, "h": 6, "dialogue": "part3_02_keeper_nave"},
  {"type": "prop", "id": "keeper", "x": 30, "y": F, "sprite": S + "npc/keeper/keeper.json", "flip": True, "if": "!saw_keeper_nave"},
  {"type": "rest_point", "id": "bench", "x": 34, "y": F, "prop": T + "pew.png"},
  scr("scr_apocrypha_gods_time", 46, T + "books.png"),
  {"type": "npc", "id": "vedran_edge", "x": 54, "y": F, "dialogue": "part3_09_vedran_edge", "if": TIME,
   "sprite": S + "npc/vedran/vedran.json"},
  {"type": "use", "id": "to_exit", "x": 60, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_open.png",
   "then_room": "the_exit", "then_spawn": "from_nave", "if": "exit_revealed"},
  {"type": "prop", "x": 66, "y": F, "prop": T + "candle_stand.png"},
  {"type": "use", "id": "to_loft", "x": 77, "y": F, "prompt": "prompt_enter", "prop": DOOR,
   "then_room": "singer_loft", "then_spawn": "from_nave"},
 ]})

save({
 "id": "the_exit", "location": "the_exit", "map_pos": [-6, -6], "status": "draft",
 "note": "Часть IV: последняя дверь, Смотритель (part4_01), выбор концовки. Испытание концовки «Выход» — механики (spawn trial).",
 **area("the_exit"), "map": flat(70),
 "entities": [
  {"type": "spawn", "id": "from_nave", "x": 5, "y": F},
  {"type": "spawn", "id": "trial", "x": 35, "y": F},
  {"type": "final_trial", "id": "trial", "x": 35, "y": F, "arena": [6, 64], "ceiling": 4, "duration": 45, "door_x": 64},
  {"type": "use", "id": "to_nave", "x": 3, "y": F, "prompt": "prompt_enter", "prop": DOOR,
   "then_room": "eternal_nave", "then_spawn": "from_exit", "if": "!ending_exit_chosen !ending_keeper_chosen !ending_liberation_chosen !ending_last_page_chosen"},
  {"type": "npc", "id": "keeper", "x": 58, "y": F, "dialogue": "part4_01_keeper_exit", "sprite": S + "npc/keeper/keeper.json",
   "if": "!ending_exit_chosen !ending_keeper_chosen !ending_liberation_chosen !ending_last_page_chosen"},
  {"type": "prop", "id": "last_door", "x": 64, "y": F, "prop": S + "props/common/gate.png"},
  {"type": "prop", "x": 52, "y": F, "prop": T + "candle_stand.png"},
 ]})
print("ok")
