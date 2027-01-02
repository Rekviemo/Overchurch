extends RoomEntity
## Колокольчик с нотой для мелодии: удар — звук своей высоты; ноты собирает
## melody (сущность с "sequence"). {"type":"tone_bell","x":..,"y":..,"note":0..6,
## "melody":"id сущности melody","hang":2?,"dots":false?} — размер колокольчика по высоте ноты,
## точки-номер ноты только при "dots".

const PITCH := [0.75, 0.84, 0.94, 1.0, 1.12, 1.26, 1.41]

var _hit: Area2D
var _swing := 0.0


func setup() -> void:
	_hit = Area2D.new()
	_hit.collision_layer = WorldConst.LAYER_ENEMIES
	_hit.collision_mask = 0
	_hit.monitoring = false
	_hit.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(18, 20)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = _bell()
	_hit.add_child(col)
	add_child(_hit)


func _bell() -> Vector2:
	return Vector2(0, -float(data.get("hang", 2)) * T - 10.0)


func note() -> int:
	return int(data.get("note", 0))


func ring() -> void:
	_swing = 0.6
	Audio.play_sfx_id("bell_toll", -6.0, PITCH[clampi(note(), 0, PITCH.size() - 1)] * 1.5)
	var m := room.get_node_or_null(String(data.get("melody", "")))
	if m and m.has_method("heard"):
		m.heard(note())


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	ring()


func is_armored() -> bool:
	return true


func _process(delta: float) -> void:
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - delta)
		queue_redraw()


func _draw() -> void:
	var b := _bell()
	draw_line(Vector2(0, -float(data.get("hang", 2)) * T - 22.0), b + Vector2(0, -8), Color("#4a4755"), 1.0)
	var a := sin(_swing * 20.0) * _swing * 0.5
	# Чем ниже нота, тем больше колокольчик: высоту на слух можно сверить глазами.
	var k := 1.3 - note() * 0.1
	var pts := PackedVector2Array()
	for p in [Vector2(-5, -8), Vector2(5, -8), Vector2(8, 4), Vector2(10, 8), Vector2(-10, 8), Vector2(-8, 4)]:
		pts.append(b + (p * k).rotated(a))
	var hue := [Color("#8a6a3a"), Color("#9a7a40"), Color("#a8813a"), Color("#b89048"), Color("#c09a50"), Color("#cda860"), Color("#d9b566")]
	draw_colored_polygon(pts, hue[clampi(note(), 0, 6)])
	if bool(data.get("dots", false)):
		for i in note() + 1:
			draw_circle(b + Vector2(-6 + i * 2, 12).rotated(a), 0.8, Color("#d8c8a0"))
