extends Node
## Тексты из data/text/<язык>/ и проигрывание диалогов. Формат — data/text/README.md.
##   Dialogue.start("prologue_02_door")  — диалог (окно: scenes/ui/dialogue_box.tscn)
##   Dialogue.inspect("church_table")    — осмотр объекта (inspect.json, с вариантами _after_<флаг>)
##   Dialogue.ui("item_received", {"item": "Хлеб"}) — строка интерфейса с подстановкой
##   Dialogue.scripture("scr_blank_morning") — писание (text учитывает after_seal)
##   Dialogue.item("bread"), Dialogue.location("wasteland")
##
## События реплик (events) sfx, play_music/stop_music, give_item/take_item, break_seal, hide_ui/show_ui, wait, fade
## выполняются здесь. Остальные (camera, scene и неизвестные) уходят в сигнал event_fired —
## их обрабатывает текущая сцена. Сцена сообщает об окончании своего действия через notify("имя"),
## что продолжает событие wait {"until": "имя"}.

signal dialogue_started(id: String)
## choices — только видимые варианты (условия уже проверены). Пустые speaker/text — окно без реплики.
signal line_shown(line: Dictionary, choices: Array)
signal dialogue_finished(id: String)
signal event_fired(event: Dictionary)
signal scene_notified(name: String)

const TEXT_ROOT := "res://data/text"

var locale: String = "ru"
var _ui: Dictionary = {}
var _speakers: Dictionary = {}
var _inspect: Dictionary = {}
var _items: Dictionary = {}
var _locations: Dictionary = {}
var _cache: Dictionary = {}

var _active_id: String = ""
var _lines: Array = []
var _index: int = -1
var _choices: Array = []
var _busy: bool = false
var _run: int = 0  # номер запуска: защищает от устаревших await после перезапуска


func _ready() -> void:
	reload()
	Game.flag_changed.connect(_on_flag_changed)


func reload() -> void:
	var root := "%s/%s" % [TEXT_ROOT, locale]
	_ui = _read_json(root + "/ui.json")
	_speakers = _read_json(root + "/speakers.json")
	_inspect = _read_json(root + "/inspect.json")
	_items = _read_json(root + "/items.json")
	_locations = _read_json(root + "/locations.json")
	_cache.clear()


# --- Справочники -----------------------------------------------------------

func ui(key: String, params: Dictionary = {}) -> String:
	var s := str(_ui.get(key, key))
	return s.format(params) if not params.is_empty() else s


func speaker_name(speaker_id: String) -> String:
	var s: Variant = _speakers.get(speaker_id)
	if s is Dictionary:
		return str(s.get("name", ""))
	return speaker_id


func item(id: String) -> Dictionary:
	return _items.get(id, {"name": id, "desc": ""})


func location(id: String) -> Dictionary:
	return _locations.get(id, {"name": id, "subtitle": ""})


func get_dialogue(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = _read_json("%s/%s/dialogues/%s.json" % [TEXT_ROOT, locale, id])
	return _cache[id]


func scripture(id: String) -> Dictionary:
	var data := _read_json("%s/%s/scriptures/%s.json" % [TEXT_ROOT, locale, id])
	var after: Variant = data.get("after_seal")
	if after is Dictionary:
		for seal in Game.broken_seals:  # в порядке разрушения, последняя побеждает
			if after.has(str(seal)):
				data["text"] = after[str(seal)]
	return data


## id всех писаний категории (по файлам data/text/<язык>/scriptures/).
func scriptures_in_category(category: String) -> Array[String]:
	var out: Array[String] = []
	var dir := "%s/%s/scriptures" % [TEXT_ROOT, locale]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var d := _read_json(dir.path_join(f))
		if str(d.get("category", "")) == category and not str(d.get("id", "")).begins_with("test_"):
			out.append(str(d.get("id", f.get_basename())))
	return out


## Флаг found_all_blank_pages, когда прочитаны все «пустые писания» (нужен секретной концовке).
func _on_flag_changed(flag: StringName, _value: Variant) -> void:
	if not str(flag).begins_with("read_") or Game.has_flag(&"found_all_blank_pages"):
		return
	var blanks := scriptures_in_category("blank")
	if blanks.is_empty():
		return
	for id in blanks:
		if not Game.has_flag(StringName("read_" + id)):
			return
	Game.set_flag(&"found_all_blank_pages")


func has_inspect(id: String) -> bool:
	return _inspect.has(id)


# --- Проигрывание ----------------------------------------------------------

func is_active() -> bool:
	return _active_id != ""


func start(id: String) -> void:
	var data := get_dialogue(id)
	if data.is_empty():
		push_error("Диалог не найден: %s" % id)
		return
	_begin(id, data.get("lines", []))


## Осмотр объекта: строка или массив строк из inspect.json.
## Ключ <id>_after_<флаг> заменяет основной, если флаг выставлен.
func inspect(id: String) -> void:
	var entry: Variant = _inspect.get(id)
	var prefix := id + "_after_"
	for key in _inspect:
		if str(key).begins_with(prefix) and Game.has_flag(StringName(str(key).substr(prefix.length()))):
			entry = _inspect[key]
	if entry == null:
		push_warning("Нет текста осмотра: %s" % id)
		return
	var texts: Array = entry if entry is Array else [entry]
	var lines: Array = []
	for t in texts:
		lines.append({"speaker": "traveler_thought", "text": str(t)})
	_begin("inspect:" + id, lines)


func notify(name: String) -> void:
	scene_notified.emit(name)


## Игрок нажал «далее» (choice = -1) или выбрал вариант (индекс в списке видимых вариантов).
func advance(choice: int = -1) -> void:
	if not is_active() or _busy:
		return
	if _index >= 0:
		var line: Dictionary = _lines[_index]
		if not _choices.is_empty():
			if choice < 0 or choice >= _choices.size():
				return
			var c: Dictionary = _choices[choice]
			_set_flags(c.get("set_flag"))
			if c.has("goto"):
				_run_from(_label_index(str(c["goto"])))
				return
		elif line.get("end", false):
			_finish()
			return
		elif line.has("goto"):
			_run_from(_label_index(str(line["goto"])))
			return
	_run_from(_index + 1)


func _begin(id: String, lines: Array) -> void:
	if is_active():
		_finish()
	_run += 1
	_active_id = id
	_lines = lines
	_index = -1
	_choices = []
	Game.lock_input(&"dialogue")
	dialogue_started.emit(id)
	_run_from(0)


## Идёт по репликам с start, выполняя события, до первой реплики, которую надо показать.
func _run_from(start: int) -> void:
	var run := _run
	var i := start
	while true:
		while i >= 0 and i < _lines.size() and not _cond_ok(_lines[i]):
			i += 1
		if i < 0 or i >= _lines.size():
			_finish()
			return
		_index = i
		var line: Dictionary = _lines[i]
		_set_flags(line.get("set_flag"))
		var events: Array = line.get("events", [])
		if not events.is_empty():
			_busy = true
			for ev in events:
				await _do_event(ev)
				if run != _run:
					return
			_busy = false
		_choices = (line.get("choices", []) as Array).filter(_cond_ok)
		var has_text := str(line.get("text", "")) != "" or str(line.get("speaker", "")) != ""
		if has_text or not _choices.is_empty():
			line_shown.emit(line, _choices)
			return
		# Реплика без окна: только события.
		if line.get("end", false):
			_finish()
			return
		i = _label_index(str(line["goto"])) if line.has("goto") else i + 1


func _do_event(ev: Dictionary) -> void:
	var t := str(ev.get("type", ""))
	match t:
		"sfx":
			Audio.play_sfx_id(str(ev.get("id", "")))
		"play_music":
			Audio.play_music_id(str(ev.get("id", "")), float(ev.get("fade", 0.0)))
		"stop_music":
			Audio.stop_music(float(ev.get("seconds", 0.0)))
		"give_item":
			Game.give_item(StringName(str(ev.get("id", ""))))
		"take_item":
			Game.take_item(StringName(str(ev.get("id", ""))))
		"take_all":
			var tid := StringName(str(ev.get("id", "")))
			Game.take_item(tid, Game.item_count(tid))
		"max_health_up":
			Game.set_max_health(Game.max_health + int(ev.get("n", 1)))
			_reward_toast("reward_health")
		"wax_max_up":
			Game.wax_max += int(ev.get("n", 3))
			Game.set_wax(Game.wax_max)
			_reward_toast("reward_wax")
		"toast":
			_reward_toast(str(ev.get("key", "")))
		"break_seal":
			Game.break_seal(StringName(str(ev.get("id", ""))))
		"hide_ui":
			Game.set_ui_hidden(true)
		"show_ui":
			Game.set_ui_hidden(false)
		"wait":
			if ev.has("seconds"):
				await get_tree().create_timer(float(ev["seconds"])).timeout
			elif ev.has("until"):
				var want := str(ev["until"])
				var got := ""
				while got != want:
					got = await scene_notified
		"fade":
			# Под окном диалога: реплики после затемнения должны быть видны.
			await Screen.backdrop(str(ev.get("to", "black")), float(ev.get("seconds", 1.0)))
		_:
			event_fired.emit(ev)


func _reward_toast(key: String) -> void:
	var w: Node = get_tree().get_first_node_in_group("world")
	if w and w.has_method("toast"):
		w.call("toast", ui(key), 4.0)


func _label_index(label: String) -> int:
	for i in _lines.size():
		if str(_lines[i].get("label", "")) == label:
			return i
	push_warning("Метка не найдена: %s в %s" % [label, _active_id])
	return -1


## Условия строки или варианта: if_flag / if_not_flag (строка или массив, все должны выполняться)
## и if (выражение Game.check_condition). Если полей несколько — должны выполняться все.
func _cond_ok(entry: Dictionary) -> bool:
	for f in _as_list(entry.get("if_flag")):
		if not Game.has_flag(StringName(f)):
			return false
	for f in _as_list(entry.get("if_not_flag")):
		if Game.has_flag(StringName(f)):
			return false
	if entry.has("if") and not Game.check_condition(str(entry["if"])):
		return false
	return true


func _set_flags(v: Variant) -> void:
	for f in _as_list(v):
		Game.set_flag(StringName(f))


func _as_list(v: Variant) -> Array:
	if v == null:
		return []
	if v is Array:
		return v
	return [str(v)]


func _finish() -> void:
	var id := _active_id
	_run += 1
	_active_id = ""
	_lines = []
	_index = -1
	_choices = []
	_busy = false
	Game.unlock_input(&"dialogue")
	dialogue_finished.emit(id)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Ошибка JSON: %s" % path)
	return {}
