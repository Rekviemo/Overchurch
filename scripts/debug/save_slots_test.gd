extends Node
## Проверка сложности и трёх ячеек сохранения. Перезаписывает user://save_1..3.json —
## запускать с резервной копией. Печатает SLOTS DONE ok|fail.
##   godot --path . res://scenes/debug/save_slots_test.tscn -- shots=/dir   (кадры — только с окном)

var _fail := 0
var _dir := ""


func _check(cond: bool, what: String) -> void:
	print("SLOTS %s %s" % ["ok  " if cond else "FAIL", what])
	if not cond:
		_fail += 1


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	if _dir == "":
		return
	await _f(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "/" + tag + ".png")
	print("SHOT " + tag)


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _f(2)
	var up := InputEventAction.new()
	up.action = action
	Input.parse_input_event(up)
	await _f(2)


func _ready() -> void:
	# Сцена теста уйдёт при смене сцены — сам тест живёт отдельным узлом в корне.
	if not has_meta("runner"):
		var r: Node = (get_script() as GDScript).new()
		r.set_meta("runner", true)
		get_tree().root.add_child.call_deferred(r)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_dir)
	await _f(2)
	for i in range(1, Game.SLOT_COUNT + 1):
		Game.delete_slot(i)

	# --- сложность: урон, здоровье боссов, воск
	Game.set_difficulty(0)
	var seq: Array = []
	for i in 4:
		seq.append(Game.scale_damage(1))
	_check(seq == [1, 0, 1, 0], "лёгкая: урон 1 → %s" % [seq])
	_check(Game.boss_hp(30) == 21, "лёгкая: босс 30 → %d" % Game.boss_hp(30))
	Game.set_difficulty(2)
	seq = []
	for i in 4:
		seq.append(Game.scale_damage(1))
	_check(seq == [2, 1, 2, 1], "трудная: урон 1 → %s" % [seq])
	_check(Game.boss_hp(30) == 42, "трудная: босс 30 → %d" % Game.boss_hp(30))
	Game.set_wax(0)
	for i in 10:
		Game.gain_wax(1)
	_check(Game.wax == 6, "трудная: 10 попаданий → воска %d" % Game.wax)
	Game.set_difficulty(3)
	_check(Game.scale_damage(1) == 2 and Game.scale_damage(2) == 4, "кошмар: урон ×2")
	Game.set_difficulty(1)
	_check(Game.scale_damage(1) == 1 and Game.boss_hp(30) == 30, "обычная без изменений")

	# --- ячейки
	Game.new_game()
	Game.set_difficulty(0)
	Game.current_location = "lantern_village"
	Game.play_time = 125.0
	Game.save_game(1)
	await get_tree().create_timer(1.1).timeout
	Game.set_difficulty(2)
	Game.current_location = "lower_galleries"
	Game.play_time = 3725.0
	Game.break_seal(&"order")
	Game.save_game(3)
	_check(Game.has_save(1) and not Game.has_save(2) and Game.has_save(3), "файлы ячеек 1 и 3")
	_check(Game.latest_slot() == 3, "последняя ячейка = 3 (%d)" % Game.latest_slot())
	_check(Game.load_game(1) and Game.difficulty == 0 and Game.current_slot == 1, "загрузка 1: лёгкая")
	_check(Game.load_game() and Game.difficulty == 2 and Game.current_slot == 3, "Продолжить → 3: трудная")
	var info := Game.slot_info(3)
	_check(info.get("location") == "lower_galleries" and int(info.get("seals")) == 1, "подпись ячейки 3: %s" % info)

	# --- меню: «Загрузить» и новая игра
	Game.change_scene("res://scenes/main/main.tscn")
	await _f(20)
	var main := get_tree().current_scene
	main._on_chosen("load")
	await _shot("menu_load")
	main._on_chosen("new")
	await _shot("menu_difficulty")
	main._on_difficulty("3")
	await _shot("menu_new_slot")
	_check(main._slots.selected == 2, "новая игра: выбрана пустая ячейка II (%d)" % main._slots.selected)

	# --- место отдыха: иконки, сохранение в ячейку 2
	Game.load_game(3)
	Game.set_health(1)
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
	var rest: Node = null
	for n in w.room.get_children():
		if n.get_script() == preload("res://scripts/world/entities/rest_point.gd"):
			rest = n
	_check(rest != null, "место отдыха в посёлке")
	if rest:
		w.player.global_position = rest.global_position
		await _f(4)
		rest.interact(w.player)
		await _f(4)
		_check(Game.health == Game.max_health, "отдых лечит (%d/%d)" % [Game.health, Game.max_health])
		_check(get_tree().paused and Game.is_input_locked(), "окно ячеек: пауза и ввод заблокирован")
		await _shot("rest_slots")
		await _press(&"ui_left")
		await _press(&"ui_accept")
		await get_tree().create_timer(0.5).timeout
		_check(Game.has_save(2) and Game.current_slot == 2, "отдых → сохранено в ячейку 2")
		_check(not get_tree().paused and not Game.is_input_locked(), "окно закрыто, игра идёт (%s)" % [Game._locks.keys()])
		await _shot("rest_toast")

	print("SLOTS DONE %s (%d fail)" % ["ok" if _fail == 0 else "fail", _fail])
	get_tree().quit()
