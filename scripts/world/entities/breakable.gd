extends RoomEntity
## Разрушаемая стена (секретный проход, GDD §8.3). Создаётся комнатой сама
## из связных клеток 'B' в карте — в "entities" её писать не нужно.
## Выглядит как обычная стена с едва заметной трещиной. После нужного числа
## ударов исчезает навсегда (флаг broken_<комната>_<id>).

const HITS := 3

var _cells: Array = []
var _body: StaticBody2D
var _hp := HITS
var _shake := 0.0


func setup() -> void:
	_cells = data.get("cells", [])
	if Game.has_flag(persistent_key("broken")):
		room.mark_broken(_cells)
		queue_free()
		return
	_body = StaticBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	_body.set_meta("hit_target", self)
	for c in _cells:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(T, T)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(c.x * T + T * 0.5, c.y * T + T * 0.5)
		_body.add_child(col)
	add_child(_body)


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	_hp -= 1
	_shake = 0.15
	if _hp > 0:
		queue_redraw()
		return
	Game.set_flag(persistent_key("broken"))
	room.mark_broken(_cells)
	queue_free()


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		position = Vector2(randf_range(-1.5, 1.5), 0) if _shake > 0.0 else Vector2.ZERO


func _draw() -> void:
	# Трещина-подсказка на верхней левой клетке; с каждым ударом заметнее.
	if _cells.is_empty():
		return
	var c: Vector2i = _cells[0]
	var p := Vector2(c.x * T, c.y * T)
	var a := 0.18 + 0.25 * (HITS - _hp)
	var col := Color(0.05, 0.05, 0.07, a)
	draw_polyline(PackedVector2Array([p + Vector2(4, 2), p + Vector2(8, 7), p + Vector2(6, 11), p + Vector2(11, 15)]), col, 1.0)
