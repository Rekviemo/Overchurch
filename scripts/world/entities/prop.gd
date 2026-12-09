extends RoomEntity
## Декорация без взаимодействия (тред интеграции):
## {"type":"prop","x":..,"y":..,"prop":"res://...png" | "sprite":"res://...json",
##  "anim":"idle"? (анимация листа, например "spin" у шестерён),
##  "ox":px?, "oy":px?, "flip":bool?, "z":int?, "chain":px?, "if":"условие"?}
## chain — цепь вверх от точки подвеса (для фонарей и колокольчиков), длина в пикселях.
## ox/oy — сдвиг в пикселях (например, хлеб на столе: "oy": -26).


func setup() -> void:
	var node: Node2D = try_prop()
	if node == null:
		node = try_sprite(String(data.get("anim", "idle")))
	if node == null:
		return
	node.position = Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	if bool(data.get("flip", false)):
		node.scale.x = -1.0
	z_index = int(data.get("z", -1))
	if data.has("chain"):
		queue_redraw()


func _draw() -> void:
	if not data.has("chain"):
		return
	var top := Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	var step := 4.0
	var length := float(data["chain"])
	var y := 0.0
	while y < length:
		draw_rect(Rect2(top + Vector2(-1, -y - 3), Vector2(2, 3)), Color("8a7a5a"))
		y += step
