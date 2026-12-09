extends CanvasLayer
## Временное окно диалога (без финального оформления).
## Слушает автозагрузку Dialogue; interact — дальше, move_up/down + interact — выбор.

var _panel: PanelContainer
var _name: Label
var _text: Label
var _choices: VBoxContainer
var _current: Dictionary = {}
var _selected: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 16
	_panel.offset_right = -16
	_panel.offset_top = -96
	_panel.offset_bottom = -12
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.92)
	style.border_color = Color("b89b5e")
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	_name = Label.new()
	_name.add_theme_color_override("font_color", Color("b89b5e"))
	_name.add_theme_font_size_override("font_size", 10)
	v.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 10)
	v.add_child(_text)
	_choices = VBoxContainer.new()
	v.add_child(_choices)
	_panel.hide()
	Dialogue.line_shown.connect(_on_line)
	Dialogue.dialogue_finished.connect(func(_id): _panel.hide())


func _on_line(line: Dictionary) -> void:
	_current = line
	_selected = 0
	var sp := str(line.get("speaker", ""))
	_name.text = Dialogue.speaker_name(sp) if sp != "" else ""
	_name.visible = sp != ""
	_text.text = str(line.get("text", ""))
	_render_choices()
	_panel.show()


func _render_choices() -> void:
	for c in _choices.get_children():
		c.queue_free()
	var choices: Array = _current.get("choices", [])
	for i in choices.size():
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 10)
		l.text = ("> " if i == _selected else "  ") + str(choices[i].get("text", ""))
		_choices.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if not Dialogue.is_active():
		return
	var choices: Array = _current.get("choices", [])
	if choices.size() > 0:
		if event.is_action_pressed(&"move_down"):
			_selected = (_selected + 1) % choices.size()
			_render_choices()
		elif event.is_action_pressed(&"move_up"):
			_selected = (_selected - 1 + choices.size()) % choices.size()
			_render_choices()
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		get_viewport().set_input_as_handled()
		Dialogue.advance(_selected if choices.size() > 0 else -1)
