extends Node
## Настройки игрока: громкость музыки и эффектов, полный экран. Хранятся в user://settings.cfg.

const PATH := "user://settings.cfg"
const STEPS := 10

var music_volume: int = 8  # 0..STEPS
var sfx_volume: int = 8
var fullscreen: bool = false
## Переназначенные клавиши: имя действия → physical keycode (Game.rebind).
var controls: Dictionary = {}


var _loaded := false


func _ready() -> void:
	_ensure_bus(&"Music")
	_ensure_bus(&"SFX")
	ensure_loaded()
	apply()


## Читает user://settings.cfg один раз (Game зовёт это раньше, чтобы применить клавиши).
func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		music_volume = int(cfg.get_value("audio", "music", music_volume))
		sfx_volume = int(cfg.get_value("audio", "sfx", sfx_volume))
		fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
		if cfg.has_section("controls"):
			for k in cfg.get_section_keys("controls"):
				controls[k] = int(cfg.get_value("controls", k))


func apply() -> void:
	_set_bus(&"Music", music_volume)
	_set_bus(&"SFX", sfx_volume)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(mode)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	for k in controls:
		cfg.set_value("controls", k, controls[k])
	cfg.save(PATH)


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_send(idx, &"Master")


func _set_bus(bus: StringName, step: int) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, step <= 0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(float(step) / STEPS))
