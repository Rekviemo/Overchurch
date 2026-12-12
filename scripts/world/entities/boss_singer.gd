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
## «Допой» (singer_let_finish): событие singer_vigil_start — испытание
## «Последняя строка». Певчий не дерётся и неуязвим, он просто допевает
## (vigil_seconds, полоса внизу — сколько осталось), а песня сама заполняет
## хоры теми же атаками, по нарастающей. Путник должен выстоять. Потом
## dialogue_song_done ломает печать. Смерть во время песни: при возвращении
## песня начинается сначала (флаг singer_let_finish остаётся).
## Старое событие singer_last_song (мирно допеть без испытания) оставлено
## для совместимости со старыми сохранёнными диалогами.
## Событие time_break (в обоих путях): вспышка, первая пыль, певчий уходит.
##
## Атаки (стоит на кафедре, не ходит). Три фазы по третям здоровья,
## между ними — пауза с репликой (неуязвим).
##  I.   Ноты: волна нот через арену. Долгая нота: полоса звука у пола или на
##       высоте уступов, сначала тонкая линия-предупреждение, потом звук.
##  II.  «Ещё куплет»: + Канон — ноты разлетаются, замирают в воздухе (их
##       видно) и возвращаются к нему тем же путём. Полосы идут парой.
##  III. «Дайте допеть»: + Хорал — столбы цветного света из витража падают
##       один за другим, догоняя путника; всё чуть быстрее.
##  Кольцо голоса (все фазы): из его рта расходится кольцо звука с одним
##  разрывом. Разрыв заранее виден — два луча света; встаньте в него.
##  В III фазе колец два подряд, разрывы в разных местах. Призрачный хор на
##  уступах отвечает ему: в III фазе после кольца двое хористов бросают ноту.
##  Ноты поют мелодию (высота звука по гамме), полосы звучат хором.
##  После каждой атаки он переводит дыхание — окно для удара.
##
## Дыхание (этап 2): пока он поёт, голос его защищает — удары отскакивают
## (как от брони, воск не копится). Уязвим он только на вдохе: к груди
## тянутся бледные струйки, и тогда его можно бить. Над хорами висят закладки
## для Нити: по ним быстро добраться до кафедры, пока вдох не кончился.

enum A { IDLE, NOTES, BAND, SONG, CANON, CHORALE, TRANSITION, RING }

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
## Мелодия нот: минорная гамма (множители высоты звука singer_note).
const SCALE: Array[float] = [0.75, 0.84, 0.89, 1.0, 1.12, 1.19, 1.335, 1.5]
## Цвета витража для столбов хорала.
const GLASS: Array[Color] = [Color("#e8c46a"), Color("#c0504d"), Color("#6f9fd8"), Color("#d8a0c8")]

var _vigil := false
var _vigil_t := 0.0
var _vigil_total := 40.0
var _vigil_hint := false
var _choir: Array[Vector2] = []     # призрачные хористы (локально, у ног)
var _choir_a := 0.0                 # их видимость
var _melody := 0
var _tint: CanvasModulate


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
	_vigil_total = float(data.get("vigil_seconds", 40.0))
	for c in data.get("choir", []):
		_choir.append(Vector2(float(c[0]) * T + T * 0.5, float(c[1]) * T) - position)
	_tint = CanvasModulate.new()
	_tint.color = Color.WHITE
	add_child(_tint)


func _start_fight() -> void:
	# Путник уже обещал дослушать (и, может быть, погиб во время песни):
	# снова начинается песня, а не бой.
	if Game.has_flag(&"singer_let_finish") and not Game.has_flag(&"singer_interrupted"):
		_start_vigil()
		return
	super._start_fight()
	act = A.IDLE
	_t = 1.0
	_set_light(1)


func _set_light(to: int) -> void:
	if _tint == null:
		return
	var c: Color = [Color.WHITE, Color.WHITE, Color(1.0, 0.95, 0.86), Color(0.86, 0.88, 1.0)][clampi(to, 0, 3)]
	if _vigil:
		c = Color(1.0, 0.93, 0.8)
	create_tween().tween_property(_tint, "color", c, 1.4)


# ---------------------------------------------------------------- «Последняя строка»

func _start_vigil() -> void:
	if stage != Stage.WAIT and stage != Stage.INTRO:
		return
	_vigil = true
	_vigil_t = 0.0
	super._start_fight()
	set_contact(false)
	invulnerable = true
	phase = 1
	act = A.IDLE
	_t = 1.6
	_pattern = 0
	_song = true
	_set_light(1)
	Audio.play_sfx_id("singer_last_song")
	bark("singer_vigil_bark1", 2.6)


func _vigil_step(delta: float) -> void:
	_vigil_t += delta
	_bar_ctrl.queue_redraw()
	var want := 1 + mini(int(3.0 * _vigil_t / _vigil_total), 2)
	if want != phase:
		phase = want
		phase2 = phase >= 2
		_pattern = 0
		bark("singer_vigil_bark%d" % phase, 2.4)
		Audio.play_sfx_id("singer_choir", -4.0)
		shake(0.25)
	if _vigil_t >= _vigil_total:
		_end_vigil()


func _end_vigil() -> void:
	_vigil = false
	stage = Stage.INTRO
	act = A.IDLE
	_bar.visible = false
	Game.set_flag(StringName(_flag + "_fight"), false)
	for c in get_parent().get_children():
		if c.has_meta("boss_projectile"):
			c.queue_free()
	Audio.play_sfx_id("singer_chord", -2.0)
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.95, 0.8), 0.5)
	play("sit_quiet")
	_song = false
	await get_tree().create_timer(1.2).timeout
	Dialogue.start(String(data.get("dialogue_song_done", "part3_03b_singer_song_done")))


func _draw_bar() -> void:
	if not _vigil:
		super._draw_bar()
		return
	var font := Fonts.title()
	var title := Dialogue.ui("singer_vigil_title")
	_bar_ctrl.draw_string_outline(font, Vector2(0, -1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.05, 0.04, 0.03, 0.85))
	_bar_ctrl.draw_string(font, Vector2(0, -1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d8c8a0"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color(0.05, 0.05, 0.07, 0.85))
	var k := clampf(1.0 - _vigil_t / _vigil_total, 0.0, 1.0)
	_bar_ctrl.draw_rect(Rect2(1, 5, 398 * k, 4), Color("#d8c48a"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color("#b89b5e"), false, 1.0)


func _on_scene_event(id: String) -> void:
	match id:
		"singer_last_song":
			_sing_last_song()
		"singer_vigil_start":
			_start_vigil()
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
	_choir_a = minf(_choir_a + delta * 0.5, 1.0 if (phase >= 2 or _vigil) else 0.45)
	if _vigil:
		_vigil_step(delta)
		if not _vigil:
			return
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
	var seq: Array = ["notes", "ring", "band_low", "notes", "band_high", "ring"]
	if phase == 2:
		seq = ["canon", "ring", "band_pair", "notes", "ring", "band_high"]
	elif phase >= 3:
		seq = ["chorale", "ring_pair", "canon", "band_pair", "chorale", "ring", "notes", "band_low"]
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
		"ring":
			_ring(0.0)
		"ring_pair":
			_ring(0.0)
			_ring(1.25)


## Поёт — голос защищает (удары отскакивают).
func in_voice() -> bool:
	return stage == Stage.FIGHT and (_vigil or (act != A.IDLE and act != A.TRANSITION))


func is_armored() -> bool:
	return invulnerable or in_voice()


func take_hit(amount: int, from_pos: Vector2) -> void:
	if _vigil:
		# Обещал дослушать: удары его не трогают.
		flash = 0.05
		if not _vigil_hint:
			_vigil_hint = true
			var vw := world()
			if vw and vw.has_method("toast"):
				vw.toast(Dialogue.ui("hint_singer_vigil"), 3.0)
		return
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
		if c is Note or c is Band or c is Column or c is Ring:
			c.queue_free()
	_set_light(n)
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
		c.tint = GLASS[i % GLASS.size()]
		c.pitch = SCALE[(4 + i * 2) % SCALE.size()] * 1.5
		spawn(c)
	Audio.play_sfx_id("singer_choir", -6.0, 1.2)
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
		note.pitch = SCALE[(_melody + [0, 2, 4, 3, 5, 4, 7][i % 7]) % SCALE.size()]
		spawn(note)
	_melody += 1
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
	b.pitch = 1.0 if high else 0.8
	spawn(b)
	if delay <= 0.0:
		play("sing")
	act = A.BAND
	_t = 2.4 + delay


## Кольцо голоса: разрыв нацелен в точку в 3–8 клетках-шагах от путника,
## на полу или (если он на уступе) на высоте уступа.
func _ring(delay: float) -> void:
	var r := Ring.new()
	var mouth := global_position + Vector2(0, -SIZE.y * 0.8)
	r.position = mouth - get_parent().global_position
	var floor_y := global_position.y + float(data.get("floor_dy", 5)) * T
	var pl := player()
	var px := pl.global_position.x if pl else (arena_x0 + arena_x1) * 0.5
	var py := pl.global_position.y if pl else floor_y
	var side := 1.0 if randf() < 0.5 else -1.0
	var off := randf_range(3.0, 7.0) * U
	if px + side * off < arena_x0 + 24.0 or px + side * off > arena_x1 - 24.0:
		side = -side
	var gx := clampf(px + side * off, arena_x0 + 24.0, arena_x1 - 24.0)
	var target := Vector2(gx, minf(py, floor_y) - 28.0)
	var dist := maxf(target.distance_to(mouth), 60.0)
	r.gap = (target - mouth).angle()
	r.gap_half = clampf(62.0 / dist, 0.16, 0.6)
	r.delay = delay
	r.warn = 1.0 * (_k() if phase < 3 else 0.9)
	r.speed = (4.6 + 0.4 * phase) * U
	r.max_r = maxf(arena_x1 - arena_x0, 400.0)
	r.boss = self
	spawn(r)
	if delay <= 0.0:
		play("sing")
	act = A.RING
	_t = r.warn + delay + 1.6


## Хористы отвечают певчему: в III фазе после кольца двое бросают ноту.
func choir_answer() -> void:
	if phase < 3 or _choir.is_empty():
		return
	var pl := player()
	if pl == null:
		return
	var idx := range(_choir.size())
	idx.shuffle()
	for j in mini(2, idx.size()):
		var from: Vector2 = global_position + _choir[idx[j]] + Vector2(0, -30)
		var note := Note.new()
		note.position = from - get_parent().global_position
		note.velocity = (pl.global_position + Vector2(0, -24) - from).normalized() * 3.4 * U
		note.amp = 0.0
		note.straight = true
		note.delay = 0.2 + 0.3 * j
		note.pitch = SCALE[(j * 3 + 1) % SCALE.size()] * 0.75
		spawn(note)


func _draw_choir() -> void:
	if _choir.is_empty() or _choir_a <= 0.01:
		return
	var a := _choir_a * fade * 0.5
	var singing := stage == Stage.FIGHT and (act != A.IDLE or _vigil)
	for i in _choir.size():
		var base: Vector2 = _choir[i] + Vector2(sin(_glow * 0.8 + i * 1.7) * 2.0, 0)
		var sway := sin(_glow * 1.3 + i) * 2.0
		var body := PackedVector2Array([base + Vector2(-9, 0), base + Vector2(9, 0),
			base + Vector2(5 + sway, -34), base + Vector2(-5 + sway, -34)])
		draw_colored_polygon(body, Color(0.75, 0.82, 0.95, a * 0.55))
		var head := base + Vector2(sway, -40)
		draw_circle(head, 6.5, Color(0.78, 0.85, 0.98, a * 0.6))
		# Капюшон и тёмный рот: когда певчий поёт, рты светятся.
		var m := 0.25 + (0.75 * (0.5 + 0.5 * sin(_glow * 6.0 + i)) if singing else 0.0)
		draw_circle(head + Vector2(0, 2), 2.0, Color(1.0, 0.92, 0.7, a * m * 1.6))
		if singing:
			draw_circle(head + Vector2(0, 2), 6.0, Color(1.0, 0.9, 0.6, a * m * 0.25))


func _boss_draw() -> void:
	_draw_choir()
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
	var pitch := 0.0          # >0: при появлении звучит singer_note на этой высоте
	var straight := false     # летит по прямой (ноты хористов)
	var _age := 0.0
	var _base_y := 0.0
	var _trail: Array[Vector2] = []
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
				if pitch > 0.0:
					Audio.play_sfx_id("singer_note", -9.0, pitch)
			return
		_age += delta
		_trail.push_front(global_position)
		if _trail.size() > 7:
			_trail.pop_back()
		if canon:
			_canon_step(delta)
			return
		if straight:
			position += velocity * delta
			if position.x < min_x or position.x > max_x or _age > 5.0:
				queue_free()
			queue_redraw()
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
		# Светящийся след: видно, откуда и куда она летит.
		for i in _trail.size():
			var k := 1.0 - float(i) / _trail.size()
			draw_circle(_trail[i] - global_position, 4.0 * k, Color(1, 0.88, 0.55, 0.28 * k))
		var c := Color("#f2e2b0") if not straight else Color("#c9d8f5")
		draw_circle(Vector2.ZERO, 11.0 + sin(_age * 12.0) * 1.5, Color(c.r, c.g, c.b, 0.16))
		draw_circle(Vector2.ZERO, 6, c)
		draw_circle(Vector2(-1.5, -1.5), 2, Color(1, 1, 1, 0.8))
		draw_line(Vector2(5, 0), Vector2(5, -14), c, 2.0)
		draw_line(Vector2(5, -14), Vector2(11, -10), c, 2.0)


## Долгая нота: горизонтальная полоса звука по всей арене.
class Band extends Area2D:
	const WARN := 0.9
	const HOLD := 1.1
	var x0 := 0.0
	var x1 := 640.0
	var y_top := 0.0
	var y_bot := 48.0
	var delay := 0.0
	var pitch := 1.0
	var _age := 0.0
	var _sounded := false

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
		if _age >= WARN and not _sounded:
			_sounded = true
			Audio.play_sfx_id("singer_choir", -5.0, pitch)
		if _age >= WARN and _age < WARN + HOLD:
			collision_layer = WorldConst.LAYER_ENEMIES
		elif _age >= WARN + HOLD:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		if delay > 0.0:
			return
		var h := y_bot - y_top
		if _age < WARN:
			# Нотный стан: пять линий проступают на высоте будущей ноты,
			# по ним бегут тени нот.
			var k := _age / WARN
			for i in 5:
				var yy := y_top + h * (0.1 + 0.2 * i)
				draw_line(Vector2(x0, yy), Vector2(x1, yy), Color(1, 0.9, 0.6, (0.12 + 0.4 * k) * (0.6 if i % 2 else 1.0)), 1.0)
			for j in 6:
				var xx := x0 + fmod(_age * 220.0 + j * (x1 - x0) / 6.0, x1 - x0)
				var yy := y_top + h * (0.1 + 0.2 * ((j * 3) % 5))
				draw_circle(Vector2(xx, yy), 2.5, Color(1, 0.9, 0.6, 0.5 * k))
		else:
			var k := (_age - WARN) / HOLD
			var a := 1.0 - k * 0.6
			draw_rect(Rect2(x0, y_top, x1 - x0, h), Color(1, 0.88, 0.55, 0.22 * a))
			# Звук дрожит волнами по всей длине.
			for w in 3:
				var pts := PackedVector2Array()
				var steps := 48
				for i in steps + 1:
					var xx := x0 + (x1 - x0) * float(i) / steps
					var yy := y_top + h * 0.5 + sin(xx * 0.06 + _age * (14.0 + w * 5.0) + w) * h * (0.38 - 0.1 * w)
					pts.append(Vector2(xx, yy))
				draw_polyline(pts, Color(1, 0.95 - 0.1 * w, 0.75, (0.75 - 0.2 * w) * a), 2.0 - 0.5 * w)
			draw_line(Vector2(x0, y_top), Vector2(x1, y_top), Color(1, 0.95, 0.8, 0.5 * a), 1.0)
			draw_line(Vector2(x0, y_bot), Vector2(x1, y_bot), Color(1, 0.95, 0.8, 0.5 * a), 1.0)


## Хорал: столб звука сверху до пола. Сначала дрожащая линия, потом удар.
class Column extends Area2D:
	const WARN := 0.7
	const HOLD := 0.35
	var h := 200.0
	var delay := 0.0
	var follow := false
	var tint := Color(1, 0.9, 0.6)
	var pitch := 1.5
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
				Audio.play_sfx_id("singer_note", -8.0, pitch)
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
		var t := tint
		if _age < WARN:
			# Луч из витража сужается к полу, на полу — цветное пятно.
			var k := _age / WARN
			var wob := sin(_age * 40.0) * (1.0 - k)
			draw_colored_polygon(PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(3 + wob, h), Vector2(-3 + wob, h)]),
				Color(t.r, t.g, t.b, 0.08 + 0.12 * k))
			draw_line(Vector2(wob, 0), Vector2(-wob, h), Color(t.r, t.g, t.b, 0.25 + 0.5 * k), 1.0 + k)
			draw_rect(Rect2(-13, h - 3, 26, 3), Color(t.r, t.g, t.b, 0.35 * k))
		else:
			var k := (_age - WARN) / HOLD
			var a := 1.0 - k * 0.6
			draw_rect(Rect2(-14, 0, 28, h), Color(t.r, t.g, t.b, 0.22 * a))
			draw_rect(Rect2(-11, 0, 22, h), Color(t.r, t.g, t.b, 0.55 * a))
			draw_rect(Rect2(-4, 0, 8, h), Color(1, 1, 0.95, 0.75 * (1.0 - k)))
			for i in 4:
				var y := fmod(_age * 500.0 + i * h / 4.0, h)
				draw_circle(Vector2(sin(i * 2.1) * 7.0, y), 2.0, Color(1, 1, 1, 0.6 * a))


## Кольцо голоса: расходится из его рта, в одном месте разрыв.
## Сначала видны два луча света по краям разрыва, потом идёт кольцо.
## Урон — проверкой расстояния до тела путника (не через Area2D).
class Ring extends Node2D:
	var gap := 0.0
	var gap_half := 0.3
	var delay := 0.0
	var warn := 1.0
	var speed := 150.0
	var max_r := 480.0
	var boss: Node2D
	var _age := 0.0
	var _r := 0.0
	var _fired := false
	const WIDTH := 12.0

	func _ready() -> void:
		set_meta("boss_projectile", true)
		z_index = 2

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if delay > 0.0:
			delay -= delta
			if delay <= 0.0:
				Audio.play_sfx_id("singer_choir", -6.0, 0.9)
			return
		_age += delta
		if _age < warn:
			queue_redraw()
			return
		if not _fired:
			_fired = true
			Audio.play_sfx_id("singer_chord", -3.0)
			var w := get_tree().get_first_node_in_group("world")
			if w and w.has_method("shake"):
				w.shake(0.2)
		_r += speed * delta
		_hurt()
		if _r > max_r:
			if is_instance_valid(boss) and boss.has_method("choir_answer"):
				boss.choir_answer()
			queue_free()
		queue_redraw()

	func _in_gap(ang: float) -> bool:
		return absf(wrapf(ang - gap, -PI, PI)) < gap_half

	func _hurt() -> void:
		var p := get_tree().get_first_node_in_group("player") as Player
		if p == null:
			return
		var feet := p.global_position - global_position
		var pts := [feet + Vector2(0, -4), feet + Vector2(0, -p.body_size.y * 0.5), feet + Vector2(0, -p.body_size.y + 4),
			feet + Vector2(-p.body_size.x * 0.5, -p.body_size.y * 0.5), feet + Vector2(p.body_size.x * 0.5, -p.body_size.y * 0.5)]
		for q: Vector2 in pts:
			if absf(q.length() - _r) < WIDTH * 0.5 and not _in_gap(q.angle()):
				p.take_damage(1, global_position)
				return

	func _draw() -> void:
		if delay > 0.0:
			return
		var reach := max_r
		if _age < warn:
			var k := _age / warn
			# Разрыв: два луча и светлый клин между ними.
			var a0 := gap - gap_half
			var a1 := gap + gap_half
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a0) * reach, Vector2.from_angle(a1) * reach]),
				Color(1, 0.95, 0.75, 0.05 + 0.08 * k))
			draw_line(Vector2.ZERO, Vector2.from_angle(a0) * reach, Color(1, 0.9, 0.6, 0.2 + 0.5 * k), 1.0)
			draw_line(Vector2.ZERO, Vector2.from_angle(a1) * reach, Color(1, 0.9, 0.6, 0.2 + 0.5 * k), 1.0)
			# Кольцо набирает силу у его рта.
			draw_arc(Vector2.ZERO, 6.0 + 10.0 * k + sin(_age * 30.0) * 2.0, a1, a0 + TAU, 32, Color(1, 0.92, 0.7, 0.4 + 0.5 * k), 2.0)
			return
		var fade := clampf(1.0 - (_r - (reach - 80.0)) / 80.0, 0.0, 1.0)
		var from := gap + gap_half
		var to := gap - gap_half + TAU
		var pts := 96
		draw_arc(Vector2.ZERO, _r, from, to, pts, Color(1, 0.9, 0.6, 0.18 * fade), WIDTH + 8.0)
		draw_arc(Vector2.ZERO, _r, from, to, pts, Color(1, 0.92, 0.7, 0.75 * fade), WIDTH * 0.6)
		draw_arc(Vector2.ZERO, _r - 2.0, from, to, pts, Color(1, 1, 0.95, 0.9 * fade), 1.5)
		# Края разрыва подсвечены.
		for e in [from, to]:
			draw_circle(Vector2.from_angle(e) * _r, 4.0, Color(1, 1, 0.9, 0.8 * fade))
