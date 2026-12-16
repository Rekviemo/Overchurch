class_name EpilogueFilm
extends CanvasLayer
## Кат-сцены концовок. Запускаются из реплик эпилога событием {"type": "film", "id": "<фильм>", "shot": "<кадр>"}:
## диалог ждёт, пока кадр отыграет, а картинка остаётся фоном под следующими репликами (до титров).
##   exit / collapse — «Выход»: Храм рушится, белая вспышка, на его месте оазис, люди выходят на свет.
##   keeper / years  — «Хранитель»: Путник остаётся у двери; дни и ночи, свечи прогорают, он стареет.
##   keeper / knock  — стук в дверь; постаревший Путник идёт открывать.
##   keeper / door   — дверь открывается: на пороге такой же путник, каким был он сам.
## Картинка живёт в текущей сцене и исчезает вместе с ней (титры — отдельная сцена).

const BG := "res://assets/sprites/backgrounds/"
const PROPS := "res://assets/sprites/cutscenes/epilogue/"
const FLOOR_NAVE := 338.0
const FLOOR_OASIS := 300.0
const FLOOR_CHURCH := 300.0

static var current: EpilogueFilm

var film := ""
var cam: Node2D          # всё, что трясётся
var white: ColorRect
var _rng := RandomNumberGenerator.new()
var _shaking := 0.0
var _stones: Array = []
var _days: Array = []    # [evening, night] фоны
var _young: AnimatedSprite2D
var _old: AnimatedSprite2D
var _candle: Sprite2D
var _door: Sprite2D


## Сыграть кадр фильма. Тот же фильм продолжается в уже открытой картинке.
static func play(id: String, shot: String = "") -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if current == null or not is_instance_valid(current) or current.film != id:
		current = EpilogueFilm.new()
		current.film = id
		var host: Node = tree.current_scene if tree.current_scene else tree.root
		host.add_child(current)
	await current._shot(shot if shot != "" else _first_shot(id))


static func _first_shot(id: String) -> String:
	return {"exit": "collapse", "keeper": "years"}.get(id, "")


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 7
	Game.set_ui_hidden(true)
	DialogueBox.set_top(true)
	var back := ColorRect.new()
	back.color = Color("0b0b0f")
	back.size = Vector2(640, 360)
	add_child(back)
	cam = Node2D.new()
	add_child(cam)
	white = ColorRect.new()
	white.color = Color(1, 1, 1, 0)
	white.size = Vector2(640, 360)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(white)


func _exit_tree() -> void:
	DialogueBox.set_top(false)
	if current == self:
		current = null


func _process(delta: float) -> void:
	if _shaking > 0.0:
		cam.position = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shaking
	else:
		cam.position = Vector2.ZERO
	for s in _stones.duplicate():
		if not is_instance_valid(s):
			_stones.erase(s)
			continue
		var v: Vector2 = s.get_meta("v") + Vector2(0, 520) * delta
		s.set_meta("v", v)
		s.position += v * delta
		s.rotation += float(s.get_meta("spin")) * delta
		if s.position.y >= float(s.get_meta("floor")):
			_puff(s.position)
			_stones.erase(s)
			s.queue_free()


func _shot(shot: String) -> void:
	match shot:
		"collapse":
			await _collapse()
		"years":
			await _years()
		"knock":
			await _knock()
		"door":
			await _open_door()
		_:
			push_warning("Нет такого кадра: %s/%s" % [film, shot])


# --- Помощники --------------------------------------------------------------

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _tw() -> Tween:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return t


func _layer(path: String, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	if ResourceLoader.exists(path):
		s.texture = load(path)
	(parent if parent else cam).add_child(s)
	return s


## Персонаж из листа спрайтов (png + json с кадрами): ноги в точке feet.
func _char(base: String, feet: Vector2, anim := "idle", flip := false) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".json")) if FileAccess.file_exists(base + ".json") else null
	if not meta is Dictionary or not ResourceLoader.exists(base + ".png"):
		cam.add_child(a)
		return a
	var tex: Texture2D = load(base + ".png")
	var fw := int(meta["frame_w"])
	var fh := int(meta["frame_h"])
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	for an in meta["animations"]:
		var d: Dictionary = meta["animations"][an]
		sf.add_animation(an)
		sf.set_animation_speed(an, float(d.get("fps", 6)))
		sf.set_animation_loop(an, bool(d.get("loop", true)))
		for i in int(d["frames"]):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, int(d["row"]) * fh, fw, fh)
			sf.add_frame(an, at)
	a.sprite_frames = sf
	a.centered = false
	var pv: Array = meta.get("pivot", [fw / 2, fh])
	a.flip_h = flip
	a.offset = Vector2(-(fw - float(pv[0])) if flip else -float(pv[0]), -float(pv[1]))
	a.position = feet
	cam.add_child(a)
	a.play(anim if sf.has_animation(anim) else &"idle")
	return a


func _motes(rect: Rect2, color: Color, amount := 40, up := true) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = rect.size * 0.5
	p.position = rect.get_center()
	p.direction = Vector2(0.3, -1.0 if up else 1.0)
	p.spread = 30.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = color
	cam.add_child(p)
	return p


func _puff(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 10
	p.lifetime = 0.8
	p.explosiveness = 1.0
	p.direction = Vector2.UP
	p.spread = 70.0
	p.gravity = Vector2(0, 40)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 50.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	p.color = Color(0.62, 0.6, 0.64, 0.8)
	p.position = at
	cam.add_child(p)
	get_tree().create_timer(1.2, true).timeout.connect(p.queue_free)


func _stone(floor_y: float) -> void:
	var s := Sprite2D.new()
	s.texture = load(PROPS + "stones.png")
	s.hframes = 4
	s.frame = _rng.randi_range(0, 3)
	s.scale = Vector2.ONE * _rng.randf_range(1.0, 2.0)
	s.position = Vector2(_rng.randf_range(20, 620), _rng.randf_range(-30, -8))
	s.set_meta("v", Vector2(_rng.randf_range(-20, 20), _rng.randf_range(0, 60)))
	s.set_meta("spin", _rng.randf_range(-4, 4))
	s.set_meta("floor", floor_y + _rng.randf_range(-4, 4))
	cam.add_child(s)
	_stones.append(s)


## Трещина по стене: ломаная от точки вверх/вниз, растёт за seconds.
func _crack(from: Vector2, dir: Vector2, length: float, seconds: float) -> void:
	var l := Line2D.new()
	l.width = 2.0
	l.default_color = Color(0.05, 0.04, 0.06)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cam.add_child(l)
	var glow := Line2D.new()
	glow.width = 1.0
	glow.default_color = Color(1.0, 0.92, 0.7, 0.9)
	cam.add_child(glow)
	var pts: Array[Vector2] = [from]
	var p := from
	var steps := 9
	for i in steps:
		p += dir.normalized() * (length / steps) + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-3, 3))
		pts.append(p.round())
	for i in pts.size():
		l.add_point(pts[i])
		glow.add_point(pts[i] + Vector2(1, 0))
		await _wait(seconds / pts.size())


# --- «Выход»: Храм рушится ------------------------------------------------

func _collapse() -> void:
	for n in ["far", "mid", "mid_glass", "near"]:
		_layer(BG + "temple_hall/%s.png" % n)
	var shafts := _layer(BG + "temple_hall/light_shafts.png")
	shafts.modulate.a = 0.0
	var hero := _char("res://assets/sprites/hero/hero", Vector2(320, FLOOR_NAVE))
	_motes(Rect2(0, 0, 640, 360), Color(0.8, 0.78, 0.72, 0.5), 30, false)
	await _wait(1.2)
	Audio.play_sfx_id("bell_break", -4.0)
	_shaking = 1.5
	_crack(Vector2(200, 60), Vector2(0.2, 1), 160, 1.6)
	await _wait(0.6)
	Audio.play_sfx_id("archive_break", -6.0)
	_crack(Vector2(470, 40), Vector2(-0.3, 1), 190, 1.8)
	_tw().tween_property(shafts, "modulate:a", 0.8, 3.0)
	for i in 34:
		_shaking = minf(6.0, _shaking + 0.15)
		_stone(FLOOR_NAVE)
		if i % 10 == 9:
			Audio.play_sfx_id("hammer_slam", -10.0, 0.7)
		if i == 18:
			_crack(Vector2(330, 0), Vector2(0, 1), 140, 1.0)
			hero.flip_h = true
		await _wait(0.13)
	Audio.play_sfx_id("door_break", -2.0)
	var t := _tw()
	t.tween_property(white, "color:a", 1.0, 1.0)
	await t.finished
	_shaking = 0.0
	for c in cam.get_children():
		c.queue_free()
	_stones.clear()
	await _wait(0.8)
	# Оазис на месте пустоши.
	for n in ["sky", "far", "mid"]:
		_layer(BG + "epilogue_oasis/%s.png" % n)
	_motes(Rect2(0, 120, 640, 200), Color(1.0, 0.94, 0.7, 0.55), 26)
	var me := _char("res://assets/sprites/hero/hero", Vector2(140, FLOOR_OASIS), "walk")
	var people: Array = []
	var spots := [["villager_woman", 420.0, true], ["villager_child", 452.0, true], ["tessa", 250.0, false],
			["villager_old", 520.0, true], ["abbot", 586.0, true], ["vedran", 560.0, true]]
	for sp in spots:
		var c := _char("res://assets/sprites/npc/%s/%s" % [sp[0], sp[0]], Vector2(sp[1], FLOOR_OASIS), "idle", sp[2])
		c.modulate.a = 0.0
		people.append(c)
	var t2 := _tw()
	t2.tween_property(white, "color:a", 0.0, 3.0)
	t2.parallel().tween_property(me, "position:x", 300.0, 3.4)
	await t2.finished
	me.play(&"idle")
	for c in people:
		_tw().tween_property(c, "modulate:a", 1.0, 1.4)
		await _wait(0.45)
	await _wait(0.8)


# --- «Хранитель»: годы у двери ----------------------------------------------

func _years() -> void:
	var eve := _layer(BG + "church/room_evening.png")
	var night := _layer(BG + "church/room_night.png")
	night.modulate.a = 0.0
	_days = [eve, night]
	_layer(BG + "church/near.png")
	_door = _layer(PROPS + "door.png")
	_door.hframes = 3
	_door.position = Vector2(560, FLOOR_CHURCH - 70)
	var bench := _layer(PROPS + "bench.png")
	bench.position = Vector2(236, FLOOR_CHURCH - 14)
	_candle = _layer(PROPS + "candle.png")
	_candle.hframes = 4
	_candle.scale = Vector2(2, 2)
	_candle.position = Vector2(266, FLOOR_CHURCH - 14 - 44)
	_young = _char("res://assets/sprites/hero/hero", Vector2(212, FLOOR_CHURCH))
	_old = _char("res://assets/sprites/npc/keeper/keeper", Vector2(214, FLOOR_CHURCH))
	_old.modulate.a = 0.0
	_motes(Rect2(0, 60, 640, 240), Color(0.85, 0.8, 0.7, 0.4), 24)
	await _wait(1.4)
	# Дни и ночи: всё быстрее; свеча прогорает, приходит новая; Путник стареет.
	var cycles := 7
	for i in cycles:
		var half := lerpf(1.1, 0.35, float(i) / (cycles - 1))
		var t := _tw()
		t.tween_property(night, "modulate:a", 1.0, half)
		await t.finished
		_candle.frame = mini(3, _candle.frame + 1) if i % 4 != 3 else 0
		if i >= 2:
			var k := float(i - 1) / (cycles - 2)
			_tw().tween_property(_young, "modulate:a", 1.0 - k, half * 2.0)
			_tw().tween_property(_old, "modulate:a", k, half * 2.0)
		var t2 := _tw()
		t2.tween_property(night, "modulate:a", 0.0, half)
		await t2.finished
	_young.visible = false
	_old.modulate.a = 1.0
	var t3 := _tw()
	t3.tween_property(night, "modulate:a", 0.75, 1.5)
	await t3.finished


func _knock() -> void:
	if _door == null:
		await _years()
	Audio.play_sfx_id("door_knock")
	await _wait(1.6)
	Audio.play_sfx_id("door_knock", -3.0)
	await _wait(1.2)
	if _old:
		_old.play(&"walk")
		var t := _tw()
		t.tween_property(_old, "position:x", 470.0, 2.4)
		await t.finished
		_old.play(&"idle")


func _open_door() -> void:
	if _door == null:
		await _years()
	Audio.play_sfx_id("door_creak")
	# Тёплый свет с порога на пол.
	var light := Polygon2D.new()
	light.color = Color(1.0, 0.72, 0.42, 0.0)
	light.polygon = PackedVector2Array([Vector2(564, FLOOR_CHURCH), Vector2(600, FLOOR_CHURCH),
			Vector2(566, FLOOR_CHURCH + 8), Vector2(452, FLOOR_CHURCH + 8)])
	cam.add_child(light)
	cam.move_child(light, _door.get_index() + 1)
	var guest := _char("res://assets/sprites/hero/hero", Vector2(584, FLOOR_CHURCH), "idle", true)
	guest.modulate = Color(0.16, 0.12, 0.14, 0.0)
	cam.move_child(guest, _door.get_index() + 1)
	for f in [1, 2]:
		_door.frame = f
		await _wait(0.35)
	var t2 := _tw()
	t2.tween_property(light, "color:a", 0.28, 1.0)
	t2.parallel().tween_property(guest, "modulate:a", 1.0, 1.4)
	await t2.finished
	await _wait(0.6)
