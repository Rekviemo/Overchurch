extends InteractableEntity
## Безопасная точка отдыха: восстанавливает здоровье, становится точкой
## возрождения и сохраняет игру. {"type":"rest_point","x":..,"y":..}

func setup() -> void:
	prompt_key = "prompt_rest"
	super.setup()
	room.spawns[_spawn_id()] = position
	_prop = try_prop()


var _prop: Sprite2D


func _spawn_id() -> String:
	return "rest_" + entity_id()


func interact(_player: Player) -> void:
	Game.set_health(Game.max_health)
	Game.respawn_room = room.room_id
	Game.respawn_spawn = StringName(_spawn_id())
	Game.save_game()
	var w := world()
	if w:
		w.toast(Dialogue.ui("toast_rested"))


func _draw() -> void:
	if _prop:
		return
	# Заглушка: скамья со свечой.
	draw_rect(Rect2(-22, -12, 44, 4), Color("#5b4630"))
	draw_rect(Rect2(-20, -8, 3, 8), Color("#5b4630"))
	draw_rect(Rect2(17, -8, 3, 8), Color("#5b4630"))
	draw_rect(Rect2(-2, -24, 4, 12), Color("#e8e0c8"))
	draw_circle(Vector2(0, -27), 3, Color("#ffcf6a"))
