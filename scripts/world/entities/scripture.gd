extends InteractableEntity
## Писание: {"type":"scripture","x":..,"y":..,"scripture":"id"}
## Текст — data/text/<язык>/scriptures/<id>.json. Прочитанное отмечается
## флагом read_<id> (на него могут ссылаться условия, например "read_x").

var _prop: Sprite2D


func setup() -> void:
	prompt_key = "prompt_read"
	super.setup()
	_prop = try_prop()


func interact(_player: Player) -> void:
	var id := String(data.get("scripture", ""))
	var s := Dialogue.scripture(id)
	if s.is_empty():
		push_warning("Писание не найдено: " + id)
		return
	Game.set_flag(StringName("read_" + id))
	var w := world()
	if w:
		w.show_scripture(s)
	queue_redraw()


func _draw() -> void:
	if _prop:
		return
	# Заглушка: аналой с книгой.
	var read := Game.has_flag(StringName("read_" + String(data.get("scripture", ""))))
	draw_rect(Rect2(-3, -22, 6, 22), Color("#4b3a2a"))
	draw_rect(Rect2(-10, -28, 20, 7), Color("#6b5236"))
	var page := Color("#d8cba6") if not read else Color("#8f8670")
	draw_rect(Rect2(-9, -31, 8, 4), page)
	draw_rect(Rect2(1, -31, 8, 4), page)
