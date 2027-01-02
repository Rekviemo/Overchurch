extends CanvasLayer
## Временное окно диалога (без финального оформления).
## interact/jump — дальше; move_up/move_down + interact — выбор варианта.
## traveler_thought — курсивом без имени; пустой speaker — ремарка без имени.

const UI := "res://assets/sprites/ui/"
## Портреты: assets/sprites/ui/portrait_<speaker>.png; traveler_thought берёт портрет путника.
const PORTRAIT_ALIAS := {"traveler_thought": "traveler", "la": "stranger", "newcomer": "traveler"}
## Портрет меняется после печати: portrait_<id>_after.png.
const PORTRAIT_AFTER_SEAL := {"stranger": &"memory"}

var _panel: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: RichTextLabel
var _choices_box: VBoxContainer
var _choices: Array = []
var _selected: int = 0

## Печать текста по буквам с «голосом» персонажа (в духе Undertale).
const CHARS_PER_SEC := 42.0
const SFX := "res://assets/audio/sfx/"
## Голос: [тембр (voice_<тембр>.wav), высота, громкость дБ, разброс высоты].
## voice_square/soft около 440 Гц, voice_low около 150 Гц (звуки из ElevenLabs).
const VOICES := {
	"traveler": ["square", 1.0, -6.0, 0.03],
	"traveler_thought": ["square", 1.0, -13.0, 0.03],   # тот же голос героя, только тише
	"traveler_old": ["low", 1.3, -5.0, 0.03],             # путник через много лет (концовка «Хранитель»)
	"newcomer": ["square", 1.0, -6.0, 0.03],              # новый путник: голос героя в начале игры
	"narration": ["soft", 0.7, -14.0, 0.0],
	"keeper": ["low", 1.14, -4.0, 0.03],
	"tessa": ["square", 1.35, -7.0, 0.04],
	"unknown": ["square", 1.35, -7.0, 0.04],
	"abbot": ["low", 1.32, -5.0, 0.02],
	"gash": ["low", 0.91, -3.0, 0.05],
	"vedran": ["square", 0.8, -7.0, 0.03],
	"court_guard": ["low", 1.03, -4.0, 0.02],
	"villager_woman": ["soft", 1.25, -6.0, 0.04],
	"villager_child": ["square", 1.75, -8.0, 0.06],
	"villager_old": ["soft", 0.72, -6.0, 0.03],
	"bell_warden": ["low", 0.70, -2.0, 0.02],
	"noema": ["soft", 1.1, -6.0, 0.03],
	"stranger": ["soft", 1.5, -7.0, 0.03],
	"la": ["soft", 1.5, -7.0, 0.03],
	"archivist": ["soft", 0.6, -6.0, 0.0],
	"ivel": ["square", 1.15, -7.0, 0.03],
	"singer": ["soft", 1.0, -5.0, 0.14],
	"test_watcher": ["square", 1.0, -6.0, 0.03],
}
const SILENT_CHARS := " \n\t.,!?…—–-:;«»\"'()"

var _voice: AudioStreamPlayer
var _voice_streams := {}
var _speaker := ""
var _typing := false
var _shown := 0.0
var _blip_n := 0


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
	Fonts.apply(_name, Fonts.title(), Fonts.SIZE_NAME + 1, Fonts.GOLD)
	v.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	Fonts.apply_book_rich(_text, Fonts.SIZE_BODY, 1)
	_text.add_theme_color_override("default_color", Fonts.PARCHMENT)
	v.add_child(_text)
	_choices_box = VBoxContainer.new()
	v.add_child(_choices_box)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	add_child(_voice)
	for t in ["square", "soft", "low"]:
		var path := SFX + "voice_%s.wav" % t
		if ResourceLoader.exists(path):
			_voice_streams[t] = load(path)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_panel.accept_event()
			_click_next())
	_panel.hide()
	Dialogue.line_shown.connect(_on_line)
	Dialogue.dialogue_finished.connect(func(_id):
		_typing = false
		_panel.hide())


## Окно у верхнего края (кат-сцены концовок: внизу стоят герои).
func set_top(top: bool) -> void:
	_panel.anchor_top = 0.0 if top else 1.0
	_panel.anchor_bottom = 0.0 if top else 1.0
	_panel.offset_top = 16 if top else -120
	_panel.offset_bottom = 120 if top else -16
	_panel.grow_vertical = Control.GROW_DIRECTION_END if top else Control.GROW_DIRECTION_BEGIN


## Спрятать окно до следующей реплики (пока кат-сцена что-то показывает).
func hide_panel() -> void:
	_typing = false
	_panel.hide()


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
	_speaker = sp
	_shown = 0.0
	_blip_n = 0
	_typing = body != ""
	_text.visible_characters = 0 if _typing else -1
	_choices_box.visible = not _typing
	_render_choices()
	_panel.show()


func _exit_tree() -> void:
	if _voice:
		_voice.stop()
		_voice.stream = null
	_voice_streams.clear()


func _process(delta: float) -> void:
	if not _typing:
		return
	var total := _text.get_total_character_count()
	var before := int(_shown)
	_shown += delta * CHARS_PER_SEC
	var now := mini(int(_shown), total)
	if now > before:
		var plain := _text.get_parsed_text()
		for i in range(before, now):
			if i < plain.length() and not SILENT_CHARS.contains(plain[i]):
				_blip_n += 1
				if _blip_n % 2 == 1:
					_blip()
	_text.visible_characters = now
	if now >= total:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_choices_box.visible = true


func _blip() -> void:
	var v: Array = VOICES.get(_speaker, ["square", 1.0, -8.0, 0.03])
	var stream: AudioStream = _voice_streams.get(v[0])
	if stream == null:
		return
	_voice.stream = stream
	_voice.pitch_scale = float(v[1]) * (1.0 + randf_range(-float(v[3]), float(v[3])))
	_voice.volume_db = float(v[2])
	_voice.play()


func _render_choices() -> void:
	for c in _choices_box.get_children():
		c.queue_free()
	for i in _choices.size():
		var l := Label.new()
		Fonts.apply(l, Fonts.book(), Fonts.SIZE_BODY, Fonts.PARCHMENT)
		l.text = ("› " if i == _selected else "   ") + str(_choices[i].get("text", ""))
		if i == _selected:
			l.add_theme_color_override("font_color", Color("e8b860"))
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.gui_input.connect(_on_choice_mouse.bind(i))
		_choices_box.add_child(l)


func _on_choice_mouse(event: InputEvent, i: int) -> void:
	if event is InputEventMouseMotion and _selected != i:
		_selected = i
		_render_choices()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_panel.hide()
		Dialogue.advance(i)


## Клик по окну: допечатать реплику или перейти дальше (если нет вариантов).
func _click_next() -> void:
	if _typing:
		_finish_typing()
	elif _choices.is_empty() and Dialogue.is_active():
		_panel.hide()
		Dialogue.advance(-1)


func _unhandled_input(event: InputEvent) -> void:
	if not Dialogue.is_active() or not _panel.visible:
		return
	# ЛКМ по окну — дальше (выбор варианта — кликом по нему, см. _render_choices).
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var next: bool = click or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") \
			or event.is_action_pressed(&"jump")
	if _typing:
		# Нажатие во время печати показывает реплику целиком.
		if next:
			get_viewport().set_input_as_handled()
			_finish_typing()
		return
	if _choices.size() > 0:
		if event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
			_selected = (_selected + 1) % _choices.size()
			_render_choices()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
			_selected = (_selected - 1 + _choices.size()) % _choices.size()
			_render_choices()
			get_viewport().set_input_as_handled()
			return
		if click:
			return   # клик по самому варианту обрабатывает его Label
	if next:
		get_viewport().set_input_as_handled()
		_panel.hide()
		Dialogue.advance(_selected if _choices.size() > 0 else -1)
