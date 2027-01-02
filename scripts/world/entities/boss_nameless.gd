extends SubBoss
## Необязательный подбосс Затворённого города: Безымянный. Последний горожанин,
## который ещё ходит по улицам с фонарём. Имени у него нет, лица тоже.
##
## {"type":"boss_nameless","flag":"nameless","hp":34,"arena":[x0,x1],"start_x":..,
##  "speaker":"nameless","sprite":"res://assets/sprites/enemies/nameless/nameless.json",
##  "start_event":"boss_nameless_start","dialogue_before":..,"dialogue_after":..}
##
## Атаки:
##  Фонарь — замах назад (0.55 с), удар фонарём на 4.5 U вперёд по высоте груди.
##     Во II+ по полу от удара катится огонёк (перепрыгнуть).
##  Дверь — тает; там, где он выйдет (за спиной путника), проступает контур двери
##     0.7 с. Выходит и сразу бьёт фонарём. После — 0.9 с стоит (окно).
##  II: Имена — поднимает руки, с потолка падают таблички с именами. Метки на полу
##     за 0.8 с; между табличками всегда есть просвет.
##  III: Ставни — от стен навстречу друг другу идут тени горожан (низкие,
##     перепрыгнуть), пока он зовёт имена.

enum A { WALK, WINDUP, SWING, VANISH, DOOR, APPEAR, CALL, RECOVER, TRANSITION }

const SIZE := Vector2(26, 88)
const REACH := 4.5

var act: A = A.WALK
var _t := 0.0
var _count := 0
var _door_x := 0.0
var _after_door := false
var _flames: Array = []     # {x, dir, left}
var _signs: Array = []      # {x, t, y}
var _shades: Array = []     # {x, dir}


func _hurtbox_size() -> Vector2:
	return SIZE


func _phase_count() -> int:
	return 3


func _k() -> float:
	return [1.0, 1.0, 0.88, 0.76][phase]


func _start_fight() -> void:
	super._start_fight()
	act = A.WALK
	_t = 0.8


func _fight(delta: float) -> void:
	_t -= delta
	_step_flames(delta)
	_step_signs(delta)
	_step_shades(delta)
	match act:
		A.TRANSITION:
			if _t <= 0.0:
				invulnerable = false
				set_contact(true)
				_walk(0.4)
		A.WALK:
			face_player()
			if dist_to_player() > 3.0 * U:
				global_position.x = clampf(global_position.x + face * 1.7 * U * delta, arena_x0 + 24.0, arena_x1 - 24.0)
			if _t <= 0.0:
				_choose()
		A.WINDUP:
			if _t <= 0.0:
				_swing()
		A.SWING:
			if _t <= 0.0:
				if _after_door:
					_after_door = false
					act = A.RECOVER
					_t = 0.9 * _k()
					play("idle")
				else:
					_walk(0.5)
		A.VANISH:
			if _t <= 0.0:
				act = A.DOOR
				_t = 0.7 * _k()
				var pl := player()
				var px := pl.global_position.x if pl else global_position.x
				var side := -1.0 if (pl and pl.facing > 0) else 1.0
				_door_x = clampf(px + side * 2.2 * U, arena_x0 + 24.0, arena_x1 - 24.0)
				if absf(_door_x - px) < 1.5 * U:
					_door_x = clampf(px - side * 2.2 * U, arena_x0 + 24.0, arena_x1 - 24.0)
				Audio.play_sfx_id("door_creak", -4.0)
		A.DOOR:
			if _t <= 0.0:
				global_position.x = _door_x
				act = A.APPEAR
				_t = 0.35
				play("appear")
				face_player()
		A.APPEAR:
			if _t <= 0.0:
				invulnerable = false
				set_contact(true)
				_after_door = true
				act = A.WINDUP
				_t = 0.3
				play("windup", 1.6)
		A.CALL, A.RECOVER:
			if _t <= 0.0:
				_walk(0.5)


func _walk(t: float) -> void:
	act = A.WALK
	_t = t * _k()
	play("walk")


func _choose() -> void:
	_count += 1
	if phase >= 3 and _count % 5 == 0:
		_shutters()
	elif phase >= 2 and _count % 3 == 0:
		_call()
	elif _count % 2 == 0:
		_vanish()
	else:
		_windup()


func _windup() -> void:
	face_player()
	act = A.WINDUP
	_t = 0.55 * _k()
	play("windup")
	Audio.play_sfx_id("acolyte_windup", -4.0)


func _swing_rect() -> Rect2:
	var x0 := global_position.x if face > 0.0 else global_position.x - REACH * U
	return Rect2(x0, floor_y() - 84.0, REACH * U, 64.0)


func _swing() -> void:
	act = A.SWING
	_t = 0.45
	play("swing")
	shake(0.15)
	Audio.play_sfx_id("hammer_slam", -6.0)
	hurt_rect(_swing_rect())
	if phase >= 2:
		_flames.append({"x": global_position.x + face * REACH * U * 0.6, "dir": face, "left": 7.0 * U})


func _vanish() -> void:
	act = A.VANISH
	_t = 0.4
	invulnerable = true
	set_contact(false)
	play("vanish")
	Audio.play_sfx_id("keeper_vanish", -4.0)


func _call() -> void:
	act = A.CALL
	play("call")
	bark("nameless_bark_call", 1.6)
	Audio.play_sfx_id("bell_toll", -6.0)
	var w := arena_x1 - arena_x0
	var n := 5 if phase == 2 else 7
	var gap := randi() % n
	for i in n:
		if i == gap:
			continue
		var x := arena_x0 + w * (float(i) + 0.5) / n + randf_range(-6.0, 6.0)
		_signs.append({"x": x, "t": -0.15 * i, "y": 0.0})
	_t = 2.0


func _shutters() -> void:
	act = A.CALL
	play("call")
	bark("nameless_bark_shutters", 1.8)
	_shades.append({"x": arena_x0 + 6.0, "dir": 1.0})
	_shades.append({"x": arena_x1 - 6.0, "dir": -1.0})
	Audio.play_sfx_id("door_unbolt", -4.0)
	_t = 1.4


func _step_flames(delta: float) -> void:
	var keep: Array = []
	for f in _flames:
		var s: float = 7.0 * U * delta
		f["x"] += float(f["dir"]) * s
		f["left"] -= s
		if f["left"] > 0.0 and f["x"] > arena_x0 and f["x"] < arena_x1:
			hurt_rect(Rect2(float(f["x"]) - 6.0, floor_y() - 16.0, 12.0, 16.0))
			keep.append(f)
	_flames = keep


const SIGN_WARN := 0.8
const SIGN_TOP := 15.0 * 16.0


func _step_signs(delta: float) -> void:
	var keep: Array = []
	for s in _signs:
		s["t"] += delta
		var t: float = s["t"]
		if t > SIGN_WARN:
			var k := (t - SIGN_WARN) / 0.35
			s["y"] = floor_y() - SIGN_TOP * (1.0 - clampf(k, 0.0, 1.0))
			hurt_rect(Rect2(float(s["x"]) - 9.0, float(s["y"]) - 14.0, 18.0, 14.0))
			if k >= 1.0 and k - delta / 0.35 < 1.0:
				Audio.play_sfx_id("door_knock", -10.0)
		if t < SIGN_WARN + 0.9:
			keep.append(s)
	_signs = keep


func _step_shades(delta: float) -> void:
	var keep: Array = []
	for s in _shades:
		s["x"] += float(s["dir"]) * 3.0 * U * delta
		var x: float = s["x"]
		if (float(s["dir"]) > 0.0 and x > arena_x1) or (float(s["dir"]) < 0.0 and x < arena_x0):
			continue
		hurt_rect(Rect2(x - 7.0, floor_y() - 44.0, 14.0, 44.0))
		keep.append(s)
	_shades = keep


func _on_phase(n: int) -> void:
	_flames.clear()
	_signs.clear()
	_shades.clear()
	_after_door = false
	invulnerable = true
	set_contact(false)
	act = A.TRANSITION
	_t = 1.3
	play("hurt")
	bark("nameless_bark_phase%d" % n, 2.6)
	Audio.play_sfx_id("bell_toll", -2.0)


func _sub_defeat() -> void:
	_flames.clear()
	_signs.clear()
	_shades.clear()


func _hold_anim(anim: String) -> bool:
	return anim in ["death", "vanish"]


func _boss_draw() -> void:
	if stage != Stage.FIGHT:
		return
	var o := global_position
	var fl := floor_y() - o.y
	if act == A.WINDUP:
		warn_rect(to_local_rect(_swing_rect()), 1.0 - clampf(_t / 0.55, 0.0, 1.0), Color(1, 0.85, 0.5))
	if act == A.DOOR or act == A.VANISH:
		var k := 1.0 - clampf(_t / 0.7, 0.0, 1.0) if act == A.DOOR else 0.0
		var dx := _door_x - o.x
		var r := Rect2(dx - 14.0, fl - 70.0, 28.0, 70.0)
		draw_rect(r, Color(0.02, 0.02, 0.03, 0.25 + 0.5 * k))
		draw_rect(r, Color(1, 0.85, 0.55, 0.3 + 0.6 * k), false, 1.0)
		draw_line(Vector2(dx - 14.0, fl - 70.0), Vector2(dx, fl - 80.0), Color(1, 0.85, 0.55, 0.3 + 0.6 * k), 1.0)
		draw_line(Vector2(dx + 14.0, fl - 70.0), Vector2(dx, fl - 80.0), Color(1, 0.85, 0.55, 0.3 + 0.6 * k), 1.0)
	for f in _flames:
		var x: float = float(f["x"]) - o.x
		var fl_k := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03 + x)
		draw_circle(Vector2(x, fl - 7.0), 6.0 + fl_k * 2.0, Color(1, 0.6, 0.2, 0.55))
		draw_circle(Vector2(x, fl - 7.0), 3.0, Color(1, 0.95, 0.7, 0.9))
	for s in _signs:
		var t: float = s["t"]
		if t < 0.0:
			continue
		var x: float = float(s["x"]) - o.x
		if t <= SIGN_WARN:
			warn_rect(Rect2(x - 9.0, fl - 4.0, 18.0, 4.0), t / SIGN_WARN, Color(1, 0.8, 0.6))
			draw_line(Vector2(x, fl - SIGN_TOP), Vector2(x, fl - 4.0), Color(1, 0.8, 0.6, 0.12 + 0.2 * t / SIGN_WARN), 1.0)
		else:
			var y: float = float(s["y"]) - o.y
			var a := 1.0 - clampf((t - SIGN_WARN - 0.5) / 0.4, 0.0, 1.0)
			draw_line(Vector2(x, y - 14.0), Vector2(x, y - 40.0), Color(0.5, 0.5, 0.55, 0.6 * a), 1.0)
			draw_rect(Rect2(x - 9.0, y - 14.0, 18.0, 14.0), Color(0.36, 0.3, 0.24, a))
			draw_rect(Rect2(x - 9.0, y - 14.0, 18.0, 14.0), Color(0.12, 0.1, 0.08, a), false, 1.0)
			for i in 3:
				draw_line(Vector2(x - 6.0, y - 11.0 + i * 3.0), Vector2(x + 6.0 - (i % 2) * 4.0, y - 11.0 + i * 3.0), Color(0.75, 0.7, 0.6, a), 1.0)
	for s in _shades:
		var x: float = float(s["x"]) - o.x
		var c := Color(0.05, 0.04, 0.07, 0.8)
		draw_rect(Rect2(x - 6.0, fl - 36.0, 12.0, 36.0), c)
		draw_circle(Vector2(x, fl - 40.0), 5.0, c)
		draw_rect(Rect2(x - 9.0, fl - 46.0, 18.0, 2.0), c)
