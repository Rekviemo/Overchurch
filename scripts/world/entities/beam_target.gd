extends RoomEntity
## Приёмник луча: загорается от light_beam и ставит флаг.
## {"type":"beam_target","x":..,"y":..,"flag":"lit_a","mode":"hold"|"latch"}
## x,y — КЛЕТКА приёмника.

var lit_by := {}
var _flag: StringName
var _cell := Vector2i.ZERO
var _lit := false


func setup() -> void:
	_cell = Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	position = Vector2(_cell) * T + Vector2(T, T) * 0.5
	_flag = StringName(String(data.get("flag", entity_id())))
	if String(data.get("mode", "hold")) == "hold":
		Game.set_flag(_flag, false)


func target_cell() -> Vector2i:
	return _cell


func _physics_process(_delta: float) -> void:
	var now := false
	for v in lit_by.values():
		if v:
			now = true
	if now == _lit:
		return
	_lit = now
	queue_redraw()
	if now:
		Audio.play_sfx_id("bell_toll", -12.0, 0.9 if bool(data.get("red", false)) else 1.6)
	if String(data.get("mode", "hold")) == "latch":
		if now:
			Game.set_flag(_flag)
	else:
		Game.set_flag(_flag, now)


func _draw() -> void:
	var on := _lit or (String(data.get("mode", "hold")) == "latch" and Game.has_flag(_flag))
	draw_rect(Rect2(-8, -8, 16, 16), Color("#2c2a33"))
	var red := bool(data.get("red", false))
	var lit_c := Color("#ff5a3c") if red else Color("#ffd27a")
	draw_rect(Rect2(-6, -6, 12, 12), lit_c if on else (Color("#4a2420") if red else Color("#4a3e2c")))
	draw_rect(Rect2(-8, -8, 16, 16), Color("#a8813a"), false, 1.0)
	if red:
		# Красный глаз — «стоп»: косой крест поверх.
		draw_line(Vector2(-5, -5), Vector2(5, 5), Color("#1d1416"), 1.5)
		draw_line(Vector2(5, -5), Vector2(-5, 5), Color("#1d1416"), 1.5)
	if on:
		draw_circle(Vector2.ZERO, 12.0, Color(lit_c.r, lit_c.g, lit_c.b, 0.25))
