extends InteractableEntity
## Циферблат для головоломок: удар или кнопка — стрелка на час вперёд.
## {"type":"dial","x":..,"y":..,"flag":"dial_a","target":3,"start":0,"oy":-40?}
## Флаг стоит, пока стрелка показывает target (0..11; 0 = двенадцать).
## Нужное время подсказывают писания и надписи. Решётка с "solve_flag" запомнит решение.

var _flag: StringName
var _hour := 0
var _hit: Area2D
var _spin := 0.0


func setup() -> void:
	prompt_key = "prompt_interact"
	_flag = StringName(String(data.get("flag", entity_id())))
	_hour = int(data.get("start", 0)) % 12
	super.setup()
	_hit = Area2D.new()
	_hit.collision_layer = WorldConst.LAYER_ENEMIES
	_hit.collision_mask = 0
	_hit.monitoring = false
	_hit.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 26)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = _center()
	_hit.add_child(col)
	add_child(_hit)
	_apply()


func _center() -> Vector2:
	return Vector2(0, float(data.get("oy", -40)))


func hour() -> int:
	return _hour


func advance() -> void:
	_hour = (_hour + 1) % 12
	_spin = 0.2
	Audio.play_sfx_id("door_knock", -6.0, 1.3)
	_apply()


func _apply() -> void:
	Game.set_flag(_flag, _hour == int(data.get("target", 0)) % 12)
	queue_redraw()


func interact(_player: Player) -> void:
	advance()


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	advance()


func is_armored() -> bool:
	return true


func _process(delta: float) -> void:
	super._process(delta)
	if _spin > 0.0:
		_spin = maxf(0.0, _spin - delta)
		queue_redraw()


func _draw() -> void:
	var c := _center()
	draw_rect(Rect2(c + Vector2(-2, 14), Vector2(4, -c.y - 14)), Color("#3a3640"))
	draw_circle(c, 15.0, Color("#5e4620"))
	draw_circle(c, 13.0, Color("#c9bc9a"))
	for i in 12:
		var a := i * TAU / 12.0 - PI * 0.5
		var r0 := 9.0 if i % 3 == 0 else 11.0
		draw_line(c + Vector2(cos(a), sin(a)) * r0, c + Vector2(cos(a), sin(a)) * 12.5, Color("#1d1c22"), 1.0)
	var a := (_hour - _spin * 5.0) * TAU / 12.0 - PI * 0.5
	draw_line(c, c + Vector2(cos(a), sin(a)) * 10.0, Color("#1d1c22"), 2.0)
	draw_circle(c, 2.0, Color("#a8813a"))
