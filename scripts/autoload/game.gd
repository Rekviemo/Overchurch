extends Node
## Глобальное состояние игры: флаги, печати, способности, здоровье, сохранение, блокировка ввода.
## Доступ из любого скрипта: Game.set_flag(&"met_keeper"), Game.check_condition("!met_keeper").

signal flag_changed(flag: StringName, value: Variant)
signal flags_changed
signal seal_broken(seal: StringName)
signal ability_granted(id: StringName)
signal health_changed(health: int, max_health: int)
signal wax_changed(wax: int, wax_max: int)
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
## Способность, которую путник уносит из сломанной печати.
const SEAL_ABILITY := {&"order": &"bell_call", &"memory": &"thread", &"time": &"echo"}

## Действия ввода. Регистрируются в коде, чтобы project.godot оставался простым.
## Механики могут добавлять свои действия сюда же.
## Две раскладки (Settings.preset): «классическая» — как было с самого начала, и «правая рука» —
## движение на стрелках, действия под левой рукой. Поверх раскладки — свои клавиши (Settings.controls,
## меняется только основная клавиша действия; остальные — запасные).
## Меню всегда управляются стрелками, Enter, Esc и мышью (ui_* Godot), что бы ни было переназначено.
const PRESETS := {
	"classic": {
		&"move_left": [KEY_A, KEY_LEFT],
		&"move_right": [KEY_D, KEY_RIGHT],
		&"move_up": [KEY_W, KEY_UP],
		&"move_down": [KEY_S, KEY_DOWN],
		&"jump": [KEY_SPACE, KEY_Z],
		&"attack": [KEY_J, KEY_X],
		&"interact": [KEY_E, KEY_ENTER],
		&"dash": [KEY_K, KEY_SHIFT],
		&"heal": [KEY_F],
		&"call": [KEY_L, KEY_Q],
		&"thread": [KEY_U],
		&"map": [KEY_M, KEY_TAB],
		&"journal": [KEY_I],
		&"pause": [KEY_ESCAPE],
	},
	"right_hand": {
		&"move_left": [KEY_LEFT],
		&"move_right": [KEY_RIGHT],
		&"move_up": [KEY_UP],
		&"move_down": [KEY_DOWN],
		&"jump": [KEY_Z, KEY_SPACE],
		&"attack": [KEY_X],
		&"interact": [KEY_C, KEY_ENTER],
		&"dash": [KEY_D, KEY_SHIFT],
		&"heal": [KEY_V],
		&"call": [KEY_F, KEY_Q],
		&"thread": [KEY_E],
		&"map": [KEY_A, KEY_TAB],
		&"journal": [KEY_S],
		&"pause": [KEY_ESCAPE],
	},
}
const PRESET_ORDER: Array[String] = ["classic", "right_hand"]
## Мышь в игре: ЛКМ — удар, ПКМ — действие (говорить, читать, войти).
const MOUSE_BUTTONS := {
	&"attack": MOUSE_BUTTON_LEFT,
	&"interact": MOUSE_BUTTON_RIGHT,
}
## Порядок в экране «Управление»; pause (Esc) не переназначается — им всегда можно выйти.
const ACTION_ORDER: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"attack", &"interact", &"dash", &"heal", &"call", &"thread", &"map", &"journal"]
## Клавиши, которые нельзя забрать под действие: ими управляются меню.
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]
const PAD_BUTTONS := {
	&"jump": JOY_BUTTON_A,
	&"interact": JOY_BUTTON_Y,
	&"dash": JOY_BUTTON_LEFT_SHOULDER,
	&"heal": JOY_BUTTON_B,
	&"call": JOY_BUTTON_RIGHT_STICK,
	&"thread": JOY_BUTTON_LEFT_STICK,
	&"attack": JOY_BUTTON_X,
	&"pause": JOY_BUTTON_START,
	&"map": JOY_BUTTON_BACK,
	&"journal": JOY_BUTTON_RIGHT_SHOULDER,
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
## Воск: удары по врагам копят его, WAX_HEAL воска — одна свеча здоровья.
const WAX_HEAL := 3
var wax: int = 0
var wax_max: int = 9
## Где возрождаться: путь сцены комнаты и имя точки появления в ней.
var respawn_room: String = ""
## Свои метки на карте: [{"x": экраны, "y": экраны, "kind": 0..3}], сохраняются в save.json.
var map_markers: Array = []
var respawn_spawn: StringName = &""

## Блокировка управления по причинам ("dialogue", "cutscene", ...).
## Игрок не двигается, пока is_input_locked() == true.
var _locks: Dictionary = {}
## Только для чтения; оставлено для совместимости.
var input_locked: bool:
	get:
		return is_input_locked()


func _enter_tree() -> void:
	Settings.ensure_loaded()
	_register_input()


## Действия текущей раскладки: имя → [клавиши].
var INPUT_ACTIONS: Dictionary:
	get:
		return PRESETS.get(Settings.preset, PRESETS["classic"])


func _register_input() -> void:
	var primary := {}
	for action in INPUT_ACTIONS:
		primary[action] = int(Settings.controls.get(String(action), INPUT_ACTIONS[action][0]))
	var used := primary.values()
	for action in INPUT_ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		var keys: Array = [primary[action]]
		for k in INPUT_ACTIONS[action].slice(1):
			# Запасная клавиша, если её не заняли основной у другого действия.
			if not int(k) in used:
				keys.append(int(k))
		for key in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		if PAD_BUTTONS.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = PAD_BUTTONS[action]
			InputMap.action_add_event(action, jb)
		if MOUSE_BUTTONS.has(action):
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTONS[action]
			InputMap.action_add_event(action, mb)


func _primary(action: StringName) -> int:
	return int(Settings.controls.get(String(action), INPUT_ACTIONS[action][0]))


## Основная клавиша действия (для подсказок и экрана управления).
func key_name(action: StringName) -> String:
	return OS.get_keycode_string(_primary(action))


## Назначить основную клавишу. Если она была основной у другого действия, они меняются клавишами.
## Возвращает действие, с которым поменялись (или &""), либо &"reserved" — клавиша занята меню.
func rebind(action: StringName, keycode: int) -> StringName:
	if keycode in RESERVED_KEYS or action == &"pause":
		return &"reserved"
	var old := _primary(action)
	var swapped: StringName = &""
	for other in INPUT_ACTIONS:
		if other != action and _primary(other) == keycode:
			_set_primary(other, old)
			swapped = other
	_set_primary(action, keycode)
	Settings.save()
	_register_input()
	return swapped


func set_preset(preset: String) -> void:
	if not PRESETS.has(preset):
		return
	Settings.preset = preset
	Settings.controls.clear()
	Settings.save()
	_register_input()


func _set_primary(action: StringName, keycode: int) -> void:
	if keycode == int(INPUT_ACTIONS[action][0]):
		Settings.controls.erase(String(action))
	else:
		Settings.controls[String(action)] = keycode


func reset_controls() -> void:
	Settings.controls.clear()
	Settings.save()
	_register_input()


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
	if SEAL_ABILITY.has(seal):
		grant_ability(SEAL_ABILITY[seal])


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


func set_wax(value: int) -> void:
	wax = clampi(value, 0, wax_max)
	wax_changed.emit(wax, wax_max)


func add_wax(amount: int) -> void:
	set_wax(wax + amount)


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
		"wax": wax,
		"wax_max": wax_max,
		"respawn_room": respawn_room,
		"respawn_spawn": str(respawn_spawn),
		"flow_step": Flow.current_step(),
		"map_markers": map_markers,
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
	wax_max = int(data.get("wax_max", 9))
	wax = clampi(int(data.get("wax", 0)), 0, wax_max)
	respawn_room = str(data.get("respawn_room", ""))
	respawn_spawn = StringName(data.get("respawn_spawn", ""))
	saved_flow_step = int(data.get("flow_step", 0))
	map_markers = data.get("map_markers", [])
	flags_changed.emit()
	health_changed.emit(health, max_health)
	wax_changed.emit(wax, wax_max)
	return true


func new_game() -> void:
	flags = {}
	broken_seals.clear()
	abilities.clear()
	inventory = {}
	_locks.clear()
	set_ui_hidden(false)
	set_max_health(5)
	wax_max = 9
	set_wax(0)
	respawn_room = ""
	respawn_spawn = &""
	map_markers = []
	flags_changed.emit()


# --- Сцены -----------------------------------------------------------------


func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("Сцена не найдена: %s" % path)
		return
	get_tree().change_scene_to_file.call_deferred(path)
	scene_changed.emit(path)
