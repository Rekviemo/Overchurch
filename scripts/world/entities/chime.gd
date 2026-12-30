extends RoomEntity
## Немой колокольчик (способность «Колокольный зов», печать Порядка).
## Мечом его не разбудить: от удара он лишь глухо стукнет. Зов заставляет его
## звенеть — ставится флаг (открывает решётки: "open_if": "<flag>").
## {"type":"chime","x":..,"y":..,"flag":"chime_deep","hang":3? (клеток цепи),"bad":false?}
## "ring_time":сек? — звенит и снова немеет (флаг снимается).
## "bad" — красная медь: его будить нельзя (условие решётки с "!флаг"), сброс — reset_lever.

var _flag: StringName
var _hit: Area2D
var _swing := 0.0
var _t := 0.0
var _ring := 0.0
var _left := 0.0


func setup() -> void:
	_flag = StringName(String(data.get("flag", entity_id())))
	_hit = Area2D.new()
	_hit.collision_layer = WorldConst.LAYER_ENEMIES
	_hit.collision_mask = 0
	_hit.monitoring = false
	_hit.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 18)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = _bell_pos()
	_hit.add_child(col)
	add_child(_hit)


func _bell_pos() -> Vector2:
	return Vector2(0, -float(data.get("hang", 0)) * T - 10.0)


func is_armored() -> bool:
	return true


## Меч: глухой стук, колокольчик качнётся — но молчит.
func take_hit(_amount: int, _from_pos: Vector2) -> void:
	_swing = 0.35


## Колокольный зов.
func bell_call(_from: Vector2) -> void:
	_swing = 1.0
	_ring = 1.6
	_left = float(data.get("ring_time", 0.0))
	if not Game.has_flag(_flag):
		Game.set_flag(_flag)
		Audio.play_sfx_id("bell_toll", -4.0)
		var w := world()
		if w:
			w.shake(0.15)


func _process(delta: float) -> void:
	_t += delta
	# "ring_time": звенит столько секунд и снова немеет (несколько колокольчиков — разом).
	if data.has("ring_time") and Game.has_flag(_flag):
		_left -= delta
		if _left <= 0.0:
			Game.set_flag(_flag, false)
	_swing = maxf(_swing - delta * 0.6, 0.0)
	_ring = maxf(_ring - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var top := Vector2(0, -float(data.get("hang", 0)) * T - 24.0)
	var ang := sin(_t * 9.0) * 0.5 * _swing
	var b := _bell_pos().rotated(0.0)
	var pivot := top
	var tip := pivot + (b + Vector2(0, 6) - pivot).rotated(ang)
	draw_line(Vector2(0, top.y - float(data.get("hang", 0)) * 0.0), pivot, Color("#4a4440"), 1.0)
	if float(data.get("hang", 0)) > 0.0:
		draw_line(Vector2(0, top.y), Vector2(0, top.y + 2), Color("#4a4440"), 1.0)
	var awake := Game.has_flag(_flag)
	var body := Color("#b89b5e") if awake else Color("#6b6358")
	if bool(data.get("bad", false)):
		# «Чужой» колокольчик: красная медь. Разбудишь — головоломку сбрасывать.
		body = Color("#d0503a") if awake else Color("#6b3a32")
	var c := pivot + (b - pivot).rotated(ang)
	var pts := PackedVector2Array([
		c + Vector2(-4, -8).rotated(ang), c + Vector2(4, -8).rotated(ang),
		c + Vector2(8, 6).rotated(ang), c + Vector2(-8, 6).rotated(ang)])
	draw_colored_polygon(pts, body)
	draw_line(c + Vector2(-9, 7).rotated(ang), c + Vector2(9, 7).rotated(ang), body.darkened(0.3), 2.0)
	draw_circle(tip + Vector2(0, 2), 2.0, body.darkened(0.4))
	# Немой — перечёркнутый «язык» (трещина); разбуженный светится.
	if awake:
		draw_circle(c, 13.0, Color(1, 0.85, 0.5, 0.10 + 0.05 * sin(_t * 3.0)))
	if _ring > 0.0:
		var k := 1.0 - _ring / 1.6
		draw_arc(c, 10.0 + 40.0 * k, 0.0, TAU, 24, Color(1, 0.9, 0.6, 0.6 * (1.0 - k)), 1.5)
