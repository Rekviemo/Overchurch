extends Node
## Главное меню: Новая игра / Продолжить (если есть сохранение) / Настройки / Выход.
## Фон — зал Храма (временно, пока нет отдельного арта титульного экрана).

const MENU_MUSIC := "res://assets/audio/music/Main Menu.mp3"

var _main: MenuList
var _settings: SettingsPanel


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


func _show_main() -> void:
	_settings.visible = false
	_main.visible = true
	var items: Array = []
	if Game.has_save():
		items.append({"id": "continue", "text": Dialogue.ui("menu_continue")})
	items.append({"id": "new", "text": Dialogue.ui("menu_new_game")})
	items.append({"id": "settings", "text": Dialogue.ui("menu_settings")})
	items.append({"id": "quit", "text": Dialogue.ui("menu_quit")})
	_main.set_items(items)


func _on_chosen(id: String) -> void:
	match id:
		"continue":
			if Game.load_game():
				Audio.stop_music(1.0)
				Flow.resume(Game.saved_flow_step)
		"new":
			Audio.stop_music(1.0)
			Flow.start_intro()
		"settings":
			_main.visible = false
			_settings.visible = true
			_settings.refresh()
		"quit":
			get_tree().quit()
