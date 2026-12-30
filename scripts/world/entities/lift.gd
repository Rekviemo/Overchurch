extends RoomEntity
## Подъёмник / движущаяся платформа (вертикальные залы, GDD §8.3).
## {"type":"lift","x":..,"y":..,"w":клеток (3),"to_x":клетка?,"to_y":клетка?,
##  "speed":U/с (2.5),"mode":"loop"|"ride","wait":сек (1.0)}
## x,y — клетка у пола (верх платформы на уровне ног в этой клетке).
## loop — ездит туда-обратно всегда; ride — стоит, пока на неё не встанут,
## довозит до другого конца и ждёт; вернётся, когда путник сойдёт.
## weight — противовес: стоит в B, пока выполнено "at_b_if" (например, ящик на плите
## по другую сторону весов), иначе едет в A.
## ride + "on_if" — без условия (противовес не на месте) снизу не поедет.
## Платформа односторонняя: на неё запрыгивают снизу и спрыгивают вниз+прыжок.

var _body: AnimatableBody2D
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _t := 0.0        # 0 = в точке A, 1 = в точке B
var _dir := 0.0      # куда едем: +1 к B, -1 к A, 0 стоим
var _wait := 0.0
var _w := 3
var _speed := 2.5 * U
var _mode := "loop"
var _rider := false
var _need_reboard := false   # приехал с путником: ждём, пока сойдёт


func setup() -> void:
	_w = int(data.get("w", 3))
	_speed = float(data.get("speed", 2.5)) * U
	_mode = String(data.get("mode", "loop"))
	_a = Vector2.ZERO
	var tx := int(data.get("to_x", data.get("x", 0)))
	var ty := int(data.get("to_y", data.get("y", 0)))
	_b = WorldConst.tile_feet(tx, ty) - position
	_dir = 1.0 if _mode == "loop" else 0.0
	if _mode == "weight" and Game.check_condition(String(data.get("at_b_if", "x_never"))):
		_t = 1.0

	_body = AnimatableBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	_body.sync_to_physics = true
	_body.add_to_group("one_way")
	var shape := RectangleShape2D.new()
	shape.size = Vector2(_w * T, 6)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.one_way_collision = true
	col.position = Vector2(0, 3)
	_body.add_child(col)
	add_child(_body)
	_body.position = _a.lerp(_b, _ease(_t))

	# Датчик «на платформе стоят».
	var sensor := Area2D.new()
	sensor.collision_layer = 0
	sensor.collision_mask = WorldConst.LAYER_PLAYER
	var ss := RectangleShape2D.new()
	ss.size = Vector2(_w * T - 4, 8)
	var sc := CollisionShape2D.new()
	sc.shape = ss
	sc.position = Vector2(0, -4)
	sensor.add_child(sc)
	_body.add_child(sensor)
	sensor.body_entered.connect(_on_enter)
	sensor.body_exited.connect(_on_exit)


func _on_enter(b: Node) -> void:
	if b is Player:
		_rider = true


func _on_exit(b: Node) -> void:
	if b is Player:
		_rider = false
		_need_reboard = false


func _physics_process(delta: float) -> void:
	var length := _a.distance_to(_b)
	if length < 1.0:
		return
	if _mode == "weight":
		var want := 1.0 if Game.check_condition(String(data.get("at_b_if", ""))) else 0.0
		if absf(want - _t) > 0.001:
			_t = move_toward(_t, want, _speed * delta / length)
			_body.position = _a.lerp(_b, _ease(_t))
			queue_redraw()
		return
	if _wait > 0.0:
		_wait -= delta
		return
	if data.has("on_if"):
		queue_redraw()
	if _mode == "ride" and _dir == 0.0:
		if _rider and not _need_reboard and (_t > 0.0 or Game.check_condition(String(data.get("on_if", "")))):
			_dir = 1.0 if _t <= 0.0 else -1.0
		elif not _rider and _t >= 1.0:
			_dir = -1.0   # пустой подъёмник возвращается домой (в точку A)
		if _dir == 0.0:
			return
	_t = clampf(_t + _dir * _speed * delta / length, 0.0, 1.0)
	if _t <= 0.0 or _t >= 1.0:
		_wait = float(data.get("wait", 1.0))
		_dir = -_dir if _mode == "loop" else 0.0
		_need_reboard = _rider
	_body.position = _a.lerp(_b, _ease(_t))
	queue_redraw()


func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _draw() -> void:
	var p := _body.position if _body else Vector2.ZERO
	var w := _w * T
	draw_rect(Rect2(p.x - w * 0.5, p.y, w, 6), Color("#6b5a3a"))
	draw_rect(Rect2(p.x - w * 0.5, p.y, w, 2), Color("#a8905c"))
	# Цепи вверх — читается как подъёмник.
	draw_line(p + Vector2(-w * 0.4, 0), p + Vector2(-w * 0.4, -400), Color(0.35, 0.33, 0.3, 0.6), 1.0)
	draw_line(p + Vector2(w * 0.4, 0), p + Vector2(w * 0.4, -400), Color(0.35, 0.33, 0.3, 0.6), 1.0)
	if data.has("on_if"):
		# Огонёк противовеса: горит, когда подъёмник может ехать.
		var on := Game.check_condition(String(data["on_if"]))
		draw_circle(p + Vector2(0, 3), 2.5, Color("#ffd27a") if on else Color("#3a3036"))
