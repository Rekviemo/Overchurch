extends Node2D
## Раскрытие внутреннего мира под Sacred Space (GDD §3.4, §12.5).
## Тексты и порядок событий — диалог prologue_05c_reveal (тред сюжета):
##   sfx door_open_heavy, hide_ui, camera reveal_pan, play_music sacred_space,
##   wait until reveal_pan_done, реплика героя, show_ui.
## Сцена отвечает за событие camera "reveal_pan":
##   1) темно, крупно — закрытая дверь, из щелей сочится свет;
##   2) дверь распахивается, вспышка, путник выходит из света на каменный пол;
##   3) камера медленно отъезжает: огромный зал, лучи, пыль в свете, путник крошечный.
## Музыкальный файл не обрезается и не меняется. Точный монтаж не утверждён — параметры ниже.

## Через сколько секунд после старта музыки вернуть управление (минимум). Не утверждено.
@export var control_return_time: float = 25.0
## Длительность отъезда камеры.
@export var pan_duration: float = 14.0
@export var zoom_start: float = 3.2
const DIALOGUE_ID := "prologue_05c_reveal"

const BG := "res://assets/sprites/backgrounds/temple_hall/"
const TILESET := "res://assets/sprites/tiles/temple_hall/tileset.png"
const DOOR_CLOSED := "res://assets/sprites/props/church/door_closed.png"
const DOOR_OPEN := "res://assets/sprites/props/church/door_open.png"
const PORTAL := "res://assets/sprites/props/doorways/temple_hall_door.png"
const FLOOR_Y := 150.0          # верх пола (ноги героя)
const DOOR_X := -262.0          # дверь в левой стене зала
const WARM := Color(1.0, 0.86, 0.6)

var cam: Camera2D
var hero: AnimatedSprite2D
var door: Sprite2D
var layers := {}                # имя -> Sprite2D (для параллакса)
var crack: Sprite2D             # свет из щелей двери
var burst: Sprite2D             # сноп света из открытой двери
var flash: ColorRect
var black: ColorRect
var vignette: TextureRect
var dust: CPUParticles2D

var _music_started_at := -1.0
var _done := false


func _ready() -> void:
	Game.lock_input(&"cutscene")
	_build()
	Dialogue.event_fired.connect(_on_event)
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	Audio.music_started.connect(_on_music_started)
	_crack_flicker()
	var t := create_tween()
	t.tween_property(black, "color:a", 0.55, 1.0)
	await get_tree().create_timer(1.0).timeout
	if Dialogue.get_dialogue(DIALOGUE_ID).is_empty():
		Audio.play_music_id("sacred_space")
		await _reveal_pan()
		_on_dialogue_finished(DIALOGUE_ID)
	else:
		Dialogue.start(DIALOGUE_ID)


# ------------------------------------------------------------------ постройка сцены
func _sprite(path: String, z: int, pos := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	if ResourceLoader.exists(path):
		s.texture = load(path)
	s.z_index = z
	s.position = pos
	add_child(s)
	return s


func _build() -> void:
	for n in [["far", -40], ["mid", -30], ["near", -20]]:
		layers[n[0]] = _sprite(BG + n[0] + ".png", n[1])
	layers["glass"] = _sprite(BG + "mid_glass.png", -18)   # витраж поверх флагов ближнего плана
	var shafts := _sprite(BG + "light_shafts.png", -15)
	shafts.modulate.a = 0.0
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shafts.material = add
	layers["light"] = shafts
	_build_floor()

	# Дверь в левой стене: портал, створка, свет.
	_sprite(PORTAL, -5, Vector2(DOOR_X, FLOOR_Y + 2)).offset = Vector2(0, -_tex_h(PORTAL) * 0.5)
	door = _sprite(DOOR_CLOSED, -4, Vector2(DOOR_X, FLOOR_Y + 2))
	door.offset = Vector2(0, -_tex_h(DOOR_CLOSED) * 0.5)
	crack = _glow_sprite(Vector2(DOOR_X, FLOOR_Y - 32), Vector2(0.55, 1.1), -3)
	crack.modulate = Color(WARM, 0.0)
	burst = _glow_sprite(Vector2(DOOR_X + 6, FLOOR_Y - 34), Vector2(2.6, 2.2), -3)
	burst.modulate = Color(WARM, 0.0)

	hero = AnimatedSprite2D.new()
	hero.centered = false
	hero.z_index = 0
	hero.position = Vector2(DOOR_X - 4, FLOOR_Y)
	hero.modulate = Color(0, 0, 0, 1)   # силуэт в проёме, пока горит свет
	hero.visible = false
	var sheet := SpriteFramesLoader.load_sheet("res://assets/sprites/hero/hero.json")
	if not sheet.is_empty():
		hero.sprite_frames = sheet.frames
		hero.offset = sheet.offset
		hero.play(&"idle")
	add_child(hero)

	layers["fg"] = _sprite(BG + "fg.png", 10)
	layers["fg"].modulate.a = 0.0   # передний план проявляется при отъезде, чтобы не закрывать путника вблизи

	dust = CPUParticles2D.new()
	dust.z_index = 8
	dust.amount = 90
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(330, 190)
	dust.direction = Vector2(0.3, 1)
	dust.spread = 40.0
	dust.gravity = Vector2(0, 2)
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 6.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.0
	dust.color = Color(1.0, 0.9, 0.65, 0.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.9, 0.65, 0))
	ramp.set_color(1, Color(1, 0.9, 0.65, 0))
	ramp.add_point(0.3, Color(1, 0.92, 0.7, 0.8))
	ramp.add_point(0.7, Color(1, 0.92, 0.7, 0.6))
	dust.color_ramp = ramp
	dust.texture = _dot_texture()
	dust.material = add
	dust.modulate.a = 0.0
	add_child(dust)

	cam = Camera2D.new()
	cam.zoom = Vector2.ONE * zoom_start
	cam.position = Vector2(DOOR_X + 10, FLOOR_Y - 30)
	add_child(cam)
	cam.make_current()

	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	vignette = TextureRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.texture = _vignette_texture()
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(vignette)
	black = ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0.01, 0.01, 0.02, 1.0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1.0, 0.95, 0.82, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)


func _tex_h(path: String) -> float:
	return float((load(path) as Texture2D).get_height()) if ResourceLoader.exists(path) else 0.0


## Пол зала из тайлсета храма: верхний ряд с кромкой и заливка до низа кадра.
func _build_floor() -> void:
	if not ResourceLoader.exists(TILESET):
		return
	var tex: Texture2D = load(TILESET)
	for row in 3:
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.region_enabled = true
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var tile := 1 if row == 0 else 0   # floor_top_0 / floor_fill_0
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(tile * 16, 0, 16, 16)
		s.texture = at
		s.region_rect = Rect2(0, 0, 720, 16)
		s.position = Vector2(-360, FLOOR_Y + row * 16)
		s.z_index = -10
		add_child(s)


func _glow_sprite(pos: Vector2, sc: Vector2, z: int) -> Sprite2D:
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.35, Color(1, 1, 1, 0.55))
	g.gradient = gr
	var s := Sprite2D.new()
	s.texture = g
	s.position = pos
	s.scale = sc
	s.z_index = z
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = add
	add_child(s)
	return s


func _dot_texture() -> Texture2D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)


func _vignette_texture() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 320
	g.height = 180
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.05, 1.05)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(0, 0, 0, 0.85))
	gr.add_point(0.55, Color(0, 0, 0, 0.0))
	g.gradient = gr
	return g


func _crack_flicker() -> void:
	var t := create_tween().set_loops()
	t.tween_property(crack, "modulate:a", 0.75, 0.9).set_trans(Tween.TRANS_SINE)
	t.tween_property(crack, "modulate:a", 0.45, 1.1).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------ события
func _on_music_started(_path: String) -> void:
	if _music_started_at < 0.0:
		_music_started_at = Time.get_ticks_msec() / 1000.0


func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) == "camera" and str(ev.get("id")) == "reveal_pan":
		await _reveal_pan()
		Dialogue.notify("reveal_pan_done")


func _process(_delta: float) -> void:
	if cam == null:
		return
	# Параллакс относительно финального кадра (камера в 0,0): дальние планы отстают от камеры.
	var d := cam.position
	if layers.has("far"):
		layers["far"].position = d * 0.25
	if layers.has("mid"):
		layers["mid"].position = d * 0.12
	if layers.has("glass") and layers["glass"]:
		layers["glass"].position = d * 0.12
	if layers.has("fg"):
		layers["fg"].position = -d * 0.15


func _reveal_pan() -> void:
	# 1. Дверь распахивается: вспышка, сноп света, путник силуэтом в проёме.
	var t := create_tween()
	t.tween_property(crack, "modulate:a", 1.0, 0.4)
	t.tween_callback(func():
		if ResourceLoader.exists(DOOR_OPEN):
			door.texture = load(DOOR_OPEN)
		hero.visible = true)
	t.tween_property(flash, "color:a", 1.0, 0.12)
	t.parallel().tween_property(burst, "modulate:a", 1.0, 0.12)
	t.tween_property(black, "color:a", 0.0, 0.1)
	t.tween_property(flash, "color:a", 0.0, 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(burst, "modulate:a", 0.55, 2.0)
	await t.finished
	# 2. Путник выходит из света на пол зала, силуэт постепенно обретает цвет.
	hero.play(&"walk")
	var w := create_tween()
	w.tween_property(hero, "position:x", DOOR_X + 46, 2.6)
	w.parallel().tween_property(hero, "modulate", Color(1, 1, 1, 1), 2.2)
	w.parallel().tween_property(cam, "position", Vector2(DOOR_X + 50, FLOOR_Y - 34), 2.6)\
		.set_trans(Tween.TRANS_SINE)
	w.parallel().tween_property(dust, "modulate:a", 1.0, 3.0)
	await w.finished
	hero.play(&"idle")
	# 3. Отъезд камеры: путник крошечный на фоне огромного зала; лучи разгораются.
	var p := create_tween()
	p.tween_property(cam, "zoom", Vector2.ONE, pan_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	p.parallel().tween_property(cam, "position", Vector2(0, 0), pan_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	p.parallel().tween_property(layers["light"], "modulate:a", 0.75, pan_duration * 0.6)\
		.set_trans(Tween.TRANS_SINE)
	p.parallel().tween_property(burst, "modulate:a", 0.25, pan_duration)
	p.parallel().tween_property(layers["fg"], "modulate:a", 1.0, pan_duration * 0.5).set_delay(pan_duration * 0.4)
	# путник делает ещё несколько шагов вглубь зала
	p.parallel().tween_callback(func(): hero.play(&"walk")).set_delay(pan_duration * 0.35)
	p.parallel().tween_property(hero, "position:x", DOOR_X + 96, pan_duration * 0.3)\
		.set_delay(pan_duration * 0.35)
	p.parallel().tween_callback(func(): hero.play(&"idle")).set_delay(pan_duration * 0.65)
	await p.finished
	var pulse := create_tween().set_loops()
	pulse.tween_property(layers["light"], "modulate:a", 0.55, 3.0).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(layers["light"], "modulate:a", 0.8, 3.0).set_trans(Tween.TRANS_SINE)


func _on_dialogue_finished(id: String) -> void:
	if id != DIALOGUE_ID or _done:
		return
	_done = true
	if _music_started_at >= 0.0:
		var left := control_return_time - (Time.get_ticks_msec() / 1000.0 - _music_started_at)
		if left > 0.0:
			await get_tree().create_timer(left).timeout
	Game.unlock_input(&"cutscene")
	Game.set_flag(&"saw_sacred_space")
	Flow.next()
