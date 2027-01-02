extends RoomEntity
## Вода с уровнем: поверхность выбирается первым выполненным условием из "levels"
## и плавно к нему едет. Упасть в воду — как на шипы (возврат на опору).
## По воде плавают доски (float_plank), их поднимает и опускает вместе с ней.
## {"type":"water","x0":..,"x1":..,"bottom":ряд,"levels":[["valve_up",8],["",16]]}
## Ряд — номер клетки, верх которой — поверхность.

var x0 := 0.0
var x1 := 0.0
var bottom := 0.0
var level := 0.0          # y поверхности в px (комната)
var _area: Area2D
var _shape: RectangleShape2D
var _t := 0.0


func setup() -> void:
	position = Vector2.ZERO
	x0 = float(int(data.get("x0", 0))) * T
	x1 = float(int(data.get("x1", 0)) + 1) * T
	bottom = float(int(data.get("bottom", 0)) + 1) * T
	level = _target()
	_area = Area2D.new()
	_area.collision_layer = WorldConst.LAYER_HAZARDS
	_area.collision_mask = 0
	_area.monitoring = false
	_area.set_meta("hazard", true)
	_shape = RectangleShape2D.new()
	var col := CollisionShape2D.new()
	col.shape = _shape
	_area.add_child(col)
	add_child(_area)
	_place()
	z_index = 3


func _target() -> float:
	for l in data.get("levels", []):
		if String(l[0]) == "" or Game.check_condition(String(l[0])):
			return float(int(l[1])) * T
	return bottom


func surface() -> float:
	return level


func _place() -> void:
	var top := level + 10.0
	_shape.size = Vector2(x1 - x0, maxf(2.0, bottom - top))
	(_area.get_child(0) as CollisionShape2D).position = Vector2((x0 + x1) * 0.5, (top + bottom) * 0.5)


func _physics_process(delta: float) -> void:
	_t += delta
	var want := _target()
	if absf(want - level) > 0.5:
		var was := level
		level = move_toward(level, want, 2.0 * U * delta)
		if int(was / 8.0) != int(level / 8.0):
			Audio.play_sfx_id("drowned_rise", -18.0, 0.7)
		_place()
	queue_redraw()


func _draw() -> void:
	if bottom <= level:
		return
	draw_rect(Rect2(x0, level, x1 - x0, bottom - level), Color(0.12, 0.25, 0.34, 0.62))
	var pts := PackedVector2Array()
	var x := x0
	while x <= x1:
		pts.append(Vector2(x, level + sin(x * 0.12 + _t * 2.5) * 1.5))
		x += 4.0
	draw_polyline(pts, Color(0.6, 0.8, 0.9, 0.8), 1.5)
