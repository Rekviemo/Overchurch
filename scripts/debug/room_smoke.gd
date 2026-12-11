extends Node
## Отладка: по очереди грузит в World каждую комнату из data/rooms и все её точки появления,
## чтобы поймать ошибки сущностей. Запуск: godot --headless --path . res://scenes/debug/room_smoke.tscn
## Печатает "SMOKE OK <n>" в конце. Сохранение игрока не трогает.

func _ready() -> void:
	Game.new_game()
	var world: World = load("res://scenes/rooms/test_room.tscn").instantiate()
	add_child(world)
	await get_tree().process_frame
	var ids: Array[String] = []
	for f in DirAccess.get_files_at(Room.ROOMS_DIR):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	var n := 0
	for id in ids:
		var data := Room.load_data(id)
		var spawns: Array[String] = []
		if "P" in "".join(PackedStringArray(data.get("map", []))):
			spawns.append("default")
		for e in data.get("entities", []):
			if str(e.get("type", "")) == "spawn":
				spawns.append(str(e.get("id")))
		for sp in spawns:
			print("SMOKE room=%s spawn=%s" % [id, sp])
			world._load_room(id, sp)
			for i in 10:
				await get_tree().physics_frame
			n += 1
	# Те же комнаты после всех трёх печатей.
	Game.break_seal(&"order")
	Game.break_seal(&"memory")
	Game.break_seal(&"time")
	for id in ids:
		var d := Room.load_data(id)
		var sp := "default"
		for e in d.get("entities", []):
			if str(e.get("type", "")) == "spawn":
				sp = str(e.get("id"))
				break
		world._load_room(id, sp)
		for i in 5:
			await get_tree().physics_frame
		n += 1
	print("SMOKE OK %d" % n)
	get_tree().quit()
