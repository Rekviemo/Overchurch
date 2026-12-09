class_name SpriteFramesLoader
extends RefCounted
## Собирает SpriteFrames из манифеста анимаций (формат — data/sprites/README.md).
##   var frames := SpriteFramesLoader.load_manifest("res://data/sprites/player.json")
##   $AnimatedSprite2D.sprite_frames = frames


static func load_manifest(path: String) -> SpriteFrames:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Ошибка манифеста спрайтов: %s" % path)
		return null
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var fw: int = int(data.get("frame_width", 0))
	var fh: int = int(data.get("frame_height", 0))
	var base: String = str(data.get("folder", path.get_base_dir()))
	var anims: Dictionary = data.get("animations", {})
	for anim_name in anims:
		var a: Dictionary = anims[anim_name]
		var tex := load(base.path_join(str(a["file"]))) as Texture2D
		if tex == null:
			push_error("Нет файла анимации: %s" % a["file"])
			continue
		var w: int = int(a.get("frame_width", fw))
		var h: int = int(a.get("frame_height", fh))
		var count: int = int(a.get("frames", maxi(1, tex.get_width() / maxi(w, 1))))
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(a.get("fps", 10)))
		frames.set_animation_loop(anim_name, bool(a.get("loop", true)))
		for i in count:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * w, 0, w, h)
			frames.add_frame(anim_name, at)
	return frames
