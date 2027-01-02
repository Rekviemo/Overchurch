extends InteractableEntity
## Безопасная точка отдыха: восстанавливает здоровье, становится точкой
## возрождения (после смерти путник встаёт здесь) и предлагает ячейку сохранения
## (три иконки, SaveSlotsDialog). {"type":"rest_point","x":..,"y":..}

func setup() -> void:
	prompt_key = "prompt_rest"
	super.setup()
	room.spawns[_spawn_id()] = position
	_prop = try_prop()


var _prop: Sprite2D


func _spawn_id() -> String:
	return "rest_" + entity_id()


var _open := false


func interact(_player: Player) -> void:
	if _open:
		return
	Game.set_health(Game.max_health)
	Game.respawn_room = room.room_id
	Game.respawn_spawn = StringName(_spawn_id())
	_open = true
	var d := SaveSlotsDialog.open_in(self, "save", Game.current_slot)
	var slot: int = await d.done
	_open = false
	var w := world()
	if slot > 0:
		Game.save_game(slot)
		if w:
			w.toast(Dialogue.ui("toast_rested_slot", {"slot": SaveSlots.ROMAN[slot]}))
	elif w:
		w.toast(Dialogue.ui("toast_rested_nosave"))


func _draw() -> void:
	if _prop:
		return
	# Заглушка: скамья со свечой.
	draw_rect(Rect2(-22, -12, 44, 4), Color("#5b4630"))
	draw_rect(Rect2(-20, -8, 3, 8), Color("#5b4630"))
	draw_rect(Rect2(17, -8, 3, 8), Color("#5b4630"))
	draw_rect(Rect2(-2, -24, 4, 12), Color("#e8e0c8"))
	draw_circle(Vector2(0, -27), 3, Color("#ffcf6a"))
