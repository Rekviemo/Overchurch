extends BossBase
## Босс части III: Последний певчий (docs/story/PART3_TIME.md, part3_03_singer).
## Его песня держит неизменность Храма. Он устал и не держится за роль:
## путник может дать ему допеть (без боя) или прервать (бой).
##
## {"type":"boss_singer","x":..,"y":..,"flag":"singer","hp":20,"arena":[x0,x1],
##  "start_x":..,"start_event":"boss_singer_start","speaker":"singer",
##  "dialogue_before":"part3_03_singer","dialogue_after":"part3_04_singer_after_fight",
##  "floor_dy": на сколько клеток пол арены ниже ног певчего (он на кафедре),
##  "song_seconds":8}
## Полосы рассчитаны на уступы в 6 клетках над полом арены.
##
## Без боя: событие singer_last_song → певчий допевает (song_seconds), затем
## Dialogue.notify("singer_song_done"); диалог сам ломает печать.
## Событие time_break (в обоих путях): вспышка, первая пыль, певчий уходит.
##
## Атаки (стоит на кафедре, не ходит). Три фазы по третям здоровья,
## между ними — пауза с репликой (неуязвим).
##  I.   Ноты: волна нот через арену. Долгая нота: полоса звука у пола или на
##       высоте уступов, сначала тонкая линия-предупреждение, потом звук.
##  II.  «Ещё куплет»: + Канон — ноты разлетаются, замирают в воздухе (их
##       видно) и возвращаются к нему тем же путём. Полосы идут парой.
##  III. «Дайте допеть»: + Хорал — столбы звука падают сверху один за другим,
##       догоняя путника; всё чуть быстрее.
##  После каждой атаки он переводит дыхание — окно для удара.
##
## Дыхание (этап 2): пока он поёт, голос его защищает — удары отскакивают
## (как от брони, воск не копится). Уязвим он только на вдохе: к груди
## тянутся бледные струйки, и тогда его можно бить. Над хорами висят закладки
## для Нити: по ним быстро добраться до кафедры, пока вдох не кончился.

enum A { IDLE, NOTES, BAND, SONG, CANON, CHORALE, TRANSITION }

const SIZE := Vector2(30, 60)

var act: A = A.IDLE
var _t := 0.0
var _pattern := 0
var _glow := 0.0
var _song := false
var _dust: Array[Vector2] = []
var _time_broken := false
var _breath_hint := false
const BREATH := 1.35   # окно вдоха (до множителя _k)


func _hurtbox_size() -> Vector2:
	return SIZE


func _phase_count() -> int:
	return 3


func _k() -> float:
	return [1.0, 1.0, 0.85, 0.72][phase]


func _boss_setup() -> void:
	_time_broken = Game.is_seal_broken(&"time")
	if _time_broken:
		stage = Stage.GONE


func _start_fight() -> void:
	super._start_fight()
	act = A.IDLE
	_t = 1.0


func _on_scene_event(id: String) -> void:
	match id:
		"singer_last_song":
			_sing_last_song()
		"time_break":
			_time_broken = true
			Game.set_flag(StringName(_flag + "_defeated"))
			Game.set_flag(StringName(_flag + "_fight"), false)
			shake(0.5)
			Audio.play_sfx_id("time_break")
			var w := world()
			if w:
				w.flash_screen(Color(1, 0.95, 0.8), 0.8)
			var tw := create_tween()
			tw.tween_property(self, "fade", 0.0, 2.0)
			tw.tween_callback(func() -> void: stage = Stage.GONE)


func _sing_last_song() -> void:
	_song = true
	Audio.play_sfx_id("singer_last_song")
	play("idle")   # idle — это и есть его песня
	await get_tree().create_timer(float(data.get("song_seconds", 8.0))).timeout
	_song = false
	play("sit_quiet")
	Dialogue.notify("singer_song_done")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_glow += delta
	# Песня видна и в диалоге: ноты мирно поднимаются вверх.
	if _song or _time_broken:
		queue_redraw()


func _fight(delta: float) -> void:
	_t -= delta
	if act == A.TRANSITION:
		if _t <= 0.0:
			invulnerable = false
			set_contact(true)
			act = A.IDLE
			_t = 0.6
	elif act == A.IDLE and _t <= 0.0:
		_next()
	elif act != A.IDLE and _t <= 0.0:
		# Переводит дыхание: окно для удара.
		act = A.IDLE
		_t = BREATH * _k()


func _next() -> void:
	var seq: Array = ["notes", "band_low", "notes", "band_high"]
	if phase == 2:
		seq = ["canon", "band_pair", "notes", "band_low", "canon", "band_high"]
	elif phase >= 3:
		seq = ["chorale", "canon", "band_pair", "chorale", "notes", "band_high", "chorale", "band_low"]
	var a: String = seq[_pattern % seq.size()]
	_pattern += 1
	match a:
		"notes":
			_notes()
		"band_low":
			_band(false, 0.0)
		"band_high":
			_band(true, 0.0)
		"band_pair":
			_band(false, 0.0)
			_band(true, 1.6)
		"canon":
			_canon()
		"chorale":
			_chorale()


## Поёт — голос защищает (удары отскакивают).
func in_voice() -> bool:
	return stage == Stage.FIGHT and act != A.IDLE and act != A.TRANSITION


func is_armored() -> bool:
	return invulnerable or in_voice()


func take_hit(amount: int, from_pos: Vector2) -> void:
	if in_voice() and not invulnerable:
		flash = 0.05
		if not _breath_hint and not Game.has_flag(&"hint_singer_breath"):
			_breath_hint = true
			Game.set_flag(&"hint_singer_breath")
			var w := world()
			if w and w.has_method("toast"):
				w.toast(Dialogue.ui("hint_singer_breath"), 3.5)
		return
	super.take_hit(amount, from_pos)


func _on_phase(n: int) -> void:
	for c in get_parent().get_children():
		if c is Note or c is Band or c is Column:
			c.queue_free()
	invulnerable = true
	set_contact(false)
	_pattern = 0
	bark("singer_bark_phase%d" % n, 2.6)
	flash = 0.3
	shake(0.5)
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.95, 0.8), 0.35)
	Audio.play_sfx_id("singer_note")
	play("hurt")
	act = A.TRANSITION
	_t = 1.4


## Канон: ноты расходятся веером, замирают (видно, где они встанут),
## затем возвращаются к певчему по прямой.
func _canon() -> void:
	var n := 8 if phase == 2 else 10
	var from := global_position + Vector2(0, -SIZE.y * 0.6)
	for i in n:
		var note := Note.new()
		note.position = from
		var ang := PI * (0.08 + 0.84 * float(i) / float(n - 1))   # нижняя полусфера
		note.velocity = Vector2.from_angle(ang) * 4.0 * U
		note.amp = 0.0
		note.canon = true
		note.stop_after = 0.55 + 0.25 * float(i % 3)
		note.home = from
		note.delay = 0.04 * i
		note.min_x = arena_x0
		note.max_x = arena_x1
		spawn(note)
	Audio.play_sfx_id("singer_note")
	play("sing")
	act = A.CANON
	_t = 3.2


## Хорал: столбы звука падают сверху, каждый следующий ближе к путнику.
func _chorale() -> void:
	var pl := player()
	var floor_y := global_position.y + float(data.get("floor_dy", 5)) * T
	var top := floor_y - 15.0 * T
	var x := pl.global_position.x if pl else (arena_x0 + arena_x1) * 0.5
	var n := 4
	for i in n:
		var c := Column.new()
		c.position = Vector2(clampf(x, arena_x0 + 12.0, arena_x1 - 12.0), top)
		c.h = floor_y - top
		c.delay = i * 0.55 * _k()
		c.follow = true
		spawn(c)
	Audio.play_sfx_id("singer_note")
	play("sing")
	act = A.CHORALE
	_t = 0.6 + n * 0.55 * _k() + 0.6


func _notes() -> void:
	var n := 7 if phase2 else 5
	var from := global_position + Vector2(0, -SIZE.y * 0.6)
	for i in n:
		var note := Note.new()
		note.position = from
		var dir := -1 if i % 2 == 0 else 1
		note.velocity = Vector2(dir * (3.0 + 0.35 * i) * U, 0)
		note.amp = 22.0 + 6.0 * (i % 3)
		note.phase = i * 0.7
		note.delay = i * 0.18
		note.min_x = arena_x0
		note.max_x = arena_x1
		spawn(note)
	Audio.play_sfx_id("singer_note")
	play("sing")
	act = A.NOTES
	_t = 1.2 * _k()


func _band(high: bool, delay: float) -> void:
	var b := Band.new()
	b.x0 = arena_x0
	b.x1 = arena_x1
	var floor_y := global_position.y + float(data.get("floor_dy", 5)) * T
	if high:
		# Выше головы стоящего на полу, на уровне тела стоящего на уступах
		# (уступы на 6 клеток выше пола).
		b.y_top = floor_y - 140.0
		b.y_bot = floor_y - 100.0
	else:
		b.y_top = floor_y - 3.0 * T
		b.y_bot = floor_y
	b.delay = delay
	spawn(b)
	if delay <= 0.0:
		play("sing")
	act = A.BAND
	_t = 2.4 + delay


func _boss_draw() -> void:
	var a := fade
	if stage == Stage.GONE:
		pass
	elif sprite:
		sprite.modulate.a = a
	else:
		var robe := Color(0.82, 0.8, 0.76, a) if flash <= 0.0 else Color(1, 1, 1, a)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-14, 0), Vector2(14, 0), Vector2(8, -SIZE.y * 0.8), Vector2(-8, -SIZE.y * 0.8)]), robe)
		draw_circle(Vector2(0, -SIZE.y * 0.88), 8, Color(0.75, 0.7, 0.64, a))
		# Открытый рот — тёмная черта: он поёт.
		draw_line(Vector2(-3, -SIZE.y * 0.85), Vector2(3, -SIZE.y * 0.85), Color(0.15, 0.1, 0.1, a), 2.0)
	# Вдох: бледные струйки тянутся к груди — сейчас его можно бить.
	if stage == Stage.FIGHT and act == A.IDLE and not invulnerable:
		var chest := Vector2(0, -SIZE.y * 0.6)
		for i in 5:
			var k := fmod(_glow * 0.9 + i / 5.0, 1.0)
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := chest + Vector2(side * (46.0 - 40.0 * k), -10.0 + sin(_glow * 2.0 + i) * 8.0 * (1.0 - k))
			draw_circle(p, 2.0, Color(0.88, 0.93, 1.0, 0.35 + 0.55 * k))
			draw_line(p, p + (chest - p).normalized() * 6.0, Color(0.88, 0.93, 1.0, 0.3 * k), 1.0)
		draw_circle(chest, 6.0 + 2.0 * sin(_glow * 5.0), Color(0.9, 0.95, 1.0, 0.22))
	# Мирная песня: ноты поднимаются вверх.
	if _song:
		for i in 6:
			var k := fmod(_glow * 0.5 + i / 6.0, 1.0)
			var p := Vector2(sin(_glow + i) * 30.0, -SIZE.y - k * 120.0)
			draw_circle(p, 3, Color(1, 0.92, 0.7, 1.0 - k))
	# После печати: первая пыль медленно падает в свете.
	if _time_broken:
		if _dust.is_empty():
			for i in 40:
				_dust.append(Vector2(randf_range(arena_x0, arena_x1) - global_position.x, randf_range(-300, 0)))
		for i in _dust.size():
			var d := _dust[i]
			d.y += 0.25
			d.x += sin(_glow + i) * 0.1
			if d.y > 0:
				d.y = -300
			_dust[i] = d
			draw_rect(Rect2(d, Vector2(1, 1)), Color(0.9, 0.85, 0.7, 0.5))


func _draw() -> void:
	# Пыль после печати рисуется и когда певчего уже нет.
	if stage == Stage.GONE and _time_broken:
		_boss_draw()
		return
	super._draw()


# ---------------------------------------------------------------- снаряды

## Нота: летит волной (синусом) через арену.
class Note extends Area2D:
	var velocity := Vector2.ZERO
	var amp := 24.0
	var phase := 0.0
	var delay := 0.0
	var min_x := -INF
	var max_x := INF
	var canon := false
	var stop_after := 0.6
	var home := Vector2.ZERO
	var _age := 0.0
	var _base_y := 0.0
	const HOLD := 0.8

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var shape := CircleShape2D.new()
		shape.radius = 6
		var col := CollisionShape2D.new()
		col.shape = shape
		add_child(col)
		_base_y = position.y
		visible = false

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if not visible:
			delay -= delta
			if delay <= 0.0:
				visible = true
				collision_layer = WorldConst.LAYER_ENEMIES
			return
		_age += delta
		if canon:
			_canon_step(delta)
			return
		position.x += velocity.x * delta
		position.y = _base_y + sin(_age * 4.0 + phase) * amp
		if position.x < min_x or position.x > max_x or _age > 6.0:
			queue_free()
		queue_redraw()

	func _canon_step(delta: float) -> void:
		if _age < stop_after:
			position += velocity * delta
			position.x = clampf(position.x, min_x + 6.0, max_x - 6.0)
		elif _age < stop_after + HOLD:
			pass   # висит: видно, куда она полетит обратно
		else:
			var to := home - position
			if to.length() < 10.0 or _age > stop_after + HOLD + 3.0:
				queue_free()
				return
			position += to.normalized() * 6.0 * WorldConst.MOVE_UNIT * delta
		queue_redraw()

	func _draw() -> void:
		if canon and _age >= stop_after and _age < stop_after + HOLD:
			# Замерла: дрожит и светится, тонкая линия к певчему — её путь назад.
			var k := (_age - stop_after) / HOLD
			draw_line(Vector2.ZERO, home - position, Color(1, 0.9, 0.6, 0.12 + 0.25 * k), 1.0)
			draw_circle(Vector2(randf_range(-1, 1), 0), 7.0 + 2.0 * k, Color(1, 0.92, 0.7, 0.25))
		draw_circle(Vector2.ZERO, 5, Color("#f2e2b0"))
		draw_line(Vector2(4, 0), Vector2(4, -12), Color("#f2e2b0"), 2.0)
		draw_line(Vector2(4, -12), Vector2(9, -9), Color("#f2e2b0"), 2.0)


## Долгая нота: горизонтальная полоса звука по всей арене.
class Band extends Area2D:
	const WARN := 0.9
	const HOLD := 1.1
	var x0 := 0.0
	var x1 := 640.0
	var y_top := 0.0
	var y_bot := 48.0
	var delay := 0.0
	var _age := 0.0

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var shape := RectangleShape2D.new()
		shape.size = Vector2(x1 - x0, y_bot - y_top)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2((x0 + x1) * 0.5, (y_top + y_bot) * 0.5)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if delay > 0.0:
			delay -= delta
			return
		_age += delta
		if _age >= WARN and _age < WARN + HOLD:
			collision_layer = WorldConst.LAYER_ENEMIES
		elif _age >= WARN + HOLD:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if delay > 0.0:
			return
		var mid := (y_top + y_bot) * 0.5
		if _age < WARN:
			var k := _age / WARN
			draw_line(Vector2(x0, mid), Vector2(x1, mid), Color(1, 0.9, 0.6, 0.25 + 0.5 * k), 1.0)
		else:
			var k := (_age - WARN) / HOLD
			var c := Color(1, 0.9, 0.6, 0.55 * (1.0 - k * 0.5))
			draw_rect(Rect2(x0, y_top, x1 - x0, y_bot - y_top), c)
			for i in 6:
				var yy := y_top + (y_bot - y_top) * (0.5 + 0.4 * sin(_age * 30.0 + i))
				draw_line(Vector2(x0, yy), Vector2(x1, yy), Color(1, 1, 0.9, 0.35), 1.0)


## Хорал: столб звука сверху до пола. Сначала дрожащая линия, потом удар.
class Column extends Area2D:
	const WARN := 0.7
	const HOLD := 0.35
	var h := 200.0
	var delay := 0.0
	var follow := false
	var _age := 0.0
	var _armed := false

	func _ready() -> void:
		set_meta("boss_projectile", true)
		set_meta("damage", 1)
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		visible = false

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if not visible:
			delay -= delta
			if delay <= 0.0:
				visible = true
				# Встаёт туда, где путник сейчас.
				if follow:
					var pl := get_tree().get_first_node_in_group("player") as Node2D
					if pl:
						position.x = pl.global_position.x
				Audio.play_sfx_id("singer_note", -8.0)
			return
		_age += delta
		if _age >= WARN and not _armed:
			_armed = true
			var shape := RectangleShape2D.new()
			shape.size = Vector2(22, h)
			var col := CollisionShape2D.new()
			col.shape = shape
			col.position = Vector2(0, h * 0.5)
			add_child(col)
			collision_layer = WorldConst.LAYER_ENEMIES
		elif _age >= WARN + HOLD:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if _age < WARN:
			var k := _age / WARN
			var wob := sin(_age * 40.0) * (1.0 - k)
			draw_line(Vector2(wob, 0), Vector2(-wob, h), Color(1, 0.9, 0.6, 0.2 + 0.5 * k), 1.0 + k)
			draw_rect(Rect2(-12, h - 3, 24, 3), Color(1, 0.9, 0.6, 0.3 * k))
		else:
			var k := (_age - WARN) / HOLD
			draw_rect(Rect2(-11, 0, 22, h), Color(1, 0.9, 0.6, 0.6 * (1.0 - k * 0.6)))
			draw_rect(Rect2(-4, 0, 8, h), Color(1, 1, 0.92, 0.7 * (1.0 - k)))
