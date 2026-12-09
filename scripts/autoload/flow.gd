extends Node
## Порядок сцен игры. Каждый этап вступления (GDD §12) — отдельная сцена.
## Пока сцены не готовы, недостающие этапы пропускаются.
## Сцена этапа по завершении вызывает Flow.next().

const INTRO: Array[String] = [
	"res://scenes/rooms/wasteland.tscn",          # 1. Пустошь
	"res://scenes/rooms/church_entrance.tscn",    # 2. Вход, служитель, хлеб
	"res://scenes/cutscenes/night.tscn",          # 3. Ночь
	"res://scenes/rooms/church_morning.tscn",     # 4. Утро, дверь
	"res://scenes/cutscenes/sacred_space_reveal.tscn", # 5. Sacred Space
	"res://scenes/rooms/first_area.tscn",         # 6. Первое исследование
]
## Если первой области ещё нет — тестовая комната из треда механик.
const FALLBACK_ROOM := "res://scenes/rooms/test_room.tscn"

var _step: int = -1


func start_intro() -> void:
	Game.new_game()
	_step = -1
	next()


func next() -> void:
	_step += 1
	while _step < INTRO.size() and not ResourceLoader.exists(INTRO[_step]):
		_step += 1
	if _step < INTRO.size():
		Game.change_scene(INTRO[_step])
	elif ResourceLoader.exists(FALLBACK_ROOM):
		Game.change_scene(FALLBACK_ROOM)
	else:
		Game.change_scene("res://scenes/main/main.tscn")
