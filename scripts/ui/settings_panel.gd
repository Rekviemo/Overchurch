class_name SettingsPanel
extends MenuList
## Пункты настроек: влево/вправо меняют значение, «Назад» или pause — выход (сигнал back).


## Экран «Управление»: список действий с клавишами; выбрать — нажать новую клавишу.
var _controls := false
var _capturing: StringName = &""
var _note := ""            # строка-пояснение после переназначения (обмен, занятая клавиша)


func _ready() -> void:
	super._ready()
	adjusted.connect(_on_adjusted)
	chosen.connect(_on_chosen)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	# В экране управления «назад» возвращает в настройки, а не закрывает их.
	if _controls and is_visible_in_tree() and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		_controls = false
		refresh()
		return
	super._unhandled_input(event)


func refresh() -> void:
	if _controls:
		_refresh_controls()
		return
	set_items([
		{"id": "music", "text": "%s: %d%%" % [Dialogue.ui("settings_music_volume"), Settings.music_volume * 10]},
		{"id": "sfx", "text": "%s: %d%%" % [Dialogue.ui("settings_sfx_volume"), Settings.sfx_volume * 10]},
		{"id": "fullscreen", "text": "%s: %s" % [Dialogue.ui("settings_fullscreen"),
				Dialogue.ui("menu_yes") if Settings.fullscreen else Dialogue.ui("menu_no")]},
		{"id": "controls", "text": Dialogue.ui("settings_controls")},
		{"id": "back", "text": Dialogue.ui("menu_back")},
	], true)


func _refresh_controls() -> void:
	var list: Array = []
	list.append({"id": "preset", "text": "%s:  ‹ %s ›" % [Dialogue.ui("controls_preset"),
		Dialogue.ui("controls_preset_" + Settings.preset)]})
	for a in Game.ACTION_ORDER:
		var key := Dialogue.ui("controls_press") if a == _capturing else Game.key_name(a)
		list.append({"id": "act:" + String(a), "text": "%s:  %s" % [Dialogue.ui("action_" + String(a)), key]})
	list.append({"id": "mouse", "text": Dialogue.ui("controls_mouse")})
	list.append({"id": "reset", "text": Dialogue.ui("controls_reset")})
	list.append({"id": "controls_back", "text": Dialogue.ui("menu_back")})
	if _note != "":
		list.append({"id": "note", "text": _note})
	set_items(list, true)


func _input(event: InputEvent) -> void:
	if _capturing == &"" or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		_capturing = &""   # клик мышью — отмена
		refresh()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var k := (event as InputEventKey).physical_keycode
		_note = ""
		if k != KEY_ESCAPE:
			var r := Game.rebind(_capturing, k)
			if r == &"reserved":
				_note = Dialogue.ui("controls_reserved", {"key": OS.get_keycode_string(k)})
			elif r != &"":
				_note = Dialogue.ui("controls_swapped", {"key": OS.get_keycode_string(k),
					"other": Dialogue.ui("action_" + String(r)), "old": Game.key_name(r)})
		_capturing = &""
		refresh()


func _on_adjusted(id: String, dir: int) -> void:
	match id:
		"music":
			Settings.music_volume = clampi(Settings.music_volume + dir, 0, Settings.STEPS)
		"sfx":
			Settings.sfx_volume = clampi(Settings.sfx_volume + dir, 0, Settings.STEPS)
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
		"preset":
			var i := Game.PRESET_ORDER.find(Settings.preset)
			Game.set_preset(Game.PRESET_ORDER[(i + dir + Game.PRESET_ORDER.size()) % Game.PRESET_ORDER.size()])
			_note = ""
			refresh()
			return
		_:
			return
	Settings.apply()
	Settings.save()
	refresh()


func _on_chosen(id: String) -> void:
	if id.begins_with("act:"):
		_capturing = StringName(id.substr(4))
		_note = ""
		refresh()
		return
	match id:
		"note", "mouse":
			return
		"preset", "music", "sfx":
			_on_adjusted(id, 1)
			return
		"controls":
			_controls = true
			refresh()
			return
		"controls_back":
			_controls = false
			refresh()
			return
		"reset":
			Game.reset_controls()
			_note = ""
			refresh()
			return
	if id == "back":
		back.emit()
	elif id == "fullscreen":
		_on_adjusted(id, 1)
