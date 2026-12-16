extends Node2D
## Кат-сцена концовки «Хранитель» (epilogue_keeper). Запускает Endings после part4_01.
## Маленькая церковь из пролога. Путник остаётся у двери, стареет, и однажды в дверь стучит
## новый путник — такой же, каким был он сам. Тексты и порядок — диалог epilogue_keeper;
## сцена отвечает за события camera:
##   keeper_leaves — старик уходит в дверь, не оглядываясь;
##   days          — дни и ночи: свеча прогорает, путник метёт пол, засечки на стене;
##   years         — годы: смены дня и ночи быстрее, огарки копятся, путник стареет;
##   open_door     — старый путник открывает дверь: на пороге новый путник;
##   come_in       — новый путник входит, дверь закрывается, затемнение.
## После каждого — Dialogue.notify("<id>_done").

const DIALOGUE_ID := "epilogue_keeper"
const K := preload("res://scripts/cutscenes/cutscene_kit.gd")

const BG := "res://assets/sprites/backgrounds/church/"
const TILESET := "res://assets/sprites/tiles/church/tileset.png"
const P := "res://assets/sprites/props/church/"
const HERO := "res://assets/sprites/hero/hero.json"
const OLD := "res://assets/sprites/npc/traveler_old/traveler_old.json"
const KEEPER := "res://assets/sprites/npc/keeper/keeper.json"
const TESSA := "res://assets/sprites/npc/tessa/tessa.json"
const DOOR_X := 72.0
const TABLE_X := 296.0
const CANDLE_X := 306.0
const CANDLE_Y := K.FLOOR_Y - 26.0
const BENCH_X := 536.0
const HERO_X := 508.0
const NIGHT := Color(0.42, 0.46, 0.66)
const DAY := Color(1.0, 1.0, 1.0)
const SUNSET := Color(1.0, 0.62, 0.32)

var cam: Camera2D
var tint: CanvasModulate
var night_bg: Sprite2D
var door: Sprite2D
var door_light: Sprite2D
var candle: Sprite2D
var candle_glow: Sprite2D
var hero: AnimatedSprite2D
var old: AnimatedSprite2D
var keeper: AnimatedSprite2D
var newcomer: AnimatedSprite2D
var tally: Node2D
var fx: Dictionary

var _marks := 0
var _stubs := 0
var _done := false


func _ready() -> void:
	Game.lock_input(&"cutscene")
	Game.set_ui_hidden(true)
	DialogueBox.set_top(true)
	_build()
	Dialogue.event_fired.connect(_on_event)
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	Audio.play_track("sacred_space", 3.0)
	Screen.fade("scene", 1.5)
	await get_tree().create_timer(1.6).timeout
	if Dialogue.get_dialogue(DIALOGUE_ID).is_empty():
		for id in ["keeper_leaves", "days", "years", "open_door", "come_in"]:
			await _run(id)
		_on_dialogue_finished(DIALOGUE_ID)
		Game.set_flag(&"ending_keeper")
		Game.change_scene(Endings.CREDITS_SCENE)
	else:
		Dialogue.start(DIALOGUE_ID)


# ------------------------------------------------------------------ постройка сцены
func _build() -> void:
	tint = CanvasModulate.new()
	tint.color = DAY
	add_child(tint)
	K.sprite(self, BG + "room_evening.png", -40)
	night_bg = K.sprite(self, BG + "room_night.png", -39)
	night_bg.modulate.a = 0.0
	K.sprite(self, BG + "near.png", -30)
	K.tile_floor(self, TILESET, 1, 0, -20)
	door = K.prop(self, P + "door_closed.png", -12, DOOR_X)
	door_light = K.glow(self, Vector2(DOOR_X + 18, K.FLOOR_Y - 30), Vector2(2.0, 2.6), -11, Color(SUNSET, 0.0))
	K.prop(self, P + "table.png", -10, TABLE_X)
	K.prop(self, P + "jug.png", -9, TABLE_X - 14, K.FLOOR_Y - 26 + K.PROP_SINK)
	K.prop(self, P + "bench_blanket.png", -10, BENCH_X)
	candle = K.sprite(self, P + "candle_single.png", -8, Vector2(CANDLE_X, CANDLE_Y))
	if candle.texture:
		candle.offset = Vector2(-candle.texture.get_width() * 0.5, -candle.texture.get_height())
	candle_glow = K.glow(self, Vector2(CANDLE_X, CANDLE_Y - 18), Vector2(0.9, 0.9), -7, Color(1.0, 0.8, 0.5, 0.8))
	_candle_flicker()
	tally = Node2D.new()
	tally.z_index = -25
	tally.position = Vector2(574, 212)
	add_child(tally)
	keeper = K.actor(self, KEEPER, 0, Vector2(360, K.FLOOR_Y))
	K.face(keeper, true)
	hero = K.actor(self, HERO, 1, Vector2(HERO_X, K.FLOOR_Y))
	K.face(hero, true)
	old = K.actor(self, OLD, 1, Vector2(HERO_X, K.FLOOR_Y))
	K.face(old, true)
	old.modulate.a = 0.0
	newcomer = K.actor(self, HERO, 2, Vector2(DOOR_X, K.FLOOR_Y))
	newcomer.visible = false
	K.dust(self, 5, Color(1.0, 0.9, 0.7), 40)
	cam = Camera2D.new()
	cam.position = Vector2(400, 220)
	cam.zoom = Vector2.ONE * 1.5
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 640
	cam.limit_bottom = 360
	add_child(cam)
	cam.make_current()
	fx = K.overlay(self)
	fx["vignette"].modulate.a = 0.6


func _candle_flicker() -> void:
	var t := create_tween().set_loops()
	t.tween_property(candle_glow, "modulate:a", 0.95, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(candle_glow, "modulate:a", 0.65, 0.8).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------ события
func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) != "camera":
		return
	var id := str(ev.get("id"))
	DialogueBox.hide_panel()
	if id in ["keeper_leaves", "days", "years", "open_door", "come_in"]:
		await _run(id)
		Dialogue.notify(id + "_done")


func _run(id: String) -> void:
	match id:
		"keeper_leaves":
			await _keeper_leaves()
		"days":
			await _days()
		"years":
			await _years()
		"open_door":
			await _open_door()
		"come_in":
			await _come_in()


func _process(_delta: float) -> void:
	# Пламя стоит на верхушке свечи, как бы она ни прогорела.
	if candle and candle_glow:
		candle_glow.position.y = CANDLE_Y - 18.0 * candle.scale.y
		candle_glow.scale = Vector2.ONE * (0.4 + 0.5 * candle.scale.y) if candle.visible else Vector2.ZERO


## Старик уходит в дверь, не оглядываясь. Путник садится у двери — теперь это его место.
func _keeper_leaves() -> void:
	K.play(keeper, &"walk")
	var t := create_tween()
	t.tween_property(cam, "position", Vector2(240, 230), 4.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(keeper, "position:x", DOOR_X + 26.0, 4.5)
	t.tween_callback(func():
		Audio.play_sfx_id("door_creak", -4.0)
		_door(true, Color(0.55, 0.62, 0.85, 0.7)))
	t.tween_property(keeper, "position:x", DOOR_X - 4.0, 1.2)
	t.parallel().tween_property(keeper, "modulate", Color(0.5, 0.55, 0.8, 0.0), 1.2)
	t.tween_interval(0.6)
	t.tween_callback(func():
		Audio.play_sfx_id("door_creak", -8.0, 0.8)
		_door(false))
	t.tween_interval(0.4)
	t.tween_property(cam, "position", Vector2(420, 230), 3.0).set_trans(Tween.TRANS_SINE)
	await t.finished
	keeper.queue_free()


func _door(open: bool, col := Color(0, 0, 0, 0)) -> void:
	var path := P + ("door_open.png" if open else "door_closed.png")
	if ResourceLoader.exists(path):
		door.texture = load(path)
	create_tween().tween_property(door_light, "modulate", col if open else Color(col, 0.0), 0.5)


## Одна смена дня и ночи за seconds. Свеча за ночь прогорает, утром — новая.
func _day(seconds: float, sweep: bool) -> void:
	var t := create_tween()
	t.tween_property(tint, "color", NIGHT, seconds * 0.4).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(night_bg, "modulate:a", 1.0, seconds * 0.4)
	t.parallel().tween_property(candle, "scale:y", 0.25, seconds * 0.8)
	t.tween_interval(seconds * 0.2)
	t.tween_property(tint, "color", DAY, seconds * 0.4).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(night_bg, "modulate:a", 0.0, seconds * 0.4)
	if sweep:
		var who: AnimatedSprite2D = old if old.modulate.a > 0.5 else hero
		K.play(who, &"walk")
		var w := create_tween()
		w.tween_property(who, "position:x", HERO_X - 120.0, seconds * 0.45)
		w.tween_callback(func(): K.face(who, false))
		w.tween_property(who, "position:x", HERO_X, seconds * 0.45)
		w.tween_callback(func():
			K.face(who, true)
			K.play(who, &"idle"))
	await t.finished
	_add_mark()
	_add_stub()
	candle.scale.y = 1.0


func _add_mark() -> void:
	var i := _marks
	_marks += 1
	var group := i / 5
	var k := i % 5
	var gx := float(group % 4) * 14.0
	var gy := float(group / 4) * 14.0
	var l := Line2D.new()
	l.width = 1.0
	l.default_color = Color(0.82, 0.76, 0.64, 0.85)
	if k < 4:
		l.points = PackedVector2Array([Vector2(gx + k * 2.0, gy), Vector2(gx + k * 2.0, gy + 9.0)])
	else:
		l.points = PackedVector2Array([Vector2(gx - 1.0, gy + 7.0), Vector2(gx + 8.0, gy + 2.0)])
	tally.add_child(l)


## Огарки копятся вдоль стены у стола.
func _add_stub() -> void:
	if _stubs >= 18 or candle.texture == null:
		return
	var s := K.sprite(self, P + "candle_single.png", -9,
		Vector2(TABLE_X + 44.0 + _stubs * 7.0 - (_stubs / 9) * 60.0, K.FLOOR_Y + 1.0 + (_stubs / 9) * 1.0))
	s.offset = Vector2(-candle.texture.get_width() * 0.5, -candle.texture.get_height())
	s.scale.y = randf_range(0.15, 0.3)
	s.modulate = Color(0.85, 0.8, 0.7)
	_stubs += 1


## Дни: путник метёт пол, свеча прогорает; если путник встречал Тессу — она приносит свечи.
func _days() -> void:
	await _day(3.0, true)
	if Game.has_flag(&"met_tessa") and ResourceLoader.exists(TESSA):
		await _tessa_visit()
	await _day(2.6, true)
	await _day(2.2, false)


func _tessa_visit() -> void:
	_door(true, Color(1.0, 0.95, 0.85, 0.5))
	Audio.play_sfx_id("door_creak", -8.0, 1.1)
	var t_npc := K.actor(self, TESSA, 0, Vector2(DOOR_X, K.FLOOR_Y), &"walk")
	t_npc.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(t_npc, "modulate:a", 1.0, 0.5)
	t.parallel().tween_property(t_npc, "position:x", TABLE_X - 24.0, 3.0)
	t.tween_callback(func(): K.play(t_npc, &"idle"))
	t.tween_interval(0.8)
	t.tween_callback(func():
		K.face(t_npc, true)
		K.play(t_npc, &"walk"))
	t.tween_property(t_npc, "position:x", DOOR_X, 2.6)
	t.parallel().tween_property(t_npc, "modulate:a", 0.0, 0.6).set_delay(2.0)
	t.tween_callback(func():
		_door(false)
		t_npc.queue_free())
	await t.finished


## Годы: дни мелькают, засечек всё больше, путник стареет.
func _years() -> void:
	var c := create_tween()
	c.tween_property(cam, "zoom", Vector2.ONE * 1.25, 8.0).set_trans(Tween.TRANS_SINE)
	c.parallel().tween_property(cam, "position", Vector2(400, 210), 8.0).set_trans(Tween.TRANS_SINE)
	var n := 16
	for i in n:
		var sec := lerpf(1.4, 0.45, float(i) / float(n - 1))
		if i == 5:
			# Плащ светлеет, плечи опускаются: старик с бородой и выцветшим шарфом.
			var a := create_tween()
			a.tween_property(hero, "modulate:a", 0.0, 3.5)
			a.parallel().tween_property(old, "modulate:a", 1.0, 3.5)
		await _day(sec, i % 4 == 1)
	hero.visible = false
	old.modulate.a = 1.0
	old.position.x = hero.position.x
	K.play(old, &"idle")
	await get_tree().create_timer(0.5).timeout


## Стук. Старый путник открывает: на пороге закат и новый путник.
func _open_door() -> void:
	var f: ColorRect = fx["fill"]
	var t := create_tween()
	t.tween_property(f, "color:a", 1.0, 0.7)
	t.tween_callback(func():
		old.position.x = DOOR_X + 90.0
		K.face(old, true)
		K.play(old, &"walk")
		old.speed_scale = 0.6
		cam.position = Vector2(DOOR_X + 50.0, 250.0)
		cam.zoom = Vector2.ONE * 2.2
		tint.color = Color(0.85, 0.78, 0.72))
	t.tween_property(f, "color:a", 0.0, 0.8)
	t.tween_property(old, "position:x", DOOR_X + 46.0, 2.4)
	t.tween_callback(func():
		K.play(old, &"idle")
		Audio.play_sfx_id("door_unbolt", -4.0))
	t.tween_interval(1.0)
	t.tween_callback(func():
		Audio.play_sfx_id("door_creak", -4.0)
		_door(true, Color(SUNSET, 0.9))
		newcomer.visible = true
		newcomer.modulate = Color(0.05, 0.04, 0.05)
		K.face(newcomer, false))
	t.tween_property(newcomer, "modulate", Color(1.0, 0.92, 0.85), 1.8)
	t.parallel().tween_property(cam, "position", Vector2(DOOR_X + 30.0, 255.0), 1.8).set_trans(Tween.TRANS_SINE)
	await t.finished


## Новый путник входит. Дверь закрывается. Свеча горит.
func _come_in() -> void:
	var t := create_tween()
	t.tween_callback(func():
		K.face(old, false)
		K.play(old, &"walk"))
	t.tween_property(old, "position:x", DOOR_X + 96.0, 2.6)
	t.parallel().tween_callback(func(): K.play(newcomer, &"walk")).set_delay(0.6)
	t.parallel().tween_property(newcomer, "position:x", DOOR_X + 40.0, 2.0).set_delay(0.6)
	t.parallel().tween_property(newcomer, "modulate", Color.WHITE, 1.5).set_delay(0.6)
	t.tween_callback(func():
		K.play(old, &"idle")
		K.play(newcomer, &"idle")
		K.face(old, true)
		Audio.play_sfx_id("door_creak", -6.0, 0.9)
		_door(false))
	t.tween_property(cam, "zoom", Vector2.ONE * 1.4, 4.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(cam, "position", Vector2(220, 230), 4.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(tint, "color", Color(0.7, 0.64, 0.6), 4.0)
	t.tween_property(fx["fill"], "color:a", 1.0, 2.5)
	await t.finished


func _exit_tree() -> void:
	DialogueBox.set_top(false)


func _on_dialogue_finished(id: String) -> void:
	if id != DIALOGUE_ID or _done:
		return
	_done = true
	# Титры запускает событие scene "credits" в конце эпилога (Endings).
	Game.unlock_input(&"cutscene")
