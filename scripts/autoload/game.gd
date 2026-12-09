extends Node
## Глобальное состояние игры: флаги, печати, способности, здоровье, сохранение, блокировка ввода.
## Доступ из любого скрипта: Game.set_flag(&"met_keeper"), Game.check_condition("!met_keeper").

signal flag_changed(flag: StringName, value: Variant)
signal flags_changed
signal seal_broken(seal: StringName)
signal ability_granted(id: StringName)
signal health_changed(health: int, max_health: int)
signal input_lock_changed(locked: bool)
signal inventory_changed
signal item_received(id: StringName)
## Скрыть/показать игровой интерфейс (HUD) — сцена Sacred Space и события hide_ui/show_ui.
signal ui_visibility_changed(hidden: bool)
signal scene_changed(path: String)
## World шлёт при загрузке комнаты: id комнаты и id области из locations.json ("" если нет).
signal room_entered(room_id: String, location_id: String)

const SAVE_PATH := "user://save.json"

## Три печати Храма (GDD §4.3). Порядок разрушения не зашит в код.
const SEALS: Array[StringName] = [&"order", &"memory", &"time"]

## Действия ввода. Регистрируются в коде, чтобы project.godot оставался простым.
## Механики могут добавлять свои действия сюда же.
const INPUT_ACTIONS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"jump": [KEY_SPACE, KEY_Z],
	&"interact": [KEY_E, KEY_ENTER],
	&"attack": [KEY_J, KEY_X],
	&"pause": [KEY_ESCAPE],
	&"map": [KEY_M, KEY_TAB],
}
const PAD_BUTTONS := {
	&"jump": JOY_BUTTON_A,
	&"interact": JOY_BUTTON_Y,
	&"attack": JOY_BUTTON_X,
	&"pause": JOY_BUTTON_START,
	&"map": JOY_BUTTON_BACK,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"move_up": JOY_BUTTON_DPAD_UP,
	&"move_down": JOY_BUTTON_DPAD_DOWN,
}

var flags: Dictionary = {}
var broken_seals: Array[StringName] = []
var abilities: Array[StringName] = []
## Предметы: id из data/text/<язык>/items.json → количество.
var inventory: Dictionary = {}
var ui_hidden: bool = false
## Этап Flow из загруженного сохранения.
var saved_flow_step: int = 0
var max_health: int = 5
var health: int = 5
## Где возрождаться: путь сцены комнаты и имя точки появления в ней.
var respawn_room: String = ""
var respawn_spawn: StringName = &""

## Блокировка управления по причинам ("dialogue", "cutscene", ...).
## Игрок не двигается, пока is_input_locked() == true.
var _locks: Dictionary = {}
## Только для чтения; оставлено для совместимости.
var input_locked: bool:
	get:
		return is_input_locked()


func _enter_tree() -> void:
	_register_input()


func _register_input() -> void:
	for action in INPUT_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in INPUT_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		if PAD_BUTTONS.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = PAD_BUTTONS[action]
			InputMap.action_add_event(action, jb)


# --- Флаги ---------------------------------------------------------------

func set_flag(flag: StringName, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)
	flags_changed.emit()


func get_flag(flag: StringName, default: Variant = false) -> Variant:
	return flags.get(flag, default)


func has_flag(flag: StringName) -> bool:
	return bool(flags.get(flag, false))


## Условия: "flag", "!flag", "ability:x", "!ability:x", "item:x", "seal:order". Пустая строка — истина.
## Несколько условий через пробел или запятую — все должны выполняться.
func check_condition(cond: String) -> bool:
	for part in cond.replace(",", " ").split(" ", false):
		var neg := part.begins_with("!")
		var p := part.substr(1) if neg else part
		var ok: bool
		if p.begins_with("ability:"):
			ok = has_ability(StringName(p.substr(8)))
		elif p.begins_with("item:"):
			ok = has_item(StringName(p.substr(5)))
		elif p.begins_with("seal:"):
			ok = is_seal_broken(StringName(p.substr(5)))
		else:
			ok = has_flag(StringName(p))
		if ok == neg:
			return false
	return true


# --- Печати (флаги seal_order / seal_memory / seal_time) -------------------

func break_seal(seal: StringName) -> void:
	assert(seal in SEALS, "Неизвестная печать: %s" % seal)
	if seal in broken_seals:
		return
	broken_seals.append(seal)
	set_flag(StringName("seal_%s" % seal))
	seal_broken.emit(seal)


func is_seal_broken(seal: StringName) -> bool:
	return seal in broken_seals


# --- Способности -----------------------------------------------------------

func grant_ability(id: StringName) -> void:
	if id in abilities:
		return
	abilities.append(id)
	ability_granted.emit(id)
	flags_changed.emit()


func has_ability(id: StringName) -> bool:
	return id in abilities


# --- Предметы -------------------------------------------------------------

func give_item(id: StringName, count: int = 1) -> void:
	inventory[id] = int(inventory.get(id, 0)) + count
	item_received.emit(id)
	inventory_changed.emit()
	flags_changed.emit()  # условия item:x у сущностей


func take_item(id: StringName, count: int = 1) -> void:
	var left := int(inventory.get(id, 0)) - count
	if left > 0:
		inventory[id] = left
	else:
		inventory.erase(id)
	inventory_changed.emit()
	flags_changed.emit()


func has_item(id: StringName) -> bool:
	return int(inventory.get(id, 0)) > 0


func set_ui_hidden(value: bool) -> void:
	ui_hidden = value
	ui_visibility_changed.emit(value)


# --- Здоровье --------------------------------------------------------------

func set_health(value: int) -> void:
	health = clampi(value, 0, max_health)
	health_changed.emit(health, max_health)


func damage(amount: int) -> void:
	set_health(health - amount)


func heal(amount: int) -> void:
	set_health(health + amount)


func set_max_health(value: int, refill: bool = true) -> void:
	max_health = maxi(1, value)
	set_health(max_health if refill else health)


# --- Блокировка ввода ------------------------------------------------------

func lock_input(reason: StringName) -> void:
	var was := is_input_locked()
	_locks[reason] = true
	if not was:
		input_lock_changed.emit(true)


func unlock_input(reason: StringName) -> void:
	_locks.erase(reason)
	if not is_input_locked():
		input_lock_changed.emit(false)


func is_input_locked() -> bool:
	return not _locks.is_empty()


# --- Сохранение ------------------------------------------------------------

func save_game() -> void:
	var data := {
		"version": 1,
		"flags": flags,
		"broken_seals": broken_seals.map(func(x): return str(x)),
		"abilities": abilities.map(func(x): return str(x)),
		"inventory": inventory,
		"health": health,
		"max_health": max_health,
		"respawn_room": respawn_room,
		"respawn_spawn": str(respawn_spawn),
		"flow_step": Flow.current_step(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось сохранить: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data, "\t"))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary:
		return false
	flags = data.get("flags", {})
	broken_seals.clear()
	for x in data.get("broken_seals", []):
		broken_seals.append(StringName(x))
	abilities.clear()
	for x in data.get("abilities", []):
		abilities.append(StringName(x))
	inventory = {}
	var inv: Dictionary = data.get("inventory", {})
	for k in inv:
		inventory[StringName(k)] = int(inv[k])
	max_health = int(data.get("max_health", 5))
	health = int(data.get("health", max_health))
	respawn_room = str(data.get("respawn_room", ""))
	respawn_spawn = StringName(data.get("respawn_spawn", ""))
	saved_flow_step = int(data.get("flow_step", 0))
	flags_changed.emit()
	health_changed.emit(health, max_health)
	return true


func new_game() -> void:
	flags = {}
	broken_seals.clear()
	abilities.clear()
	inventory = {}
	_locks.clear()
	set_ui_hidden(false)
	set_max_health(5)
	respawn_room = ""
	respawn_spawn = &""
	flags_changed.emit()


# --- Сцены -----------------------------------------------------------------


func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("Сцена не найдена: %s" % path)
		return
	get_tree().change_scene_to_file.call_deferred(path)
	scene_changed.emit(path)
