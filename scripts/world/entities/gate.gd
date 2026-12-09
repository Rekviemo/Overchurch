extends RoomEntity
## Твёрдая преграда, исчезающая по условию.
## {"type":"gate","x":..,"y":..,"w":клеток,"h":клеток,"open_if":"seal:order"}
## "solve_flag":"name"? — при первом открытии ставит флаг и дальше открыта всегда.
## x,y — ЛЕВАЯ ВЕРХНЯЯ клетка. Так печати и способности открывают новые
## маршруты в уже посещённых комнатах (GDD §4.3, §8.3).

const GATE_TEX := "res://assets/sprites/props/common/gate.png"

var _body: StaticBody2D
var _size := Vector2.ZERO
var _open := false


func setup() -> void:
	_size = Vector2(int(data.get("w", 1)), int(data.get("h", 3))) * T
	position = Vector2(int(data.get("x", 0)), int(data.get("y", 0))) * T
	_body = StaticBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = _size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = _size * 0.5
	_body.add_child(col)
	add_child(_body)
	Game.flags_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var solve := StringName(String(data.get("solve_flag", "")))
	_open = (solve != &"" and Game.has_flag(solve)) or Game.check_condition(String(data.get("open_if", "")))
	# Решённая головоломка остаётся решённой, даже если потом сбить переключатели.
	if _open and solve != &"" and not Game.has_flag(solve):
		Game.set_flag.call_deferred(solve)
	# Отложенно: флаг может смениться внутри физического колбэка (подбор предмета).
	_body.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED if _open else Node.PROCESS_MODE_INHERIT)
	queue_redraw()


func _draw() -> void:
	if _open:
		draw_rect(Rect2(Vector2.ZERO, _size), Color(0.6, 0.55, 0.4, 0.12), false, 1.0)
		return
	if ResourceLoader.exists(GATE_TEX):
		var tex: Texture2D = load(GATE_TEX)
		# Решётка 32×64: по ширине растягиваем, по высоте повторяем.
		var y := 0.0
		while y < _size.y:
			var hh := minf(tex.get_height(), _size.y - y)
			draw_texture_rect_region(tex, Rect2(0, y, _size.x, hh), Rect2(0, 0, tex.get_width(), hh))
			y += hh
		return
	draw_rect(Rect2(Vector2.ZERO, _size), Color("#2e2b36"))
	draw_rect(Rect2(Vector2.ZERO, _size), Color("#8a7346"), false, 2.0)
	var c := _size * 0.5
	draw_arc(c, minf(_size.x, _size.y) * 0.3, 0, TAU, 16, Color("#b89b5e"), 1.5)
