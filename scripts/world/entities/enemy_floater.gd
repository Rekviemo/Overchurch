extends RoomEntity
## Летающий противник (Архив): висит, покачиваясь, у своего места; заметив
## путника, медленно плывёт к нему по прямой, сквозь воздух, но не сквозь
## стены. Ранит касанием, отлетает от удара. Временная фигура без лора:
## вихрь страниц. Можно бить снизу и сверху (отскок).
## {"type":"enemy_floater","x":..,"y":..,"hp":2,"speed":1.6 (U/с),
##  "sight":6 (U),"leash":10 (U, дальше от дома не улетает),"sprite":"res://...json"?}

var hp := 2
var speed := 1.6 * U
var sight := 6.0 * U
var leash := 10.0 * U
var body: CharacterBody2D
var _home := Vector2.ZERO
var _t := 0.0
var _knock := Vector2.ZERO
var _flash := 0.0
var _dead := false
var _sprite: AnimatedSprite2D
const SIZE := Vector2(20, 20)


func setup() -> void:
	hp = Game.enemy_hp(int(data.get("hp", 2)))
	speed = float(data.get("speed", 1.6)) * U
	sight = float(data.get("sight", 6.0)) * U
	leash = float(data.get("leash", 10.0)) * U
	_t = randf() * TAU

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
	body.position = Vector2(0, -U)   # парит на уровне груди
	add_child(body)
	_home = body.position

	var hurt := Area2D.new()
	hurt.collision_layer = WorldConst.LAYER_ENEMIES
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.set_meta("damage", int(data.get("damage", 1)))
	var hs := RectangleShape2D.new()
	hs.size = SIZE - Vector2(4, 4)
	var hc := CollisionShape2D.new()
	hc.shape = hs
	hurt.add_child(hc)
	body.add_child(hurt)

	if not data.has("sprite"):
		data["sprite"] = "res://assets/sprites/enemies/page_swirl/page_swirl.json"
	_sprite = try_sprite("fly")
	if _sprite:
		remove_child(_sprite)
		body.add_child(_sprite)
	# Печать Памяти: за летучего врага можно зацепиться Нитью.
	add_to_group("thread_anchor")


func _physics_process(delta: float) -> void:
	if _dead:
		queue_redraw()
		return
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	var target := _home + Vector2(sin(_t * 0.9) * 10.0, sin(_t * 1.7) * 6.0)
	var p := get_tree().get_first_node_in_group("player") as Player
	if p and not Game.is_input_locked():
		var chest := p.global_position + Vector2(0, -p.body_size.y * 0.6) - global_position
		if chest.distance_to(body.position) < sight and chest.distance_to(_home) < leash:
			target = chest + Vector2(0, sin(_t * 3.0) * 8.0)
	var want := (target - body.position).limit_length(speed)
	if _knock.length() > 1.0:
		_knock = _knock.move_toward(Vector2.ZERO, 12.0 * U * delta)
		body.velocity = _knock
	else:
		body.velocity = body.velocity.move_toward(want, 6.0 * U * delta)
	body.move_and_slide()
	if _sprite:
		_sprite.scale.x = -1.0 if body.velocity.x < 0.0 else 1.0
	queue_redraw()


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


func take_hit(amount: int, from_pos: Vector2) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.12
	_knock = (body.global_position - from_pos).normalized() * 7.0 * U
	if hp > 0 and _sprite and _sprite.sprite_frames.has_animation("hurt"):
		_sprite.play("hurt")
		_sprite.animation_finished.connect(func() -> void:
			if not _dead and _sprite:
				_sprite.play("fly"), CONNECT_ONE_SHOT)
	if hp <= 0:
		_dead = true
		_flash = 0.0
		DeathFx.disarm(body)
		if _sprite and _sprite.sprite_frames.has_animation("death"):
			# Вихрь распадается: страницы разлетаются (кадры death) и тают.
			_sprite.modulate = Color.WHITE
			_sprite.play("death")
			Audio.play_sfx_id("pages_rustle", -4.0)
			var tw := create_tween()
			tw.tween_interval(0.35)
			tw.tween_property(self, "modulate:a", 0.0, 0.3)
			await tw.finished
		elif _sprite:
			_sprite.modulate = Color.WHITE
			await DeathFx.play(self, _sprite, DeathFx.away_from_player(self), true)
		else:
			await _scatter()
		queue_free()


## Без листа спрайтов: вихрь распадается, страницы разлетаются и опадают.
var _scatter_t := -1.0


func _scatter() -> void:
	_scatter_t = 0.0
	var tw := create_tween()
	tw.tween_property(self, "_scatter_t", 1.0, 0.7)
	await tw.finished


func _draw() -> void:
	if _sprite:
		_sprite.modulate = Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
		return
	if _dead:
		if _scatter_t >= 0.0:
			var c0 := body.position
			var a0 := 1.0 - _scatter_t
			for i in 4:
				var ang := i * TAU / 4.0 + 0.4
				var o := c0 + Vector2(cos(ang), sin(ang) * 0.6) * (10.0 + 30.0 * _scatter_t) + Vector2(0, 40.0 * _scatter_t * _scatter_t)
				draw_set_transform(o, _scatter_t * 3.0 * (1.0 if i % 2 == 0 else -1.0))
				draw_rect(Rect2(Vector2(-4, -3), Vector2(8, 6)), Color(0.85, 0.8, 0.65, a0))
			draw_set_transform(Vector2.ZERO)
		return
	# Заглушка: вихрь из нескольких страниц вокруг тёмной середины.
	var c := body.position
	draw_circle(c, 6, Color(0.12, 0.1, 0.12, 0.9))
	var page := Color("#d8cba6") if _flash <= 0.0 else Color.WHITE
	for i in 4:
		var a := _t * 4.0 + i * TAU / 4.0
		var o := c + Vector2(cos(a), sin(a) * 0.6) * 10.0
		draw_rect(Rect2(o - Vector2(4, 3), Vector2(8, 6)), page)
