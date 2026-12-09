extends Node
## Глобальное состояние игры: сюжетные флаги, печати, смена сцен.
## Доступ из любого скрипта: Game.set_flag("met_keeper"), Game.change_scene("res://...").

signal flag_changed(flag: StringName, value: Variant)
signal seal_broken(seal: StringName)
signal scene_changed(path: String)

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
}
const PAD_BUTTONS := {
	&"jump": JOY_BUTTON_A,
	&"interact": JOY_BUTTON_Y,
	&"attack": JOY_BUTTON_X,
	&"pause": JOY_BUTTON_START,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"move_up": JOY_BUTTON_DPAD_UP,
	&"move_down": JOY_BUTTON_DPAD_DOWN,
}

var flags: Dictionary = {}
var broken_seals: Array[StringName] = []
## Блокировка управления игроком (катсцены, диалоги). Игрок должен проверять Game.input_locked.
var input_locked: bool = false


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


func set_flag(flag: StringName, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)


func get_flag(flag: StringName, default: Variant = false) -> Variant:
	return flags.get(flag, default)


func break_seal(seal: StringName) -> void:
	assert(seal in SEALS, "Неизвестная печать: %s" % seal)
	if seal in broken_seals:
		return
	broken_seals.append(seal)
	seal_broken.emit(seal)


func is_seal_broken(seal: StringName) -> bool:
	return seal in broken_seals


func change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("Сцена не найдена: %s" % path)
		return
	get_tree().change_scene_to_file.call_deferred(path)
	scene_changed.emit(path)
