extends Node
## Музыка по комнатам и боям: data/music.json.
## Переход в комнату с тем же треком — музыка играет дальше; с другим — плавный переход.
## Комнаты без записи продолжают музыку области. Бой с боссом включает свой трек,
## после события конца боя (или при выходе из комнаты) возвращается музыка области.

const DATA := "res://data/music.json"
const ROOM_FADE := 2.5
const BOSS_FADE := 1.0

var _tracks: Dictionary = {}
var _rooms: Dictionary = {}
var _bosses: Dictionary = {}
var _ends: Array = []
var _area := ""          # трек области ("" — не задан, "none" — тишина)
var _boss := false


func _ready() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if d is Dictionary:
		_tracks = d.get("tracks", {})
		_rooms = d.get("rooms", {})
		_bosses = d.get("bosses", {})
		_ends = d.get("ends", [])
	for id in _tracks:
		Audio.MUSIC[id] = _tracks[id]
	# Трек ещё не положили в проект — играет запасной (fallbacks), а не тишина/ошибка.
	var fb: Dictionary = d.get("fallbacks", {}) if d is Dictionary else {}
	for id in _tracks:
		var path: String = String(_tracks[id])
		if not ResourceLoader.exists(path) and fb.has(id) and _tracks.has(String(fb[id])):
			Audio.MUSIC[id] = _tracks[String(fb[id])]
	Game.room_entered.connect(_on_room_entered)
	Dialogue.event_fired.connect(_on_event)
	Audio.music_started.connect(_on_music_started)


func _on_room_entered(room_id: String, _location: String) -> void:
	var was_boss := _boss
	_boss = false
	if _rooms.has(room_id):
		_area = String(_rooms[room_id])
		_play_area(ROOM_FADE)
	elif was_boss:
		_play_area(ROOM_FADE)


func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	var id := String(ev.get("id", ""))
	if _bosses.has(id):
		boss_started(id)
	elif id in _ends and _boss:
		_boss = false
		_play_area(3.0)


## Бой начался. Зовут и сами боссы из _start_fight: повторный бой после гибели
## начинается без диалога, и события сцены тогда нет.
func boss_started(start_event: String) -> void:
	if not _bosses.has(start_event):
		return
	_boss = true
	Audio.play_track(String(_bosses[start_event]), BOSS_FADE)


## Музыку запустили в обход (например Sacred Space в катсцене): она становится музыкой области.
func _on_music_started(path: String) -> void:
	if _boss:
		return
	for id in _tracks:
		if _tracks[id] == path:
			_area = id


func _play_area(fade: float) -> void:
	if _area == "none":
		Audio.stop_music(fade)
	elif _area != "":
		Audio.play_track(_area, fade)
