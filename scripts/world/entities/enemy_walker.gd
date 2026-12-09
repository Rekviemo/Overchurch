extends RoomEntity
## Простейший противник-патрульный: ходит, разворачивается у стен и краёв,
## ранит касанием, отлетает от удара. Временная фигура, пока в GDD нет
## конкретных существ (§8.2: часть противников действует без воли,
## подчиняясь функции — этот как раз такой «механизм»).
## {"type":"enemy_walker","x":..,"y":..,"hp":3,"speed":2.0 (единиц U/с),
##  "damage":1,"sprite":"res://...json"?,"dir":-1|1}

var hp := 3
var speed := 2.0 * U
var dir := -1
var gravity := 40.0 * U
var body: CharacterBody2D
var _knock := 0.0
var _flash := 0.0
var _sprite: AnimatedSprite2D
var _size := Vector2(22, 56)   # под листы врагов 64×72 (acolyte, drowned, bell_bearer)
var _dead := false


func setup() -> void:
	hp = int(data.get("hp", 3))
	speed = float(data.get("speed", 2.0)) * U
	dir = -1 if int(data.get("dir", -1)) < 0 else 1

	body = CharacterBody2D.new()
	body.collision_layer = WorldConst.LAYER_ENEMIES
	body.collision_mask = WorldConst.LAYER_WORLD
	body.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = _size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -_size.y * 0.5)
	body.add_child(col)
	add_child(body)

	# Зона урона при касании (опрашивается хёртбоксом игрока).
	var hurt := Area2D.new()
	hurt.collision_layer = WorldConst.LAYER_ENEMIES
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.set_meta("damage", int(data.get("damage", 1)))
	var hs := RectangleShape2D.new()
	hs.size = _size - Vector2(4, 4)
	var hc := CollisionShape2D.new()
	hc.shape = hs
	hc.position = Vector2(0, -_size.y * 0.5)
	hurt.add_child(hc)
	body.add_child(hurt)

	_sprite = try_sprite("walk")
	if _sprite:
		remove_child(_sprite)
		body.add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_flash = maxf(_flash - delta, 0.0)
	body.velocity.y = minf(body.velocity.y + gravity * delta, 20.0 * U)
	if _knock > 0.0:
		_knock -= delta
		body.velocity.x = move_toward(body.velocity.x, 0.0, 30.0 * U * delta)
	else:
		body.velocity.x = dir * speed
	body.move_and_slide()

	if _knock <= 0.0 and body.is_on_floor():
		var ahead := body.global_position + Vector2(dir * (_size.x * 0.5 + 2.0), 0.0)
		var hit_wall := body.is_on_wall()
		var no_floor := room and not room.is_solid_at(ahead + Vector2(0, 4))
		var wall_cell := room and room.cell_at(ahead + Vector2(0, -4)) == "#"
		if hit_wall or no_floor or wall_cell:
			dir = -dir
	if _sprite:
		_sprite.scale.x = -1.0 if dir < 0 else 1.0
		_attack_anim()
	queue_redraw()


## Путник прямо перед врагом: замах (анимация attack, если она есть в листе).
func _attack_anim() -> void:
	if _knock > 0.0 or not _sprite.sprite_frames.has_animation("attack"):
		return
	if _sprite.animation == &"hurt" or (_sprite.animation == &"attack" and _sprite.is_playing()):
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var d := p.global_position - body.global_position
	if absf(d.y) < 40.0 and signf(d.x) == float(dir) and absf(d.x) < 1.6 * U:
		_sprite.play("attack")
		if not _sprite.animation_finished.is_connected(_back_to_walk):
			_sprite.animation_finished.connect(_back_to_walk, CONNECT_ONE_SHOT)


func take_hit(amount: int, from_pos: Vector2) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.12
	var away := signf(body.global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	body.velocity = Vector2(away * 6.0 * U, -4.0 * U)
	_knock = 0.2
	if hp <= 0:
		_die()
	elif _sprite and _sprite.sprite_frames.has_animation("hurt"):
		_sprite.play("hurt")
		if not _sprite.animation_finished.is_connected(_back_to_walk):
			_sprite.animation_finished.connect(_back_to_walk, CONNECT_ONE_SHOT)


func _back_to_walk() -> void:
	if not _dead and _sprite and _sprite.sprite_frames.has_animation("walk"):
		_sprite.play("walk")


func _die() -> void:
	# Враги возвращаются при повторном входе в комнату.
	_dead = true
	body.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	if _sprite and _sprite.sprite_frames.has_animation("death"):
		_sprite.play("death")
		await _sprite.animation_finished
	queue_free()


func _draw() -> void:
	if _sprite:
		_sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
		return
	var p := body.position
	var c := Color("#6e2f35") if _flash <= 0.0 else Color("#f4e8d0")
	draw_rect(Rect2(p.x - _size.x * 0.5, p.y - _size.y, _size.x, _size.y), c)
	draw_rect(Rect2(p.x + dir * 6 - 2, p.y - _size.y + 7, 4, 4), Color("#e6c46e"))
