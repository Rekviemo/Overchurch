# Мирные области части II (тред интеграции): python3 tools/build_part2_rooms.py .
# Архив, его лестница и Сердце Архива с боссом — тред механик.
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


def flat(w):
    return ["#" * w if y >= GROUND else "##" + "." * (w - 4) + "##" for y in range(H)]


def area(name, tiles="temple_hall"):
    bg = name if name else "temple_hall"
    import os
    if not os.path.exists(f"{root}/assets/sprites/backgrounds/{bg}/far.png"):
        bg = "temple_hall"
    if not os.path.exists(f"{root}/assets/sprites/tiles/{tiles}/tileset.json"):
        tiles = "temple_hall"
    return {"background": "#16151c", "tileset": S + f"tiles/{tiles}/tileset.json",
            "parallax": [{"texture": S + f"backgrounds/{bg}/far.png", "scroll": [0.0, 0.0]},
                         {"texture": S + f"backgrounds/{bg}/mid.png", "scroll": [0.3, 0.0]}] + depth(bg)}


def sprite_or_color(sid, color):
    import os
    p = f"assets/sprites/npc/{sid}/{sid}.json"
    return {"sprite": "res://" + p} if os.path.exists(f"{root}/{p}") else {"color": color}


def save(room):
    with open(f"{root}/data/rooms/{room['id']}.json", "w", encoding="utf-8") as f:
        json.dump(room, f, ensure_ascii=False, indent=1)
        f.write("\n")


MEM = "seal_memory_broken"

save({
 "id": "copyists_quarter", "location": "copyists_quarter", "map_pos": [5, 3], "status": "draft",
 "note": "Часть II, сцена 2: поселение переписчиков внутри Архива, Ноэма, место отдыха.",
 **area("copyists_quarter"),
 "map": flat(60),
 "entities": [
  {"type": "spawn", "id": "from_halls", "x": 55, "y": F},
  {"type": "use", "id": "to_halls", "x": 57, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "archive_halls", "then_spawn": "from_quarter"},
  {"type": "inspect", "id": "desk", "x": 12, "y": F, "inspect": "copyists_desk", "prop": T + "lectern.png"},
  {"type": "rest_point", "id": "bench", "x": 18, "y": F, "prop": T + "pew.png"},
  {"type": "npc", "id": "noema", "x": 26, "y": F, "dialogue": "part2_02_noema", "if": "!seal:time",
   **sprite_or_color("noema", "#4b4a3a")},
  {"type": "npc", "id": "noema_after", "x": 26, "y": F, "dialogue": "part3_07_noema_after", "if": "seal:time",
   **sprite_or_color("noema", "#4b4a3a")},
  {"type": "inspect", "id": "empty_shelf", "x": 33, "y": F, "inspect": "archive_empty_shelf", "prop": T + "books.png"},
  {"type": "scripture", "id": "vedran_record", "x": 39, "y": F, "scripture": "scr_chronicle_vedran_record", "prop": T + "lectern.png"},
  {"type": "scripture", "id": "forgetting", "x": 45, "y": F, "scripture": "scr_revelation_forgetting", "prop": T + "books.png"},
  {"type": "prop", "x": 8, "y": F, "prop": T + "candle_stand.png"},
  {"type": "prop", "x": 50, "y": F, "prop": T + "candle_stand.png"},
 ]})

save({
 "id": "reading_rooms", "location": "reading_rooms", "map_pos": [5, 4], "status": "draft",
 "note": "Часть II, сцены 3 и 7-8: светлые читальни, Незнакомка до и после печати Памяти.",
 **area("reading_rooms"),
 "map": flat(50),
 "entities": [
  {"type": "spawn", "id": "from_halls", "x": 45, "y": F},
  {"type": "use", "id": "to_halls", "x": 47, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "archive_halls", "then_spawn": "from_reading"},
  {"type": "inspect", "id": "window", "x": 10, "y": F, "inspect": "reading_room_window"},
  {"type": "spawn", "id": "from_gardens", "x": 5, "y": F},
  {"type": "use", "id": "to_gardens", "x": 3, "y": F, "prompt": "prompt_enter", "prop": S + "props/church/door_closed.png",
   "then_room": "still_gardens", "then_spawn": "from_reading", "if": "seal:memory"},
  {"type": "prop", "x": 16, "y": F, "prop": T + "pew.png"},
  {"type": "npc", "id": "stranger", "x": 22, "y": F, "dialogue": "part2_03_stranger", "if": "!" + MEM,
   **sprite_or_color("stranger", "#5a5560")},
  {"type": "npc", "id": "stranger_after", "x": 22, "y": F, "dialogue": "part2_08_stranger_after", "if": MEM,
   **sprite_or_color("stranger", "#5a5560")},
  {"type": "prop", "x": 28, "y": F, "prop": T + "lectern.png"},
  {"type": "prop", "x": 34, "y": F, "prop": T + "books.png"},
  {"type": "prop", "x": 38, "y": F, "prop": T + "candle_stand.png"},
 ]})
print("ok")
