extends BossBase
## Босс части II: Безликий архивариус (docs/story/PART2_MEMORY.md, GDD §8.7).
## Служитель, который хранит чужую память и не помнит себя. Он не враг:
## «Я буду защищаться. Не потому, что хочу. Потому что так записано».
## Поэтому бой — про уклонение: он почти не преследует, а перекладывает
## себя между полками и отвечает страницами.
##
## {"type":"boss_archivist","x":..,"y":..,"flag":"archivist","hp":22,
##  "arena":[x0,x1],"start_x":..,"anchors":[[x,y],...] (клетки, где он стоит),
##  "start_event":"boss_archivist_start","dialogue_before":"part2_06_archivist_before",
##  "dialogue_after":"part2_07_archivist_after","speaker":"archivist"}
##
## Атаки:
##  • Перекладка: растворяется и проявляется у другой опоры (неуязвим ~0.8 с).
##  • Страницы: веер листов в сторону путника (3, во второй фазе 5), летят
##    по прямой; во второй фазе слегка доворачивают.
##  • Стирание: на полу проступают пятна чернил (0.9 с), затем бьют вверх
##    столбы. Во второй фазе одно пятно всегда под путником.
##  • Вторая фаза: зовёт два вихря страниц (enemy_floater).

enum A { IDLE, FADE_OUT, FADE_IN, VOLLEY, ERASE, SUMMON }

const SIZE := Vector2(36, 76)

var act: A = A.IDLE
var _t := 0.0
var _anchors: Array[Vector2] = []
var _anchor_i := 0
var _pattern := 0
var _alpha := 1.0
var _float_t := 0.0


func _hurtbox_size() -> Vector2:
	return SIZE


func _boss_setup() -> void:
	for a in data.get("anchors", []):
		_anchors.append(WorldConst.tile_feet(int(a[0]), int(a[1])))
	if _anchors.is_empty():
		_anchors.append(position)


func _start_fight() -> void:
	super._start_fight()
	_go(A.IDLE, 1.0)


func _go(a: A, t: float) -> void:
	act = a
	_t = t


func _fight(delta: float) -> void:
	_t -= delta
	_float_t += delta
	match act:
		A.IDLE:
			if _t <= 0.0:
				_next()
		A.FADE_OUT:
			_alpha = clampf(_t / 0.4, 0.0, 1.0)
			if _t <= 0.0:
				_anchor_i = _pick_anchor()
				position = _anchors[_anchor_i]
				play("appear")
				_go(A.FADE_IN, 0.4)
		A.FADE_IN:
			_alpha = 1.0 - clampf(_t / 0.4, 0.0, 1.0)
			if _t <= 0.0:
				_alpha = 1.0
				invulnerable = false
				set_contact(true)
				_go(A.IDLE, 0.5 if phase2 else 0.8)
		A.VOLLEY, A.ERASE, A.SUMMON:
			if _t <= 0.0:
				_go(A.IDLE, 0.7 if phase2 else 1.1)
	# Со спрайтом растворение рисуют кадры vanish/appear; прозрачность мягче.
	fade = lerpf(0.35, 1.0, _alpha) if sprite else _alpha


func _next() -> void:
	var seq := ["volley", "move", "erase", "move"]
	if phase2:
		seq = ["volley", "erase", "move", "volley", "summon", "move", "erase"]
	var a: String = seq[_pattern % seq.size()]
	_pattern += 1
	match a:
		"move":
			invulnerable = true
			set_contact(false)
			Audio.play_sfx_id("pages_rustle")
			play("vanish")
			_go(A.FADE_OUT, 0.4)
		"volley":
			_volley()
		"erase":
			_erase()
		"summon":
			_summon()


func _pick_anchor() -> int:
	if _anchors.size() <= 1:
		return 0
	var pl := player()
	var best := _anchor_i
	var tries := 0
	while tries < 8:
		var i := randi() % _anchors.size()
		tries += 1
		if i == _anchor_i:
			continue
		# Не проявляться прямо на путнике.
		if pl and _anchors[i].distance_to(pl.global_position) < 3.0 * U:
			continue
		best = i
		break
	return best


func _volley() -> void:
	var pl := player()
	if pl == null:
		_go(A.IDLE, 0.5)
		return
	var from := global_position + Vector2(0, -SIZE.y * 0.7)
	var aim := (pl.global_position + Vector2(0, -24) - from).angle()
	var n := 5 if phase2 else 3
	var spread := 0.22
	for i in n:
		var p := Page.new()
		p.position = from
		p.velocity = Vector2.from_angle(aim + (i - (n - 1) * 0.5) * spread) * (4.2 if phase2 else 3.6) * U
		p.homing = 1.2 if phase2 else 0.0
		spawn(p)
	Audio.play_sfx_id("pages_throw")
	play("cast")
	_go(A.VOLLEY, 0.6)


func _erase() -> void:
	var pl := player()
	var floor_y := global_position.y
	var xs: Array[float] = []
	if phase2 and pl:
		xs.append(pl.global_position.x)
	var n := 4 if phase2 else 3
	while xs.size() < n:
		xs.append(randf_range(arena_x0 + 24.0, arena_x1 - 24.0))
	for x in xs:
		var e := Ink.new()
		e.position = Vector2(x, floor_y)   # столбы бьют с основного пола арены
		spawn(e)
	play("cast")
	_go(A.ERASE, 1.4)


func _summon() -> void:
	var script: Script = load("res://scripts/world/entities/enemy_floater.gd")
	for i in 2:
		var f: RoomEntity = script.new()
		f.room = room
		f.data = {"id": "summoned_%d_%d" % [Time.get_ticks_msec(), i], "hp": 1, "speed": 2.0, "sight": 12.0, "leash": 30.0}
		f.position = global_position + Vector2((i * 2 - 1) * 48, -40)
		f.set_meta("boss_projectile", true)
		room.add_child(f)
		f.setup()
	play("cast")
	_go(A.SUMMON, 0.8)


func _on_phase2() -> void:
	# Смена фазы: сразу перекладка.
	invulnerable = true
	set_contact(false)
	play("vanish")
	_go(A.FADE_OUT, 0.4)


func _on_scene_event(id: String) -> void:
	if id == "archive_break":
		shake(0.6)
		Audio.play_sfx_id("archive_break")
		var w := world()
		if w:
			w.flash_screen(Color(0.95, 0.92, 0.85), 0.6)


func _boss_draw() -> void:
	if sprite:
		sprite.modulate.a = fade
		var pl := player()
		if pl:
			sprite.scale.x = -1.0 if pl.global_position.x < global_position.x else 1.0
		return
	var a := fade
	var bob := sin(_float_t * 2.0) * 2.0
	var robe := Color(0.24, 0.22, 0.30, a) if flash <= 0.0 else Color(1, 0.96, 0.9, a)
	# Высокая фигура в мантии, вместо лица — гладкий светлый овал.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, 0), Vector2(18, 0), Vector2(12, -SIZE.y * 0.8 + bob), Vector2(-12, -SIZE.y * 0.8 + bob)]), robe)
	draw_circle(Vector2(0, -SIZE.y * 0.88 + bob), 9, Color(0.86, 0.82, 0.74, a))
	# Страницы вокруг.
	for i in 5:
		var ang := _float_t * 1.5 + i * TAU / 5.0
		var o := Vector2(cos(ang) * 26.0, -SIZE.y * 0.5 + sin(ang) * 14.0 + bob)
		draw_rect(Rect2(o - Vector2(4, 3), Vector2(8, 6)), Color(0.85, 0.8, 0.66, 0.8 * a))


# ---------------------------------------------------------------- снаряды

## Летящая страница.
class Page extends Area2D:
	var velocity := Vector2.ZERO
	var homing := 0.0
	var _age := 0.0

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		var shape := RectangleShape2D.new()
		shape.size = Vector2(10, 8)
		var col := CollisionShape2D.new()
		col.shape = shape
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		if homing > 0.0 and _age < 1.2:
			var pl := get_tree().get_first_node_in_group("player") as Node2D
			if pl:
				var want := (pl.global_position + Vector2(0, -24) - global_position).angle()
				velocity = velocity.rotated(clampf(angle_difference(velocity.angle(), want), -homing * delta, homing * delta))
		position += velocity * delta
		rotation = velocity.angle()
		if _age > 4.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-6, -4, 12, 8), Color("#e4d8b8"))
		draw_line(Vector2(-4, -1), Vector2(4, -1), Color(0.3, 0.25, 0.2), 1.0)
		draw_line(Vector2(-4, 2), Vector2(3, 2), Color(0.3, 0.25, 0.2), 1.0)


## Пятно стирания: предупреждение, потом столб.
class Ink extends Area2D:
	const WARN := 0.9
	const BURST := 0.45
	var _age := 0.0

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26, 96)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -48)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		if _age >= WARN and collision_layer == 0 and _age < WARN + BURST:
			collision_layer = WorldConst.LAYER_ENEMIES
		elif _age >= WARN + BURST:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if _age < WARN:
			var k := _age / WARN
			draw_rect(Rect2(-14 * k - 2, -3, 28 * k + 4, 4), Color(0.05, 0.04, 0.07, 0.4 + 0.5 * k))
		else:
			var k := (_age - WARN) / BURST
			var h := 96.0 * minf(1.0, k * 4.0)
			draw_rect(Rect2(-13, -h, 26, h), Color(0.08, 0.06, 0.1, 0.9 * (1.0 - k * 0.6)))
			draw_rect(Rect2(-13, -h, 26, 3), Color(0.85, 0.8, 0.66, 0.8))
