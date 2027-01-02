class_name SpriteFramesLoader
extends RefCounted
## Собирает SpriteFrames из листа спрайтов треда спрайтов (формат — assets/sprites/README.md):
## рядом лежат name.png и name.json, каждая анимация — строка (row) кадров одинакового размера.
##   var sheet := SpriteFramesLoader.load_sheet("res://assets/sprites/hero/hero_a.json")
##   $AnimatedSprite2D.sprite_frames = sheet.frames
##   $AnimatedSprite2D.offset = sheet.offset   # ставит точку опоры (pivot) в начало координат узла
##   $AnimatedSprite2D.centered = false


## Возвращает {"frames": SpriteFrames, "offset": Vector2, "facing": String} или {} при ошибке.
static func load_sheet(json_path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not data is Dictionary:
		push_error("Ошибка листа спрайтов: %s" % json_path)
		return {}
	var png := str(data.get("image", json_path.get_basename().get_file() + ".png"))
	var tex := load(json_path.get_base_dir().path_join(png)) as Texture2D
	if tex == null:
		push_error("Нет PNG для листа: %s" % json_path)
		return {}
	var fw: int = int(data.get("frame_w", 0))
	var fh: int = int(data.get("frame_h", 0))
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var anims: Dictionary = data.get("animations", {})
	for anim_name in anims:
		var a: Dictionary = anims[anim_name]
		var row: int = int(a.get("row", 0))
		var count: int = int(a.get("frames", 1))
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(a.get("fps", 10)))
		frames.set_animation_loop(anim_name, bool(a.get("loop", true)))
		for i in count:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, row * fh, fw, fh)
			frames.add_frame(anim_name, at)
	var pivot: Array = data.get("pivot", [fw / 2, fh])
	return {
		"frames": frames,
		"offset": -Vector2(float(pivot[0]), float(pivot[1])),
		"facing": str(data.get("facing", "right")),
	}


static var _rect_cache: Dictionary = {}


## Непрозрачная часть кадра frame анимации anim относительно опоры (лист смотрит вправо).
## По ней подгоняются зоны удара: бьёт ровно то, что нарисовано. Пустой Rect2 — нет данных.
static func opaque_rect(json_path: String, anim: String, frame: int) -> Rect2:
	var key := "%s|%s|%d" % [json_path, anim, frame]
	if _rect_cache.has(key):
		return _rect_cache[key]
	var r := Rect2()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if data is Dictionary and (data.get("animations", {}) as Dictionary).has(anim):
		var png := str(data.get("image", json_path.get_basename().get_file() + ".png"))
		var tex := load(json_path.get_base_dir().path_join(png)) as Texture2D
		var img: Image = tex.get_image() if tex else null
		if img:
			if img.is_compressed():
				img.decompress()
			var fw: int = int(data.get("frame_w", 0))
			var fh: int = int(data.get("frame_h", 0))
			var a: Dictionary = data["animations"][anim]
			var f := clampi(frame, 0, int(a.get("frames", 1)) - 1)
			var used := img.get_region(Rect2i(f * fw, int(a.get("row", 0)) * fh, fw, fh)).get_used_rect()
			var pivot: Array = data.get("pivot", [fw / 2, fh])
			if used.size != Vector2i.ZERO:
				r = Rect2(Vector2(used.position) - Vector2(float(pivot[0]), float(pivot[1])), Vector2(used.size))
	_rect_cache[key] = r
	return r
