extends RoomEntity
## Невидимая зона-событие. Срабатывает при входе игрока.
## {"type":"trigger","x":..,"y":..,"w":клеток,"h":клеток,
##   "dialogue":"id"?, "set_flag":"name"?, "once":true}
## x,y — клетка у пола в центре зоны (как у остальных сущностей).

var _zone: Area2D


func setup() -> void:
	if bool(data.get("once", true)) and Game.has_flag(persistent_key("fired")):
		queue_free()
		return
	var size := Vector2(float(data.get("w", 1)), float(data.get("h", 3))) * T
	_zone = make_area(size, 0, WorldConst.LAYER_PLAYER)
	_zone.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if not body is Player or Dialogue.is_active():
		return
	if bool(data.get("once", true)):
		Game.set_flag(persistent_key("fired"))
	if data.has("set_flag"):
		Game.set_flag(StringName(data["set_flag"]))
	if data.has("dialogue"):
		Dialogue.start(String(data["dialogue"]))
	if bool(data.get("once", true)):
		queue_free()
