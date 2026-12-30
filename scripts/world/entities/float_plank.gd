extends RoomEntity
## Доска на воде (water): односторонняя площадка, держится на поверхности.
## {"type":"float_plank","x":..,"w":4,"water":"id воды"} — x: левая клетка.

var _body: AnimatableBody2D
var _w := 64.0
var _water: Node


func setup() -> void:
	_w = float(int(data.get("w", 4))) * T
	_body = AnimatableBody2D.new()
	_body.sync_to_physics = false
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	var sh := RectangleShape2D.new()
	sh.size = Vector2(_w, 6)
	var col := CollisionShape2D.new()
	col.shape = sh
	col.position = Vector2(_w * 0.5, 3)
	col.one_way_collision = true
	_body.add_child(col)
	add_child(_body)
	_follow()


func _follow() -> void:
	if _water == null:
		_water = room.get_node_or_null(String(data.get("water", "")))
	var y := float(room.height * T)
	if _water and _water.has_method("surface"):
		y = float(_water.surface()) - 3.0
	position = Vector2(float(int(data.get("x", 0))) * T, y)


func _physics_process(_delta: float) -> void:
	_follow()


func _draw() -> void:
	draw_rect(Rect2(0, 0, _w, 6), Color("#5a4128"))
	draw_rect(Rect2(1, 1, _w - 2, 2), Color("#7a5a36"))
	var x := 6.0
	while x < _w:
		draw_line(Vector2(x, 0), Vector2(x, 6), Color("#3a2818"), 1.0)
		x += 14.0
