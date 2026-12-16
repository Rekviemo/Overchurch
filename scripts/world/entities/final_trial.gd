extends RoomEntity
## Финальное испытание концовки «Выход» (docs/story/PART4_EXIT.md: «пройти
## мимо Смотрителя; дверь разбита»). Это не бой со Смотрителем: Храм в
## последний раз сопротивляется, и путнику надо выстоять, пока трескается
## дверь. Испытание повторяет то, что он уже прошёл: обвалы Колокола,
## страницы и чернила Архива, долгие ноты Певчего.
##
## {"type":"final_trial","x":..,"y":.. (клетка у пола в центре площадки),
##  "arena":[x0,x1], "ceiling": клеток до потолка (16), "duration": 45,
##  "door_x": клетка двери (рисуется у края), "draw_door": false — не рисовать свою дверь (есть prop), только трещины, "start_event":"final_trial_start",
##  "dialogue_after":"part4_02_keeper_after_trial"}
## Флаги: final_trial_active на время испытания (им закрывают площадку:
## gate с "open_if": "!final_trial_active"), final_trial_done после.
## Событие door_break (в part4_02) — вспышка, тряска, дверь разбита.

const BW := preload("res://scripts/world/entities/bell_warden.gd")
const AR := preload("res://scripts/world/entities/boss_archivist.gd")
const SG := preload("res://scripts/world/entities/boss_singer.gd")

enum St { WAIT, RUN, DONE }

var st: St = St.WAIT
var _t := 0.0
var _duration := 45.0
var _next := 0.0
var _next2 := 0.0
var _x0 := 0.0
var _x1 := 0.0
var _ceiling := 0.0
var _door := Vector2.ZERO
var _door_broken := false
var _draw_door := true
var _bar: CanvasLayer
var _bar_ctrl: Control


func setup() -> void:
	var arena: Array = data.get("arena", [4, 60])
	_x0 = float(arena[0]) * T
	_x1 = float(int(arena[1]) + 1) * T
	_ceiling = position.y - float(data.get("ceiling", 16)) * T
	_duration = float(data.get("duration", 45.0))
	_door = Vector2(float(data.get("door_x", arena[1])) * T + T * 0.5, position.y)
	_door_broken = Game.has_flag(&"door_broken")
	_draw_door = bool(data.get("draw_door", true))
	Game.set_flag(&"final_trial_active", false)
	if Game.has_flag(&"final_trial_done"):
		st = St.DONE
	elif Game.has_flag(&"ending_exit_chosen"):
		# Путник уже выбрал «Выход» и погиб во время испытания: Смотрителя
		# здесь больше нет, и диалог, который начинает испытание, не повторится.
		# Испытание начинается заново само, как только путник войдёт.
		_restart_later.call_deferred()
	Dialogue.event_fired.connect(_on_event)
	_bar = CanvasLayer.new()
	_bar.layer = 6
	_bar.visible = false
	add_child(_bar)
	_bar_ctrl = Control.new()
	_bar_ctrl.position = Vector2(120, 330)
	_bar_ctrl.size = Vector2(400, 12)
	_bar_ctrl.draw.connect(_draw_bar)
	_bar.add_child(_bar_ctrl)
	z_index = -1


func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	match String(ev.get("id", "")):
		"final_trial_start":
			_start()
		"door_break":
			_door_broken = true
			Game.set_flag(&"door_broken")
			var w := world()
			if w:
				w.shake(0.9)
				w.flash_screen(Color.WHITE, 1.2)
			Audio.play_sfx_id("door_break")
			queue_redraw()


func _restart_later() -> void:
	if not is_inside_tree():
		await tree_entered
	await get_tree().create_timer(1.5).timeout
	while is_inside_tree() and Game.is_input_locked():
		await get_tree().create_timer(0.2).timeout
	if not is_inside_tree() or st != St.WAIT:
		return
	var w := world()
	if w and w.has_method("toast"):
		w.toast(Dialogue.ui("toast_trial_again"), 3.0)
	_start()


func _start() -> void:
	if st != St.WAIT:
		return
	st = St.RUN
	_t = 0.0
	_next = 1.5
	_next2 = 3.0
	Game.set_flag(&"final_trial_active", true)
	_bar.visible = true
	# Тема концовки «Выход» (data/music.json): играет без перерыва через эпилог в титры.
	# Повторный запуск после гибели идёт без события сцены — включаем сами.
	RoomMusic.boss_started("final_trial_start")


func _physics_process(delta: float) -> void:
	if st != St.RUN:
		return
	if Game.is_input_locked():
		return
	_t += delta
	_next -= delta
	_next2 -= delta
	var k := _t / _duration
	if k < 0.27:
		if _next <= 0.0:
			_rubble(3)
			_next = 1.4
	elif k < 0.53:
		if _next <= 0.0:
			_pages()
			_next = 1.8
		if _next2 <= 0.0:
			_ink(3)
			_next2 = 2.4
	elif k < 0.8:
		if _next <= 0.0:
			_band(randi() % 2 == 0)
			_next = 2.6
		if _next2 <= 0.0:
			_notes()
			_next2 = 2.1
	else:
		if _next <= 0.0:
			_rubble(2)
			_next = 2.0
		if _next2 <= 0.0:
			if randi() % 2 == 0:
				_ink(2)
			else:
				_pages()
			_next2 = 2.2
	_bar_ctrl.queue_redraw()
	queue_redraw()
	if _t >= _duration:
		_finish()


func _finish() -> void:
	st = St.DONE
	_bar.visible = false
	Game.set_flag(&"final_trial_active", false)
	Game.set_flag(&"final_trial_done")
	for n in get_parent().get_children():
		if n.has_meta("boss_projectile") or n is BW.Rubble or n is BW.Wave:
			n.queue_free()
	var w := world()
	if w:
		w.shake(0.5)
	await get_tree().create_timer(1.0).timeout
	Dialogue.start(String(data.get("dialogue_after", "part4_02_keeper_after_trial")))


# ---------------------------------------------------------------- опасности

func _player_x() -> float:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return p.global_position.x if p else (_x0 + _x1) * 0.5


func _rubble(n: int) -> void:
	for i in n:
		var r := BW.Rubble.new()
		var x := _player_x() if i == 0 else randf_range(_x0 + 24.0, _x1 - 24.0)
		r.position = Vector2(x, position.y)
		r.ceiling_y = _ceiling
		r.delay = 0.8 + i * 0.2
		get_parent().add_child(r)
	var w := world()
	if w:
		w.shake(0.2)


func _pages() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var from := _door + Vector2(-20, -60)
	var aim := (p.global_position + Vector2(0, -24) - from).angle()
	for i in 3:
		var pg := AR.Page.new()
		pg.position = from
		pg.velocity = Vector2.from_angle(aim + (i - 1) * 0.25) * 3.8 * U
		get_parent().add_child(pg)


func _ink(n: int) -> void:
	for i in n:
		var e := AR.Ink.new()
		var x := _player_x() if i == 0 else randf_range(_x0 + 24.0, _x1 - 24.0)
		e.position = Vector2(x, position.y)
		get_parent().add_child(e)


func _band(high: bool) -> void:
	var b := SG.Band.new()
	b.x0 = _x0
	b.x1 = _x1
	if high:
		b.y_top = position.y - 140.0
		b.y_bot = position.y - 100.0
	else:
		b.y_top = position.y - 3.0 * T
		b.y_bot = position.y
	get_parent().add_child(b)


func _notes() -> void:
	for i in 4:
		var note := SG.Note.new()
		note.position = _door + Vector2(-10, -50 - i * 8)
		note.velocity = Vector2(-(3.0 + 0.4 * i) * U, 0)
		note.amp = 20.0 + 6.0 * i
		note.phase = i * 0.8
		note.delay = i * 0.2
		note.min_x = _x0
		note.max_x = _x1
		get_parent().add_child(note)


# ---------------------------------------------------------------- рисунок

func _draw_bar() -> void:
	var k := clampf(_t / _duration, 0.0, 1.0)
	_bar_ctrl.draw_rect(Rect2(0, 0, 400, 6), Color(0.05, 0.05, 0.07, 0.85))
	_bar_ctrl.draw_rect(Rect2(1, 1, 398 * k, 4), Color("#e8dcc0"))
	_bar_ctrl.draw_rect(Rect2(0, 0, 400, 6), Color("#b89b5e"), false, 1.0)


func _draw() -> void:
	# Дверь: по мере испытания по ней идут трещины; потом — проём со светом.
	var d := _door - position
	var w := 40.0
	var h := 88.0
	if _door_broken:
		if _draw_door:
			draw_rect(Rect2(d.x - w * 0.5, d.y - h, w, h), Color(1.0, 0.97, 0.85, 0.9))
		return
	if _draw_door:
		draw_rect(Rect2(d.x - w * 0.5, d.y - h, w, h), Color("#2a211a"))
		draw_rect(Rect2(d.x - w * 0.5, d.y - h, w, h), Color("#8a7346"), false, 2.0)
	var cracks := int(clampf(_t / _duration, 0.0, 1.0) * 6.0) if st == St.RUN else (6 if st == St.DONE else 0)
	for i in cracks:
		var y0 := d.y - h + 10 + i * 12
		draw_polyline(PackedVector2Array([Vector2(d.x - 12 + i * 3, y0), Vector2(d.x + 2, y0 + 7), Vector2(d.x - 4 + i, y0 + 14)]),
				Color(1, 0.95, 0.8, 0.8), 1.0)
