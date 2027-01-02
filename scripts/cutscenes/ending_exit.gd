extends Node2D
## Кат-сцена концовки «Выход» (epilogue_exit, GDD §10.3). Запускает Endings после part4_02.
## Тексты и порядок — диалог epilogue_exit; сцена отвечает за события camera:
##   collapse   — дверь выбита, Храм рушится кусками, всё заливает свет;
##   oasis      — свет оседает: на месте Храма оазис, путник посреди травы;
##   look_back  — путник оглядывается: от церкви остались камни основания;
##   people     — из травы выходят люди (без ожидания, идёт под репликами);
##   walk_away  — путник уходит вправо, кадр пустеет.
## После каждого (кроме people) — Dialogue.notify("<id>_done").

const DIALOGUE_ID := "epilogue_exit"
const K := preload("res://scripts/cutscenes/cutscene_kit.gd")

const EXIT_BG := "res://assets/sprites/backgrounds/the_exit/"
const OASIS_BG := "res://assets/sprites/backgrounds/epilogue_oasis/"
const TILESET := "res://assets/sprites/tiles/temple_hall/tileset.png"
const DOOR_OPEN := "res://assets/sprites/props/the_exit/door_open.png"
const BENCH := "res://assets/sprites/props/the_exit/bench.png"
const HERO := "res://assets/sprites/hero/hero.json"
const NPC := "res://assets/sprites/npc/%s/%s.json"
const CHUNK := 32
const DOOR_X := 584.0
const HERO_X := 520.0
const LIGHT := Color(1.0, 0.97, 0.88)

var cam: Camera2D
var hero: AnimatedSprite2D
var light: ColorRect               # свет за Храмом: виден в проломах, потом гаснет до оазиса
var oasis: Array[Sprite2D] = []
var chunks: Array[Node2D] = []     # осколки стен и сводов
var floor_tiles: Array[Sprite2D] = []
var door: Sprite2D
var bench: Sprite2D
var door_glow: Sprite2D
var dust: CPUParticles2D
var rubble: CPUParticles2D
var fx: Dictionary
var people: Array[AnimatedSprite2D] = []

var _shake := 0.0
var _done := false


func _ready() -> void:
	Game.lock_input(&"cutscene")
	Game.set_ui_hidden(true)
	DialogueBox.set_top(true)
	_build()
	Dialogue.event_fired.connect(_on_event)
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	# Endings уводит сцену в белое (вспышка разбитой двери): проявляемся из неё.
	Screen.fade("scene", 1.2)
	await get_tree().create_timer(1.4).timeout
	if Dialogue.get_dialogue(DIALOGUE_ID).is_empty():
		for id in ["collapse", "oasis", "look_back", "people", "walk_away"]:
			await _run(id)
		_on_dialogue_finished(DIALOGUE_ID)
		Game.set_flag(&"ending_exit")
		Game.change_scene(Endings.CREDITS_SCENE)
	else:
		Dialogue.start(DIALOGUE_ID)


# ------------------------------------------------------------------ постройка сцены
func _build() -> void:
	for n in [["sky", -70], ["far", -69], ["mid", -68]]:
		oasis.append(K.sprite(self, OASIS_BG + n[0] + ".png", n[1]))
	light = ColorRect.new()
	light.color = Color(LIGHT, 0.0)
	light.position = Vector2(-80, -80)
	light.size = Vector2(800, 520)
	light.z_index = -60
	add_child(light)
	# Зал у Выхода, нарезанный на куски: они будут падать.
	var z := -50
	for n in ["far", "mid", "near"]:
		_slice(EXIT_BG + n + ".png", z)
		z += 5
	floor_tiles = K.tile_floor(self, TILESET, 1, 0, -30)
	bench = K.prop(self, BENCH, -28, 420.0)
	door = K.prop(self, DOOR_OPEN, -27, DOOR_X)
	door_glow = K.glow(self, Vector2(DOOR_X + 4, K.FLOOR_Y - 34), Vector2(2.2, 2.4), -26, Color(LIGHT, 0.9))
	hero = K.actor(self, HERO, 0, Vector2(HERO_X, K.FLOOR_Y))
	dust = K.dust(self, 5, Color(1.0, 0.93, 0.75), 80)
	rubble = _rubble_particles()
	cam = Camera2D.new()
	cam.position = Vector2(400, 200)
	cam.zoom = Vector2.ONE * 1.6
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 640
	cam.limit_bottom = 360
	add_child(cam)
	cam.make_current()
	fx = K.overlay(self)


## Слой зала режется на осколки: сетка с дрожащими узлами, каждая ячейка — два треугольника.
## Соседние осколки делят узлы, поэтому до обвала картинка цельная.
func _slice(path: String, z: int) -> void:
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var img := tex.get_image()
	var cols := ceili(float(tex.get_width()) / CHUNK)
	var rows := ceili(float(tex.get_height()) / CHUNK)
	var pts: Array[PackedVector2Array] = []
	for j in rows + 1:
		var row := PackedVector2Array()
		for i in cols + 1:
			var p := Vector2(i * CHUNK, j * CHUNK)
			if i > 0 and i < cols:
				p.x += randf_range(-11.0, 11.0)
			if j > 0 and j < rows:
				p.y += randf_range(-11.0, 11.0)
			row.append(p)
		pts.append(row)
	for j in rows:
		for i in cols:
			var r := Rect2i(i * CHUNK, j * CHUNK, CHUNK, CHUNK).intersection(Rect2i(0, 0, tex.get_width(), tex.get_height()))
			if img and img.get_region(r).is_invisible():
				continue
			var a := pts[j][i]
			var b := pts[j][i + 1]
			var c := pts[j + 1][i + 1]
			var d := pts[j + 1][i]
			var tris: Array[PackedVector2Array] = []
			if randf() < 0.5:
				tris = [PackedVector2Array([a, b, c]), PackedVector2Array([a, c, d])]
			else:
				tris = [PackedVector2Array([a, b, d]), PackedVector2Array([b, c, d])]
			for tri in tris:
				var center := (tri[0] + tri[1] + tri[2]) / 3.0
				var poly := Polygon2D.new()
				poly.texture = tex
				poly.uv = tri
				var local := PackedVector2Array()
				for q in tri:
					local.append(q - center)
				poly.polygon = local
				poly.position = center
				poly.z_index = z
				add_child(poly)
				chunks.append(poly)


func _rubble_particles() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.z_index = 4
	p.amount = 160
	p.lifetime = 2.2
	p.emitting = false
	p.position = Vector2(320, -10)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(330, 4)
	p.direction = Vector2(0, 1)
	p.spread = 15.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 80.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	p.color = Color(0.42, 0.40, 0.44)
	p.texture = K.dot_texture()
	add_child(p)
	return p


# ------------------------------------------------------------------ события
func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) != "camera":
		return
	var id := str(ev.get("id"))
	DialogueBox.hide_panel()
	if id in ["collapse", "oasis", "look_back", "people", "walk_away"]:
		await _run(id)
		if id != "people":
			Dialogue.notify(id + "_done")


func _run(id: String) -> void:
	match id:
		"collapse":
			await _collapse()
		"oasis":
			await _oasis()
		"look_back":
			await _look_back()
		"people":
			_people()
		"walk_away":
			await _walk_away()


func _process(_delta: float) -> void:
	if cam == null:
		return
	if _shake > 0.0:
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		cam.offset = Vector2.ZERO


## Дверь выбита — Храм рушится. Сначала своды, потом стены; в проломах свет.
func _collapse() -> void:
	Audio.play_sfx_id("time_break", -2.0)
	var t := create_tween()
	t.tween_property(self, "_shake", 2.0, 1.2)
	t.parallel().tween_property(door_glow, "scale", Vector2(3.2, 3.4), 1.2)
	t.parallel().tween_property(cam, "zoom", Vector2.ONE * 1.15, 4.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(cam, "position", Vector2(360, 190), 4.0).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.0).timeout
	rubble.emitting = true
	Audio.play_sfx_id("bell_break", -4.0)
	# Свет за стенами: сперва просвечивает в трещинах между осколками.
	create_tween().tween_property(light, "color:a", 1.0, 1.4)
	# Путник — силуэт на фоне света.
	create_tween().tween_property(hero, "modulate", Color(0.08, 0.07, 0.09), 3.5)
	var max_y := 360.0
	for c in chunks:
		var top_k := clampf(c.position.y / max_y, 0.0, 1.0)            # своды раньше стен
		var side_k := absf(c.position.x - DOOR_X) / 640.0               # от двери к краям
		var delay := 0.2 + top_k * 2.6 + side_k * 1.2 + randf() * 0.7
		var fall := create_tween()
		fall.tween_interval(delay)
		fall.tween_property(c, "position:y", c.position.y + 420.0 + randf() * 80.0, 1.3 + randf() * 0.5)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.parallel().tween_property(c, "rotation", randf_range(-2.4, 2.4), 1.5)
		fall.parallel().tween_property(c, "modulate", Color(LIGHT, 0.0), 1.4).set_delay(0.3)
	# Удары обвала.
	for i in 4:
		get_tree().create_timer(1.2 + i * 0.9).timeout.connect(
			func(): Audio.play_sfx_id("hammer_slam" if i % 2 == 0 else "archive_break", -6.0 - i))
	var t2 := create_tween()
	t2.tween_interval(2.6)
	t2.tween_property(self, "_shake", 4.0, 1.0)
	t2.tween_callback(func(): Audio.play_sfx_id("door_break", -3.0))
	# Пол, скамья и дверь растворяются в свете последними.
	t2.tween_property(door, "modulate", Color(LIGHT, 0.0), 1.2)
	t2.parallel().tween_property(bench, "modulate", Color(LIGHT, 0.0), 1.2)
	t2.parallel().tween_property(door_glow, "modulate:a", 0.0, 1.2)
	for f in floor_tiles:
		t2.parallel().tween_property(f, "modulate", Color(LIGHT, 0.0), 1.6)
	t2.tween_callback(func(): rubble.emitting = false)
	t2.tween_property(self, "_shake", 0.0, 1.4).set_ease(Tween.EASE_OUT)
	t2.parallel().tween_property(dust, "modulate", Color(1.0, 0.95, 0.8, 1.0), 1.0)
	await t2.finished
	for c in chunks:
		c.queue_free()
	chunks.clear()


## Свет оседает — под ним трава, пальмы, вода.
func _oasis() -> void:
	var t := create_tween()
	t.tween_property(light, "color:a", 0.0, 3.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(hero, "modulate", Color.WHITE, 3.0).set_delay(0.5)
	t.parallel().tween_property(cam, "zoom", Vector2.ONE, 5.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(cam, "position", Vector2(320, 180), 5.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(fx["vignette"], "modulate:a", 0.45, 3.0)
	await t.finished


## Путник оглядывается: позади только камни основания (они нарисованы в mid оазиса).
func _look_back() -> void:
	K.play(hero, &"walk")
	K.face(hero, true)
	var t := create_tween()
	t.tween_property(hero, "position:x", HERO_X - 40.0, 1.4)
	t.parallel().tween_property(cam, "position", Vector2(300, 190), 2.4).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(cam, "zoom", Vector2.ONE * 1.25, 2.4).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): K.play(hero, &"idle"))
	t.tween_interval(0.6)
	await t.finished


## Люди выходят из травы и щурятся. Ближние — знакомые, дальние — силуэты поменьше.
func _people() -> void:
	var t := create_tween()
	t.tween_property(cam, "zoom", Vector2.ONE, 3.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(cam, "position", Vector2(320, 180), 3.0).set_trans(Tween.TRANS_SINE)
	var near := [
		["tessa", 380.0, 300.0, false, 0.4],
		["villager_child", 120.0, 70.0, false, 1.0],
		["villager_woman", 40.0, 150.0, false, 1.3],
		["abbot", 250.0, 200.0, true, 2.0],
		["vedran", 610.0, 560.0, true, 2.2],
		["villager_old", 680.0, 620.0, true, 2.8],
	]
	for p in near:
		_walker(p[0], p[1], p[2], p[3], p[4], K.FLOOR_Y + 6.0, 1.0, 1.0)
	# Даль: сотни. Те же жители, мельче и бледнее.
	var far_ids := ["villager_woman", "villager_old", "villager_child", "abbot", "vedran", "tessa"]
	for i in 14:
		var id: String = far_ids[i % far_ids.size()]
		var x0 := randf_range(-20.0, 660.0)
		var left := randf() < 0.5
		_walker(id, x0, x0 + (-30.0 if left else 30.0), left, 0.3 + i * 0.35, 281.0 + randf() * 6.0, 0.5, 0.55)


func _walker(id: String, x0: float, x1: float, left: bool, delay: float, y: float, sc: float, bright: float) -> void:
	var path := NPC % [id, id]
	if not ResourceLoader.exists(path):
		return
	var a := K.actor(self, path, (2 if sc >= 1.0 else -65), Vector2(x0, y), &"walk")
	a.scale = Vector2.ONE * sc
	K.face(a, left)
	var tint := Color(bright, bright * 0.97, bright * 0.92)
	a.modulate = Color(tint, 0.0)
	a.speed_scale = 0.8
	people.append(a)
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(a, "modulate", tint, 1.2)
	t.parallel().tween_property(a, "position:x", x1, absf(x1 - x0) / 22.0)
	t.tween_callback(func(): K.play(a, &"idle"))


## Путник уходит вправо — дорога ждёт.
func _walk_away() -> void:
	K.face(hero, false)
	K.play(hero, &"walk")
	var t := create_tween()
	t.tween_property(hero, "position:x", 700.0, 6.0)
	t.parallel().tween_property(fx["fill"], "color:a", 1.0, 3.0).set_delay(4.5)
	await t.finished


func _exit_tree() -> void:
	DialogueBox.set_top(false)


func _on_dialogue_finished(id: String) -> void:
	if id != DIALOGUE_ID or _done:
		return
	_done = true
	# Титры запускает событие scene "credits" в конце эпилога (Endings).
	Game.unlock_input(&"cutscene")
