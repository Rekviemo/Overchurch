extends Node
## Титры. Текст — data/text/<язык>/credits.json: {"lines": ["...", ...]}; если файла нет — по умолчанию.
## После титров: главное меню, а после концовки «Последняя страница» — снова пролог.

@export var scroll_speed: float = 22.0

var _label: Label
var _done := false


func _ready() -> void:
	Game.set_ui_hidden(true)
	# Музыка титров. После испытания концовки «Выход» она уже играет — тогда не перезапускается.
	Audio.play_track("voyageur", 2.0)
	Screen.fade("scene", 1.5)
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("0b0b0f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	# Концовка «Выход»: за титрами — оазис на месте пустоши (GDD §10.3).
	if Game.has_flag(&"ending_exit"):
		for l in ["sky", "far", "mid"]:
			var path := "res://assets/sprites/backgrounds/epilogue_oasis/%s.png" % l
			if ResourceLoader.exists(path):
				var tr := TextureRect.new()
				tr.texture = load(path)
				tr.set_anchors_preset(Control.PRESET_FULL_RECT)
				layer.add_child(tr)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.35)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(shade)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", Fonts.quote())
	_label.add_theme_font_size_override("font_size", Fonts.SIZE_QUOTE)
	_label.add_theme_color_override("font_color", Color("e8d9a8"))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 4)
	_label.size = Vector2(640, 10)
	_label.position = Vector2(0, 380)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/text/%s/credits.json" % Dialogue.locale)) \
			if FileAccess.file_exists("res://data/text/%s/credits.json" % Dialogue.locale) else null
	var lines: Array = data.get("lines", []) if data is Dictionary else ["OVERCHURCH", "", "Спасибо, что прошли этот путь."]
	_label.text = "\n".join(lines)
	layer.add_child(_label)


func _process(delta: float) -> void:
	if _done:
		return
	_label.position.y -= scroll_speed * delta
	if _label.position.y + _label.get_combined_minimum_size().y < -20:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact"):
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	Game.set_ui_hidden(false)
	if Game.has_flag(&"ending_last_page"):
		Flow.start_intro()
	else:
		Flow.to_title()
