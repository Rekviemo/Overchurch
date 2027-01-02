extends Node


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _f(3)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await _f(3)


func _state(tag: String) -> void:
	var w := get_tree().get_first_node_in_group("world") as World
	print("REPRO %s: paused=%s locks=%s map_visible=%s cursor=%s markers=%s room=%s journal_open=%s" % [
		tag, get_tree().paused, Game._locks.keys(), w._map.visible if w else "no world",
		w._map._cursor if w else "-", Game.map_markers, w.room.room_id if w and w.room else "-",
		Journal.is_open()])


func _ready() -> void:
	await _f(2)
	print("REPRO preset=%s map_key=%s load=%s" % [Settings.preset, Game.key_name(&"map"), Game.load_game()])
	print("REPRO hinted=%s" % [Journal.hinted_rooms()])
	Game.change_scene("res://scenes/rooms/test_room.tscn")
	await _f(30)
	_state("in room")
	await _press(&"map")
	await _f(30)
	_state("after map press")
	var t0 := Time.get_ticks_msec()
	await _f(60)
	print("REPRO 60 frames with map: %d ms" % (Time.get_ticks_msec() - t0))
	await _press(&"move_right")
	_state("after move_right")
	await _press(&"map")
	await _f(10)
	_state("after second map press")
	await _press(&"move_right")
	await _f(10)
	_state("after walking")
	print("REPRO DONE")
	get_tree().quit()
