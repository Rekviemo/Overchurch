class_name MapView
extends Control
## Карта посещённых комнат (клавиша M / Tab, кнопка Back).
## Комната попадает на карту, если в её JSON есть "map_pos": [x, y] —
## координаты левого верхнего угла в «экранах» (40×23 клеток). Размер на
## карте считается по размеру комнаты. Показываются только посещённые
## комнаты (флаг visited_<id>), текущая подсвечена, путник — точкой.
## Цели дневника отмечают свои комнаты: «!» (посещённая) или пунктир с «?» (ещё нет).
## Свои метки: стрелки двигают курсор, «Действие» ставит/убирает метку, «Удар» меняет её вид.

const CELL := 20.0                 # пикселей карты на один экран комнаты
const SCREEN_CELLS := Vector2(40, 23)

var current_room := ""
var player_pos := Vector2.ZERO     # в пикселях комнаты
var _rooms: Dictionary = {}        # id -> Rect2 в экранах
var _cursor := Vector2.ZERO        # в экранах карты
var _origin := Vector2.ZERO
var _t := 0.0
const CURSOR_STEP := 0.5
const MARK_COLORS: Array[Color] = [Color("#e8b860"), Color("#d0574f"), Color("#6fb0d8"), Color("#9fd07a")]
const MARK_DIST := 0.4             # метка под курсором, если ближе (в экранах)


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


## Карту открыли: курсор — на путнике.
func open() -> void:
	_fit()
	if _rooms.has(current_room):
		var cur: Rect2 = _rooms[current_room]
		var room_px := Vector2(cur.size.x * SCREEN_CELLS.x, cur.size.y * SCREEN_CELLS.y) * WorldConst.TILE
		_cursor = cur.position + Vector2(player_pos.x / room_px.x, player_pos.y / room_px.y) * cur.size
	else:
		_cursor = Vector2.ZERO
	queue_redraw()


## Карта всегда во весь кадр 640×360. Скрытый Control под CanvasLayer мог остаться
## нулевого размера — тогда всё рисовалось от левого верхнего угла.
func _fit() -> void:
	var vs: Vector2 = get_viewport_rect().size
	set_anchors_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = vs


func _process(delta: float) -> void:
	if visible:
		if size != get_viewport_rect().size:
			_fit()
		_t += delta
		queue_redraw()


## Ввод открытой карты (World передаёт сюда всё, кроме закрытия). true — событие наше.
func handle_input(event: InputEvent) -> bool:
	var d := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed:
		# Мышь: ЛКМ — метка там, куда кликнули; ПКМ — сменить вид метки; колесо — ничего.
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_cursor += ((event as InputEventMouseButton).position - size * 0.5) / CELL
			if event.button_index == MOUSE_BUTTON_LEFT:
				_toggle_marker()
			else:
				var j := _marker_at_cursor()
				if j >= 0:
					Game.map_markers[j]["kind"] = (int(Game.map_markers[j].get("kind", 0)) + 1) % MARK_COLORS.size()
			queue_redraw()
			return true
		return false
	if event.is_action_pressed(&"ui_left", true) or event.is_action_pressed(&"move_left", true):
		d.x = -1
	elif event.is_action_pressed(&"ui_right", true) or event.is_action_pressed(&"move_right", true):
		d.x = 1
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"move_up", true):
		d.y = -1
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"move_down", true):
		d.y = 1
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		_toggle_marker()
		return true
	elif event.is_action_pressed(&"attack"):
		var i := _marker_at_cursor()
		if i >= 0:
			Game.map_markers[i]["kind"] = (int(Game.map_markers[i].get("kind", 0)) + 1) % MARK_COLORS.size()
		queue_redraw()
		return true
	else:
		return false
	_cursor += d * CURSOR_STEP
	queue_redraw()
	return true


func _marker_at_cursor() -> int:
	for i in Game.map_markers.size():
		var m: Dictionary = Game.map_markers[i]
		if Vector2(float(m["x"]), float(m["y"])).distance_to(_cursor) < MARK_DIST:
			return i
	return -1


func _toggle_marker() -> void:
	var i := _marker_at_cursor()
	if i >= 0:
		Game.map_markers.remove_at(i)
	else:
		Game.map_markers.append({"x": _cursor.x, "y": _cursor.y, "kind": 0})
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.88))
	# Заголовок и подсказка рисуются всегда, даже там, где карты нет:
	# иначе экран просто темнеет и кажется, что игра зависла.
	draw_string(Fonts.title(), Vector2(8, 19), Dialogue.ui("map_title"), HORIZONTAL_ALIGNMENT_LEFT, -1, Fonts.SIZE_HEADING,
		Color("#e8b860"))
	var hint := Dialogue.ui("map_hint", {"mark": Game.key_name(&"interact"), "kind": Game.key_name(&"attack"),
		"key": Game.key_name(&"map")})
	draw_string(ThemeDB.fallback_font, Vector2(8, size.y - 8), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, 9,
		Color(0.75, 0.72, 0.65, 0.85))
	var center := size * 0.5
	var here := _rooms.has(current_room)
	if not here:
		draw_string(ThemeDB.fallback_font, Vector2(0, center.y - 30), Dialogue.ui("map_no_room"),
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color(0.85, 0.8, 0.7, 0.9))
	var cur: Rect2 = _rooms[current_room] if here else Rect2(Vector2.ZERO, Vector2.ONE)
	# Карта едет за курсором, чтобы можно было ставить метки далеко от путника.
	var origin := center - _cursor * CELL
	_origin = origin
	var hints: Array = Journal.hinted_rooms()
	for id in hints:
		if _rooms.has(id) and id != current_room and not Game.has_flag(StringName("visited_" + id)):
			var rr: Rect2 = _rooms[id]
			var hr := Rect2(origin + rr.position * CELL, rr.size * CELL).grow(-1.0)
			_dashed_rect(hr, Color("#b89b5e"))
			draw_string(ThemeDB.fallback_font, hr.get_center() + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e8b860"))
	for id in _rooms:
		if id != current_room and not Game.has_flag(StringName("visited_" + id)):
			continue
		var r: Rect2 = _rooms[id]
		var px := Rect2(origin + r.position * CELL, r.size * CELL).grow(-1.0)
		var fill := Color("#3a3d4a") if id != current_room else Color("#6b5a3a")
		draw_rect(px, fill)
		draw_rect(px, Color("#b89b5e"), false, 1.0)
	if here:
		var room_px := Vector2(cur.size.x * SCREEN_CELLS.x, cur.size.y * SCREEN_CELLS.y) * WorldConst.TILE
		var rel := Vector2(player_pos.x / room_px.x, player_pos.y / room_px.y)
		var dot: Vector2 = origin + (cur.position + rel * cur.size) * CELL
		draw_circle(dot, 2.5, Color("#f4e8d0"))
	# Цели дневника в посещённых комнатах: мигающий «!».
	var pulse := 0.6 + 0.4 * sin(_t * 4.0)
	for id in hints:
		if _rooms.has(id) and (id == current_room or Game.has_flag(StringName("visited_" + id))):
			var r: Rect2 = _rooms[id]
			var c: Vector2 = origin + (r.position + r.size * 0.5) * CELL
			draw_string(ThemeDB.fallback_font, c + Vector2(-2, 5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				Color(0.95, 0.75, 0.35, pulse))
	# Свои метки.
	for m in Game.map_markers:
		var p := origin + Vector2(float(m["x"]), float(m["y"])) * CELL
		var col: Color = MARK_COLORS[int(m.get("kind", 0)) % MARK_COLORS.size()]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4, 0), p + Vector2(0, 5), p + Vector2(-4, 0)]), col)
		draw_polyline(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4, 0), p + Vector2(0, 5), p + Vector2(-4, 0), p + Vector2(0, -5)]), Color(0, 0, 0, 0.7), 1.0)
	# Курсор.
	var cp := center
	draw_line(cp + Vector2(-7, 0), cp + Vector2(-3, 0), Color("#f4e8d0"), 1.0)
	draw_line(cp + Vector2(3, 0), cp + Vector2(7, 0), Color("#f4e8d0"), 1.0)
	draw_line(cp + Vector2(0, -7), cp + Vector2(0, -3), Color("#f4e8d0"), 1.0)
	draw_line(cp + Vector2(0, 3), cp + Vector2(0, 7), Color("#f4e8d0"), 1.0)


func _dashed_rect(r: Rect2, c: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(pts[i], pts[i + 1], c, 1.0, 3.0)
