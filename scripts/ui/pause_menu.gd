extends CanvasLayer
## Меню паузы (Esc / Start) во время игры в мире: Вернуться / Настройки / В главное меню / Выход.
## Не открывается во время диалогов, катсцен и на титульном экране.

var _root: Control
var _menu: MenuList
var _settings: SettingsPanel


var _time: Label

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.04, 0.75)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	_root.add_child(col)
	var title := Label.new()
	title.text = Dialogue.ui("pause_title")
	title.add_theme_font_override("font", Fonts.title())
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("b89b5e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_time = Label.new()
	_time.add_theme_font_override("font", Fonts.quote_bold())
	_time.add_theme_font_size_override("font_size", 12)
	_time.add_theme_color_override("font_color", Color("8a8270"))
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_time)
	_menu = MenuList.new()
	_menu.font = Fonts.quote_bold()
	_menu.font_size = 16
	col.add_child(_menu)
	_menu.set_items(_items())
	_menu.chosen.connect(_on_chosen)
	_menu.adjusted.connect(_on_adjusted)
	_menu.back.connect(close)
	_settings = SettingsPanel.new()
	_settings.visible = false
	col.add_child(_settings)
	_settings.back.connect(func():
		_settings.visible = false
		_menu.visible = true)


func _items() -> Array:
	return [
		{"id": "resume", "text": Dialogue.ui("pause_resume")},
		{"id": "difficulty", "text": Dialogue.ui("pause_difficulty", {"name": Game.difficulty_name()})},
		{"id": "settings", "text": Dialogue.ui("menu_settings")},
		{"id": "title", "text": Dialogue.ui("pause_to_menu")},
		{"id": "quit", "text": Dialogue.ui("menu_quit")},
	]


## Сложность меняется прямо в игре (←/→ или Enter по кругу); в ячейку попадёт при следующем отдыхе.
## Здоровье уже встреченных врагов не меняется — только тех, кто появится после.
func _on_adjusted(id: String, dir: int) -> void:
	if id != "difficulty":
		return
	Game.set_difficulty(wrapi(Game.difficulty + dir, 0, Game.DIFFICULTIES.size()))
	_menu.set_items(_items(), true)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	var m := int(Game.play_time / 60.0)
	_time.text = Dialogue.ui("pause_play_time", {"time": "%d:%02d" % [m / 60, m % 60]})
	_menu.selected = 0
	_menu.set_items(_items())
	_menu.visible = true
	_settings.visible = false
	_root.visible = true
	get_tree().paused = true


func close() -> void:
	_root.visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if _root.visible or not event.is_action_pressed(&"pause"):
		return
	if get_tree().get_first_node_in_group("world") == null:
		return
	if Dialogue.is_active() or Game.is_input_locked():
		return
	get_viewport().set_input_as_handled()
	open()


func _on_chosen(id: String) -> void:
	match id:
		"resume":
			close()
		"difficulty":
			_on_adjusted("difficulty", 1)
		"settings":
			_menu.visible = false
			_settings.visible = true
			_settings.refresh()
		"title":
			close()
			Flow.to_title()
		"quit":
			get_tree().quit()
