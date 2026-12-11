extends InteractableEntity
## Дверь/проход по кнопке: {"type":"door","x":..,"y":..,
##   "target_room":"id","target_spawn":"id"}

func setup() -> void:
	prompt_key = "prompt_enter"
	super.setup()


func is_passage() -> bool:
	return true


func interact(_player: Player) -> void:
	var w := world()
	if w:
		w.change_room(String(data.get("target_room", "")), String(data.get("target_spawn", "default")))


func _draw() -> void:
	# Заглушка: стрельчатая дверь.
	var c := Color("#2a1f1a")
	draw_rect(Rect2(-14, -52, 28, 52), c)
	draw_circle(Vector2(0, -52), 14, c)
	draw_arc(Vector2(0, -52), 14, PI, TAU, 12, Color("#8a7346"), 2.0)
	draw_line(Vector2(-14, -52), Vector2(-14, 0), Color("#8a7346"), 2.0)
	draw_line(Vector2(14, -52), Vector2(14, 0), Color("#8a7346"), 2.0)
