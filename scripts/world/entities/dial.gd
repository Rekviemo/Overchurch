extends InteractableEntity
## Циферблат для головоломок: удар или кнопка — стрелка на час вперёд.
## {"type":"dial","x":..,"y":..,"flag":"dial_a","target":3,"start":0,"oy":-40?,"icon":"key"?}
## Флаг стоит, пока стрелка показывает target (0..11; 0 = двенадцать).
## "hours":{"3":"флаг",…}? — флаг на каждый час; "group":"имя"? — общая стрелка у всех циферблатов группы.
## "fixed": true — остановленные часы-подсказка (не крутятся, без флага).
## Нужное время подсказывают писания и надписи. Решётка с "solve_flag" запомнит решение.

var _flag: StringName
var _hour := 0
var _hit: Area2D
var _spin := 0.0


func setup() -> void:
	prompt_key = "prompt_interact"
	_flag = StringName(String(data.get("flag", entity_id())))
	_hour = int(data.get("start", 0)) % 12
	if bool(data.get("fixed", false)):
		# Остановленные часы — только подсказка: не крутятся, флага не ставят.
		return
	if data.has("group"):
		add_to_group("dial_" + String(data["group"]))
		# Общая стрелка: если такой циферблат уже стоит в комнате, берём его час.
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group("dial_" + String(data["group"])):
				if n != self:
					_hour = n.hour()
					break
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
	# Связанные циферблаты ("group"): одна стрелка на всех.
	if data.has("group") and is_inside_tree():
		for n in get_tree().get_nodes_in_group("dial_" + String(data["group"])):
			if n != self:
				n.set_hour(_hour)


func set_hour(h: int) -> void:
	_hour = h % 12
	_spin = 0.2
	_apply()


func _apply() -> void:
	if data.has("target"):
		Game.set_flag(_flag, _hour == int(data.get("target", 0)) % 12)
	# "hours": {"3": "aq_h3", …} — флаг на каждый час (для воды, фаз, закладок).
	var hours: Dictionary = data.get("hours", {})
	for h in hours:
		Game.set_flag(StringName(String(hours[h])), _hour == int(h) % 12)
	queue_redraw()


func interact(_player: Player) -> void:
	advance()


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	if not bool(data.get("fixed", false)):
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
	if data.has("icon"):
		_draw_icon(String(data["icon"]), c + Vector2(0, -26))


## Значок над циферблатом (подшивка страниц: ключ, колокол, свеча, рыба…).
func _draw_icon(kind: String, at: Vector2) -> void:
	var ink := Color("#d8c8a0")
	draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), Color("#2a2420"))
	draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), Color("#8a7346"), false, 1.0)
	match kind:
		"key":
			draw_arc(at + Vector2(-3, 0), 3.0, 0, TAU, 10, ink, 1.0)
			draw_line(at + Vector2(0, 0), at + Vector2(6, 0), ink, 1.0)
			draw_line(at + Vector2(5, 0), at + Vector2(5, 3), ink, 1.0)
			draw_line(at + Vector2(3, 0), at + Vector2(3, 2), ink, 1.0)
		"bell":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-2, -5), at + Vector2(2, -5), at + Vector2(5, 3), at + Vector2(-5, 3)]), ink)
			draw_circle(at + Vector2(0, 5), 1.2, ink)
		"candle":
			draw_rect(Rect2(at + Vector2(-2, -1), Vector2(4, 7)), ink)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7), at + Vector2(2, -3), at + Vector2(0, -2), at + Vector2(-2, -3)]), Color("#ffd27a"))
		"fish":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-5, 0), at + Vector2(0, -3), at + Vector2(4, 0), at + Vector2(0, 3)]), ink)
			draw_colored_polygon(PackedVector2Array([at + Vector2(4, 0), at + Vector2(7, -3), at + Vector2(7, 3)]), ink)
		"eye":
			draw_arc(at, 5.0, PI * 0.15, PI * 0.85, 8, ink, 1.0)
			draw_arc(at, 5.0, PI * 1.15, PI * 1.85, 8, ink, 1.0)
			draw_circle(at, 1.6, ink)
		"moon":
			draw_circle(at, 5.0, ink)
			draw_circle(at + Vector2(2, -1), 4.5, Color("#2a2420"))
		_:
			draw_string(Fonts.title(), at + Vector2(-8, 4), kind, HORIZONTAL_ALIGNMENT_CENTER, 16, 10, ink)
