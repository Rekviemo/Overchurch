extends RoomEntity
## Наземный противник с поведением: патруль, замечает путника, подходит,
## замахивается (видно заранее), бьёт, восстанавливается. Вид задаёт "kind":
##  - "acolyte"     — безликий аколит с кадилом: короткий взмах, после удара
##                    висит облачко ладана (ранит, если войти в него);
##  - "drowned"     — утопленник-паломник с багром: медленный, длинный выпад,
##                    может лежать в воде ("lurk": true) и подниматься рядом;
##  - "bell_bearer" — колокононосец: тяжёлый, не отлетает от ударов,
##                    бьёт колоколом о пол, по полу в обе стороны идут волны;
##  - "scribe"      — переписчик Архива: держит дистанцию, замахивается пером
##                    и швыряет кляксу чернил по дуге; клякса растекается лужей.
## {"type":"acolyte"|"drowned"|"bell_bearer","x":..,"y":..,"dir":-1|1,
##  "hp":?, "speed":? (U/с), "sight":? (U), "lurk":?, "sprite":? }
## Тип "scribe" тоже сюда (дальний бой).

const KINDS := {
	"acolyte": {"hp": 3, "speed": 2.0, "chase": 2.8, "sight": 7.0, "reach": 1.4,
		"windup": 0.45, "active": 0.2, "recover": 0.55, "size": Vector2(20, 50),
		"hit": Vector2(44, 34), "hit_dy": -30.0, "lunge": 2.0, "armor": false},
	"drowned": {"hp": 4, "speed": 1.2, "chase": 1.8, "sight": 6.0, "reach": 2.6,
		"windup": 0.7, "active": 0.25, "recover": 0.8, "size": Vector2(22, 50),
		"hit": Vector2(84, 14), "hit_dy": -34.0, "lunge": 4.0, "armor": false},
	"bell_bearer": {"hp": 8, "speed": 0.9, "chase": 1.3, "sight": 8.0, "reach": 1.8,
		"windup": 0.95, "active": 0.2, "recover": 1.1, "size": Vector2(30, 54),
		"hit": Vector2(56, 40), "hit_dy": -20.0, "lunge": 0.0, "armor": true},
	"scribe": {"hp": 3, "speed": 1.0, "chase": 1.6, "sight": 9.0, "reach": 8.0,
		"windup": 0.6, "active": 0.1, "recover": 0.8, "size": Vector2(20, 50),
		"hit": Vector2(4, 4), "hit_dy": -30.0, "lunge": 0.0, "armor": false, "ranged": true, "keep": 3.5},
}

enum St { LURK, RISE, PATROL, CHASE, WINDUP, ACTIVE, RECOVER, DEAD }

var kind := "acolyte"
var cfg: Dictionary
var hp := 3
var dir := -1
var st := St.PATROL
var body: CharacterBody2D
var _t := 0.0
var _cool := 0.0
var _knock := 0.0
var _flash := 0.0
var _sprite: AnimatedSprite2D
var _hit: Area2D
var _gravity := 40.0 * U


func setup() -> void:
	kind = String(data.get("type", "acolyte"))
	if not KINDS.has(kind):
		kind = "acolyte"
	cfg = KINDS[kind].duplicate()
	hp = Game.enemy_hp(int(data.get("hp", cfg["hp"])))
	if data.has("speed"):
		cfg["speed"] = float(data["speed"])
	if data.has("sight"):
		cfg["sight"] = float(data["sight"])
	dir = -1 if int(data.get("dir", -1)) < 0 else 1
	if not data.has("sprite"):
		data["sprite"] = "res://assets/sprites/enemies/%s/%s.json" % [kind, kind]
	var size: Vector2 = cfg["size"]

	body = CharacterBody2D.new()
	body.collision_layer = WorldConst.LAYER_ENEMIES
	body.collision_mask = WorldConst.LAYER_WORLD
	body.set_meta("hit_target", self)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector2(0, -size.y * 0.5)
	body.add_child(col)
	add_child(body)

	# Касание тела ранит всегда (опрашивается хёртбоксом путника).
	var touch := _area(size - Vector2(6, 8), Vector2(0, -size.y * 0.5))
	touch.collision_layer = WorldConst.LAYER_ENEMIES
	touch.set_meta("damage", 1)
	body.add_child(touch)

	# Зона удара по нарисованному оружию: кадр 2 анимации attack (фаза ACTIVE).
	var art := SpriteFramesLoader.opaque_rect(String(data["sprite"]), "attack", 2)
	if art.size != Vector2.ZERO and not cfg.get("ranged", false):
		var reach := art.end.x + 2.0
		var top := art.position.y
		# Оружие — верхние две трети фигуры перед телом; по высоте как раньше, если кадр узкий.
		cfg["hit"] = Vector2(reach, maxf(18.0, minf(cfg["hit"].y, -top * 0.6)))
		cfg["reach"] = minf(cfg["reach"], reach / U)
	# Зона удара: включается только в фазе ACTIVE.
	_hit = _area(cfg["hit"], Vector2.ZERO)
	_hit.set_meta("damage", 2 if kind == "bell_bearer" else 1)
	body.add_child(_hit)

	_sprite = try_sprite("walk")
	if _sprite:
		remove_child(_sprite)
		body.add_child(_sprite)

	if bool(data.get("lurk", false)):
		st = St.LURK
		if _sprite:
			_sprite.modulate.a = 0.0


func _area(size: Vector2, pos: Vector2) -> Area2D:
	var a := Area2D.new()
	a.collision_layer = 0
	a.collision_mask = 0
	a.monitoring = false
	var s := RectangleShape2D.new()
	s.size = size
	var c := CollisionShape2D.new()
	c.shape = s
	c.position = pos
	a.add_child(c)
	return a


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	if st == St.DEAD:
		return
	_flash = maxf(_flash - delta, 0.0)
	_cool = maxf(_cool - delta, 0.0)
	_t += delta
	body.velocity.y = minf(body.velocity.y + _gravity * delta, 20.0 * U)

	var p := _player()
	var to_p := Vector2.INF
	if p and not Game.is_input_locked():
		to_p = p.global_position - body.global_position
	var sees: bool = absf(to_p.x) < cfg["sight"] * U and absf(to_p.y) < 2.5 * U

	match st:
		St.LURK:
			body.velocity.x = 0.0
			if absf(to_p.x) < 3.5 * U and absf(to_p.y) < 2.0 * U:
				st = St.RISE
				_t = 0.0
				dir = 1 if to_p.x > 0 else -1
				Audio.play_sfx_id("drowned_rise")
		St.RISE:
			body.velocity.x = 0.0
			if _sprite:
				_sprite.modulate.a = clampf(_t / 0.6, 0.0, 1.0)
			if _t >= 0.6:
				st = St.CHASE
		St.PATROL, St.CHASE:
			if sees:
				st = St.CHASE
				dir = 1 if to_p.x > 0 else -1
			elif st == St.CHASE and (to_p == Vector2.INF or absf(to_p.x) > cfg["sight"] * U * 1.5):
				st = St.PATROL
			var spd: float = (cfg["chase"] if st == St.CHASE else cfg["speed"]) * U
			var move_dir := dir
			# Дальний бой: не подходит вплотную, а пятится, держа дистанцию.
			if cfg.get("ranged", false) and st == St.CHASE and absf(to_p.x) < float(cfg["keep"]) * U:
				move_dir = -dir
			if _knock > 0.0:
				_knock -= delta
				body.velocity.x = move_toward(body.velocity.x, 0.0, 30.0 * U * delta)
			else:
				body.velocity.x = move_dir * spd
				if cfg.get("ranged", false) and st == St.CHASE and absf(to_p.x) < float(cfg["reach"]) * U and absf(to_p.x) >= float(cfg["keep"]) * U:
					body.velocity.x = 0.0   # на нужной дистанции стоит и целится
				if _edge_ahead(move_dir):
					if st == St.PATROL:
						dir = -dir
					else:
						body.velocity.x = 0.0
			var vert: float = 4.0 if cfg.get("ranged", false) else 1.6
			if st == St.CHASE and _cool <= 0.0 and absf(to_p.x) < (cfg["reach"] + 0.6) * U and absf(to_p.y) < vert * U:
				_begin(St.WINDUP)
		St.WINDUP:
			body.velocity.x = move_toward(body.velocity.x, 0.0, 30.0 * U * delta)
			if _t >= cfg["windup"]:
				_begin(St.ACTIVE)
		St.ACTIVE:
			body.velocity.x = dir * cfg["lunge"] * U if not _edge_ahead() else 0.0
			if _t >= cfg["active"]:
				_begin(St.RECOVER)
		St.RECOVER:
			body.velocity.x = move_toward(body.velocity.x, 0.0, 30.0 * U * delta)
			if _t >= cfg["recover"]:
				st = St.CHASE
				_cool = 0.4
				_anim("walk")
	body.move_and_slide()
	_update_sprite()
	queue_redraw()


func _edge_ahead(d: int = 0) -> bool:
	if d == 0:
		d = dir
	if not room or not body.is_on_floor():
		return false
	var half: float = cfg["size"].x * 0.5 + 2.0
	var ahead := body.global_position + Vector2(d * half, 0.0)
	return body.is_on_wall() or not room.is_solid_at(ahead + Vector2(0, 4)) \
			or room.cell_at(ahead + Vector2(0, -4)) == "#" or room.is_hazard_near(ahead + Vector2(0, -2), 4.0)


func _begin(s: St) -> void:
	st = s
	_t = 0.0
	match s:
		St.WINDUP:
			Audio.play_sfx_id("%s_windup" % kind)
		St.ACTIVE:
			var reach: float = cfg["hit"].x * 0.5
			(_hit.get_child(0) as CollisionShape2D).position = Vector2(dir * reach, cfg["hit_dy"])
			_hit.collision_layer = WorldConst.LAYER_ENEMIES
			Audio.play_sfx_id("%s_attack" % kind)
			if kind == "bell_bearer":
				_slam()
			elif kind == "scribe":
				_throw_ink()
		St.RECOVER:
			_hit.collision_layer = 0
			if kind == "acolyte":
				_smoke()


## Колокол о пол: тряска и две волны по полу.
func _slam() -> void:
	var w := world()
	if w:
		w.shake(0.25)
	for d in [-1, 1]:
		var wave := Shock.new()
		wave.dir = d
		wave.room = room
		wave.position = body.global_position + Vector2(d * 20, 0) - get_parent().global_position
		get_parent().add_child(wave)


## Клякса по дуге туда, где путник будет через ~0.8 с (с небольшим упреждением).
func _throw_ink() -> void:
	_hit.collision_layer = 0
	var p := _player()
	if p == null:
		return
	var ink := Ink.new()
	ink.room = room
	var from: Vector2 = body.global_position + Vector2(dir * 14, -44) - get_parent().global_position
	var target: Vector2 = p.global_position + Vector2(p.velocity.x * 0.35, 0) - get_parent().global_position
	ink.position = from
	var t := 0.8
	ink.velocity = Vector2((target.x - from.x) / t, (target.y - from.y - 0.5 * Ink.GRAV * t * t) / t)
	get_parent().add_child(ink)


## Облачко ладана там, где прошёл взмах кадила.
func _smoke() -> void:
	var s := Smoke.new()
	s.position = body.global_position + Vector2(dir * 26, -26) - get_parent().global_position
	get_parent().add_child(s)


func _update_sprite() -> void:
	if not _sprite:
		return
	_sprite.scale.x = -1.0 if dir < 0 else 1.0
	var frames := _sprite.sprite_frames
	match st:
		St.WINDUP, St.ACTIVE, St.RECOVER:
			if frames.has_animation("attack"):
				if _sprite.animation != "attack":
					_sprite.play("attack")
				_sprite.pause()
				var n := frames.get_frame_count("attack")
				var f := 0
				if st == St.WINDUP:
					f = 0 if _t < cfg["windup"] * 0.5 else 1
				elif st == St.ACTIVE:
					f = 2
				else:
					f = mini(3, n - 1)
				# Перед ударом фигура подрагивает: так замах читается.
				_sprite.position.x = sin(_t * 60.0) * 1.0 if st == St.WINDUP and _t > cfg["windup"] * 0.6 else 0.0
				_sprite.frame = mini(f, n - 1)
		_:
			_sprite.position.x = 0.0
			if _sprite.animation == "attack" or (_sprite.animation != "hurt" and _sprite.animation != "walk"):
				_anim("walk")
			if _sprite.animation == "walk":
				_sprite.speed_scale = 0.0 if absf(body.velocity.x) < 1.0 else 1.0


func _anim(a: String) -> void:
	if _sprite and _sprite.sprite_frames.has_animation(a):
		_sprite.speed_scale = 1.0
		_sprite.play(a)


func is_armored() -> bool:
	return bool(cfg.get("armor", false))


## Колокольный зов оглушает: стоит, не атакует.
func bell_stun(t: float) -> void:
	if hp <= 0:
		return
	_knock = maxf(_knock, t)
	body.velocity.x = 0.0
	if st in [St.WINDUP, St.ACTIVE]:
		_hit.collision_layer = 0
		st = St.CHASE
	_cool = maxf(_cool, t)

func take_hit(amount: int, from_pos: Vector2) -> void:
	if st == St.DEAD or st == St.LURK:
		return
	hp -= amount
	_flash = 0.12
	if hp <= 0:
		_die()
		return
	if st == St.PATROL:
		st = St.CHASE
		dir = 1 if from_pos.x > body.global_position.x else -1
	if cfg["armor"]:
		return   # колокононосец не сбивается с замаха
	var away := signf(body.global_position.x - from_pos.x)
	if away == 0.0:
		away = 1.0
	body.velocity = Vector2(away * 6.0 * U, -3.0 * U)
	_knock = 0.2
	if st in [St.WINDUP, St.ACTIVE]:
		# Удар во время замаха сбивает его: награда за риск.
		_hit.collision_layer = 0
		st = St.CHASE
		_cool = 0.6
	if st != St.RECOVER and _sprite and _sprite.sprite_frames.has_animation("hurt"):
		_sprite.play("hurt")
		if not _sprite.animation_finished.is_connected(_after_hurt):
			_sprite.animation_finished.connect(_after_hurt, CONNECT_ONE_SHOT)


func _after_hurt() -> void:
	if st != St.DEAD and st != St.WINDUP and st != St.ACTIVE and st != St.RECOVER:
		_anim("walk")


func _die() -> void:
	# Враги возвращаются при повторном входе в комнату.
	st = St.DEAD
	_hit.set_deferred("collision_layer", 0)
	DeathFx.disarm(body)
	Audio.play_sfx_id("%s_death" % kind)
	if _sprite:
		_sprite.position.x = 0.0
		await DeathFx.play(self, _sprite, DeathFx.away_from_player(self), false)
	queue_free()


func _draw() -> void:
	if _sprite:
		var a := _sprite.modulate.a
		_sprite.modulate = Color(3, 3, 3, a) if _flash > 0.0 else Color(1, 1, 1, a)
		# Отблеск замаха над головой: предупреждение, даже если лист плохо читается.
		if st == St.WINDUP:
			var k: float = clampf(_t / cfg["windup"], 0.0, 1.0)
			draw_circle(body.position + Vector2(dir * 10, -cfg["size"].y - 6), 2.0 + k * 2.0, Color(1, 0.85, 0.55, 0.4 + k * 0.5))
		return
	if st == St.DEAD or st == St.LURK:
		return
	var p := body.position
	var size: Vector2 = cfg["size"]
	var c := Color("#6e2f35") if _flash <= 0.0 else Color("#f4e8d0")
	if st == St.WINDUP:
		c = c.lerp(Color("#e6c46e"), 0.4)
	draw_rect(Rect2(p.x - size.x * 0.5, p.y - size.y, size.x, size.y), c)
	if st == St.ACTIVE:
		draw_rect(Rect2(p.x + (0 if dir > 0 else -cfg["hit"].x), p.y + cfg["hit_dy"] - cfg["hit"].y * 0.5, cfg["hit"].x, cfg["hit"].y), Color(1, 0.9, 0.6, 0.35))


## Волна от удара колокола: бежит по полу, гаснет у стены, края или через 6U.
class Shock extends Area2D:
	var dir := 1
	var room: Room
	var _d := 0.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var s := RectangleShape2D.new()
		s.size = Vector2(16, 14)
		var c := CollisionShape2D.new()
		c.shape = s
		c.position = Vector2(0, -7)
		add_child(c)

	func _physics_process(delta: float) -> void:
		var step := 5.0 * WorldConst.MOVE_UNIT * delta
		position.x += dir * step
		_d += step
		var g := global_position
		if _d > 6.0 * WorldConst.MOVE_UNIT or (room and (not room.is_solid_at(g + Vector2(dir * 8, 4)) or room.cell_at(g + Vector2(dir * 8, -6)) == "#")):
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - _d / (6.0 * WorldConst.MOVE_UNIT)
		for i in 3:
			var h := 14.0 - i * 4.0
			draw_line(Vector2(-i * 5 * dir, 0), Vector2(-i * 5 * dir, -h), Color(0.9, 0.8, 0.55, a * (1.0 - i * 0.3)), 2.0)


## Клякса чернил: летит по дуге, на полу растекается лужей (ранит 1.2 с), потом сохнет.
class Ink extends Area2D:
	const GRAV := 700.0
	var room: Room
	var velocity := Vector2.ZERO
	var _puddle := -1.0
	var _life := 0.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		set_meta("boss_projectile", true)
		var s := CircleShape2D.new()
		s.radius = 5.0
		var c := CollisionShape2D.new()
		c.shape = s
		add_child(c)

	func _physics_process(delta: float) -> void:
		_life += delta
		if _puddle >= 0.0:
			_puddle += delta
			if _puddle > 1.2:
				collision_layer = 0
			if _puddle > 1.7:
				queue_free()
			queue_redraw()
			return
		velocity.y += GRAV * delta
		position += velocity * delta
		if _life > 3.0:
			queue_free()
			return
		if room and velocity.y > 0.0 and room.is_solid_at(global_position + Vector2(0, 5)):
			# Лужа: плоская зона на полу.
			_puddle = 0.0
			position.y = floorf((global_position.y + 5.0) / WorldConst.TILE) * WorldConst.TILE - get_parent().global_position.y
			var sh := RectangleShape2D.new()
			sh.size = Vector2(26, 6)
			(get_child(0) as CollisionShape2D).set_deferred("shape", sh)
			(get_child(0) as CollisionShape2D).set_deferred("position", Vector2(0, -3))
			Audio.play_sfx_id("wax_drop", -6.0)
		queue_redraw()

	func _draw() -> void:
		var ink := Color(0.08, 0.05, 0.1, 0.95)
		if _puddle >= 0.0:
			var k := clampf(_puddle / 0.15, 0.0, 1.0)
			var a := 1.0 if _puddle < 1.2 else clampf(1.0 - (_puddle - 1.2) / 0.5, 0.0, 1.0)
			draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, 6.0 + 8.0 * k, Color(ink, ink.a * a))
			draw_set_transform(Vector2.ZERO)
			draw_rect(Rect2(-3, -2, 2, 1), Color(0.55, 0.2, 0.25, 0.6 * a))
			return
		draw_circle(Vector2.ZERO, 4.0, ink)
		draw_circle(Vector2(-1, -1), 1.5, Color(0.5, 0.2, 0.3, 0.9))
		draw_line(Vector2.ZERO, -velocity.normalized() * 7.0, Color(ink, 0.5), 2.0)


## Облачко ладана: ранит 1.2 с, потом рассеивается.
class Smoke extends Area2D:
	var _t := 0.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var s := CircleShape2D.new()
		s.radius = 11.0
		var c := CollisionShape2D.new()
		c.shape = s
		add_child(c)

	func _physics_process(delta: float) -> void:
		_t += delta
		position.y -= 6.0 * delta
		if _t > 0.9:
			collision_layer = 0
		if _t > 1.4:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := clampf(1.4 - _t, 0.0, 1.0) * 0.55
		for i in 4:
			var o := Vector2(cos(i * 1.7 + _t * 2.0), sin(i * 2.3 + _t)) * (5.0 + _t * 6.0)
			draw_circle(o, 6.0 + _t * 4.0, Color(0.75, 0.72, 0.68, a))
