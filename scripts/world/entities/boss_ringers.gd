extends SubBoss
## Подбосс Противовесов: Двое звонарей. Старший и младший, у обоих вместо
## головы колокол. Бьют по очереди, в такт, одна полоса здоровья на двоих.
##
## {"type":"boss_ringers","flag":"ringers","hp":28,"arena":[x0,x1],"start_x":..,
##  "speaker":"ringers","start_event":"boss_ringers_start",
##  "sprites":[старший, младший], "x2": клетка младшего,
##  "dialogue_before":..,"dialogue_after":..,"fade_event":..}
##
## Сам узел босса стоит на месте (реплики, волны); тела — два дочерних Body.
## Атаки (ведущий бьёт, второй отходит в сторону):
##  Било — замах (колокол вспыхивает), удар в пол: по полу в обе стороны бегут
##     волны. Перепрыгнуть.
##  Звон — колокол-голова звенит, от него расходится кольцо. Отойти или пройти
##     рывком сквозь кольцо.
##  Таран (II+) — пригибается и бежит к стене головой вперёд. Перепрыгнуть;
##     о стену он оглушается (окно).
##  III «В такт» — оба бьют одновременно с краёв, волны идут навстречу;
##     с потолка падают колокола (тень на полу).

enum A { WALK, WINDUP, SLAM, TOLL, CHARGE_WIND, CHARGE, STUN, IDLE, DEAD }

const SIZE := Vector2(30, 84)
const WAVE_SPEED := 9.0
const WAVE_RANGE := 7.0

var bodies: Array = []
var act := A.IDLE          # для сценария наблюдения: действие ведущего
var _lead := 0
var _t := 0.0
var _count := 0
var _waves: Array = []      # {x, dir, left}
var _rings: Array = []      # {c: Vector2, r, hit}
var _drops: Array = []      # {x, t, y}
var _glow := 0.0


func _hurtbox_size() -> Vector2:
	return SIZE


func _phase_count() -> int:
	return 3


func _k() -> float:
	return [1.0, 1.0, 0.9, 0.8][phase]


func _boss_setup() -> void:
	if stage == Stage.GONE:
		return
	# Тело узла босса не бьют — бьют двоих.
	_hit_area.collision_layer = 0
	_contact.collision_layer = 0
	var sp: Array = data.get("sprites", [])
	var x2 := float(data.get("x2", float(data.get("x", 0)) - 10.0)) * T + T * 0.5
	for i in 2:
		var b := Body.new()
		b.boss = self
		b.top_level = true
		add_child(b)
		b.global_position = Vector2(global_position.x if i == 0 else x2, floor_y())
		b.build(String(sp[i]) if i < sp.size() else "")
		bodies.append(b)


func set_contact(on: bool) -> void:
	for b in bodies:
		b.set_contact(on)


func is_armored() -> bool:
	return invulnerable


func _start_fight() -> void:
	super._start_fight()
	_t = 0.8
	for b in bodies:
		b.go(A.WALK, 0.0)


func _fight(delta: float) -> void:
	_t -= delta
	_glow += delta
	_step_waves(delta)
	_step_rings(delta)
	_step_drops(delta)
	for b in bodies:
		b.step(delta)
	var lead: Body = bodies[_lead]
	act = lead.act
	if invulnerable:
		return
	var other: Body = bodies[1 - _lead]
	if _t <= 0.0 and lead.act in [A.WALK, A.IDLE] and other.act in [A.WALK, A.IDLE] \
			and lead.target_x == 0.0 and other.target_x == 0.0:
		_choose()


func _choose() -> void:
	_count += 1
	_lead = 1 - _lead
	var lead: Body = bodies[_lead]
	var other: Body = bodies[1 - _lead]
	if phase >= 3 and _count % 3 == 0:
		# В такт: оба с краёв, одновременно.
		lead.go_slam_at(arena_x0 + 40.0)
		other.go_slam_at(arena_x1 - 40.0)
		_t = 2.6 * _k()
		_drop_bells()
		return
	var d := absf(lead.global_position.x - player_x())
	if phase >= 2 and _count % 3 == 1:
		lead.go(A.CHARGE_WIND, 0.6 * _k())
	elif d < 3.0 * U:
		lead.go(A.WINDUP, 0.5 * _k(), true)  # «звон» вблизи
	else:
		lead.go(A.WINDUP, 0.6 * _k())
	other.go(A.WALK, 0.0)
	_t = 1.6 * _k()


func player_x() -> float:
	var pl := player()
	return pl.global_position.x if pl else (arena_x0 + arena_x1) * 0.5


# ---------------------------------------------------------------- снаряды (рисует узел босса)

func slam_waves(x: float) -> void:
	for dir in [-1.0, 1.0]:
		_waves.append({"x": x + dir * 24.0, "dir": dir, "left": WAVE_RANGE * U})
	shake(0.2)
	Audio.play_sfx_id("bell_bearer_attack")


func toll_ring(c: Vector2) -> void:
	_rings.append({"c": c, "r": 6.0, "hit": false})
	Audio.play_sfx_id("bell_toll", -4.0)


func _drop_bells() -> void:
	var x := player_x()
	for i in 3:
		var dx := (i - 1) * 3.5 * U
		_drops.append({"x": clampf(x + dx, arena_x0 + 20.0, arena_x1 - 20.0), "t": 0.9 + i * 0.25, "y": 0.0})


func _step_waves(delta: float) -> void:
	var keep: Array = []
	for w in _waves:
		var s: float = WAVE_SPEED * U * delta
		w["x"] += float(w["dir"]) * s
		w["left"] -= s
		if w["left"] > 0.0 and w["x"] > arena_x0 and w["x"] < arena_x1:
			hurt_rect(Rect2(float(w["x"]) - 8.0, floor_y() - 16.0, 16.0, 16.0))
			keep.append(w)
	_waves = keep


func _step_rings(delta: float) -> void:
	var keep: Array = []
	var pl := player()
	for r in _rings:
		r["r"] += 3.6 * U * delta
		if r["r"] > 3.4 * U:
			continue
		if pl and not r["hit"]:
			var pc: Vector2 = pl.global_position + Vector2(0, -28)
			var dd := pc.distance_to(r["c"])
			if dd < float(r["r"]) + 8.0 and dd > float(r["r"]) - 14.0:
				r["hit"] = hurt_rect(Rect2(pl.global_position + Vector2(-9, -56), Vector2(18, 56)))
		keep.append(r)
	_rings = keep


func _step_drops(delta: float) -> void:
	var keep: Array = []
	for d in _drops:
		d["t"] -= delta
		if d["t"] <= 0.0:
			d["y"] += 22.0 * U * delta
			var top := floor_y() - 15.0 * T + float(d["y"])
			if top >= floor_y() - 26.0:
				hurt_rect(Rect2(float(d["x"]) - 14.0, floor_y() - 30.0, 28.0, 30.0))
				Audio.play_sfx_id("bell_toll", -8.0)
				shake(0.1)
				continue
			hurt_rect(Rect2(float(d["x"]) - 12.0, top, 24.0, 26.0))
		keep.append(d)
	_drops = keep


func _on_phase(n: int) -> void:
	invulnerable = true
	set_contact(false)
	_waves.clear()
	_rings.clear()
	bark("ringers_bark_phase%d" % n, 2.6)
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.9, 0.7), 0.3)
	Audio.play_sfx_id("bell_toll")
	for b in bodies:
		b.go(A.IDLE, 0.0)
		b.play("hurt")
	await get_tree().create_timer(1.4).timeout
	if stage == Stage.FIGHT:
		invulnerable = false
		set_contact(true)
		_t = 0.4


func _sub_defeat() -> void:
	_waves.clear()
	_rings.clear()
	_drops.clear()
	for b in bodies:
		b.die()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if stage == Stage.DEAD:
		for b in bodies:
			b.queue_redraw()


func _boss_draw() -> void:
	var fl := local_floor()
	for b in bodies:
		b.modulate.a = fade
	if stage != Stage.FIGHT:
		return
	for w in _waves:
		var x: float = float(w["x"]) - global_position.x
		var k: float = clampf(float(w["left"]) / (WAVE_RANGE * U), 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 10, fl), Vector2(x, fl - 16.0 * (0.5 + 0.5 * k)), Vector2(x + 10, fl)]),
			Color(0.95, 0.8, 0.5, 0.75))
		draw_line(Vector2(x - 10, fl - 1), Vector2(x + 10, fl - 1), Color(1, 0.95, 0.8, 0.9), 1.0)
	for r in _rings:
		var c: Vector2 = r["c"] - global_position
		var rr: float = r["r"]
		var a := 1.0 - rr / (3.4 * U)
		draw_arc(c, rr, 0, TAU, 40, Color(1, 0.88, 0.6, 0.85 * a), 3.0)
		draw_arc(c, rr - 5.0, 0, TAU, 40, Color(1, 0.95, 0.8, 0.35 * a), 1.0)
	for d in _drops:
		var x: float = float(d["x"]) - global_position.x
		if float(d["t"]) > 0.0:
			var k := clampf(1.0 - float(d["t"]) / 1.2, 0.0, 1.0)
			draw_rect(Rect2(x - 14.0 * k, fl - 3.0, 28.0 * k, 3.0), Color(0, 0, 0, 0.5))
			draw_line(Vector2(x, fl - 15.0 * T), Vector2(x, fl), Color(1, 0.85, 0.6, 0.12 + 0.2 * k), 1.0)
		else:
			var top := fl - 15.0 * T + float(d["y"])
			draw_rect(Rect2(x - 14.0, fl - 3.0, 28.0, 3.0), Color(0, 0, 0, 0.6))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 6, top), Vector2(x + 6, top), Vector2(x + 12, top + 22),
				Vector2(x - 12, top + 22)]), Color("#a88a4e"))
			draw_line(Vector2(x - 12, top + 22), Vector2(x + 12, top + 22), Color("#4a3b22"), 2.0)


# ---------------------------------------------------------------- тело звонаря

class Body extends Node2D:
	var boss
	var sprite: AnimatedSprite2D
	var act := A.IDLE
	var t := 0.0
	var face := 1.0
	var flash := 0.0
	var toll := false
	var target_x := 0.0
	var hp: int:
		get:
			return boss.hp
	var max_hp: int:
		get:
			return boss.max_hp
	var _hit: Area2D
	var _contact: Area2D

	func build(sheet_path: String) -> void:
		_hit = _area(Vector2(30, 84), WorldConst.LAYER_ENEMIES)
		_hit.set_meta("hit_target", self)
		_contact = _area(Vector2(22, 74), 0)
		_contact.set_meta("damage", 1)
		if sheet_path != "" and FileAccess.file_exists(sheet_path):
			var sh := SpriteFramesLoader.load_sheet(sheet_path)
			if not sh.is_empty():
				sprite = AnimatedSprite2D.new()
				sprite.sprite_frames = sh["frames"]
				sprite.centered = false
				sprite.offset = sh["offset"]
				add_child(sprite)
				sprite.play("idle")
				sprite.animation_finished.connect(_anim_done)

	func _area(size: Vector2, layer: int) -> Area2D:
		var a := Area2D.new()
		a.collision_layer = layer
		a.collision_mask = 0
		a.monitoring = false
		var sh := RectangleShape2D.new()
		sh.size = size
		var col := CollisionShape2D.new()
		col.shape = sh
		col.position = Vector2(0, -size.y * 0.5)
		a.add_child(col)
		add_child(a)
		return a

	func take_hit(amount: int, from_pos: Vector2) -> void:
		if boss.invulnerable or act == A.DEAD:
			return
		flash = 0.1
		boss.take_hit(amount, from_pos)
		if act in [A.WALK, A.IDLE] and boss.hp > 0:
			play("hurt")

	func is_armored() -> bool:
		return boss.invulnerable

	func set_contact(on: bool) -> void:
		if act == A.DEAD:
			on = false
		_contact.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES if on else 0)

	func play(anim: String) -> void:
		if sprite and sprite.sprite_frames.has_animation(anim):
			sprite.stop()
			sprite.play(anim)

	func _anim_done() -> void:
		if act == A.DEAD:
			return
		if String(sprite.animation) in ["hurt", "slam"]:
			sprite.play("walk" if act == A.WALK else "idle")

	func face_to(x: float) -> void:
		face = 1.0 if x >= global_position.x else -1.0
		if sprite:
			sprite.flip_h = face < 0.0

	func go(a: int, time: float, ring: bool = false) -> void:
		act = a
		t = time
		toll = ring
		match a:
			A.WALK:
				play("walk")
			A.IDLE:
				play("idle")
			A.WINDUP:
				face_to(boss.player_x())
				play("toll" if ring else "windup")
				Audio.play_sfx_id("bell_bearer_windup", -3.0)
			A.CHARGE_WIND:
				face_to(boss.player_x())
				play("charge")
				Audio.play_sfx_id("door_creak", -4.0)

	## «В такт»: дойти до точки и ударить.
	func go_slam_at(x: float) -> void:
		target_x = x
		act = A.WALK
		t = -1.0
		toll = false
		play("walk")

	func step(delta: float) -> void:
		flash = maxf(flash - delta, 0.0)
		t -= delta
		match act:
			A.WALK:
				var goal := target_x if t < 0.0 and target_x != 0.0 else _keep_x()
				if absf(goal - global_position.x) > 6.0:
					face_to(goal)
					global_position.x += signf(goal - global_position.x) * 2.2 * U * delta
				elif t < 0.0 and target_x != 0.0:
					target_x = 0.0
					face_to(boss.player_x())
					go(A.WINDUP, 0.55 * boss._k())
			A.WINDUP:
				if t <= 0.0:
					if toll:
						boss.toll_ring(global_position + Vector2(0, -74))
						go(A.IDLE, 0.0)
						act = A.STUN
						t = 0.8
					else:
						play("slam")
						boss.slam_waves(global_position.x + face * 20.0)
						act = A.STUN
						t = 0.9 * boss._k()
			A.CHARGE_WIND:
				if t <= 0.0:
					act = A.CHARGE
			A.CHARGE:
				global_position.x += face * 11.0 * U * delta
				boss.hurt_rect(Rect2(global_position.x - 18.0, global_position.y - 64.0, 36.0, 64.0))
				var lo: float = boss.arena_x0 + 20.0
				var hi: float = boss.arena_x1 - 20.0
				if global_position.x <= lo or global_position.x >= hi:
					global_position.x = clampf(global_position.x, lo, hi)
					boss.shake(0.3)
					Audio.play_sfx_id("hammer_slam", -2.0)
					play("hurt")
					act = A.STUN
					t = 1.4
			A.STUN:
				if t <= 0.0:
					go(A.WALK, 0.0)
		queue_redraw()

	## Ведомый держится в стороне: по другую сторону путника от ведущего.
	func _keep_x() -> float:
		var other: Body = boss.bodies[0] if boss.bodies[1] == self else boss.bodies[1]
		var px: float = boss.player_x()
		var side := -1.0 if other.global_position.x > px else 1.0
		return clampf(px + side * 4.0 * U, boss.arena_x0 + 30.0, boss.arena_x1 - 30.0)

	func die() -> void:
		act = A.DEAD
		_hit.collision_layer = 0
		set_contact(false)
		play("death")

	func _draw() -> void:
		if sprite:
			sprite.modulate = Color(3, 3, 3) if flash > 0.0 else Color(1, 1, 1)
		if act == A.WINDUP:
			var at := Vector2(0, -78)
			draw_circle(at, 10.0 + 6.0 * sin(Time.get_ticks_msec() * 0.03), Color(1, 0.85, 0.5, 0.25))
		if act == A.CHARGE_WIND:
			for i in 3:
				draw_circle(Vector2(-face * (8 + i * 7), -3 - i), 2.0, Color(0.8, 0.75, 0.65, 0.6))
