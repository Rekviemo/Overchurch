class_name CutsceneKit
extends RefCounted
## Общие кирпичики кат-сцен концовок (ending_exit.gd, ending_keeper.gd).
## Кадр сцены — 640x360, как экран игры: камера в (320, 180), зум 1.

const FLOOR_Y := 304.0     # верх пола (ноги героя), как в комнатах: клетка y=18
const PROP_SINK := 2.0


static func sprite(parent: Node, path: String, z: int, pos := Vector2.ZERO, centered := false) -> Sprite2D:
	var s := Sprite2D.new()
	if ResourceLoader.exists(path):
		s.texture = load(path)
	s.centered = centered
	s.z_index = z
	s.position = pos
	parent.add_child(s)
	return s


## Реквизит, стоящий на полу: pos — точка на полу под серединой.
static func prop(parent: Node, path: String, z: int, x: float, floor_y := FLOOR_Y) -> Sprite2D:
	var s := sprite(parent, path, z, Vector2(x, floor_y))
	if s.texture:
		s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height() + PROP_SINK)
	return s


## Персонаж из листа спрайтов (assets/sprites/.../name.json); pos — точка опоры (ступни).
static func actor(parent: Node, json_path: String, z: int, pos: Vector2, anim := &"idle") -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.centered = false
	a.z_index = z
	a.position = pos
	var sheet: Dictionary = SpriteFramesLoader.load_sheet(json_path)
	if not sheet.is_empty():
		a.sprite_frames = sheet["frames"]
		a.offset = sheet["offset"]
		if a.sprite_frames.has_animation(anim):
			a.play(anim)
	parent.add_child(a)
	return a


## Смотреть влево/вправо, не сдвигая точку опоры (лист нарисован лицом вправо).
static func face(a: Node2D, left: bool) -> void:
	a.scale.x = -absf(a.scale.x) if left else absf(a.scale.x)


static func play(a: AnimatedSprite2D, anim: StringName) -> void:
	if a.sprite_frames and a.sprite_frames.has_animation(anim):
		a.play(anim)


## Пол из тайлсета: верхний ряд (кромка) и заливка до низа кадра.
static func tile_floor(parent: Node, tileset_png: String, top_tile: int, fill_tile: int, z: int,
		x0 := -40.0, width := 720.0) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	if not ResourceLoader.exists(tileset_png):
		return out
	var tex: Texture2D = load(tileset_png)
	for row in 4:
		var tile := top_tile if row == 0 else fill_tile
		var col := tile % 8
		var trow := tile / 8
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(col * 16, trow * 16, 16, 16)
		var s := Sprite2D.new()
		s.texture = at
		s.centered = false
		s.region_enabled = true
		s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		s.region_rect = Rect2(0, 0, width, 16)
		s.position = Vector2(x0, FLOOR_Y + row * 16)
		s.z_index = z
		parent.add_child(s)
		out.append(s)
	return out


## Мягкое световое пятно (аддитивное).
static func glow(parent: Node, pos: Vector2, sc: Vector2, z: int, col := Color(1.0, 0.86, 0.6)) -> Sprite2D:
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
	s.modulate = col
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = add
	parent.add_child(s)
	return s


static func dot_texture() -> Texture2D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)


## Пыль в воздухе.
static func dust(parent: Node, z: int, col: Color, amount := 70) -> CPUParticles2D:
	var d := CPUParticles2D.new()
	d.z_index = z
	d.amount = amount
	d.lifetime = 9.0
	d.preprocess = 9.0
	d.position = Vector2(320, 180)
	d.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	d.emission_rect_extents = Vector2(330, 190)
	d.direction = Vector2(0.3, 1)
	d.spread = 40.0
	d.gravity = Vector2(0, 2)
	d.initial_velocity_min = 2.0
	d.initial_velocity_max = 6.0
	d.scale_amount_min = 1.0
	d.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col, 0))
	ramp.set_color(1, Color(col, 0))
	ramp.add_point(0.3, Color(col, 0.8))
	ramp.add_point(0.7, Color(col, 0.6))
	d.color_ramp = ramp
	d.texture = dot_texture()
	parent.add_child(d)
	return d


## Виньетка и полноэкранная заливка поверх сцены, но под окном диалога (слой 5).
static func overlay(parent: Node) -> Dictionary:
	var ui := CanvasLayer.new()
	ui.layer = 5
	parent.add_child(ui)
	var g := GradientTexture2D.new()
	g.width = 320
	g.height = 180
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.05, 1.05)
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(0, 0, 0, 0.8))
	gr.add_point(0.55, Color(0, 0, 0, 0.0))
	g.gradient = gr
	var vig := TextureRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.texture = g
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(vig)
	var fill := ColorRect.new()
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.color = Color(0, 0, 0, 0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fill)
	return {"layer": ui, "vignette": vig, "fill": fill}
