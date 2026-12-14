extends Node
## Главное меню: Продолжить (последняя ячейка) / Загрузить (три ячейки) / Новая игра
## (сложность → ячейка) / Настройки / Выход.
## Фон — зал Храма (временно, пока нет отдельного арта титульного экрана).

const MENU_MUSIC := "res://assets/audio/music/Main Menu.mp3"

var _main: MenuList
var _settings: SettingsPanel
var _slots: SaveSlots
var _slots_title: Label
var _diff: MenuList
var _diff_desc: Label
var _new_difficulty := Game.DIFFICULTY_NORMAL


func _ready() -> void:
	get_tree().paused = false
	Game.set_ui_hidden(false)
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/sprites/backgrounds/temple_hall/far.png")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.55, 0.55, 0.65)
	layer.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 28)
	layer.add_child(col)
	var title := Label.new()
	title.text = Dialogue.ui("title")
	title.add_theme_font_override("font", Fonts.title_spaced())
	title.add_theme_font_size_override("font_size", Fonts.SIZE_TITLE_HUGE)
	title.add_theme_color_override("font_color", Color("b89b5e"))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	_main = MenuList.new()
	_main.font = Fonts.quote_bold()
	_main.font_size = 17
	col.add_child(_main)
	_main.chosen.connect(_on_chosen)
	_settings = SettingsPanel.new()
	_settings.visible = false
	col.add_child(_settings)
	_settings.back.connect(_show_main)

	_slots_title = Label.new()
	_slots_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Fonts.apply(_slots_title, Fonts.quote_bold(), 17, Fonts.GOLD)
	col.add_child(_slots_title)
	_slots = SaveSlots.new()
	col.add_child(_slots)
	_slots.chosen.connect(_on_slot)
	_slots.back.connect(_slots_back)

	_diff = MenuList.new()
	_diff.font = Fonts.quote_bold()
	_diff.font_size = 17
	col.add_child(_diff)
	_diff.chosen.connect(_on_difficulty)
	_diff.back.connect(_show_main)
	_diff_desc = Label.new()
	_diff_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diff_desc.custom_minimum_size = Vector2(420, 34)
	_diff_desc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Fonts.apply(_diff_desc, Fonts.ui(), Fonts.SIZE_UI, Fonts.ASH)
	col.add_child(_diff_desc)
	_show_main()
	# Не через data/music.json: иначе тема меню стала бы «музыкой области» для комнат без записи.
	Audio.MUSIC["main_menu"] = MENU_MUSIC
	Audio.play_track("main_menu", 1.5)

	var hint := Label.new()
	hint.text = "%s/%s — ходить · %s — прыжок · %s — удар · %s — действие · %s — карта · %s — дневник · %s — пауза" % [
		Game.key_name(&"move_left"), Game.key_name(&"move_right"), Game.key_name(&"jump"),
		Game.key_name(&"attack"), Game.key_name(&"interact"), Game.key_name(&"map"),
		Game.key_name(&"journal"), Game.key_name(&"pause")]
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62, 0.7))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func _show_only(c: Control) -> void:
	for x in [_main, _settings, _slots, _slots_title, _diff, _diff_desc]:
		x.visible = x == c
	if c == _slots:
		_slots_title.visible = true
	elif c == _diff:
		_diff_desc.visible = true
		_slots_title.visible = true
		_slots_title.text = Dialogue.ui("difficulty_title")


func _show_main() -> void:
	_show_only(_main)
	var items: Array = []
	if Game.has_save():
		items.append({"id": "continue", "text": Dialogue.ui("menu_continue")})
		items.append({"id": "load", "text": Dialogue.ui("menu_load")})
	items.append({"id": "new", "text": Dialogue.ui("menu_new_game")})
	items.append({"id": "settings", "text": Dialogue.ui("menu_settings")})
	items.append({"id": "quit", "text": Dialogue.ui("menu_quit")})
	_main.set_items(items)


func _on_chosen(id: String) -> void:
	match id:
		"continue":
			_load(Game.latest_slot())
		"load":
			_slots.mode = "load"
			_slots_title.text = Dialogue.ui("slots_title_load")
			_show_only(_slots)
			_slots.refresh()
			_slots.select(Game.latest_slot())
		"new":
			var items: Array = []
			for i in Game.DIFFICULTIES.size():
				items.append({"id": str(i), "text": Game.difficulty_name(i)})
			_show_only(_diff)
			_diff.set_items(items)
			_diff.selected = Game.DIFFICULTY_NORMAL
			_diff.set_items(items, true)
		"settings":
			_show_only(_settings)
			_settings.refresh()
		"quit":
			get_tree().quit()


func _process(_delta: float) -> void:
	if _diff and _diff.visible and not _diff.items.is_empty():
		var key := String(Game.DIFFICULTIES[_diff.selected]["desc"])
		var t := Dialogue.ui(key)
		if _diff_desc.text != t:
			_diff_desc.text = t


func _on_difficulty(id: String) -> void:
	_new_difficulty = int(id)
	_slots.mode = "new"
	_slots_title.text = Dialogue.ui("slots_title_new")
	_show_only(_slots)
	_slots.refresh()
	# Первая пустая ячейка, а если все заняты — I.
	var pick := 1
	for i in range(Game.SLOT_COUNT, 0, -1):
		if not Game.has_save(i):
			pick = i
	_slots.select(pick)


func _on_slot(slot: int) -> void:
	if _slots.mode == "load":
		_load(slot)
		return
	Audio.stop_music(1.0)
	Game.set_difficulty(_new_difficulty)
	Game.current_slot = slot
	Flow.start_intro()


func _slots_back() -> void:
	if _slots.mode == "new":
		_on_chosen("new")
	else:
		_show_main()


func _load(slot: int) -> void:
	if Game.load_game(slot):
		Audio.stop_music(1.0)
		Flow.resume(Game.saved_flow_step)
