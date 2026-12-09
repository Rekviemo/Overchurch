class_name MapView
extends Control
## Карта посещённых комнат (клавиша M / Tab, кнопка Back).
## Комната попадает на карту, если в её JSON есть "map_pos": [x, y] —
## координаты левого верхнего угла в «экранах» (40×23 клеток). Размер на
## карте считается по размеру комнаты. Показываются только посещённые
## комнаты (флаг visited_<id>), текущая подсвечена, путник — точкой.

const CELL := 20.0                 # пикселей карты на один экран комнаты
const SCREEN_CELLS := Vector2(40, 23)

var current_room := ""
var player_pos := Vector2.ZERO     # в пикселях комнаты
var _rooms: Dictionary = {}        # id -> Rect2 в экранах


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scan()


func _scan() -> void:
	_rooms.clear()
	for f in DirAccess.get_files_at(Room.ROOMS_DIR):
		if not f.ends_with(".json"):
			continue
		var d := Room.load_data(f.get_basename())
		if not d.has("map_pos"):
			continue
		var m: Array = d.get("map", [])
		var w := 0
		for line in m:
			w = maxi(w, String(line).length())
		var size := Vector2(ceilf(w / SCREEN_CELLS.x), ceilf(m.size() / SCREEN_CELLS.y))
		var pos: Array = d["map_pos"]
		_rooms[f.get_basename()] = Rect2(Vector2(float(pos[0]), float(pos[1])), size)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.88))
	if not _rooms.has(current_room):
		return
	var center := size * 0.5
	var cur: Rect2 = _rooms[current_room]
	var origin := center - (cur.position + cur.size * 0.5) * CELL
	for id in _rooms:
		if id != current_room and not Game.has_flag(StringName("visited_" + id)):
			continue
		var r: Rect2 = _rooms[id]
		var px := Rect2(origin + r.position * CELL, r.size * CELL).grow(-1.0)
		var fill := Color("#3a3d4a") if id != current_room else Color("#6b5a3a")
		draw_rect(px, fill)
		draw_rect(px, Color("#b89b5e"), false, 1.0)
	var room_px := Vector2(cur.size.x * SCREEN_CELLS.x, cur.size.y * SCREEN_CELLS.y) * WorldConst.TILE
	var rel := Vector2(player_pos.x / room_px.x, player_pos.y / room_px.y)
	var dot := origin + (cur.position + rel * cur.size) * CELL
	draw_circle(dot, 2.5, Color("#f4e8d0"))
