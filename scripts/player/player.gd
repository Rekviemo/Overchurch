class_name Player
extends CharacterBody2D
## Путник. Движение платформера: бег с разгоном, прыжок переменной высоты,
## койот-тайм, буфер прыжка, мягкая вершина прыжка, спрыгивание с
## односторонних платформ, удар в трёх направлениях (вниз — в воздухе,
## с отскоком), урон с отбрасыванием и неуязвимостью, возврат после ловушки.
##
## Расстояния и скорости — в единицах движения U (WorldConst.MOVE_UNIT = 32 px),
## поэтому размер тайла карты можно менять, не трогая физику героя.
##
## Графика: первый найденный лист из SPRITE_SHEETS (формат треда спрайтов,
## SpriteFramesLoader) подключается автоматически. Ожидаемые анимации:
## idle, run (или walk), jump, fall, attack, attack_up, attack_down, hurt
## (недостающие заменяются ближайшими или не проигрываются). Пока листа нет — рисуется заглушка.

signal died
signal damaged
signal landed
signal hazard_respawned
signal healed

const U := WorldConst.MOVE_UNIT
const SPRITE_SHEETS: Array[String] = [
	"res://assets/sprites/hero/hero.json",
	"res://assets/sprites/hero/hero_b.json",
	"res://assets/sprites/hero/hero_a.json",
]

# --- Параметры движения (в единицах U и секундах) ---
@export var run_speed_tiles := 7.0         # макс. скорость бега, U/с
@export var ground_accel_time := 0.08      # сек до полной скорости на земле
@export var ground_decel_time := 0.06
@export var air_accel_time := 0.12
@export var jump_height_tiles := 3.6       # высота полного прыжка
@export var jump_time_to_apex := 0.38      # сек до вершины
@export var fall_gravity_mult := 1.6       # падение быстрее подъёма
@export var jump_cut_mult := 0.45          # отпустил кнопку — прыжок ниже
@export var apex_gravity_mult := 0.55      # «зависание» на вершине
@export var apex_threshold_tiles := 2.5    # |vy| ниже этого — вершина
@export var max_fall_tiles := 20.0         # U/с
@export var coyote_time := 0.10
@export var jump_buffer_time := 0.12

# --- Бой ---
@export var attack_damage := 1
@export var attack_cooldown := 0.38
@export var attack_active_time := 0.10
@export var pogo_height_tiles := 2.4
@export var invuln_time := 1.0
@export var hurt_stun_time := 0.22

# Размер коллизии (пиксели). Ноги героя = позиция узла.
@export var body_size := Vector2(18, 56)  # лист hero.json 80×72, герой ~60 px, опора у ног

var facing := 1
var gravity := 0.0
var jump_velocity := 0.0

var _coyote := 0.0
var _jump_buffer := 0.0
var _jumping := false
var _attack_cd := 0.0
var _attack_show := 0.0
var _attack_dir := Vector2.RIGHT
const ATTACK_FPS := 14.0
var _sheet_path := ""
## Окно удара: зона бьёт только на «ударных» кадрах анимации (не в момент нажатия).
var _swing_t := -1.0
var _swing_from := 0.0
var _swing_to := 0.0
var _swing_size := Vector2.ZERO
var _swing_offset := Vector2.ZERO
var _swing_hit: Array = []
var _swing_pogo := false
var _invuln := 0.0
var _stun := 0.0
var _was_locked := false
var _drop_timer := 0.0
var _was_on_floor := true
var _land_show := 0.0
var _fall_speed := 0.0
var _dropping_through: Array[Node] = []
## Сколько держится «вниз» стоя на деревянном уступе: после DROP_HOLD — спрыгнуть
## (так же работает «вниз + прыжок»). Без этого спуск с мостов был неочевиден.
var _down_held := 0.0
const DROP_HOLD := 0.14

## Воск: удержание heal стоя на земле — через HEAL_TIME зажигает свечу
## (Game.WAX_HEAL воска). Удар по путнику или отпускание кнопки прерывает.
const HEAL_TIME := 0.9
var _heal_t := 0.0
## Рывок (способность "dash"): короткий бросок по горизонтали без гравитации,
## в воздухе — один до приземления.
const DASH_TIME := 0.17
const DASH_SPEED := 21.0   # U/с: ~3.5 U за рывок
const DASH_COOLDOWN := 0.42
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := 1.0
var _air_dash := true
var _ghost_t := 0.0
## Нить (способность "thread"): притяжение к закладке в пределах THREAD_RANGE,
## если между ними нет стены. В конце — выброс вперёд-вверх, рывок в воздухе снова доступен.
const THREAD_RANGE := 8.0     # U
const THREAD_SPEED := 19.0    # U/с
const THREAD_MAX := 0.7
var _thread_t := 0.0
var _thread_to := Vector2.ZERO
var _thread_last := Vector2.INF   # закладка, к которой только что притянулись
var _thread_node: Node = null     # цель нити (закладка или летучий враг)
## «Проскальзывание»: во время рывка и полёта на нити (и чуть после) касания
## врагов и их удары не ранят. Шипы и пропасти ранят всегда.
var _graze := 0.0
const DASH_GRAZE := 0.06
const THREAD_GRAZE := 0.3

var last_safe_position := Vector2.ZERO
var room: Room = null   # текущая комната, выставляет WorldController

var _interactables: Array[InteractableEntity] = []
var _sprite: AnimatedSprite2D = null
var _sprite_faces_left := false
var _hurtbox: Area2D


func _ready() -> void:
	add_to_group("player")
	collision_layer = WorldConst.LAYER_PLAYER
	collision_mask = WorldConst.LAYER_WORLD
	floor_snap_length = 4.0
	floor_constant_speed = true

	var shape := RectangleShape2D.new()
	shape.size = body_size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -body_size.y * 0.5)
	add_child(col)

	# Хёртбокс: опрашиваем каждый кадр, чтобы урон проходил и при долгом контакте.
	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 0
	_hurtbox.collision_mask = WorldConst.LAYER_ENEMIES | WorldConst.LAYER_HAZARDS
	_hurtbox.monitorable = false
	var hshape := RectangleShape2D.new()
	hshape.size = body_size - Vector2(2, 4)
	var hcol := CollisionShape2D.new()
	hcol.shape = hshape
	hcol.position = Vector2(0, -body_size.y * 0.5)
	_hurtbox.add_child(hcol)
	add_child(_hurtbox)

	for sheet_path in SPRITE_SHEETS:
		if not FileAccess.file_exists(sheet_path):
			continue
		var sheet := SpriteFramesLoader.load_sheet(sheet_path)
		if sheet.is_empty():
			continue
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = sheet["frames"]
		_sprite.centered = false
		_sprite.offset = sheet["offset"]
		_sprite_faces_left = sheet["facing"] == "left"
		_sheet_path = sheet_path
		# Удар не быстрее 14 к/с: на 16 к/с он читался слишком коротким.
		for an in ["attack", "attack_up", "attack_down"]:
			if _sprite.sprite_frames.has_animation(an):
				_sprite.sprite_frames.set_animation_speed(an, minf(_sprite.sprite_frames.get_animation_speed(an), ATTACK_FPS))
		add_child(_sprite)
		break

	_recalc_jump()
	last_safe_position = position


func _recalc_jump() -> void:
	var h := jump_height_tiles * U
	gravity = 2.0 * h / (jump_time_to_apex * jump_time_to_apex)
	jump_velocity = -2.0 * h / jump_time_to_apex


func _physics_process(delta: float) -> void:
	var locked: bool = Game.is_input_locked()
	var fresh_unlock := _was_locked and not locked
	_was_locked = locked

	_tick_timers(delta)

	var input_x := 0.0
	var want_jump := false
	var hold_jump := false
	var want_attack := false
	var want_interact := false
	var want_pass := false
	var hold_down := false
	var hold_up := false
	var want_dash := false
	var want_call := false
	var want_thread := false
	var hold_heal := false
	if not locked and _stun <= 0.0:
		input_x = Input.get_axis("move_left", "move_right")
		hold_jump = Input.is_action_pressed("jump")
		hold_down = Input.is_action_pressed("move_down")
		hold_up = Input.is_action_pressed("move_up")
		# Нажатие, закрывшее диалог, не должно сразу стать прыжком.
		if not fresh_unlock:
			want_jump = Input.is_action_just_pressed("jump")
			want_attack = Input.is_action_just_pressed("attack")
			want_interact = Input.is_action_just_pressed("interact")
			want_pass = Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down")
			want_dash = Input.is_action_just_pressed("dash")
			want_call = Input.is_action_just_pressed("call")
			want_thread = Input.is_action_just_pressed("thread")
		hold_heal = Input.is_action_pressed("heal")

	# --- Воск: лечение стоя ---
	if hold_heal and is_on_floor() and _dash_t <= 0.0 and _attack_show <= 0.0 \
			and Game.wax >= Game.WAX_HEAL and Game.health < Game.max_health:
		if _heal_t <= 0.0:
			Audio.play_sfx_id("wax_drop", -6.0)
		_heal_t += delta
		input_x = 0.0
		want_jump = false
		want_attack = false
		if _heal_t >= _heal_time():
			_heal_t = 0.0
			Game.add_wax(-Game.WAX_HEAL)
			Game.heal(1)
			healed.emit()
			Audio.play_sfx_id("wax_drop", -1.0)
			_spawn_dust(0.4)
	else:
		_heal_t = 0.0

	# --- Колокольный зов (печать Порядка): тратит воск, звенит вокруг ---
	if want_call and Game.has_ability(&"bell_call") and Game.wax >= Game.WAX_HEAL and _heal_t <= 0.0:
		Game.add_wax(-Game.WAX_HEAL)
		var bc := BellCall.new()
		bc.room = room if room else get_parent()
		bc.position = position
		get_parent().add_child(bc)
		var w := get_tree().get_first_node_in_group("world")
		if w:
			w.shake(0.1)

	# --- Нить ---
	if want_thread and Game.has_ability(&"thread") and _thread_t <= 0.0:
		var a := thread_target()
		if a != Vector2.INF:
			_thread_to = a
			_thread_last = a
			_thread_node = _thread_pick
			_thread_t = THREAD_MAX
			_dash_t = 0.0
			_heal_t = 0.0
			_jumping = false
			Audio.play_sfx_id("pages_throw", -6.0)
	if _thread_t > 0.0:
		_thread_t -= delta
		_graze = maxf(_graze, THREAD_GRAZE)
		# Летучий враг движется — нить следует за ним; погиб — нить рвётся.
		var foe := _thread_node != null and is_instance_valid(_thread_node) and _thread_node.has_method("thread_struck")
		if _thread_node != null and is_instance_valid(_thread_node) and _thread_node.is_in_group("thread_anchor"):
			var pp: Vector2 = _thread_node.pull_point()
			if pp != Vector2.INF:
				_thread_to = pp
		var chest := global_position + Vector2(0, -body_size.y * 0.55)
		var to := _thread_to - chest
		if to.length() < (18.0 if foe else 14.0) or _thread_t <= 0.0 or (is_on_wall() and _thread_t < THREAD_MAX - 0.1):
			_thread_t = 0.0
			var d := to.normalized() if to.length() > 0.1 else Vector2(facing, 0)
			if foe and to.length() < 24.0:
				# Отталкивание от врага: его отбрасывает вниз-назад, путника — вверх.
				_thread_node.call("thread_struck", d)
				velocity = Vector2(d.x * 6.0 * U, -10.5 * U)
				_thread_last = Vector2.INF
				_spawn_dust(0.4)
				Audio.play_sfx_id("enemy_hit", -6.0)
				var w := get_tree().get_first_node_in_group("world")
				if w and w.has_method("hit_stop"):
					w.hit_stop(0.05)
			else:
				velocity = Vector2(d.x * 7.0 * U, minf(d.y * 7.0 * U, -6.0 * U))
			_thread_node = null
			_air_dash = true
			_jumping = false
		else:
			velocity = to.normalized() * THREAD_SPEED * U
			if absf(to.x) > 2.0:
				facing = 1 if to.x > 0.0 else -1
			_fall_speed = 0.0
			move_and_slide()
			_update_safe_position()
			_check_hurtbox()
			_update_visual()
			return

	# --- Рывок ---
	if is_on_floor():
		_air_dash = true
		_thread_last = Vector2.INF
	if want_dash and Game.has_ability(&"dash") and _dash_cd <= 0.0 and _dash_t <= 0.0 and (is_on_floor() or _air_dash):
		_dash_dir = float(facing)
		if absf(input_x) > 0.1:
			_dash_dir = signf(input_x)
			facing = int(_dash_dir)
		_dash_t = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		_graze = DASH_TIME + DASH_GRAZE
		if not is_on_floor():
			_air_dash = false
		_jumping = false
		Audio.play_sfx_id("player_jump", -5.0)
		_spawn_dust(0.5)
	if _dash_t > 0.0:
		_dash_t -= delta
		velocity = Vector2(_dash_dir * DASH_SPEED * U, 0.0)
		if _dash_t <= 0.0:
			# Выход из рывка — обычная скорость бега (если держат направление).
			velocity.x = _dash_dir * run_speed_tiles * U * clampf(absf(input_x), 0.0, 1.0)
		_ghost_t -= delta
		if _ghost_t <= 0.0:
			_ghost_t = 0.04
			_spawn_ghost()
		_fall_speed = 0.0
		move_and_slide()
		_update_safe_position()
		_check_hurtbox()
		_update_visual()
		return

	if want_jump:
		_jump_buffer = jump_buffer_time

	# --- Горизонталь ---
	var target := input_x * run_speed_tiles * U
	var accel_time := ground_accel_time
	if not is_on_floor():
		accel_time = air_accel_time
	elif absf(target) < 0.01:
		accel_time = ground_decel_time
	if _stun <= 0.0:
		var rate := run_speed_tiles * U / maxf(accel_time, 0.001)
		velocity.x = move_toward(velocity.x, target, rate * delta)
	if absf(input_x) > 0.1 and _attack_show <= 0.0:
		facing = 1 if input_x > 0.0 else -1

	# --- Вертикаль ---
	if is_on_floor():
		_coyote = coyote_time
		_jumping = false
	var g := gravity
	if velocity.y > 0.0:
		g *= fall_gravity_mult
	elif _jumping and absf(velocity.y) < apex_threshold_tiles * U and hold_jump:
		g *= apex_gravity_mult
	velocity.y = minf(velocity.y + g * delta, max_fall_tiles * U)

	if hold_down and is_on_floor() and _standing_on_one_way() and not _near_passage():
		_down_held += delta
		if _down_held >= DROP_HOLD:
			_drop_through()
			_down_held = 0.0
	else:
		_down_held = 0.0
	if _jump_buffer > 0.0:
		if hold_down and is_on_floor() and _standing_on_one_way():
			_drop_through()
			_jump_buffer = 0.0
		elif _coyote > 0.0:
			velocity.y = jump_velocity
			_jumping = true
			_coyote = 0.0
			_jump_buffer = 0.0
	if _jumping and not hold_jump and velocity.y < 0.0:
		velocity.y *= jump_cut_mult
		_jumping = false

	# --- Действия ---
	if want_attack and _attack_cd <= 0.0:
		_attack(hold_up, hold_down)
	if (want_interact or want_pass) and is_on_floor():
		var target_node := get_current_interactable()
		# Вверх/вниз у двери или спуска — тоже войти (привычно по другим играм).
		if target_node and (want_interact or (target_node.has_method("is_passage") and target_node.is_passage())):
			target_node.interact(self)

	_fall_speed = velocity.y
	move_and_slide()
	_check_landing()

	_update_safe_position()
	_check_hurtbox()
	_update_visual()


func _check_landing() -> void:
	var on := is_on_floor()
	if on and not _was_on_floor and _fall_speed > 6.0 * U:
		_land_show = 0.1
		landed.emit()
		Audio.play_sfx_id("player_land", -6.0)
		_spawn_dust(clampf(_fall_speed / (max_fall_tiles * U), 0.3, 1.0))
	if not on and _was_on_floor and velocity.y < 0.0:
		_spawn_dust(0.35)
		Audio.play_sfx_id("player_jump", -8.0)
	_was_on_floor = on


func _spawn_dust(strength: float) -> void:
	var p := get_parent()
	if p == null:
		return
	var d := Dust.new()
	d.position = position
	d.strength = strength
	p.add_child(d)


func _tick_timers(delta: float) -> void:
	_land_show = maxf(_land_show - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_attack_show = maxf(_attack_show - delta, 0.0)
	_update_swing(delta)
	_invuln = maxf(_invuln - delta, 0.0)
	_graze = maxf(_graze - delta, 0.0)
	_stun = maxf(_stun - delta, 0.0)
	if _drop_timer > 0.0:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			for b in _dropping_through:
				if is_instance_valid(b):
					remove_collision_exception_with(b)
			_dropping_through.clear()


# ---------------------------------------------------------------- платформы

func _standing_on_one_way() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < -0.5 and c.get_collider() is Node and (c.get_collider() as Node).is_in_group("one_way"):
			return true
	return false


func _near_passage() -> bool:
	var n := get_current_interactable()
	return n != null and n.has_method("is_passage") and n.is_passage()


func _drop_through() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as Node
		if body and body.is_in_group("one_way") and not _dropping_through.has(body):
			add_collision_exception_with(body)
			_dropping_through.append(body)
	_drop_timer = 0.25
	position.y += 1.0


# ---------------------------------------------------------------- бой

func _attack(hold_up: bool, hold_down: bool) -> void:
	_attack_cd = attack_cooldown
	_attack_show = attack_active_time
	Audio.play_sfx_id("player_swing", -4.0)
	var size := Vector2(1.6 * U, 1.2 * U)
	var offset := Vector2(facing * (body_size.x * 0.5 + size.x * 0.5), -body_size.y * 0.55)
	_attack_dir = Vector2(facing, 0)
	if hold_up:
		_attack_dir = Vector2.UP
		size = Vector2(1.2 * U, 1.6 * U)
		offset = Vector2(0, -body_size.y - size.y * 0.5)
	elif hold_down and not is_on_floor():
		_attack_dir = Vector2.DOWN
		size = Vector2(1.2 * U, 1.6 * U)
		offset = Vector2(0, size.y * 0.5)
	_swing_from = 0.0
	_swing_to = attack_active_time

	# С листом спрайтов: зона и время удара — по нарисованным кадрам.
	if _sprite:
		var an := "attack_up" if _attack_dir == Vector2.UP else ("attack_down" if _attack_dir == Vector2.DOWN else "attack")
		var fr := _sprite.sprite_frames
		if fr.has_animation(an) and fr.get_animation_speed(an) > 0.0:
			var fps := fr.get_animation_speed(an)
			var n := fr.get_frame_count(an)
			# Удар начинается сразу с замаха (кадр 1), а не с кадра покоя: попадание
			# через ~0.07 с после нажатия вместо 0.14 — отзывчивее, длина взмаха та же.
			var skip := 1 if n >= 5 else 0
			_attack_show = maxf(attack_active_time, (n - skip) / fps)
			_attack_cd = maxf(attack_cooldown, _attack_show * 0.8)
			# Ударные кадры (лист героя v4): 7 кадров — замах 0-1, удар 2-3, затем возврат;
			# 5 кадров (вверх/вниз) — удар 2-3; старые 3-4 кадра — удар 1(-2).
			var first := 2 if n >= 5 else (1 if n > 1 else 0)
			var last := 3 if n >= 5 else (2 if n == 4 else first)
			_swing_from = (first - skip) / fps
			_swing_to = (last + 1 - skip) / fps
			var art := Rect2()
			for f in range(first, last + 1):
				var r := SpriteFramesLoader.opaque_rect(_sheet_path, an, f)
				art = r if art.size == Vector2.ZERO else art.merge(r)
			if art.size != Vector2.ZERO:
				if _attack_dir == Vector2.UP:
					var top := minf(art.position.y, -body_size.y - 8.0)
					size = Vector2(maxf(art.size.x, 1.0 * U), -body_size.y - top + 6.0)
					offset = Vector2(0, -body_size.y - size.y * 0.5 + 6.0)
				elif _attack_dir == Vector2.DOWN:
					size = Vector2(maxf(art.size.x, 1.0 * U), maxf(art.end.y, 0.0) + 0.8 * U)
					offset = Vector2(0, size.y * 0.5)
				else:
					var reach := maxf(art.end.x + 8.0, body_size.x * 0.5 + 0.8 * U)   # +8: дуга взмаха
					size = Vector2(reach, 1.2 * U)
					offset = Vector2(facing * reach * 0.5, -body_size.y * 0.55)
			_sprite.stop()   # перезапуск, даже если та же анимация
			_sprite.play(an)
			_sprite.frame = skip
	_swing_size = size
	_swing_offset = offset
	_swing_hit = []
	_swing_pogo = false
	_swing_t = 0.0


## Каждый физический кадр, пока идёт окно удара: бьём всё, что в зоне (каждую цель один раз).
func _update_swing(delta: float) -> void:
	if _swing_t < 0.0:
		return
	_swing_t += delta
	if _swing_t < _swing_from:
		return
	if _swing_t > _swing_to:
		_swing_t = -1.0
		return
	var params := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = _swing_size
	params.shape = shape
	params.transform = Transform2D(0.0, global_position + _swing_offset)
	# WORLD — чтобы бить разрушаемые стены (у них meta hit_target).
	params.collision_mask = WorldConst.LAYER_ENEMIES | WorldConst.LAYER_HAZARDS | WorldConst.LAYER_WORLD
	params.collide_with_areas = true
	params.collide_with_bodies = true
	var hits := get_world_2d().direct_space_state.intersect_shape(params, 16)

	var pogo := false
	for h in hits:
		var col: Object = h["collider"]
		if col == null:
			continue
		var target: Variant = col.get_meta("hit_target") if col.has_meta("hit_target") else null
		if target and not _swing_hit.has(target) and target.has_method("take_hit"):
			_swing_hit.append(target)
			var hp_before: Variant = target.get("hp")
			target.take_hit(attack_damage, global_position)
			# Воск — только за настоящее попадание по живому (не стена, не неуязвимый).
			var hp_after: Variant = target.get("hp")
			if hp_before is int and hp_after is int and int(hp_after) < int(hp_before) and not col.has_meta("breakable"):
				Game.gain_wax(2 if Game.has_flag(&"perk_beads") else 1)
			pogo = true
			_hit_feedback(target, col)
		elif col.has_meta("pogo"):
			pogo = true
	if not pogo or _swing_pogo:
		return
	_swing_pogo = true
	if _attack_dir == Vector2.DOWN:
		velocity.y = -sqrt(2.0 * gravity * pogo_height_tiles * U)
		_jumping = false
	elif _attack_dir.x != 0.0 and is_on_floor():
		velocity.x = -facing * 2.0 * U   # лёгкая отдача


## Отдача попадания: стоп-кадр, искры, звук; у убийства стоп-кадр длиннее и тряска.
func _hit_feedback(target: Object, col: Object) -> void:
	var at := global_position + _swing_offset
	if col is Node2D:
		at = (at + (col as Node2D).global_position) * 0.5
	var armored := false
	if target is Node:
		var tn := target as Node
		armored = tn.has_method("is_armored") and tn.is_armored()
	var hp_left: Variant = target.get("hp")
	var killed: bool = hp_left is int and int(hp_left) <= 0
	var is_boss := "max_hp" in target
	var w := get_tree().get_first_node_in_group("world")
	if w and w.has_method("hit_stop"):
		w.hit_stop(0.09 if killed else (0.06 if is_boss else 0.045))
		if killed:
			w.shake(0.12)
	var parent := get_parent()
	if parent:
		DeathFx.hit_sparks(parent, at - parent.global_position, _attack_dir if _attack_dir != Vector2.ZERO else Vector2(facing, 0), armored)
	Audio.play_sfx_id("enemy_hit_armor" if armored else "enemy_hit", -3.0)


func _check_hurtbox() -> void:
	if _invuln > 0.0:
		return
	for a in _hurtbox.get_overlapping_areas():
		if a.has_meta("hazard"):
			hit_hazard()
			return
		if a.has_meta("damage"):
			if _graze > 0.0:
				continue
			take_damage(int(a.get_meta("damage")), a.global_position)
			return


func take_damage(amount: int, from_pos: Vector2) -> void:
	if _invuln > 0.0 or _graze > 0.0:
		return
	_invuln = invuln_time
	_stun = hurt_stun_time
	_heal_t = 0.0
	_dash_t = 0.0
	_thread_t = 0.0
	var dir := signf(global_position.x - from_pos.x)
	if dir == 0.0:
		dir = -facing
	velocity = Vector2(dir * 8.0 * U, -9.0 * U)
	_jumping = false
	damaged.emit()
	Audio.play_sfx_id("player_hurt", -2.0)
	# Сложность: урон врагов и боссов масштабируется (шипы и пропасти — нет).
	Game.damage(Game.scale_damage(amount))
	if Game.health <= 0:
		died.emit()


## Шипы и пропасти: урон и возврат на последнюю безопасную опору.
func hit_hazard() -> void:
	_invuln = invuln_time
	damaged.emit()
	Game.damage(1)
	if Game.health <= 0:
		died.emit()
		return
	position = last_safe_position
	velocity = Vector2.ZERO
	_stun = 0.35
	hazard_respawned.emit()


func _update_safe_position() -> void:
	if not is_on_floor() or room == null or _invuln > 0.0:
		return
	var half := body_size.x * 0.5
	var below := 2.0
	if room.is_solid_at(position + Vector2(-half, below)) \
			and room.is_solid_at(position + Vector2(half, below)) \
			and not room.is_hazard_near(position, U):
		last_safe_position = position


func reset_state(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	last_safe_position = at
	_stun = 0.0
	_dash_t = 0.0
	_heal_t = 0.0
	_thread_t = 0.0
	_jumping = false
	_interactables.clear()


func is_invulnerable() -> bool:
	return _invuln > 0.0


# ---------------------------------------------------------------- взаимодействие

func register_interactable(n: InteractableEntity) -> void:
	if not _interactables.has(n):
		_interactables.append(n)


func unregister_interactable(n: InteractableEntity) -> void:
	_interactables.erase(n)


func get_current_interactable() -> InteractableEntity:
	var best: InteractableEntity = null
	var best_d := INF
	for n in _interactables:
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		var d := n.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


# ---------------------------------------------------------------- визуал

func _update_visual() -> void:
	if _sprite:
		# Зеркалим через scale, а не flip_h: так опора (у ног) остаётся на месте.
		var flipped := (facing < 0) != _sprite_faces_left
		_sprite.scale.x = -1.0 if flipped else 1.0
		var anim := "idle"
		if _stun > 0.0 and _invuln > 0.0:
			anim = "hurt"
		elif _attack_show > 0.0:
			anim = "attack_up" if _attack_dir == Vector2.UP else ("attack_down" if _attack_dir == Vector2.DOWN else "attack")
		elif not is_on_floor():
			anim = "jump" if velocity.y < 0.0 else "fall"
		elif _land_show > 0.0:
			anim = "land"
		elif absf(velocity.x) > 5.0:
			anim = "run"
		var fallback := {"run": "walk", "attack_up": "attack", "attack_down": "attack", "hurt": "fall"}
		if not _sprite.sprite_frames.has_animation(anim) and fallback.has(anim):
			anim = fallback[anim]
		if _sprite.sprite_frames.has_animation(anim) and (_sprite.animation != anim or not _sprite.is_playing()):
			if not (_sprite.animation == anim and not _sprite.sprite_frames.get_animation_loop(anim) and _sprite.frame_progress >= 1.0 and _sprite.frame == _sprite.sprite_frames.get_frame_count(anim) - 1):
				_sprite.play(anim)
		_sprite.visible = not (_invuln > 0.0 and int(_invuln * 20.0) % 2 == 0)
	queue_redraw()


func _draw() -> void:
	if not _sprite:
		_draw_placeholder()
	if _thread_t <= 0.0 and Game.has_ability(&"thread") and not Game.is_input_locked():
		# Прицел Нити: тонкие уголки вокруг того, за что зацепится нить.
		var tp := thread_target()
		if tp != Vector2.INF:
			var o := tp - global_position
			var r := 7.0 + sin(Time.get_ticks_msec() * 0.008) * 1.0
			var col := Color(0.92, 0.88, 1.0, 0.55)
			for i in 4:
				var ang := i * TAU / 4.0 + PI / 4.0
				var cdir := Vector2(cos(ang), sin(ang))
				draw_line(o + cdir * r, o + cdir * (r + 3.0), col, 1.0)
	if _thread_t > 0.0:
		var chest := Vector2(0, -body_size.y * 0.55)
		var tgt := _thread_to - global_position
		draw_line(chest, tgt, Color(0.92, 0.88, 1.0, 0.85), 1.0)
		draw_line(chest + Vector2(0, 1), tgt, Color(0.62, 0.2, 0.24, 0.5), 1.0)
	if _heal_t > 0.0:
		# Воск собирается к груди: капли тянутся внутрь, огонёк растёт.
		var k := _heal_t / _heal_time()
		var c := Vector2(0, -body_size.y * 0.55)
		for i in 6:
			var ang := i * TAU / 6.0 + _heal_t * 3.0
			var r := lerpf(26.0, 4.0, k)
			draw_circle(c + Vector2(cos(ang), sin(ang) * 0.7) * r, 1.5, Color(1.0, 0.86, 0.55, 0.4 + 0.5 * k))
		draw_circle(c, 2.0 + 5.0 * k, Color(1.0, 0.8, 0.45, 0.25 + 0.35 * k))
	if _attack_show > 0.0 and not _sprite:
		var c := Color(0.95, 0.88, 0.62, 0.8)
		var center := Vector2(0, -body_size.y * 0.55)
		if _attack_dir == Vector2.UP:
			draw_arc(Vector2(0, -body_size.y), U * 0.9, PI * 1.15, PI * 1.85, 8, c, 2.0)
		elif _attack_dir == Vector2.DOWN:
			draw_arc(Vector2(0, 0), U * 0.9, PI * 0.15, PI * 0.85, 8, c, 2.0)
		elif facing > 0:
			draw_arc(center, U * 1.1, -PI * 0.35, PI * 0.35, 8, c, 2.0)
		else:
			draw_arc(center, U * 1.1, PI * 0.65, PI * 1.35, 8, c, 2.0)


## Заглушка: путник в плаще. Удалится сама, когда появится SpriteFrames.
func _draw_placeholder() -> void:
	if _invuln > 0.0 and int(_invuln * 20.0) % 2 == 0:
		return
	var w := body_size.x
	var h := body_size.y
	var cloak := Color(0.36, 0.30, 0.26)
	draw_rect(Rect2(-w * 0.5, -h * 0.75, w, h * 0.75), cloak)
	draw_circle(Vector2(0, -h * 0.82), w * 0.38, Color(0.82, 0.72, 0.60))
	draw_rect(Rect2(-w * 0.5, -h * 0.98, w, h * 0.12), Color(0.25, 0.21, 0.18))  # капюшон
	draw_rect(Rect2(facing * w * 0.15 - 1.0, -h * 0.84, 2, 2), Color(0.1, 0.1, 0.12))  # взгляд
	draw_rect(Rect2(-facing * w * 0.6 - 2.0, -h * 0.7, 4, h * 0.4), Color(0.45, 0.38, 0.28))  # заплечный мешок


## Ближайшая закладка в пределах нити и прямой видимости (Vector2.INF — нет).
## Те, что впереди по взгляду, предпочтительнее.
var _thread_pick: Node = null


## Фитиль Гаша (поручение) ускоряет лечение.
func _heal_time() -> float:
	return HEAL_TIME * (0.55 if Game.has_flag(&"perk_wick") else 1.0)


func thread_target() -> Vector2:
	var chest := global_position + Vector2(0, -body_size.y * 0.55)
	var best := Vector2.INF
	var best_score := INF
	_thread_pick = null
	for n in get_tree().get_nodes_in_group("thread_anchor"):
		if not n.is_visible_in_tree():
			continue
		var p: Vector2 = n.pull_point()
		if p == Vector2.INF:
			continue
		var d := p.distance_to(chest)
		if d > THREAD_RANGE * U or d < 10.0 or p.distance_to(_thread_last) < 1.0:
			continue
		if not _clear_line(chest, p):
			continue
		var score := d * (0.6 if signf(p.x - chest.x) == float(facing) else 1.0)
		if score < best_score:
			best_score = score
			best = p
			_thread_pick = n
	return best


func _clear_line(a: Vector2, b: Vector2) -> bool:
	if room == null:
		return true
	var n := int(a.distance_to(b) / 6.0)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		var c: String = room.call("_vis_cell", floori(p.x / WorldConst.TILE), floori(p.y / WorldConst.TILE))
		if c == "#":
			return false
	return true


func _spawn_ghost() -> void:
	var p := get_parent()
	if p == null or _sprite == null:
		return
	var g := Sprite2D.new()
	g.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	g.centered = false
	g.offset = _sprite.offset
	g.scale = _sprite.scale
	g.position = position
	g.modulate = Color(0.75, 0.55, 0.5, 0.45)
	g.z_index = z_index - 1
	p.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


## Облачко пыли при приземлении и толчке. Само исчезает.
class Dust extends Node2D:
	var strength := 0.5
	var _t := 0.0
	const LIFE := 0.35

	func _process(delta: float) -> void:
		_t += delta
		if _t >= LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := _t / LIFE
		var c := Color(0.75, 0.7, 0.62, 0.5 * (1.0 - k) * strength)
		for i in 3:
			var off := (6.0 + 10.0 * k) * (i + 1) * 0.6 * strength
			draw_circle(Vector2(-off, -2.0 - 2.0 * k), 2.0 + 2.0 * k, c)
			draw_circle(Vector2(off, -2.0 - 2.0 * k), 2.0 + 2.0 * k, c)
