extends RoomEntity
## Декорация без взаимодействия (тред интеграции):
## {"type":"prop","x":..,"y":..,"prop":"res://...png" | "sprite":"res://...json",
##  "ox":px?, "oy":px?, "flip":bool?, "z":int?, "if":"условие"?}
## ox/oy — сдвиг в пикселях (например, хлеб на столе: "oy": -26).


func setup() -> void:
	var node: Node2D = try_prop()
	if node == null:
		node = try_sprite()
	if node == null:
		return
	node.position = Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	if bool(data.get("flip", false)):
		node.scale.x = -1.0
	z_index = int(data.get("z", -1))
