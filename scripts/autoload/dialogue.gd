extends Node
## Загрузка текстов из data/text/<язык>/ и запуск диалогов.
## Формат файлов описан в data/text/README.md.
##   Dialogue.start("intro_keeper")   — показать диалог (окно: scenes/ui/dialogue_box.tscn)
##   Dialogue.ui("menu_start")        — строка интерфейса
##   Dialogue.scripture("chronicle_001") — писание

signal dialogue_started(id: String)
signal line_shown(line: Dictionary)
signal dialogue_finished(id: String)

const TEXT_ROOT := "res://data/text"

var locale: String = "ru"
var _ui: Dictionary = {}
var _speakers: Dictionary = {}
var _cache: Dictionary = {}
var _active_id: String = ""
var _lines: Array = []
var _index: int = -1


func _ready() -> void:
	_ui = _read_json("%s/%s/ui.json" % [TEXT_ROOT, locale])
	_speakers = _read_json("%s/%s/speakers.json" % [TEXT_ROOT, locale])


func ui(key: String) -> String:
	return str(_ui.get(key, key))


func speaker_name(speaker_id: String) -> String:
	var s: Variant = _speakers.get(speaker_id)
	if s is Dictionary:
		return str(s.get("name", speaker_id))
	return speaker_id


func get_dialogue(id: String) -> Dictionary:
	if not _cache.has(id):
		_cache[id] = _read_json("%s/%s/dialogues/%s.json" % [TEXT_ROOT, locale, id])
	return _cache[id]


func scripture(id: String) -> Dictionary:
	return _read_json("%s/%s/scriptures/%s.json" % [TEXT_ROOT, locale, id])


func is_active() -> bool:
	return _active_id != ""


func start(id: String) -> void:
	var data := get_dialogue(id)
	if data.is_empty():
		push_error("Диалог не найден: %s" % id)
		return
	_active_id = id
	_lines = data.get("lines", [])
	_index = -1
	Game.lock_input(&"dialogue")
	dialogue_started.emit(id)
	advance()


## Следующая реплика. choice — индекс выбранного варианта, если у реплики есть choices.
func advance(choice: int = -1) -> void:
	if not is_active():
		return
	if _index >= 0 and choice >= 0:
		var choices: Array = _lines[_index].get("choices", [])
		if choice < choices.size():
			var c: Dictionary = choices[choice]
			_apply_effects(c)
			if c.has("goto"):
				_jump_to(str(c["goto"]))
				return
	_index += 1
	while _index < _lines.size() and not _condition_ok(_lines[_index]):
		_index += 1
	if _index >= _lines.size():
		_finish()
		return
	var line: Dictionary = _lines[_index]
	_apply_effects(line)
	line_shown.emit(line)


func _jump_to(label: String) -> void:
	for i in _lines.size():
		if str(_lines[i].get("label", "")) == label:
			_index = i - 1
			advance()
			return
	push_warning("Метка не найдена: %s" % label)
	_finish()


func _condition_ok(line: Dictionary) -> bool:
	if line.has("if_flag") and not Game.has_flag(StringName(line["if_flag"])):
		return false
	if line.has("if_not_flag") and Game.has_flag(StringName(line["if_not_flag"])):
		return false
	if line.has("if") and not Game.check_condition(str(line["if"])):
		return false
	return true


func _apply_effects(entry: Dictionary) -> void:
	if entry.has("set_flag"):
		Game.set_flag(StringName(entry["set_flag"]))


func _finish() -> void:
	var id := _active_id
	_active_id = ""
	_lines = []
	_index = -1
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
