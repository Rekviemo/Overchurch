extends Node
## Снимки интерфейса для проверки вида: карта, дневник, пауза/настройки, диалог —
## в окне и во весь экран. Сохраняется кадр игры (640×360) в user://shots/.
## Сохранение игрока не трогает (новая игра, без записи).
## godot --path . res://scenes/debug/ui_shots.tscn   (только с окном)

var _dir := ""


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _f(8)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_dir + "/" + tag + "_frame.png")
	print("SHOT %s window=%s viewport=%s" % [tag, DisplayServer.window_get_size(), get_viewport().get_visible_rect().size])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute("user://shots")
	_dir = ProjectSettings.globalize_path("user://shots")
	await _f(2)
	Game.new_game()
	for rid in ["lantern_village", "lower_galleries", "church_court", "cistern_halls"]:
		Game.set_flag(StringName("visited_" + rid))
	Game.change_scene("res://scenes/rooms/test_room.tscn")
	await _f(20)
	var w := get_tree().get_first_node_in_group("world") as World
	w._load_room("lantern_village", "default")
	await _f(10)
	for i in 300:
		if not Dialogue.is_active():
			break
		Dialogue.advance(0)
		await _f(2)
	for mode in ["window", "fullscreen"]:
		w = get_tree().get_first_node_in_group("world") as World
		if w == null or not is_instance_valid(w):
			print("SHOT ERROR: мира нет перед режимом " + mode)
			break
		if mode == "fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await _f(30)
		await _shot(mode + "_game")
		# Карта.
		var ev := InputEventAction.new()
		ev.action = &"map"
		ev.pressed = true
		Input.parse_input_event(ev)
		await _f(3)
		var up := InputEventAction.new()
		up.action = &"map"
		Input.parse_input_event(up)
		await _shot(mode + "_map")
		print("SHOT map size=%s pos=%s" % [w._map.size, w._map.position])
		w._close_map()
		# Дневник.
		Journal.open()
		await _shot(mode + "_journal")
		Journal.close()
		# Пауза.
		PauseMenu.open()
		await _shot(mode + "_pause")
		PauseMenu._on_chosen("settings")
		await _shot(mode + "_settings")
		var sp: Node = PauseMenu.get("_settings")
		sp.call("_on_chosen", "controls")
		await _shot(mode + "_controls")
		for k in 14:
			sp.set("selected", k)
			sp.call("_render")
		await _shot(mode + "_controls_end")
		sp.call("_on_chosen", "controls_back")
		PauseMenu.close()
		await _f(5)
		# Диалог.
		# Обычная реплика жителя: без событий сцены (концовки и т.п. сменили бы сцену).
		Dialogue.start("part1_bark_woman")
		await _f(60)
		await _shot(mode + "_dialogue")
		for i in 300:
			if not Dialogue.is_active():
				break
			Dialogue.advance(0)
			await _f(2)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	print("SHOTS DONE in " + _dir)
	get_tree().quit()
