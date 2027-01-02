extends BossBase
## Босс части II: Безликий архивариус (docs/story/PART2_MEMORY.md, GDD §8.7).
## Служитель, который хранит чужую память и не помнит себя. Он не враг:
## «Я буду защищаться. Не потому, что хочу. Потому что так записано».
## Поэтому бой — про уклонение: он почти не преследует, а перекладывает
## себя между полками и отвечает страницами.
##
## {"type":"boss_archivist","x":..,"y":..,"flag":"archivist","hp":30,
##  "arena":[x0,x1],"start_x":..,"anchors":[[x,y],...] (клетки, где он стоит),
##  "start_event":"boss_archivist_start","dialogue_before":"part2_06_archivist_before",
##  "dialogue_after":"part2_07_archivist_after","speaker":"archivist"}
##
## Три фазы (по третям здоровья), между ними — пауза с репликой.
##  I.  Перекладка: растворяется и проявляется у другой опоры (неуязвим ~0.8 с).
##      Страницы: замах (листы собираются у руки), затем веер в сторону путника.
##      Стирание: пятна чернил (0.9 с), затем столбы.
##  II. «Так записано»: + Список — стена страниц летит через арену:
##      низкая (перепрыгнуть) или высокая (остаться на полу). + Двойник:
##      чернильная копия у другой опоры повторяет его залпы, рассеивается
##      от одного удара. Страницы доворачивают за путником.
##  III. «Чья это рука?»: + Забвение — стирание катится по полу волной от него
##      к дальней стене (спасают уступы или прыжок), + два вихря страниц.
##  После каждой атаки — окно, когда он стоит и его можно бить.
##  Своя страница (этап 2): в каждом втором залпе одна страница золотая —
##  его собственная. Отбей её ударом: она возвращается к нему, он теряет
##  строку (−2) и на 2 с замирает, открытый для ударов.

enum A { IDLE, FADE_OUT, FADE_IN, WINDUP, VOLLEY, ERASE, SUMMON, WALL, ECHO, ROLL, TRANSITION, STAGGER }

const SIZE := Vector2(36, 76)

var act: A = A.IDLE
var _t := 0.0
var _anchors: Array[Vector2] = []
var _anchor_i := 0
var _pattern := 0
var _alpha := 1.0
var _float_t := 0.0
var _gather := 0.0       # 0..1 — листы собираются у руки (замах залпа)
var _wall_high := false
var _echo: Echo = null
var _volley_n := 0
var _page_hint := false
const PAGE_DAMAGE := 2
const STAGGER_TIME := 2.2


func _hurtbox_size() -> Vector2:
	return SIZE


func _phase_count() -> int:
	return 3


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


## Во второй и третьей фазе всё чуть быстрее.
func _k() -> float:
	return [1.0, 1.0, 0.85, 0.75][phase]


func _fight(delta: float) -> void:
	_t -= delta
	_float_t += delta
	if not is_instance_valid(_echo):
		_echo = null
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
				_go(A.IDLE, 0.6 * _k())
		A.WINDUP:
			_gather = 1.0 - clampf(_t / (0.5 * _k()), 0.0, 1.0)
			if _t <= 0.0:
				_gather = 0.0
				_volley()
		A.STAGGER:
			if _t <= 0.0:
				# Приходит в себя и перекладывается обратно на полку.
				invulnerable = true
				play("vanish")
				Audio.play_sfx_id("pages_rustle")
				_go(A.FADE_OUT, 0.4)
		A.TRANSITION:
			_alpha = 0.6 + 0.4 * absf(sin(_float_t * 8.0))
			if _t <= 0.0:
				_alpha = 1.0
				invulnerable = true
				set_contact(false)
				play("vanish")
				_go(A.FADE_OUT, 0.4)
		_:
			if _t <= 0.0:
				# Окно для ответа: стоит и дышит.
				_go(A.IDLE, 1.0 * _k())
	# Со спрайтом растворение рисуют кадры vanish/appear; прозрачность мягче.
	fade = lerpf(0.35, 1.0, _alpha) if sprite else _alpha


func _next() -> void:
	var seq: Array = ["volley", "move", "erase", "move"]
	if phase == 2:
		seq = ["wall", "move", "echo", "volley", "erase", "move", "wall", "volley"]
	elif phase >= 3:
		seq = ["roll", "volley", "move", "wall", "summon", "erase", "move", "roll", "echo", "volley", "move"]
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
			play("cast", 0.8)
			Audio.play_sfx_id("pages_rustle")
			_go(A.WINDUP, 0.5 * _k())
		"erase":
			_erase()
		"summon":
			_summon()
		"wall":
			_wall()
		"echo":
			if _echo == null and _anchors.size() > 1:
				_make_echo()
			else:
				_erase()
		"roll":
			_roll()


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
		# Не проявляться прямо на путнике и в двойнике.
		if pl and _anchors[i].distance_to(pl.global_position) < 3.0 * U:
			continue
		if _echo and _anchors[i].distance_to(_echo.global_position) < 8.0:
			continue
		best = i
		break
	return best


func _volley() -> void:
	_volley_n += 1
	fire_volley(global_position, _volley_n % 2 == 1)
	if _echo:
		_echo.mirror_after(0.45)
	_go(A.VOLLEY, 0.6)


## Веер листов из точки (ноги) в сторону путника; им же пользуется двойник.
func fire_volley(feet: Vector2, golden: bool = false) -> void:
	var pl := player()
	if pl == null:
		return
	var from := feet + Vector2(0, -SIZE.y * 0.7)
	var aim := (pl.global_position + Vector2(0, -24) - from).angle()
	var n := 3 if phase == 1 else (5 if phase == 2 else 4)
	var spread := 0.22
	for i in n:
		var p := Page.new()
		p.position = from
		p.velocity = Vector2.from_angle(aim + (i - (n - 1) * 0.5) * spread) * (3.6 if phase == 1 else 4.2) * U
		p.homing = 0.0 if phase == 1 else 1.2
		if golden and i == n / 2:
			# Своя страница: медленнее, не доворачивает — её можно встретить ударом.
			p.golden = true
			p.boss = self
			p.homing = 0.0
			p.velocity *= 0.8
		spawn(p)
	Audio.play_sfx_id("pages_throw")


func _erase() -> void:
	var pl := player()
	var floor_y := _floor_y()
	var xs: Array[float] = []
	if phase >= 2 and pl:
		xs.append(pl.global_position.x)
	var n := 3 if phase == 1 else 4
	while xs.size() < n:
		xs.append(randf_range(arena_x0 + 24.0, arena_x1 - 24.0))
	for x in xs:
		var e := Ink.new()
		e.position = Vector2(x, floor_y)   # столбы бьют с основного пола арены
		spawn(e)
	play("cast")
	_go(A.ERASE, 1.4)


## Пол арены — самая нижняя опора (он может стоять на уступе).
func _floor_y() -> float:
	var y := global_position.y
	for a in _anchors:
		y = maxf(y, a.y)
	return y


## Забвение: столбы встают один за другим от него к дальней стене.
func _roll() -> void:
	var floor_y := _floor_y()
	var dir := 1.0 if global_position.x < (arena_x0 + arena_x1) * 0.5 else -1.0
	var x := global_position.x + dir * 40.0
	var i := 0
	while x > arena_x0 + 8.0 and x < arena_x1 - 8.0:
		var e := Ink.new()
		e.position = Vector2(x, floor_y)
		e.height = 64.0
		e.delay = 0.6 + i * 0.09
		spawn(e)
		x += dir * 30.0
		i += 1
	Audio.play_sfx_id("pages_throw")
	play("cast")
	shake(0.2)
	_go(A.ROLL, 0.6 + i * 0.09 + 1.0)


## Список: стена страниц с одной стороны арены на другую.
func _wall() -> void:
	var pl := player()
	var floor_y := _floor_y()
	_wall_high = not _wall_high
	var w := PageWall.new()
	var from_left := pl != null and pl.global_position.x > (arena_x0 + arena_x1) * 0.5
	w.dir = 1.0 if from_left else -1.0
	w.position = Vector2(arena_x0 + 6.0 if from_left else arena_x1 - 6.0, floor_y)
	w.x_end = arena_x1 if from_left else arena_x0
	w.high = _wall_high
	w.speed = (5.0 if phase == 2 else 6.0) * U
	spawn(w)
	Audio.play_sfx_id("pages_rustle")
	play("cast")
	_go(A.WALL, 1.6)


func _make_echo() -> void:
	var i := _pick_anchor()
	if i == _anchor_i:
		_erase()
		return
	_echo = Echo.new()
	_echo.boss = self
	_echo.position = _anchors[i]
	_echo.lifetime = 9.0
	spawn(_echo)
	Audio.play_sfx_id("pages_rustle")
	play("cast")
	_go(A.ECHO, 0.9)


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


## Может ли сейчас принять свою страницу (не растворён, не между фазами).
func can_take_page() -> bool:
	return stage == Stage.FIGHT and not invulnerable and act != A.TRANSITION and act != A.STAGGER


## Отбитая золотая страница долетела: теряет строку, замирает.
func page_returned() -> void:
	_gather = 0.0
	set_contact(false)
	Audio.play_sfx_id("archive_break", -4.0)
	shake(0.25)
	var ph := phase
	take_hit(PAGE_DAMAGE, global_position)
	if stage != Stage.FIGHT or phase != ph:
		return   # фаза сменилась или бой окончен — у них своя постановка
	flash = 0.25
	play("hurt")
	bark("ar_bark_page", 1.8)
	_go(A.STAGGER, STAGGER_TIME)
	# Теряет опору: соскальзывает с полки на пол, где до него можно дотянуться.
	var low := position.y
	for a in _anchors:
		low = maxf(low, a.y)
	if low > position.y + 4.0:
		var tw := create_tween()
		tw.tween_property(self, "position:y", low, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: shake(0.2))


## Золотая страница пролетела мимо: однажды подсказать, что её можно отбить.
func page_missed() -> void:
	if _page_hint or Game.has_flag(&"hint_golden_page"):
		return
	_page_hint = true
	Game.set_flag(&"hint_golden_page")
	var w := world()
	if w and w.has_method("toast"):
		w.toast(Dialogue.ui("hint_golden_page"), 3.5)


func _on_phase(n: int) -> void:
	# Смена фазы: замирает, говорит, потом перекладка.
	for c in get_parent().get_children():
		if c is Page or c is Ink or c is PageWall:
			c.queue_free()
	invulnerable = true
	set_contact(false)
	_gather = 0.0
	_pattern = 0
	bark("ar_bark_phase%d" % n)
	flash = 0.3
	shake(0.5)
	Audio.play_sfx_id("archive_break")
	play("hurt")
	_go(A.TRANSITION, 1.2)


func _on_defeat() -> void:
	if is_instance_valid(_echo):
		_echo.queue_free()
	_echo = null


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
		_draw_gather()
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
	_draw_gather()


## Замах залпа: листы стягиваются к поднятой руке и светлеют.
## В оцепенении над головой медленно кружат выпавшие строки.
func _draw_gather() -> void:
	if act == A.STAGGER:
		var top := Vector2(0, -SIZE.y - 8.0)
		for i in 3:
			var ang := _float_t * 2.2 + i * TAU / 3.0
			var o := top + Vector2(cos(ang) * 14.0, sin(ang) * 4.0)
			draw_line(o - Vector2(4, 0), o + Vector2(4, 0), Color(0.95, 0.82, 0.45, 0.85), 1.0)
	if _gather <= 0.0:
		return
	var c := Vector2(0, -SIZE.y * 0.7)
	for i in 6:
		var ang := _float_t * 4.0 + i * TAU / 6.0
		var r := lerpf(34.0, 6.0, _gather)
		var o := c + Vector2(cos(ang) * r, sin(ang) * r * 0.6)
		draw_rect(Rect2(o - Vector2(3, 2), Vector2(6, 4)), Color(0.95, 0.9, 0.75, 0.4 + 0.6 * _gather))
	draw_circle(c, 2.0 + 4.0 * _gather, Color(1, 0.96, 0.85, 0.5 * _gather))


# ---------------------------------------------------------------- снаряды

## Летящая страница.
class Page extends Area2D:
	var velocity := Vector2.ZERO
	var homing := 0.0
	var golden := false
	var returned := false
	var boss: Node2D = null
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
		if golden:
			set_meta("hit_target", self)

	## Удар по золотой странице: летит обратно к хозяину и больше не ранит.
	func take_hit(_amount: int, _from: Vector2) -> void:
		if not golden or returned:
			return
		returned = true
		remove_meta("damage")
		remove_meta("hit_target")
		_age = 0.0
		velocity = -velocity.normalized() * 7.0 * WorldConst.MOVE_UNIT
		Audio.play_sfx_id("pages_throw", -2.0)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		if returned:
			if not is_instance_valid(boss):
				queue_free()
				return
			var to: Vector2 = boss.global_position + Vector2(0, -40) - global_position
			velocity = velocity.lerp(to.normalized() * 8.0 * WorldConst.MOVE_UNIT, minf(1.0, 6.0 * delta))
			position += velocity * delta
			rotation += 14.0 * delta
			if to.length() < 26.0 and boss.call("can_take_page"):
				boss.call("page_returned")
				queue_free()
			elif _age > 5.0:
				queue_free()
			queue_redraw()
			return
		if homing > 0.0 and _age < 1.2:
			var pl := get_tree().get_first_node_in_group("player") as Node2D
			if pl:
				var want := (pl.global_position + Vector2(0, -24) - global_position).angle()
				velocity = velocity.rotated(clampf(angle_difference(velocity.angle(), want), -homing * delta, homing * delta))
		position += velocity * delta
		rotation = velocity.angle()
		if _age > 4.0:
			if golden and is_instance_valid(boss):
				boss.call("page_missed")
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if golden:
			var glow := 0.25 + 0.15 * sin(_age * 12.0)
			draw_circle(Vector2.ZERO, 11.0, Color(1.0, 0.85, 0.4, glow))
			draw_rect(Rect2(-6, -4, 12, 8), Color("#f2cf6a") if not returned else Color("#fff1c0"))
			draw_line(Vector2(-4, -1), Vector2(4, -1), Color(0.45, 0.3, 0.1), 1.0)
			draw_line(Vector2(-4, 2), Vector2(3, 2), Color(0.45, 0.3, 0.1), 1.0)
			return
		draw_rect(Rect2(-6, -4, 12, 8), Color("#e4d8b8"))
		draw_line(Vector2(-4, -1), Vector2(4, -1), Color(0.3, 0.25, 0.2), 1.0)
		draw_line(Vector2(-4, 2), Vector2(3, 2), Color(0.3, 0.25, 0.2), 1.0)


## Пятно стирания: предупреждение, потом столб.
class Ink extends Area2D:
	const WARN := 0.9
	const BURST := 0.45
	var height := 96.0
	var delay := 0.0
	var _age := 0.0

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26, height)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -height * 0.5)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if delay > 0.0:
			delay -= delta
			return
		_age += delta
		if _age >= WARN and collision_layer == 0 and _age < WARN + BURST:
			collision_layer = WorldConst.LAYER_ENEMIES
		elif _age >= WARN + BURST:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if delay > 0.0:
			# Забвение: пятно уже видно бледным, пока волна до него не дошла.
			draw_rect(Rect2(-6, -2, 12, 2), Color(0.05, 0.04, 0.07, 0.35))
		elif _age < WARN:
			var k := _age / WARN
			draw_rect(Rect2(-14 * k - 2, -3, 28 * k + 4, 4), Color(0.05, 0.04, 0.07, 0.4 + 0.5 * k))
		else:
			var k := (_age - WARN) / BURST
			var h := height * minf(1.0, k * 4.0)
			draw_rect(Rect2(-13, -h, 26, h), Color(0.08, 0.06, 0.1, 0.9 * (1.0 - k * 0.6)))
			draw_rect(Rect2(-13, -h, 26, 3), Color(0.85, 0.8, 0.66, 0.8))


## Двойник: чернильная копия архивариуса. Повторяет его залпы с задержкой,
## рассеивается от одного удара или сама через lifetime секунд.
class Echo extends Node2D:
	var boss: Node = null
	var lifetime := 9.0
	var _age := 0.0
	var _mirror_t := -1.0
	var _gone := false
	var _hit: Area2D

	func _ready() -> void:
		set_meta("boss_projectile", true)
		_hit = Area2D.new()
		_hit.collision_layer = WorldConst.LAYER_ENEMIES
		_hit.collision_mask = 0
		_hit.monitoring = false
		_hit.set_meta("hit_target", self)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(30, 70)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -35)
		_hit.add_child(col)
		add_child(_hit)
		Audio.play_sfx_id("pages_rustle")

	func mirror_after(t: float) -> void:
		if not _gone:
			_mirror_t = t

	func take_hit(_amount: int, _from: Vector2) -> void:
		_dispel()

	func _dispel() -> void:
		if _gone:
			return
		_gone = true
		_hit.set_deferred("collision_layer", 0)
		Audio.play_sfx_id("pages_rustle")
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.35)
		tw.tween_callback(queue_free)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		if _mirror_t >= 0.0:
			_mirror_t -= delta
			if _mirror_t < 0.0 and is_instance_valid(boss) and not _gone:
				boss.fire_volley(global_position)
		if _age > lifetime:
			_dispel()
		queue_redraw()

	func _draw() -> void:
		var a := clampf(_age / 0.5, 0.0, 1.0) * 0.85
		var bob := sin(_age * 2.0) * 2.0
		var ink := Color(0.06, 0.05, 0.10, a)
		var body := PackedVector2Array([
			Vector2(-17, 0), Vector2(17, 0), Vector2(11, -60 + bob), Vector2(-11, -60 + bob)])
		draw_colored_polygon(body, ink)
		# Бледный контур — чтобы двойника было видно на тёмной стене.
		body.append(body[0])
		draw_polyline(body, Color(0.75, 0.72, 0.9, a * (0.45 + 0.25 * sin(_age * 5.0))), 1.0)
		draw_circle(Vector2(0, -67 + bob), 9, Color(0.12, 0.1, 0.16, a))
		# Капли стекают с подола.
		for i in 4:
			var k := fmod(_age * 0.8 + i * 0.25, 1.0)
			draw_rect(Rect2(Vector2(-12 + i * 8, k * 6.0), Vector2(2, 3)), Color(0.06, 0.05, 0.1, a * (1.0 - k)))
		# Белый овал без лица — как у него, но пустой.
		draw_circle(Vector2(0, -67 + bob), 6, Color(0.85, 0.8, 0.72, a * 0.35))


## Список: стена страниц летит над полом через арену. Низкая — перепрыгнуть,
## высокая — остаться на полу (пролетает над головой).
class PageWall extends Area2D:
	const LOW := Vector2(0, 40)     # от пола вверх: 0..40 px
	const HIGH := Vector2(62, 150)  # 62..150 px над полом
	var dir := 1.0
	var speed := 160.0
	var x_end := 0.0
	var high := false
	var _age := 0.0
	const WARN := 0.6

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var band := HIGH if high else LOW
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16, band.y - band.x)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -(band.x + band.y) * 0.5)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		if _age >= WARN:
			collision_layer = WorldConst.LAYER_ENEMIES
			position.x += dir * speed * delta
			if (dir > 0.0 and position.x > x_end) or (dir < 0.0 and position.x < x_end):
				queue_free()
		queue_redraw()

	func _draw() -> void:
		var band := HIGH if high else LOW
		if _age < WARN:
			# Предупреждение: листы шуршат у стены на нужной высоте.
			var k := _age / WARN
			draw_rect(Rect2(-2, -band.y, 4, band.y - band.x), Color(0.9, 0.85, 0.7, 0.2 + 0.5 * k))
			return
		var n := int((band.y - band.x) / 9.0)
		for i in n:
			var y := -band.x - 5.0 - i * 9.0
			var o := sin(_age * 14.0 + i * 1.3) * 4.0
			draw_rect(Rect2(Vector2(o - 6, y - 3), Vector2(12, 7)), Color("#e4d8b8"))
			draw_line(Vector2(o - 4, y), Vector2(o + 4, y), Color(0.3, 0.25, 0.2), 1.0)
		# Хвост из обрывков.
		for i in 5:
			var y := -band.x - randf() * (band.y - band.x)
			draw_rect(Rect2(Vector2(-dir * (10 + i * 7), y), Vector2(3, 2)), Color(0.9, 0.85, 0.7, 0.5 - i * 0.09))
