extends Node
## Порядок крупных этапов игры. Каждый этап — отдельная сцена; по завершении она вызывает Flow.next().
## Внутри этапа сюжет идёт по флагам и сущностям комнат (data/rooms/*.json, тип "use" с then_room/then_flow).
##
## Пролог (GDD §12):
##   prologue.tscn       — пустошь → церковь вечером (ужин, сон) → церковь утром (комнаты wasteland,
##                         church_evening, church_morning); дверь утром вызывает Flow.next()
##   sacred_space_reveal — раскрытие Храма под Sacred Space
##   first_area.tscn     — порог Храма (комната threshold): дверь назад, Тесса
## Пока сцены нет, этап пропускается. После последнего этапа — тестовая комната механик.

const INTRO: Array[String] = [
	"res://scenes/rooms/prologue.tscn",
	"res://scenes/cutscenes/sacred_space_reveal.tscn",
	"res://scenes/rooms/first_area.tscn",
]
const FALLBACK_ROOM := "res://scenes/rooms/test_room.tscn"

var _step: int = -1


func start_intro() -> void:
	Game.new_game()
	_step = -1
	next()


func next() -> void:
	# Каждый этап начинается со своей стартовой комнаты.
	Game.respawn_room = ""
	Game.respawn_spawn = &""
	_step += 1
	while _step < INTRO.size() and not ResourceLoader.exists(INTRO[_step]):
		_step += 1
	if _step < INTRO.size():
		Game.change_scene(INTRO[_step])
	elif ResourceLoader.exists(FALLBACK_ROOM):
		Game.change_scene(FALLBACK_ROOM)
	else:
		Game.change_scene("res://scenes/main/main.tscn")
