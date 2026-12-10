extends RoomEntity
## Босс: Хранитель колокольни (часть I, сцена 7). Служитель, ставший частью
## механизма Колокола: бьёт, потому что иначе не может. Атаки построены
## вокруг звона и молота, без собственного лора сверх docs/story/PART1_ORDER.md.
##
## {"type":"bell_warden","x":..,"y":..,"arena":[x0,x1] (клетки),
##  "start_x": клетка, с которой начинается встреча,
##  "dialogue_before":"part1_08_bell_warden_before",
##  "dialogue_after":"part1_09_bell_warden_after",
##  "bell_x":клетка, "bell_y":клетка (центр Колокола), "hp":24,
##  "sprite":"res://assets/sprites/enemies/bell_warden/bell_warden.json"?,
##  "bell_prop":"res://assets/sprites/props/bell_tower/great_bell.png"?}
##
## Ход встречи:
##  1) Путник заходит за start_x → диалог «до» (первый раз) или сразу бой.
##  2) Событие сцены boss_bell_warden_start → бой, флаг bell_warden_fight
##     (им можно закрыть арену: gate с "open_if": "!bell_warden_fight").
##  3) Победа → флаг bell_warden_defeated, диалог «после». В нём события
##     bell_warden_fades (Хранитель растворяется) и bell_break (Колокол
##     раскалывается; печать ломает сам диалог событием break_seal).
##
## Атаки (вторая фаза с половины здоровья — быстрее и злее):
##  • Удар молотом: замах ~0.6 с, затем удар перед собой и короткая волна.
##  • Звон: Хранитель бьёт в Колокол, по полу в обе стороны идут волны —
##    их надо перепрыгнуть. Во второй фазе две волны подряд.
##  • Обвал (только вторая фаза): с потолка падают камни, место падения
##    заранее отмечено тенью.

enum S { WAIT, INTRO, IDLE, WALK, SLAM_WINDUP, SLAM, TOLL_WINDUP, TOLL, DEBRIS, STAGGER, DEAD, GONE }

const SIZE := Vector2(44, 88)
## Цепи в листе bell_warden.json уходят за верх кадра: x относительно опоры.
const CHAIN_X := [-14.0, 6.0, 22.0]
const STRIKE_FRAME_TIME := 0.4   # в анимации strike удар об пол на 4-м кадре при 10 fps
const WAVE_SPEED := 5.0      # U/с
const WAVE_SPEED_2 := 6.5

var hp := 24
var max_hp := 24
var state: S = S.WAIT
var facing := -1
var _t := 0.0
var _flash := 0.0
var _x0 := 0.0
var _x1 := 0.0
var _floor_y := 0.0
var _ceiling_y := 0.0
var _phase2 := false
var _next_attack := 0
var _waves_left := 0
var _fade := 1.0
var _bell_pos := Vector2.ZERO
var _bell_broken := false
var _bell_sprite: Sprite2D

var _hit_area: Area2D
var _contact: Area2D
var _slam_area: Area2D
var _bar: CanvasLayer
var _bar_ctrl: Control
var _sprite: AnimatedSprite2D


func setup() -> void:
	max_hp = int(data.get("hp", 24))
	hp = max_hp
	var arena: Array = data.get("arena", [2, 38])
	# Границы арены в координатах комнаты (пиксели).
	_x0 = float(arena[0]) * T
	_x1 = float(int(arena[1]) + 1) * T
	_floor_y = 0.0
	_ceiling_y = -float(data.get("ceiling", 18)) * T
	_bell_pos = Vector2(float(data.get("bell_x", 20)) * T + T * 0.5, float(data.get("bell_y", 5)) * T) - position
	_bell_broken = Game.has_flag(&"seal_order_broken") or Game.is_seal_broken(&"order")
	Game.set_flag(&"bell_warden_fight", false)
	_make_bell_sprite()

	if Game.has_flag(&"bell_warden_defeated"):
		state = S.GONE
		queue_redraw()
		return

	# Цель для удара путника.
	_hit_area = Area2D.new()
	_hit_area.collision_layer = WorldConst.LAYER_ENEMIES
	_hit_area.collision_mask = 0
	_hit_area.monitoring = false
	_hit_area.set_meta("hit_target", self)
	_hit_area.add_child(_rect_shape(SIZE, Vector2(0, -SIZE.y * 0.5)))
	add_child(_hit_area)

	# Урон касанием (только в бою).
	_contact = Area2D.new()
	_contact.collision_layer = 0
	_contact.collision_mask = 0
	_contact.monitoring = false
	_contact.set_meta("damage", 1)
	_contact.add_child(_rect_shape(SIZE - Vector2(12, 12), Vector2(0, -SIZE.y * 0.5 + 6)))
	add_child(_contact)

	# Зона удара молотом.
	_slam_area = Area2D.new()
	_slam_area.collision_layer = 0
	_slam_area.collision_mask = 0
	_slam_area.monitoring = false
	_slam_area.set_meta("damage", 1)
	_slam_area.add_child(_rect_shape(Vector2(64, 40), Vector2(0, -20)))
	add_child(_slam_area)

	_sprite = try_sprite("idle")
	if _sprite:
		_sprite.animation_finished.connect(_on_anim_finished)
	Dialogue.event_fired.connect(_on_event)
	_build_bar()


func _rect_shape(size: Vector2, at: Vector2) -> CollisionShape2D:
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = at
	return col


# ---------------------------------------------------------------- события сцены

func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	match String(ev.get("id", "")):
		"boss_bell_warden_start":
			_start_fight()
		"bell_warden_fades":
			var tw := create_tween()
			tw.tween_property(self, "_fade", 0.0, 1.5)
			tw.tween_callback(func() -> void: state = S.GONE)
		"bell_break":
			_bell_broken = true
			_apply_bell_broken()
			var w := world()
			if w:
				w.shake(0.6)
			Audio.play_sfx_id("bell_break")
			queue_redraw()


func _start_fight() -> void:
	if state != S.WAIT and state != S.INTRO:
		return
	Game.set_flag(&"met_bell_warden")
	Game.set_flag(&"bell_warden_fight", true)
	_set_active_damage(true)
	_bar.visible = true
	_go(S.IDLE, 0.8)
	RoomMusic.boss_started("boss_bell_warden_start")


func _set_active_damage(on: bool) -> void:
	_contact.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES if on else 0)
	if not on:
		_slam_area.set_deferred("collision_layer", 0)


# ---------------------------------------------------------------- поведение

func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _go(s: S, t: float = 0.0) -> void:
	state = s
	_t = t
	if _sprite:
		match s:
			S.SLAM_WINDUP, S.TOLL_WINDUP:
				_play("strike", STRIKE_FRAME_TIME / maxf(t, 0.05))
			S.STAGGER:
				_play("hurt")
			S.IDLE, S.WALK:
				if _sprite.animation != &"strike" or not _sprite.is_playing():
					_play("idle")
	queue_redraw()


func _play(anim: String, speed: float = 1.0) -> void:
	if _sprite and _sprite.sprite_frames.has_animation(anim):
		_sprite.speed_scale = speed
		_sprite.stop()
		_sprite.play(anim)


func _on_anim_finished() -> void:
	if state != S.DEAD and state != S.GONE and _sprite.animation != &"death":
		_play("idle")


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	match state:
		S.GONE, S.DEAD:
			queue_redraw()
			return
		S.WAIT:
			var pl := _player()
			if pl and pl.global_position.x >= float(data.get("start_x", 10)) * T and not Game.is_input_locked():
				if Game.has_flag(&"met_bell_warden"):
					_start_fight()
				else:
					state = S.INTRO
					Dialogue.start(String(data.get("dialogue_before", "part1_08_bell_warden_before")))
			return
		S.INTRO:
			return
	if Game.is_input_locked():
		return   # диалог/переход: бой замирает

	_t -= delta
	var p := _player()
	if p:
		var dx := p.global_position.x - global_position.x
		if state in [S.IDLE, S.WALK] and absf(dx) > 4.0:
			facing = 1 if dx > 0.0 else -1

	match state:
		S.IDLE:
			if _t <= 0.0:
				_choose_attack(p)
		S.WALK:
			position.x += facing * (2.0 if _phase2 else 1.4) * U * delta
			_clamp_to_arena()
			if _t <= 0.0 or (p and absf(p.global_position.x - global_position.x) < 56.0):
				_go(S.SLAM_WINDUP, 0.45 if _phase2 else 0.6)
		S.SLAM_WINDUP:
			if _t <= 0.0:
				_do_slam()
		S.SLAM:
			if _t <= 0.0:
				_slam_area.set_deferred("collision_layer", 0)
				_go(S.IDLE, 0.5 if _phase2 else 0.8)
		S.TOLL_WINDUP:
			if _t <= 0.0:
				_waves_left = 2 if _phase2 else 1
				_do_toll()
		S.TOLL:
			if _t <= 0.0:
				if _waves_left > 0:
					_do_toll()
				else:
					_go(S.IDLE, 0.6 if _phase2 else 1.0)
		S.DEBRIS:
			if _t <= 0.0:
				_go(S.IDLE, 0.6)
		S.STAGGER:
			if _t <= 0.0:
				_go(S.IDLE, 0.3)
	queue_redraw()


func _clamp_to_arena() -> void:
	var half := SIZE.x * 0.5
	position.x = clampf(position.x, _x0 + half, _x1 - half)


func _choose_attack(p: Player) -> void:
	var far := p != null and absf(p.global_position.x - global_position.x) > 140.0
	var pattern: Array
	if _phase2:
		pattern = ["toll", "walk", "debris", "walk", "toll", "slam"]
	else:
		pattern = ["walk", "toll", "walk", "slam"]
	var a: String = pattern[_next_attack % pattern.size()]
	_next_attack += 1
	if a == "slam" and far:
		a = "walk"
	match a:
		"walk":
			_go(S.WALK, 1.6)
		"slam":
			_go(S.SLAM_WINDUP, 0.45 if _phase2 else 0.6)
		"toll":
			_go(S.TOLL_WINDUP, 0.6 if _phase2 else 0.8)
		"debris":
			_do_debris()


func _do_slam() -> void:
	_slam_area.position = Vector2(facing * 44.0, 0)
	_slam_area.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES)
	var w := world()
	if w:
		w.shake(0.2)
	Audio.play_sfx_id("hammer_slam")
	_spawn_wave(facing, 0.6)
	_go(S.SLAM, 0.2)


func _do_toll() -> void:
	_waves_left -= 1
	var w := world()
	if w:
		w.shake(0.25)
	Audio.play_sfx_id("bell_toll")
	_spawn_wave(-1, 1.0)
	_spawn_wave(1, 1.0)
	_go(S.TOLL, 0.55)


func _spawn_wave(dir: int, scale_len: float) -> void:
	var wave := Wave.new()
	wave.position = position + Vector2(dir * SIZE.x * 0.5, 0)
	wave.dir = dir
	wave.speed = (WAVE_SPEED_2 if _phase2 else WAVE_SPEED) * U
	wave.life = 3.0 * scale_len
	wave.min_x = _x0
	wave.max_x = _x1
	get_parent().add_child(wave)


func _do_debris() -> void:
	var p := _player()
	var xs: Array[float] = []
	if p:
		xs.append(p.global_position.x)
	for i in 3:
		xs.append(randf_range(_x0 + 24.0, _x1 - 24.0))
	for i in xs.size():
		var r := Rubble.new()
		r.position = Vector2(xs[i], position.y)
		r.ceiling_y = position.y + _ceiling_y
		r.delay = 0.7 + i * 0.25
		get_parent().add_child(r)
	var w := world()
	if w:
		w.shake(0.3)
	_go(S.DEBRIS, 1.6)


func take_hit(amount: int, _from_pos: Vector2) -> void:
	if state in [S.WAIT, S.INTRO, S.DEAD, S.GONE]:
		return
	hp -= amount
	_flash = 0.1
	if _bar_ctrl:
		_bar_ctrl.queue_redraw()
	if not _phase2 and hp <= max_hp / 2:
		_phase2 = true
		_next_attack = 0
		_slam_area.set_deferred("collision_layer", 0)
		_go(S.STAGGER, 0.9)   # передышка и сигнал смены фазы
		var w := world()
		if w:
			w.shake(0.4)
	if hp <= 0:
		_defeat()


func _defeat() -> void:
	state = S.DEAD
	_set_active_damage(false)
	_bar.visible = false
	Game.set_flag(&"bell_warden_fight", false)
	Game.set_flag(&"bell_warden_defeated")
	for n in get_parent().get_children():
		if n is Wave or n is Rubble:
			n.queue_free()
	_play("death")
	await get_tree().create_timer(1.0).timeout
	Dialogue.start(String(data.get("dialogue_after", "part1_09_bell_warden_after")))


# ---------------------------------------------------------------- полоса здоровья

func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.layer = 6
	_bar.visible = false
	add_child(_bar)
	_bar_ctrl = Control.new()
	_bar_ctrl.position = Vector2(120, 330)
	_bar_ctrl.size = Vector2(400, 20)
	_bar_ctrl.draw.connect(_draw_bar)
	_bar.add_child(_bar_ctrl)
	Game.ui_visibility_changed.connect(func(hidden: bool) -> void: _bar_ctrl.visible = not hidden)


func _draw_bar() -> void:
	var font := ThemeDB.fallback_font
	_bar_ctrl.draw_string(font, Vector2(0, 0), Dialogue.speaker_name("bell_warden"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#d8c8a0"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color(0.05, 0.05, 0.07, 0.85))
	var k := clampf(float(hp) / max_hp, 0.0, 1.0)
	_bar_ctrl.draw_rect(Rect2(1, 5, 398 * k, 4), Color("#8a2f35"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color("#b89b5e"), false, 1.0)


# ---------------------------------------------------------------- заглушка-графика

func _draw() -> void:
	_draw_bell()
	if state == S.GONE or _fade <= 0.0:
		if _sprite:
			_sprite.visible = false
		return
	if _sprite:
		_sprite.scale.x = float(facing)
		_sprite.modulate = Color(3, 3, 3, _fade) if _flash > 0.0 else Color(1, 1, 1, _fade)
		var top := -float(_sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_height()) + 2.0
		for cx in CHAIN_X:
			var x: float = cx * facing
			draw_line(Vector2(x, top), Vector2(x, top - 400.0), Color(0.05, 0.047, 0.067, _fade), 3.0)
		return
	var a := _fade
	var robe := Color(0.32, 0.30, 0.36, a) if _flash <= 0.0 else Color(1, 0.95, 0.85, a)
	var metal := Color(0.55, 0.50, 0.40, a)
	# Тело: высокая сгорбленная фигура, сросшаяся с цепями.
	draw_rect(Rect2(-SIZE.x * 0.5, -SIZE.y * 0.82, SIZE.x, SIZE.y * 0.82), robe)
	draw_circle(Vector2(facing * 4, -SIZE.y * 0.86), 9, Color(0.22, 0.2, 0.24, a))
	draw_line(Vector2(-12, -SIZE.y), Vector2(-12, -SIZE.y - 200), Color(0.4, 0.38, 0.34, 0.6 * a), 2.0)
	draw_line(Vector2(12, -SIZE.y), Vector2(12, -SIZE.y - 200), Color(0.4, 0.38, 0.34, 0.6 * a), 2.0)
	# Молот: поднят на замахе, опущен при ударе.
	var hand := Vector2(facing * 18, -SIZE.y * 0.55)
	var head := hand + Vector2(facing * 20, 10)
	if state == S.SLAM_WINDUP or state == S.TOLL_WINDUP:
		head = hand + Vector2(-facing * 6, -38)
	elif state == S.SLAM:
		head = Vector2(facing * 40, -10)
	draw_line(hand, head, metal, 3.0)
	draw_rect(Rect2(head - Vector2(10, 7), Vector2(20, 14)), metal)
	if state == S.STAGGER:
		draw_arc(Vector2(0, -SIZE.y - 10), 14, 0, TAU, 12, Color(0.9, 0.8, 0.5, 0.8), 2.0)


func _make_bell_sprite() -> void:
	var path := String(data.get("bell_prop", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	_bell_sprite = Sprite2D.new()
	_bell_sprite.texture = load(path)
	_bell_sprite.position = _bell_pos
	_bell_sprite.z_index = -1
	add_child(_bell_sprite)
	if _bell_broken:
		_apply_bell_broken()


func _apply_bell_broken() -> void:
	if not _bell_sprite:
		return
	# Расколотый Колокол: темнеет, оседает и кренится.
	_bell_sprite.modulate = Color(0.55, 0.5, 0.45)
	_bell_sprite.rotation = 0.12
	_bell_sprite.position = _bell_pos + Vector2(6, 10)


func _draw_bell() -> void:
	if _bell_sprite:
		var top := _bell_sprite.position + Vector2(0, -_bell_sprite.texture.get_height() * 0.5)
		draw_line(top, top + Vector2(0, -200), Color("#2a2622"), 3.0)
		if _bell_broken:
			var c0 := _bell_sprite.position
			draw_polyline(PackedVector2Array([c0 + Vector2(-4, -50), c0 + Vector2(4, -20), c0 + Vector2(-2, 10), c0 + Vector2(6, 50)]), Color(0.05, 0.04, 0.03), 2.0)
		return
	var c := _bell_pos
	var col := Color("#8a7346") if not _bell_broken else Color("#4a4034")
	var pts := PackedVector2Array([
		c + Vector2(-22, -40), c + Vector2(22, -40), c + Vector2(30, 0),
		c + Vector2(44, 22), c + Vector2(-44, 22), c + Vector2(-30, 0)])
	if not _bell_broken:
		draw_colored_polygon(pts, col)
		draw_line(c + Vector2(0, -40), c + Vector2(0, -90), Color("#3a3530"), 3.0)
		var hint := Color(0.1, 0.08, 0.06, 0.5)
		draw_polyline(PackedVector2Array([c + Vector2(30, 0), c + Vector2(24, 8), c + Vector2(28, 14)]), hint, 1.0)
	else:
		# Расколотый Колокол: две половины лежат криво.
		var left := PackedVector2Array([pts[0], c + Vector2(-2, -40), c + Vector2(4, 22), pts[4], pts[5]])
		var right := PackedVector2Array([c + Vector2(2, -40), pts[1], pts[2], pts[3], c + Vector2(8, 22)])
		draw_colored_polygon(left, col)
		draw_set_transform(Vector2(6, 8), 0.08)
		draw_colored_polygon(right, col)
		draw_set_transform(Vector2.ZERO, 0.0)


# ---------------------------------------------------------------- снаряды

## Звуковая волна по полу: путник должен её перепрыгнуть.
class Wave extends Area2D:
	var dir := 1
	var speed := 160.0
	var life := 3.0
	var min_x := -INF
	var max_x := INF
	var _age := 0.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14, 18)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -9)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		position.x += dir * speed * delta
		if _age >= life or position.x < min_x or position.x > max_x:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := clampf(1.0 - _age / life, 0.2, 1.0)
		var c := Color(0.95, 0.85, 0.55, 0.85 * a)
		for i in 3:
			draw_arc(Vector2(-dir * i * 5, 0), 10.0 + i * 3, PI, TAU, 10, c, 2.0)


## Камень с потолка: тень-предупреждение, потом падение.
class Rubble extends Area2D:
	var delay := 0.8
	var ceiling_y := -300.0
	var _y := 0.0
	var _vy := 0.0
	var _falling := false
	var _done := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18, 18)
		var col := CollisionShape2D.new()
		col.shape = shape
		add_child(col)
		_y = ceiling_y - position.y
		(get_child(0) as Node2D).position = Vector2(0, _y)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if _done > 0.0:
			_done -= delta
			if _done <= 0.0:
				queue_free()
			queue_redraw()
			return
		delay -= delta
		if delay <= 0.0 and not _falling:
			_falling = true
			collision_layer = WorldConst.LAYER_ENEMIES
		if _falling:
			_vy += 900.0 * delta
			_y += _vy * delta
			if _y >= -9.0:
				_y = -9.0
				_done = 0.25
				collision_layer = 0
		(get_child(0) as Node2D).position = Vector2(0, _y)
		queue_redraw()

	func _draw() -> void:
		var shadow := clampf(1.0 - delay, 0.15, 0.6)
		if _done <= 0.0:
			draw_rect(Rect2(-10, -2, 20, 3), Color(0, 0, 0, shadow))
		draw_rect(Rect2(-9, _y - 9, 18, 18), Color("#5a5650"))
		draw_rect(Rect2(-9, _y - 9, 18, 3), Color("#77736a"))
