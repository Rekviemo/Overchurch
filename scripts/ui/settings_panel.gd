class_name SettingsPanel
extends MenuList
## Пункты настроек: влево/вправо меняют значение, «Назад» или pause — выход (сигнал back).


func _ready() -> void:
	super._ready()
	adjusted.connect(_on_adjusted)
	chosen.connect(_on_chosen)
	refresh()


func refresh() -> void:
	set_items([
		{"id": "music", "text": "%s: %d%%" % [Dialogue.ui("settings_music_volume"), Settings.music_volume * 10]},
		{"id": "sfx", "text": "%s: %d%%" % [Dialogue.ui("settings_sfx_volume"), Settings.sfx_volume * 10]},
		{"id": "fullscreen", "text": "%s: %s" % [Dialogue.ui("settings_fullscreen"),
				Dialogue.ui("menu_yes") if Settings.fullscreen else Dialogue.ui("menu_no")]},
		{"id": "back", "text": Dialogue.ui("menu_back")},
	], true)


func _on_adjusted(id: String, dir: int) -> void:
	match id:
		"music":
			Settings.music_volume = clampi(Settings.music_volume + dir, 0, Settings.STEPS)
		"sfx":
			Settings.sfx_volume = clampi(Settings.sfx_volume + dir, 0, Settings.STEPS)
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
		_:
			return
	Settings.apply()
	Settings.save()
	refresh()


func _on_chosen(id: String) -> void:
	if id == "back":
		back.emit()
	elif id == "fullscreen":
		_on_adjusted(id, 1)
