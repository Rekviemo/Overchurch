extends SubBoss
## Подбосс Переплётной: Переплётчик. Сшивает в Архиве всё, что рассыпалось,
## и путника считает рассыпавшейся страницей.
##
## {"type":"boss_binder","flag":"binder","hp":26,"arena":[x0,x1],"start_x":..,
##  "speaker":"binder","sprite":"res://assets/sprites/enemies/binder/binder.json",
##  "start_event":"boss_binder_start","dialogue_before":..,"dialogue_after":..}
##
## Атаки:
##  Иглы — замах за плечо, игла летит в путника (во II — веером из трёх).
##     Игла втыкается в стену и тает.
##  Шов — нить натягивается через арену низко (перепрыгнуть) или высоко
##     (остаться на полу): тонкая линия 0.9 с, потом рывок нити.
##  Пресс (II+) — приседает, прыгает к путнику, тень на полу; приземление
##     даёт волну страниц в обе стороны. Потом 1.1 с вытаскивает иглу из пола (окно).
##  III «Переплёт» — две стены страниц ползут от стен к середине: одна низкая,
##     другая высокая. Через низкую прыгнуть, под высокой остаться.

enum A { WALK, WINDUP, THROW, SEAM, CROUCH, AIR, LAND, STUCK, CLOSE, RECOVER, TRANSITION }

const SIZE := Vector2(30, 76)
const NEEDLE_SPEED := 13.0

var act: A = A.WALK
var _t := 0.0
var _count := 0
var _needles: Array = []    # {p, v, stuck}
var _seams: Array = []      # {y, t}
var _waves: Array = []      # {x, dir, left}
var _walls: Array = []      # {x, dir, high}
var _jump_from := Vector2.ZERO
var _jump_to := 0.0
var _air := 0.0
const AIR_TIME := 0.75


func _hurtbox_size() -> Vector2:
	return SIZE


func _phase_count() -> int:
	return 3


func _k() -> float:
	return [1.0, 1.0, 0.88, 0.78][phase]


func _start_fight() -> void:
	super._start_fight()
	act = A.WALK
	_t = 0.7


func _fight(delta: float) -> void:
	_t -= delta
	_step_needles(delta)
	_step_seams(delta)
	_step_waves(delta)
	_step_walls(delta)
	match act:
		A.TRANSITION:
			if _t <= 0.0:
				invulnerable = false
				set_contact(true)
				_walk(0.4)
		A.WALK:
			face_player()
			if dist_to_player() > 4.0 * U:
				global_position.x = clampf(global_position.x + face * 1.5 * U * delta, arena_x0 + 24.0, arena_x1 - 24.0)
			if _t <= 0.0:
				_choose()
		A.WINDUP:
			if _t <= 0.0:
				_throw()
		A.THROW, A.SEAM, A.RECOVER, A.CLOSE:
			if _t <= 0.0:
				_walk(0.5)
		A.CROUCH:
			if _t <= 0.0:
				act = A.AIR
				_air = 0.0
				set_contact(false)
				play("jump")
		A.AIR:
			_air += delta
			var k := clampf(_air / AIR_TIME, 0.0, 1.0)
			global_position.x = lerpf(_jump_from.x, _jump_to, k)
			global_position.y = _jump_from.y - sin(k * PI) * 7.0 * T
			if k >= 1.0:
				global_position.y = _jump_from.y
				_land()
		A.LAND:
			if _t <= 0.0:
				act = A.STUCK
				_t = 1.1 * _k()
				play("pull")
		A.STUCK:
			if _t <= 0.0:
				_walk(0.4)


func _walk(t: float) -> void:
	act = A.WALK
	_t = t * _k()
	play("walk")


func _choose() -> void:
	_count += 1
	if phase >= 3 and _count % 4 == 0:
		_close()
	elif phase >= 2 and _count % 3 == 0:
		_crouch()
	elif _count % 2 == 0:
		_seam()
	else:
		face_player()
		act = A.WINDUP
		_t = 0.6 * _k()
		play("windup")
		Audio.play_sfx_id("pages_rustle", -3.0)


func _throw() -> void:
	act = A.THROW
	_t = 0.7
	play("throw")
	var pl := player()
	var from := global_position + Vector2(face * 18.0, -SIZE.y * 0.7)
	var aim := (pl.global_position + Vector2(0, -26) - from).normalized() if pl else Vector2(face, 0)
	var spread := [0.0] if phase == 1 else [-0.28, 0.0, 0.28]
	for a in spread:
		_needles.append({"p": from, "v": aim.rotated(a) * NEEDLE_SPEED * U, "stuck": 0.0})
	Audio.play_sfx_id("pages_throw")


func _seam() -> void:
	act = A.SEAM
	var n := 1 if phase == 1 else 2
	var high := randf() < 0.5
	for i in n:
		var h := high if i == 0 else not high
		_seams.append({"y": floor_y() - (84.0 if h else 14.0), "t": -1.0 * i * 1.3})
	_t = 0.9 + 0.5 + 1.3 * (n - 1)
	play("pull")
	Audio.play_sfx_id("door_creak", -4.0)


func _crouch() -> void:
	face_player()
	act = A.CROUCH
	_t = 0.5 * _k()
	_jump_from = global_position
	var pl := player()
	_jump_to = clampf(pl.global_position.x if pl else global_position.x, arena_x0 + 24.0, arena_x1 - 24.0)
	play("jump")


func _land() -> void:
	act = A.LAND
	_t = 0.3
	set_contact(true)
	play("land")
	shake(0.3)
	Audio.play_sfx_id("hammer_slam", -3.0)
	hurt_rect(Rect2(global_position.x - 24.0, floor_y() - 70.0, 48.0, 70.0))
	for dir in [-1.0, 1.0]:
		_waves.append({"x": global_position.x + dir * 20.0, "dir": dir, "left": 6.0 * U})


func _close() -> void:
	act = A.CLOSE
	var high_left := randf() < 0.5
	_walls.append({"x": arena_x0 + 4.0, "dir": 1.0, "high": high_left})
	_walls.append({"x": arena_x1 - 4.0, "dir": -1.0, "high": not high_left})
	_t = 3.2
	play("pull")
	bark("binder_bark_close", 1.8)
	Audio.play_sfx_id("pages_rustle")


func _step_needles(delta: float) -> void:
	var keep: Array = []
	for n in _needles:
		if float(n["stuck"]) > 0.0:
			n["stuck"] -= delta
			if n["stuck"] > 0.0:
				keep.append(n)
			continue
		n["p"] += n["v"] * delta
		var p: Vector2 = n["p"]
		hurt_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)))
		if p.x <= arena_x0 or p.x >= arena_x1 or p.y >= floor_y() or p.y < floor_y() - 20.0 * T:
			n["p"] = Vector2(clampf(p.x, arena_x0, arena_x1), minf(p.y, floor_y()))
			n["stuck"] = 0.8
			Audio.play_sfx_id("door_knock", -10.0)
		keep.append(n)
	_needles = keep


func _step_seams(delta: float) -> void:
	var keep: Array = []
	for s in _seams:
		s["t"] += delta
		var t: float = s["t"]
		if t >= 0.9 and t < 1.3:
			hurt_rect(Rect2(arena_x0, float(s["y"]) - 5.0, arena_x1 - arena_x0, 10.0))
			if t - delta < 0.9:
				Audio.play_sfx_id("door_unbolt", -4.0)
		if t < 1.4:
			keep.append(s)
	_seams = keep


func _step_waves(delta: float) -> void:
	var keep: Array = []
	for w in _waves:
		var s: float = 9.0 * U * delta
		w["x"] += float(w["dir"]) * s
		w["left"] -= s
		if w["left"] > 0.0 and w["x"] > arena_x0 and w["x"] < arena_x1:
			hurt_rect(Rect2(float(w["x"]) - 7.0, floor_y() - 14.0, 14.0, 14.0))
			keep.append(w)
	_waves = keep


func _step_walls(delta: float) -> void:
	var keep: Array = []
	var mid := (arena_x0 + arena_x1) * 0.5
	for w in _walls:
		w["x"] += float(w["dir"]) * 4.2 * U * delta
		var x: float = w["x"]
		if (float(w["dir"]) > 0.0 and x > arena_x1) or (float(w["dir"]) < 0.0 and x < arena_x0):
			continue
		hurt_rect(_wall_rect(w))
		keep.append(w)
	_walls = keep


## Низкая стена — 0..40 px (перепрыгнуть), высокая — 62..150 px (стоять на полу).
func _wall_rect(w: Dictionary) -> Rect2:
	var x: float = w["x"]
	if bool(w["high"]):
		return Rect2(x - 8.0, floor_y() - 150.0, 16.0, 88.0)
	return Rect2(x - 8.0, floor_y() - 40.0, 16.0, 40.0)


func _on_phase(n: int) -> void:
	_needles.clear()
	_seams.clear()
	_walls.clear()
	if act == A.AIR:
		global_position.y = _jump_from.y
	invulnerable = true
	set_contact(false)
	act = A.TRANSITION
	_t = 1.3
	play("hurt")
	bark("binder_bark_phase%d" % n, 2.6)
	Audio.play_sfx_id("pages_rustle")


func _sub_defeat() -> void:
	_needles.clear()
	_seams.clear()
	_waves.clear()
	_walls.clear()
	if act == A.AIR:
		global_position.y = _jump_from.y


func _hold_anim(anim: String) -> bool:
	return anim in ["death", "jump"]


func _boss_draw() -> void:
	if stage != Stage.FIGHT:
		return
	var o := global_position
	var fl := floor_y() - o.y
	var paper := Color("#d6cfc2")
	var thread := Color("#8a3a3f")
	for n in _needles:
		var p: Vector2 = n["p"] - o
		var v: Vector2 = (n["v"] as Vector2).normalized()
		var a := 1.0 if float(n["stuck"]) <= 0.0 else clampf(float(n["stuck"]) / 0.8, 0.0, 1.0)
		draw_line(p - v * 14.0, p + v * 4.0, Color(0.85, 0.83, 0.9, a), 2.0)
		draw_line(p - v * 14.0, p - v * 40.0, Color(thread.r, thread.g, thread.b, 0.6 * a), 1.0)
	for s in _seams:
		var t: float = s["t"]
		if t < 0.0:
			continue
		var y: float = float(s["y"]) - o.y
		if t < 0.9:
			var k := t / 0.9
			var sag := 10.0 * (1.0 - k)
			var steps := 24
			for i in steps:
				var x0 := lerpf(arena_x0, arena_x1, float(i) / steps) - o.x
				var x1 := lerpf(arena_x0, arena_x1, float(i + 1) / steps) - o.x
				var y0 := y + sin(float(i) / steps * PI) * sag
				var y1 := y + sin(float(i + 1) / steps * PI) * sag
				draw_line(Vector2(x0, y0), Vector2(x1, y1), Color(thread.r, thread.g, thread.b, 0.3 + 0.5 * k), 1.0)
		else:
			draw_line(Vector2(arena_x0 - o.x, y), Vector2(arena_x1 - o.x, y), Color(1, 0.6, 0.6, 0.9), 3.0)
			draw_line(Vector2(arena_x0 - o.x, y), Vector2(arena_x1 - o.x, y), thread, 1.0)
	for w in _waves:
		var x: float = float(w["x"]) - o.x
		for i in 3:
			var px := x - float(w["dir"]) * i * 5.0
			draw_rect(Rect2(px - 4, fl - 12 + i * 3, 8, 6), Color(paper.r, paper.g, paper.b, 0.9 - i * 0.25))
	for w in _walls:
		var r := _wall_rect(w)
		r.position -= o
		draw_rect(r, Color(paper.r, paper.g, paper.b, 0.85))
		var yy := r.position.y + 4.0
		while yy < r.end.y - 2.0:
			draw_line(Vector2(r.position.x + 3, yy), Vector2(r.end.x - 3, yy), Color(0.4, 0.38, 0.42, 0.8), 1.0)
			yy += 5.0
	if act == A.CROUCH or act == A.AIR:
		var k := clampf(_air / AIR_TIME, 0.0, 1.0) if act == A.AIR else 0.0
		var sx := _jump_to - o.x
		draw_rect(Rect2(sx - 12.0 - 10.0 * k, fl - 3.0, 24.0 + 20.0 * k, 3.0), Color(0, 0, 0, 0.35 + 0.35 * k))
		warn_rect(Rect2(sx - 24.0, fl - 70.0, 48.0, 70.0), k, Color(1, 0.8, 0.7))
