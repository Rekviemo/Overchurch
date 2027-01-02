extends RoomEntity
## Восковой огонёк: летает, держится над путником чуть в стороне и роняет
## горячие капли воска (перед каплей огонёк вспыхивает). Хрупкий: один удар.
## Хорошая цель для удара вверх и отскока.
## {"type":"candle_wisp","x":..,"y":..,"hp":1,"sight":8 (U),"leash":12 (U),
##  "every":2.2 (с между каплями)}

var hp := 1
var sight := 8.0 * U
var leash := 12.0 * U
var every := 2.2
var body: CharacterBody2D
var _home := Vector2.ZERO
var _t := 0.0
var _timer := 1.5
var _charge := 0.0
var _knock := Vector2.ZERO
var _flash := 0.0
var _dead := false
var _sprite: AnimatedSprite2D
const SIZE := Vector2(16, 16)
const CHARGE := 0.5


func setup() -> void:
	hp = int(data.get("hp", 1))
	sight = float(data.get("sight", 8.0)) * U
	leash = float(data.get("leash", 12.0)) * U
	every = float(data.get("every", 2.2))
	_t = randf() * TAU
	_timer = 1.0 + randf()
	if not data.has("sprite"):
		data["sprite"] = "res://assets/sprites/enemies/candle_wisp/candle_wisp.json"

	body = CharacterBody2D.new()
	body.collision_layer = WorldConst.LAYER_ENEMIES
	body.collision_mask = WorldConst.LAYER_WORLD
	body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	body.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)
	body.position = Vector2(0, -2.0 * U)
	add_child(body)
	_home = body.position

	var hurt := Area2D.new()
	hurt.collision_layer = WorldConst.LAYER_ENEMIES
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.set_meta("damage", 1)
	var hs := RectangleShape2D.new()
	hs.size = SIZE - Vector2(4, 4)
	var hc := CollisionShape2D.new()
	hc.shape = hs
	hurt.add_child(hc)
	body.add_child(hurt)

	_sprite = try_sprite("fly")
	if _sprite:
		remove_child(_sprite)
		body.add_child(_sprite)
	# Печать Памяти: за летучего врага можно зацепиться Нитью.
	add_to_group("thread_anchor")


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	var target := _home + Vector2(sin(_t * 0.8) * 14.0, sin(_t * 1.9) * 6.0)
	var p := get_tree().get_first_node_in_group("player") as Player
	var hunting := false
	if p and not Game.is_input_locked():
		var feet := p.global_position - global_position
		if feet.distance_to(body.position) < sight and feet.distance_to(_home) < leash:
			hunting = true
			# Над головой путника, чуть сбоку: капля падает перед ним.
			var side := 18.0 if sin(_t * 0.5) > 0.0 else -18.0
			target = feet + Vector2(side, -p.body_size.y - 2.6 * U + sin(_t * 3.0) * 5.0)
	if _charge > 0.0:
		_charge -= delta
		target = body.position   # замирает перед каплей
		if _charge <= 0.0:
			_drop()
	elif hunting:
		_timer -= delta
		if _timer <= 0.0:
			_timer = every
			_charge = CHARGE
			if _sprite and _sprite.sprite_frames.has_animation("attack"):
				_sprite.play("attack")
	var want := (target - body.position).limit_length(2.4 * U)
	if _knock.length() > 1.0:
		_knock = _knock.move_toward(Vector2.ZERO, 12.0 * U * delta)
		body.velocity = _knock
	else:
		body.velocity = body.velocity.move_toward(want, 8.0 * U * delta)
	body.move_and_slide()
	if _sprite:
		if absf(body.velocity.x) > 2.0:
			_sprite.scale.x = -1.0 if body.velocity.x < 0.0 else 1.0
		if _charge <= 0.0 and _sprite.animation != "fly" and _sprite.animation != "hurt":
			_sprite.play("fly")
	queue_redraw()


func _drop() -> void:
	Audio.play_sfx_id("wax_drop")
	var d := Wax.new()
	d.room = room
	d.position = body.global_position + Vector2(0, 8) - get_parent().global_position
	get_parent().add_child(d)


## Точка для Нити (Vector2.INF — цепляться не за что).
func pull_point() -> Vector2:
	if _dead or body == null:
		return Vector2.INF
	return body.global_position


## Путник оттолкнулся от врага Нитью: того отбрасывает вниз по ходу нити.
func thread_struck(dir: Vector2) -> void:
	if _dead:
		return
	_knock = Vector2(dir.x, 1.0).normalized() * 9.0 * U
	_flash = 0.12
	_charge = 0.0
	_timer = maxf(_timer, 1.2)


func take_hit(amount: int, from_pos: Vector2) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.12
	_charge = 0.0
	_knock = (body.global_position - from_pos).normalized() * 7.0 * U
	if hp <= 0:
		_dead = true
		_flash = 0.0
		DeathFx.disarm(body)
		Audio.play_sfx_id("wisp_death")
		queue_redraw()
		if _sprite:
			_sprite.modulate = Color.WHITE
			await DeathFx.play(self, _sprite, 0.0, true, "flame")
		queue_free()


func _draw() -> void:
	if _dead and not _sprite:
		return
	var c := body.position
	if _charge > 0.0:
		var k := 1.0 - _charge / CHARGE
		draw_circle(c, 9.0 + k * 5.0, Color(1.0, 0.75, 0.35, 0.15 + k * 0.35))
	if _sprite:
		_sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
		return
	draw_circle(c, 7, Color("#e8d8b0") if _flash <= 0.0 else Color.WHITE)
	draw_circle(c + Vector2(0, -7 + sin(_t * 12.0)), 3, Color("#ffb347"))


## Капля воска: падает, ранит, застывает на полу и через миг пропадает.
class Wax extends Area2D:
	var room: Room
	var _vy := 0.0
	var _life := 0.0
	var _landed := -1.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var s := RectangleShape2D.new()
		s.size = Vector2(6, 8)
		var c := CollisionShape2D.new()
		c.shape = s
		add_child(c)

	func _physics_process(delta: float) -> void:
		_life += delta
		if _landed >= 0.0:
			_landed += delta
			if _landed > 0.6:
				queue_free()
			queue_redraw()
			return
		_vy = minf(_vy + 700.0 * delta, 420.0)
		position.y += _vy * delta
		if _life > 4.0:
			queue_free()
		elif room and room.is_solid_at(global_position + Vector2(0, 4)):
			_landed = 0.0
			collision_layer = 0
		queue_redraw()

	func _draw() -> void:
		if _landed >= 0.0:
			var a := 1.0 - _landed / 0.6
			draw_rect(Rect2(-6, 2, 12, 2), Color(0.92, 0.85, 0.65, a))
			return
		draw_rect(Rect2(-2, -4, 4, 7), Color("#f2e6c4"))
		draw_rect(Rect2(-1, -6, 2, 2), Color("#ffb347"))
