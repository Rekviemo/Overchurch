extends Node
## Автопрогон сюжета без рук (тред интеграции). Запуск:
##   godot --headless --path . res://scenes/debug/story_test.tscn
## Части:
##  1) все диалоги по всем веткам выбора (зависания, обрывы, ошибки событий);
##  2) этапы Flow: пролог → Sacred Space → порог → часть I грузятся по очереди;
##  3) боссы: Хранитель колокольни, Архивариус, Певчий (бой и мирный путь) — победа,
##     печать, босс не возвращается после перезахода;
##  4) финал «Выход»: испытание → эпилог → титры; три другие концовки до титров;
##  5) сохранение и загрузка.
## Печатает строки "STORY FAIL ..." и в конце "STORY DONE ok=N fail=M".
## Сохранение игрока перезаписывается: запускать с резервной копией user://save.json.

## Сцена story_test.tscn только кладёт этот узел в корень дерева, чтобы он пережил смену сцен.

var ok := 0
var fail := 0


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_speed(3.0)
	await _run_all()


## Ускорение времени; шаг физики остаётся 1/60 игровой секунды, чтобы ничего не проваливалось.
func _speed(k: float) -> void:
	Engine.time_scale = k
	Engine.physics_ticks_per_second = int(60 * maxf(k, 1.0))
	Engine.max_physics_steps_per_frame = 64


func _check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
		print("STORY ok   ", what)
	else:
		fail += 1
		print("STORY FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, false).timeout


func _run_all() -> void:
	var t0 := Time.get_ticks_msec()
	await _dialogue_sweep()
	await _flow_steps()
	await _boss_tests()
	await _ending_tests()
	await _save_load()
	await _enemy_tests()
	await _swap_tests()
	await _map_tests()
	await _passage_tests()
	print("STORY DONE ok=%d fail=%d (%.0f s)" % [ok, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	_speed(1.0)
	get_tree().quit()


# ------------------------------------------------------------------ автоответчик

## Политика выбора: путь индексов (для перебора) или флаг, который надо поставить.
var _path: Array = []
var _path_pos := 0
var _branching: Array = []   # сколько вариантов было на каждом шаге
var _prefer_flags: Array = []
var _lines_seen := 0
var _answering := false


func _start_answering() -> void:
	_answering = true
	if not Dialogue.line_shown.is_connected(_on_line):
		Dialogue.line_shown.connect(_on_line)


func _stop_answering() -> void:
	_answering = false


func _on_line(_line: Dictionary, choices: Array) -> void:
	if not _answering:
		return
	_lines_seen += 1
	var pick := -1
	if not choices.is_empty():
		_branching.append(choices.size())
		pick = 0
		if _path_pos < _path.size():
			pick = mini(int(_path[_path_pos]), choices.size() - 1)
		else:
			pick = _preferred(choices)
		_path_pos += 1
	_advance_later.call_deferred(pick)


func _preferred(choices: Array) -> int:
	for f in _prefer_flags:
		for i in choices.size():
			var c: Dictionary = choices[i]
			var sf: Variant = c.get("set_flag")
			var gt := String(c.get("goto", ""))
			if (sf is String and sf == f) or (sf is Array and f in sf) or gt == f:
				return i
	# В хабах вопросов идём по первому ещё не заданному, а «решение» — в конце.
	return 0


func _advance_later(pick: int) -> void:
	await get_tree().process_frame
	if Dialogue.is_active():
		Dialogue.advance(pick)


## Ждёт конца текущего диалога; true, если закончился сам.
func _wait_dialogue_end(limit_s: float = 40.0, untils: Array = []) -> bool:
	var t := 0.0
	var poked := 0.0
	while Dialogue.is_active():
		await _secs(0.1)
		t += 0.1
		poked += 0.1
		# Ожидание события сцены, которой нет в этом тесте: подтолкнём.
		if poked > 1.0 and Dialogue._busy:
			for u in untils:
				Dialogue.notify(String(u))
			poked = 0.0
		if t > limit_s or _lines_seen > 400:
			return false
	return true


# ------------------------------------------------------------------ 1. диалоги

func _dialogue_sweep() -> void:
	# Концовки и сцены в этой части не нужны: отключаем их реакции.
	if Dialogue.event_fired.is_connected(Endings._on_event):
		Dialogue.event_fired.disconnect(Endings._on_event)
	if Dialogue.dialogue_finished.is_connected(Endings._on_dialogue_finished):
		Dialogue.dialogue_finished.disconnect(Endings._on_dialogue_finished)
	_start_answering()
	var ids: Array[String] = []
	var untils := {}
	var dir := "res://data/text/%s/dialogues" % Dialogue.locale
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
			var d: Dictionary = Dialogue.get_dialogue(f.get_basename())
			for l in d.get("lines", []):
				for e in l.get("events", []):
					if String(e.get("type", "")) == "wait" and e.has("until"):
						untils[String(e["until"])] = true
	ids.sort()
	_speed(20.0)
	for id in ids:
		var paths := 0
		var bad := ""
		# Перебор ветвей: путь индексов, как одометр.
		var stack: Array = [[]]
		while not stack.is_empty() and paths < 24:
			var p: Array = stack.pop_back()
			Game.new_game()
			_path = p
			_path_pos = 0
			_branching = []
			_prefer_flags = []
			_lines_seen = 0
			Dialogue.start(id)
			var ended := await _wait_dialogue_end(30.0, untils.keys())
			paths += 1
			if not ended:
				bad = "не заканчивается на пути %s (реплик %d)" % [str(p), _lines_seen]
				Dialogue._finish()
				break
			# Новые ветки: на каждом шаге за пределами заданного пути — все варианты.
			for k in range(p.size(), _branching.size()):
				for c in range(1, _branching[k]):
					var np := p.duplicate()
					while np.size() < k:
						np.append(0)
					np.append(c)
					stack.append(np)
		_check(bad == "", "диалог %s (веток %d) %s" % [id, paths, bad])
	Game.unlock_input(&"dialogue")
	_speed(3.0)
	Dialogue.event_fired.connect(Endings._on_event)
	Dialogue.dialogue_finished.connect(Endings._on_dialogue_finished)


# ------------------------------------------------------------------ 2. этапы Flow

func _flow_steps() -> void:
	Flow.start_intro()
	for i in Flow.INTRO.size():
		await _frames(20)
		var cur := get_tree().current_scene
		var want := Flow.INTRO[Flow.current_step()] if Flow.current_step() < Flow.INTRO.size() else ""
		_check(cur != null and cur.scene_file_path == want, "этап Flow %d: %s" % [Flow.current_step(), want])
		await _secs(1.0)
		if Dialogue.is_active():
			Dialogue._finish()
		if i < Flow.INTRO.size() - 1:
			Flow.next()
	await _frames(10)
	Game.unlock_input(&"dialogue")


# ------------------------------------------------------------------ 3. боссы

var _ui_checked := false


func _world() -> World:
	var old: Node = get_tree().get_first_node_in_group("world")
	Game.change_scene("res://scenes/rooms/test_room.tscn")
	await _frames(10)
	# Ждём именно новый мир: старый может ещё доживать кадр, а новый — не успеть собраться.
	var w: World = null
	for i in 240:
		var n: Node = get_tree().get_first_node_in_group("world")
		if n != null and n != old and is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree():
			w = n as World
			break
		await _frames(1)
	if w == null:
		_check(false, "мир загрузился (test_room)")
		return null
	if not _ui_checked:
		# Если какой-то скрипт интерфейса не разобрался, World строит UI с ошибками — ловим это здесь.
		_ui_checked = true
		_check(w != null and w._map != null and w._fade != null and w._reader != null, "мир: интерфейс собран (карта, затемнение, окно писаний)")
		# Автозагрузки интерфейса: если скрипт не разобрался, узел есть, но без методов.
		for au in [["Journal", "hinted_rooms"], ["DialogueBox", "_on_line"], ["PauseMenu", "_ready"],
				["AreaTitle", "_ready"], ["RoomMusic", "boss_started"], ["Moments", "_on_event"]]:
			var n := get_node_or_null("/root/" + String(au[0]))
			_check(n != null and n.get_script() != null and n.has_method(String(au[1])), "автозагрузка %s со скриптом" % au[0])
	return w


func _god(on: bool) -> void:
	if on:
		Game.set_health(Game.max_health)


func _find(world: World, id: String) -> Node:
	for n in world.find_children(id, "", true, false):
		return n
	return null


func _player_to(world: World, x_cell: float, room_feet_y: float) -> void:
	world.player.global_position = Vector2(x_cell * WorldConst.TILE + 8, room_feet_y)
	world.player.velocity = Vector2.ZERO


func _boss_tests() -> void:
	await _boss_fight("bell_top", "warden", ["fight"], "order", "")
	await _boss_fight("archive_heart", "archivist", ["archivist_answer_right"], "memory", "")
	Game.new_game()
	await _boss_fight("singer_loft", "singer", ["singer_interrupted"], "time", "бой")
	await _singer_peace()


func _boss_fight(room: String, boss_id: String, prefer: Array, seal: String, tag: String) -> void:
	Game.new_game()   # снимает и блокировки ввода, оставшиеся от прошлых частей теста
	var w := await _world()
	if w == null:
		_check(false, "мир для %s" % room)
		return
	w._load_room(room, _first_spawn(room))
	await _frames(10)
	var boss := _find(w, boss_id)
	_check(boss != null, "%s: босс %s на месте" % [room, boss_id])
	if boss == null:
		return
	_prefer_flags = prefer
	_path = []
	_path_pos = 0
	_lines_seen = 0
	_start_answering()
	# Встаём за start_x: начинается диалог «до», затем бой.
	var feet: float = boss.global_position.y
	_player_to(w, float(boss.data.get("start_x", 10)) + 1.0, feet)
	var t := 0.0
	var hits := 0
	var won := false
	while t < 120.0:
		await _secs(0.1)
		t += 0.1
		_god(true)
		if Dialogue.is_active():
			continue
		var fighting := false
		if "stage" in boss:
			fighting = boss.stage == BossBase.Stage.FIGHT
			won = boss.stage == BossBase.Stage.DEAD or boss.stage == BossBase.Stage.GONE
		elif "state" in boss:
			var s: int = boss.state
			won = s == _bw(boss, "DEAD") or s == _bw(boss, "GONE")
			fighting = not won and s != _bw(boss, "WAIT") and s != _bw(boss, "INTRO")
		if won:
			break
		if fighting:
			boss.take_hit(1, boss.global_position + Vector2(-20, 0))
			hits += 1
		elif t > 3.0 and not fighting:
			# Не начался: подойти ещё раз.
			_player_to(w, float(boss.data.get("start_x", 10)) + 2.0, feet)
	_check(won, "%s %s: победа за %d ударов (%.0f с)" % [boss_id, tag, hits, t])
	# Диалог «после» и печать.
	await _secs(1.5)
	await _wait_dialogue_end(60.0)
	await _secs(2.0)
	_check(Game.is_seal_broken(StringName(seal)), "%s %s: печать %s сломана" % [boss_id, tag, seal])
	# Перезаход: босса нет или он не боеспособен.
	w._load_room(room, _first_spawn(room))
	await _frames(10)
	var again := _find(w, boss_id)
	var gone: bool = again == null or not again.visible
	if again and "stage" in again:
		gone = gone or again.stage == BossBase.Stage.GONE
	elif again and "state" in again:
		gone = gone or again.state == _bw(again, "GONE")
	_check(gone, "%s %s: после победы не возвращается" % [boss_id, tag])


func _singer_peace() -> void:
	Game.new_game()
	var w := await _world()
	w._load_room("singer_loft", _first_spawn("singer_loft"))
	await _frames(10)
	var boss := _find(w, "singer")
	_prefer_flags = ["singer_let_finish"]
	_path = []
	_path_pos = 0
	_lines_seen = 0
	_start_answering()
	_player_to(w, float(boss.data.get("start_x", 10)) + 1.0, boss.global_position.y)
	await _secs(1.0)
	var ended := await _wait_dialogue_end(60.0)
	_check(ended, "певчий мирно: диалог закончился")
	# «Допой» — песня-испытание; здесь её укорачиваем и не даём путнику погибнуть.
	_check(bool(boss.get("_vigil")), "певчий мирно: началась последняя песня")
	boss.set("_vigil_total", 3.0)
	for i in 60 * 6:
		Game.set_health(Game.max_health)
		await _frames(1)
		if Dialogue.is_active():
			break
	var ended2 := await _wait_dialogue_end(60.0)
	await _secs(3.0)
	_check(ended2, "певчий мирно: после песни диалог закончился")
	_check(Game.is_seal_broken(&"time"), "певчий мирно: печать Времени сломана")
	_check(not Game.has_flag(&"singer_fight"), "певчий мирно: боя не было")
	w._load_room("singer_loft", _first_spawn("singer_loft"))
	await _frames(10)
	var again := _find(w, "singer")
	_check(again == null or again.stage == BossBase.Stage.GONE, "певчий мирно: после печати не возвращается")


## Значение enum S у Хранителя колокольни.
func _bw(boss: Node, name: String) -> int:
	return int(boss.get_script().get_script_constant_map()["S"][name])


func _first_spawn(room: String) -> String:
	var d := Room.load_data(room)
	for e in d.get("entities", []):
		if String(e.get("type", "")) == "spawn":
			return String(e["id"])
	return "default"


# ------------------------------------------------------------------ 4. концовки

func _prepare_finale() -> void:
	Game.new_game()
	for s in [&"order", &"memory", &"time"]:
		Game.break_seal(s)
	for f in ["k_who", "k_why", "k_them", "k_other", "ending_liberation_known", "ending_last_page_known"]:
		Game.set_flag(StringName(f), false)
	Game.set_flag(&"ending_liberation_known")
	Game.set_flag(&"ending_last_page_known")


func _ending_tests() -> void:
	# goto-метки решения в part4_01_keeper_exit: exit, keeper, liberation, lastpage.
	for ending in ["keeper", "liberation", "lastpage", "exit"]:
		_prepare_finale()
		var w := await _world()
		w._load_room("the_exit", _first_spawn("the_exit"))
		await _frames(10)
		# Хаб вопросов: сначала все вопросы (по первому доступному), затем «Я решил» и концовка.
		_prefer_flags = ["k_who", "k_why", "k_them", "k_other", "decide", ending]
		_path = []
		_path_pos = 0
		_lines_seen = 0
		_start_answering()
		Dialogue.start("part4_01_keeper_exit")
		var t := 0.0
		var credits := false
		while t < 180.0:
			await _secs(0.25)
			t += 0.25
			_god(true)
			var cur := get_tree().current_scene
			if cur and cur.scene_file_path == Endings.CREDITS_SCENE:
				credits = true
				break
		_check(credits, "концовка %s: дошли до титров за %.0f с" % [ending, t])
		var flag: String = {"keeper": "ending_keeper_chosen", "liberation": "ending_liberation_chosen",
			"lastpage": "ending_last_page_chosen", "exit": "final_trial_done"}[ending]
		_check(Game.has_flag(StringName(flag)), "концовка %s: флаг %s" % [ending, flag])
		if Dialogue.is_active():
			Dialogue._finish()
		await _secs(1.0)


# ------------------------------------------------------------------ 5. сохранение

func _save_load() -> void:
	Game.new_game()
	Game.break_seal(&"order")
	Game.set_flag(&"story_test_marker")
	Game.give_item(&"bread")
	Game.respawn_room = "church_court"
	Game.save_game()
	Game.new_game()
	_check(not Game.has_flag(&"story_test_marker"), "новая игра очищает флаги")
	Game.load_game()
	_check(Game.has_flag(&"story_test_marker"), "загрузка: флаг на месте")
	_check(Game.is_seal_broken(&"order"), "загрузка: печать на месте")
	_check(Game.has_item(&"bread"), "загрузка: предмет на месте")
	_check(Game.respawn_room == "church_court", "загрузка: комната возрождения")
	# Метки карты сохраняются.
	Game.map_markers = [{"x": 1.5, "y": -2.0, "kind": 2}]
	Game.save_game()
	Game.new_game()
	Game.load_game()
	_check(Game.map_markers.size() == 1 and int(Game.map_markers[0]["kind"]) == 2, "загрузка: метки карты")
	# Дневник: цель появляется по флагу и отмечает комнату, выполнение снимает отметку.
	Game.new_game()
	Game.set_flag(&"knows_tower_path")
	_check("bell_tower" in Journal.hinted_rooms(), "дневник: цель «Колокол» отмечает колокольню")
	Game.break_seal(&"order")
	Game.set_flag(&"seal_order_broken")
	_check(not "bell_tower" in Journal.hinted_rooms(), "дневник: после Колокола отметка снята")
	# Управление: раскладки, переназначение с обменом, запрет клавиш меню, сброс.
	var was_preset := Settings.preset
	Game.set_preset("right_hand")
	_check(Game.key_name(&"jump") == "Z" and Game.key_name(&"interact") == "C", "управление: раскладка «правая рука»")
	Game.rebind(&"attack", KEY_Z)
	_check(Game.key_name(&"attack") == "Z" and Game.key_name(&"jump") == "X", "управление: обмен клавишами Z/X")
	_check(Game.rebind(&"move_down", KEY_ENTER) == &"reserved" and Game.key_name(&"move_down") == "Down",
		"управление: Enter занять нельзя")
	Game.reset_controls()
	_check(Game.key_name(&"jump") == "Z" and Game.key_name(&"attack") == "X", "управление: сброс")
	Game.set_preset("classic")
	_check(Game.key_name(&"move_left") == "A" and Game.key_name(&"interact") == "E", "управление: классическая раскладка")
	var has_mouse := false
	for ev in InputMap.action_get_events(&"attack"):
		has_mouse = has_mouse or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT)
	_check(has_mouse, "управление: ЛКМ — удар")
	_check(InputMap.has_action(&"ui_accept") and InputMap.has_action(&"ui_cancel"), "меню: ui_accept/ui_cancel есть")
	Game.set_preset(was_preset)


# ------------------------------------------------------------------ 6. рядовые враги

const ENEMY_TYPES := ["enemy_walker", "enemy_floater", "acolyte", "drowned", "bell_bearer", "scribe", "candle_wisp"]


## Каждый враг каждой комнаты: путник рядом 2 с (враг замечает и атакует), затем удары до смерти.
func _enemy_tests() -> void:
	Game.new_game()
	var w := await _world()
	var ids: Array[String] = []
	for f in DirAccess.get_files_at(Room.ROOMS_DIR):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	for rid in ids:
		var d := Room.load_data(rid)
		var enemies: Array = []
		for e in d.get("entities", []):
			if String(e.get("type", "")) in ENEMY_TYPES:
				enemies.append(e)
		if enemies.is_empty():
			continue
		if not is_instance_valid(w):
			w = await _world()
			if w == null:
				return
		w._load_room(rid, _first_spawn(rid))
		await _frames(10)
		for e in enemies:
			var n := _find(w, String(e["id"]))
			if n == null:
				_check(false, "%s/%s: враг не создан" % [rid, e["id"]])
				continue
			var at: Vector2 = n.body.global_position if "body" in n and n.body else n.global_position
			w.player.global_position = at + Vector2(-40, 0)
			w.player.velocity = Vector2.ZERO
			for i in 20:
				await _secs(0.1)
				_god(true)
			var hits := 0
			while hits < 20 and is_instance_valid(n) and not _enemy_dead(n):
				var pos: Vector2 = n.body.global_position if "body" in n and n.body else n.global_position
				n.take_hit(1, pos + Vector2(-20, 0))
				hits += 1
				for i in 4:
					await _secs(0.1)
					_god(true)
			_check(not is_instance_valid(n) or _enemy_dead(n),
				"%s/%s (%s): побеждён за %d ударов" % [rid, e["id"], e["type"], hits])


func _enemy_dead(n: Node) -> bool:
	if "_dead" in n:
		return bool(n._dead)
	if "hp" in n:
		return int(n.hp) <= 0
	return false


# ------------------------------------------------------------------ 7. смена NPC по флагу

## Сущность, у которой погасло условие, должна исчезнуть, а не остаться дублем рядом со сменщицей.
func _swap_tests() -> void:
	for c in [["church_evening", "keeper", "keeper_after", "supper_done"],
			["threshold", "tessa", "tessa_waits", "tessa_guides"]]:
		Game.new_game()
		var w := await _world()
		w._load_room(c[0], _first_spawn(c[0]))
		await _frames(10)
		var old := _find(w, c[1])
		var neu := _find(w, c[2])
		_check(old != null and old.visible and neu != null and not neu.visible, "%s: до флага виден только %s" % [c[0], c[1]])
		Game.set_flag(StringName(c[3]))
		await _secs(1.5)
		_check(old != null and not old.visible, "%s: после %s %s исчез" % [c[0], c[3], c[1]])
		_check(neu != null and neu.visible, "%s: после %s %s появился" % [c[0], c[3], c[2]])


# ------------------------------------------------------------------ 8. карта

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


## Карта открывается и закрывается в разных комнатах и раскладках, метки ставятся, игра не встаёт.
func _map_tests() -> void:
	for preset in Game.PRESET_ORDER:
		Game.new_game()
		Game.set_preset(preset)
		for rid in ["threshold", "lantern_village", "archive_halls", "the_exit"]:
			Game.set_flag(StringName("visited_" + rid))
		Game.set_flag(&"knows_tower_path")
		var w := await _world()
		for rid in ["threshold", "lantern_village", "archive_halls"]:
			w._load_room(rid, _first_spawn(rid))
			await _frames(10)
			# Сцена при входе (диалог-триггер) законно запирает ввод — доигрываем её.
			for i in 300:
				if not Dialogue.is_active():
					break
				Dialogue.advance(0)
				await _frames(2)
			await _frames(5)
			var locks_before: Array = Game._locks.keys()
			var t0 := Time.get_ticks_msec()
			await _press(&"map")
			await _frames(30)
			var ms := Time.get_ticks_msec() - t0
			_check(w._map.visible and Game.is_input_locked(), "%s/%s: карта открылась (замки до: %s)" % [preset, rid, locks_before])
			_check(w.room.process_mode == Node.PROCESS_MODE_DISABLED, "%s/%s: мир стоит, пока открыта карта" % [preset, rid])
			_check(ms < 3000, "%s/%s: 30 кадров с картой за %d мс" % [preset, rid, ms])
			await _press(&"move_right")
			await _press(&"interact")
			_check(Game.map_markers.size() >= 1, "%s/%s: метка поставлена" % [preset, rid])
			await _press(&"interact")
			await _press(&"map")
			_check(not w._map.visible and not Game.is_input_locked() and w.room.process_mode == Node.PROCESS_MODE_INHERIT,
				"%s/%s: карта закрылась, управление вернулось" % [preset, rid])
			# Esc тоже закрывает.
			await _press(&"map")
			if w._map.visible:
				await _press(&"ui_cancel")
			_check(not w._map.visible and not Game.is_input_locked(), "%s/%s: Esc закрывает карту" % [preset, rid])
		Game.map_markers.clear()
	Game.set_preset("classic")


# ------------------------------------------------------------------ 9. проходы
## Спуск в галереи из посёлка: кнопкой «Действие», стрелкой вниз и вверх, в обеих раскладках.
func _passage_tests() -> void:
	for preset in Game.PRESET_ORDER:
		for key in [&"interact", &"move_down", &"move_up"]:
			Game.new_game()
			Game.set_preset(preset)
			Game.set_flag(&"visited_lantern_village")
			var w := await _world()
			w._load_room("lantern_village", "from_galleries")
			await _frames(20)
			for i in 300:
				if not Dialogue.is_active():
					break
				Dialogue.advance(0)
				await _frames(2)
			await _frames(10)
			await _press(key)
			for i in 120:
				if w.room and w.room.room_id == "lower_galleries" and not Game.is_input_locked():
					break
				await _frames(2)
			_check(w.room != null and w.room.room_id == "lower_galleries",
				"%s/%s: из посёлка в галереи (комната: %s, замки: %s)" % [preset, key, w.room.room_id if w.room else "-", Game._locks.keys()])
	Game.set_preset("classic")
