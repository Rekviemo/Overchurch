extends RoomEntity
## Маятник-ловушка: тяжёлый груз-лезвие на штанге качается над проходом.
## {"type":"pendulum_trap","x":..,"y":.. (клетка оси), "len": длина в клетках,
##  "amp": размах в радианах (0.9), "period": секунд на полный ход (2.4), "phase": 0..1}
## Касание груза ранит (зона урона движется вместе с ним).

var _len := 8.0
var _amp := 0.9
var _period := 2.4
var _t := 0.0
var _hurt: Area2D
var _bob := Vector2.ZERO


func setup() -> void:
	position.y -= T     # x,y — клетка оси, а не ноги
	_len = float(data.get("len", 8)) * T
	_amp = float(data.get("amp", 0.9))
	_period = float(data.get("period", 2.4))
	_t = float(data.get("phase", 0.0)) * _period
	_hurt = Area2D.new()
	_hurt.collision_layer = WorldConst.LAYER_ENEMIES
	_hurt.collision_mask = 0
	_hurt.monitoring = false
	_hurt.set_meta("damage", 1)
	var sh := CircleShape2D.new()
	sh.radius = 11.0
	var col := CollisionShape2D.new()
	col.shape = sh
	_hurt.add_child(col)
	add_child(_hurt)
	z_index = 1
	_step(0.0)


func _physics_process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> void:
	_t += delta
	var ang := _amp * sin(_t / _period * TAU)
	_bob = Vector2(sin(ang), cos(ang)) * _len
	_hurt.position = _bob
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color("#4a3b22"))
	draw_line(Vector2.ZERO, _bob, Color("#564939"), 3.0)
	draw_line(Vector2(1, 0), _bob + Vector2(1, 0), Color("#8a7a60"), 1.0)
	var dir := _bob.normalized()
	var side := Vector2(-dir.y, dir.x)
	# Полумесяц груза: широкая дуга лезвием вниз.
	var pts := PackedVector2Array()
	for i in 9:
		var k := -1.0 + 2.0 * i / 8.0
		pts.append(_bob + side * k * 14.0 + dir * (6.0 - 6.0 * k * k))
	for i in 9:
		var k := 1.0 - 2.0 * i / 8.0
		pts.append(_bob + side * k * 10.0 + dir * (-6.0 + 2.0 * (1.0 - k * k)))
	draw_colored_polygon(pts, Color("#6e6a7a"))
	draw_polyline(pts.slice(0, 9), Color("#d6cfc2"), 1.0)
	draw_circle(_bob - dir * 3.0, 3.0, Color("#a88a4e"))
