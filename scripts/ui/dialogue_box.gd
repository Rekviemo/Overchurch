extends CanvasLayer
## Временное окно диалога (без финального оформления).
## interact/jump — дальше; move_up/move_down + interact — выбор варианта.
## traveler_thought — курсивом без имени; пустой speaker — ремарка без имени.

const UI := "res://assets/sprites/ui/"
## Портреты: assets/sprites/ui/portrait_<speaker>.png; traveler_thought берёт портрет путника.
const PORTRAIT_ALIAS := {"traveler_thought": "traveler", "la": "stranger"}
## Портрет меняется после печати: portrait_<id>_after.png.
const PORTRAIT_AFTER_SEAL := {"stranger": &"memory"}

var _panel: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: RichTextLabel
var _choices_box: VBoxContainer
var _choices: Array = []
var _selected: int = 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 24
	_panel.offset_right = -24
	_panel.offset_top = -120
	_panel.offset_bottom = -16
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style: StyleBox
	if ResourceLoader.exists(UI + "dialogue_frame.png"):
		var tex := StyleBoxTexture.new()
		tex.texture = load(UI + "dialogue_frame.png")
		tex.texture_margin_left = 16
		tex.texture_margin_right = 16
		tex.texture_margin_top = 16
		tex.texture_margin_bottom = 16
		tex.set_content_margin_all(12)
		style = tex
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.05, 0.05, 0.08, 0.92)
		flat.border_color = Color("b89b5e")
		flat.set_border_width_all(1)
		flat.set_content_margin_all(10)
		style = flat
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_panel.add_child(h)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(64, 64)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_portrait)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_name = Label.new()
	_name.add_theme_color_override("font_color", Color("b89b5e"))
	_name.add_theme_font_size_override("font_size", 12)
	v.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.add_theme_font_size_override("normal_font_size", 12)
	_text.add_theme_font_size_override("italics_font_size", 12)
	v.add_child(_text)
	_choices_box = VBoxContainer.new()
	v.add_child(_choices_box)
	_panel.hide()
	Dialogue.line_shown.connect(_on_line)
	Dialogue.dialogue_finished.connect(func(_id): _panel.hide())


func _on_line(line: Dictionary, choices: Array) -> void:
	_choices = choices
	_selected = 0
	var sp := str(line.get("speaker", ""))
	var who := Dialogue.speaker_name(sp) if sp != "" else ""
	_name.text = who
	_name.visible = who != ""
	var pid: String = PORTRAIT_ALIAS.get(sp, sp)
	if PORTRAIT_AFTER_SEAL.has(pid) and Game.is_seal_broken(PORTRAIT_AFTER_SEAL[pid]) \
			and ResourceLoader.exists(UI + "portrait_%s_after.png" % pid):
		pid += "_after"
	var ppath := UI + "portrait_%s.png" % pid
	_portrait.texture = load(ppath) if pid != "" and ResourceLoader.exists(ppath) else null
	_portrait.visible = _portrait.texture != null
	var body := str(line.get("text", "")).replace("[", "[lb]")
	if sp == "traveler_thought":
		body = "[i][color=#c9c2b0]%s[/color][/i]" % body
	_text.text = body
	_text.visible = body != ""
	_render_choices()
	_panel.show()


func _render_choices() -> void:
	for c in _choices_box.get_children():
		c.queue_free()
	for i in _choices.size():
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 12)
		l.text = ("› " if i == _selected else "   ") + str(_choices[i].get("text", ""))
		if i == _selected:
			l.add_theme_color_override("font_color", Color("e8b860"))
		_choices_box.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if not Dialogue.is_active() or not _panel.visible:
		return
	if _choices.size() > 0:
		if event.is_action_pressed(&"move_down"):
			_selected = (_selected + 1) % _choices.size()
			_render_choices()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"move_up"):
			_selected = (_selected - 1 + _choices.size()) % _choices.size()
			_render_choices()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		get_viewport().set_input_as_handled()
		_panel.hide()
		Dialogue.advance(_selected if _choices.size() > 0 else -1)
