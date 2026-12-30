extends RoomEntity
## Ящик для головоломок: толкается путником (идти в него, стоя на полу), падает,
## на нём можно стоять. Жмёт нажимные плиты (weight_plate) и гасит луч (light_beam).
## {"type":"crate","x":..,"y":..,"w":2,"h":2} — x,y: клетка под левым-нижним углом? нет:
## x,y как у прочих — клетка ног (середина нижнего края ящика = низ этой клетки).
## Положение не сохраняется: после выхода из комнаты ящик снова на месте.

const PUSH_SPEED := 2.4     # U/с
const GRAV := 1800.0

var body: AnimatableBody2D
var size := Vector2(32, 32)
var _vy := 0.0
var _start := Vector2.ZERO
var _push_snd := 0.0


func setup() -> void:
	size = Vector2(int(data.get("w", 2)), int(data.get("h", 2))) * T
	add_to_group("crates")
	body = AnimatableBody2D.new()
	body.sync_to_physics = false
	body.collision_layer = WorldConst.LAYER_WORLD
	body.collision_mask = WorldConst.LAYER_WORLD
	var sh := RectangleShape2D.new()
	sh.size = size - Vector2(0.5, 0.0)   # по высоте ровно: ящик в яме вровень с полом
	var col := CollisionShape2D.new()
	col.shape = sh
	col.position = Vector2(0, -size.y * 0.5)
	body.add_child(col)
	add_child(body)
	_start = position


## Прямоугольник ящика в координатах комнаты.
func rect() -> Rect2:
	return Rect2(position + Vector2(-size.x * 0.5, -size.y), size)


func _move(motion: Vector2) -> bool:
	var c := KinematicCollision2D.new()
	if body.test_move(body.global_transform, motion, c):
		position += c.get_travel()
		return true
	position += motion
	return false


func _physics_process(delta: float) -> void:
	_vy = minf(_vy + GRAV * delta, 900.0)
	if _move(Vector2(0, _vy * delta)):
		_vy = 0.0
	if room and position.y > float(room.height * T) + 64.0:
		position = _start
		_vy = 0.0
	_push_snd = maxf(0.0, _push_snd - delta)
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or not p.is_on_floor() or Game.is_input_locked():
		return
	var dir := Input.get_axis("move_left", "move_right")
	if dir == 0.0:
		return
	var pr := rect()
	var feet: Vector2 = p.position
	# Толкать можно и с приступка в одну клетку (у стен стоят приступки, чтобы ящик не зажать).
	if feet.y < pr.end.y - 20.0 or feet.y > pr.end.y + 6.0:
		return
	var half: float = p.body_size.x * 0.5
	var touching := (dir > 0.0 and absf(feet.x + half - pr.position.x) < 3.0) \
			or (dir < 0.0 and absf(feet.x - half - pr.end.x) < 3.0)
	if not touching:
		return
	var step := Vector2(dir * PUSH_SPEED * U * delta, 0)
	if body.test_move(body.global_transform, step):
		# Уступ в пару пикселей (ящик в яме чуть ниже пола) — переступаем.
		var up := Vector2(0, -3.0)
		if not body.test_move(body.global_transform, up) \
				and not body.test_move(body.global_transform.translated(up), step):
			position += up
	if not _move(step):
		if _push_snd <= 0.0:
			_push_snd = 0.35
			Audio.play_sfx_id("door_creak", -16.0, 1.6)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(-size.x * 0.5, -size.y), size)
	draw_rect(r, Color("#5a4128"))
	draw_rect(r.grow(-2), Color("#7a5a36"))
	var y := r.position.y + 2.0
	while y < r.end.y - 2.0:
		draw_line(Vector2(r.position.x + 2, y), Vector2(r.end.x - 2, y), Color("#5a4128"), 1.0)
		y += 6.0
	draw_line(r.position + Vector2(2, 2), r.end - Vector2(2, 2), Color("#4a3420"), 2.0)
	draw_line(Vector2(r.end.x - 2, r.position.y + 2), Vector2(r.position.x + 2, r.end.y - 2), Color("#4a3420"), 2.0)
	draw_rect(r, Color("#2e2014"), false, 1.0)
