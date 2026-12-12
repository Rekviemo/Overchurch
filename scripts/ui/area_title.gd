extends CanvasLayer
## Название области крупно на пару секунд, когда игрок входит в новую область
## (поле "location" комнаты → data/text/<язык>/locations.json).

var _box: VBoxContainer
var _name: Label
var _sub: Label
var _last := ""
var _tween: Tween


func _ready() -> void:
	layer = 8
	_box = VBoxContainer.new()
	_box.anchor_left = 0.0
	_box.anchor_right = 1.0
	_box.offset_top = 48
	_box.modulate.a = 0.0
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_name = _label(Fonts.title(), Fonts.SIZE_TITLE, Color("e8d9a8"))
	_sub = _label(Fonts.quote_strong(), Fonts.SIZE_QUOTE, Fonts.PARCHMENT)
	Game.room_entered.connect(_on_room_entered)
	Game.ui_visibility_changed.connect(func(hidden): visible = not hidden)
	Game.scene_changed.connect(func(_p): _last = "")


func _label(font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	Fonts.apply(l, font, size, color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l


func _on_room_entered(_room_id: String, location_id: String) -> void:
	if location_id == "" or location_id == _last:
		return
	_last = location_id
	var loc := Dialogue.location(location_id)
	_name.text = str(loc.get("name", ""))
	var sub := str(loc.get("subtitle", ""))
	_sub.text = "" if sub.begins_with("ПРЕДЛОЖЕНИЕ") else sub
	_sub.visible = _sub.text != ""
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(0.6)
	_tween.tween_property(_box, "modulate:a", 1.0, 1.0)
	_tween.tween_interval(2.2)
	_tween.tween_property(_box, "modulate:a", 0.0, 1.2)
