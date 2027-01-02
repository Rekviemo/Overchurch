extends SubBoss
## Подбосс Ступеней Выхода: Страж порога. Бледный двойник путника — Храм
## собрал его из того, как путник шёл: те же рывок, Нить, зов, отзвук.
## Лист — лист героя, окрашенный в бледный (assets/sprites/hero/hero.json).
##
## {"type":"boss_threshold","flag":"threshold","hp":30,"arena":[x0,x1],"start_x":..,
##  "speaker":"threshold","sprite":"res://assets/sprites/hero/hero.json",
##  "anchors": [[x,y],...] клетки закладок над ареной,
##  "start_event":..,"dialogue_before":..,"dialogue_after":..}
##
## Атаки (после каждой — передышка 0.8 с, как у путника после удара):
##  Рывок — пригибается, за ним тянется след; рывок по полу на 8 клеток с ударом.
##     Перепрыгнуть.
##  Прыжок — прыгает к путнику и бьёт вниз; тень на полу показывает, куда.
##  Зов — поднимает руку, кольцо расходится от него. Отойти дальше 3.5 U.
##  II: Нить — притягивается к закладке над путником и падает оттуда ударом.
##  III: Отзвук — его прозрачная копия повторяет предыдущую атаку с задержкой.

enum A { IDLE, DASH_WIND, DASH, LEAP, CALL_WIND, THREAD, DROP, REST, TRANSITION }

const SIZE := Vector2(18, 56)
const GRAV := 2400.0

var act: A = A.IDLE
var _t := 0.0
var _count := 0
var _vel := Vector2.ZERO
var _ground := true
var _trail: Array = []       # [{p, a}]
var _rings: Array = []       # {c, r, hit}
var _target := Vector2.ZERO
var _last := ""
var _echo_q: Array = []      # {what, t, from}
var _ghost := Vector2.INF
var _ghost_t := 0.0


func _hurtbox_size() -> Vector2:
	return SIZE + Vector2(6, 4)


func _phase_count() -> int:
	return 3


func _k() -> float:
	return [1.0, 1.0, 0.88, 0.78][phase]


func _boss_setup() -> void:
	if sprite:
		sprite.modulate = Color(2.6, 2.9, 3.4, 0.82)


func _start_fight() -> void:
	super._start_fight()
	act = A.IDLE
	_t = 0.7


func _fight(delta: float) -> void:
	_t -= delta
	_step_rings(delta)
	_step_echo(delta)
	if _trail.size() > 0:
		for tr in _trail:
			tr["a"] -= delta * 2.5
		_trail = _trail.filter(func(tr: Dictionary) -> bool: return float(tr["a"]) > 0.0)
	match act:
		A.TRANSITION:
			if _t <= 0.0:
				invulnerable = false
				set_contact(true)
				_rest(0.3)
		A.IDLE:
			face_player()
			var d := dist_to_player()
			if d > 5.0 * U:
				_walk(delta, 3.0)
			elif d < 2.0 * U:
				_walk(delta, -2.5)
			else:
				play_if("idle")
			if _t <= 0.0:
				_choose()
		A.DASH_WIND:
			if _t <= 0.0:
				act = A.DASH
				_t = 0.3
				play("attack")
				Audio.play_sfx_id("player_swing")
		A.DASH:
			global_position.x = clampf(global_position.x + face * 26.0 * U * delta * 0.42, arena_x0 + 12.0, arena_x1 - 12.0)
			_trail.append({"p": global_position, "a": 0.6})
			hurt_rect(Rect2(global_position.x - 20.0, floor_y() - 52.0, 40.0, 52.0))
			if _t <= 0.0:
				_rest(0.8)
		A.LEAP, A.DROP:
			_vel.y += GRAV * delta
			global_position += _vel * delta
			global_position.x = clampf(global_position.x, arena_x0 + 12.0, arena_x1 - 12.0)
			if _vel.y > 0.0 and String(sprite.animation if sprite else "") != "attack_down":
				play("attack_down")
			if _vel.y > 0.0:
				hurt_rect(Rect2(global_position.x - 14.0, global_position.y - 30.0, 28.0, 34.0))
			if global_position.y >= floor_y():
				global_position.y = floor_y()
				_vel = Vector2.ZERO
				shake(0.15)
				Audio.play_sfx_id("player_land")
				_rest(0.9)
		A.CALL_WIND:
			if _t <= 0.0:
				_rings.append({"c": global_position + Vector2(0, -30), "r": 6.0, "hit": false})
				Audio.play_sfx_id("distant_bell")
				_rest(0.8)
		A.THREAD:
			var to := _target - global_position
			var step := 18.0 * U * delta
			if to.length() <= step:
				global_position = _target
				act = A.DROP
				_vel = Vector2(0, -3.0 * U)
				play("jump")
			else:
				global_position += to.normalized() * step
				_trail.append({"p": global_position, "a": 0.5})
		A.REST:
			if _t <= 0.0:
				act = A.IDLE
				_t = 0.5 * _k()


func play_if(anim: String) -> void:
	if sprite and String(sprite.animation) != anim and not String(sprite.animation) in ["hurt", "attack", "land"]:
		play(anim)


func _walk(delta: float, speed: float) -> void:
	global_position.x = clampf(global_position.x + face * speed * U * delta, arena_x0 + 12.0, arena_x1 - 12.0)
	play_if("run" if absf(speed) > 2.8 else "walk")


func _rest(t: float) -> void:
	act = A.REST
	_t = t * _k()
	play("idle")


func _choose() -> void:
	_count += 1
	var pool: Array = ["dash", "leap", "call"]
	if phase >= 2:
		pool.append("thread")
		pool.append("thread")
	var what: String = pool[_count % pool.size()] if _count % 3 != 0 else pool[(_count * 7) % pool.size()]
	if what == _last and pool.size() > 1:
		what = pool[(_count + 1) % pool.size()]
	_do(what)
	if phase >= 3:
		_echo_q.append({"what": _last, "t": 0.9, "from": global_position})


func _do(what: String) -> void:
	_last = what
	face_player()
	var pl := player()
	match what:
		"dash":
			act = A.DASH_WIND
			_t = 0.55 * _k()
			play("land")
		"leap":
			act = A.LEAP
			var tx := pl.global_position.x if pl else global_position.x
			var air := 0.8
			_vel = Vector2((tx - global_position.x) / air, -GRAV * air * 0.5)
			_target = Vector2(tx, floor_y())
			play("jump")
			Audio.play_sfx_id("player_jump")
		"call":
			act = A.CALL_WIND
			_t = 0.7 * _k()
			play("attack_up")
		"thread":
			_target = _nearest_anchor(pl.global_position if pl else global_position)
			act = A.THREAD
			play("jump")
			Audio.play_sfx_id("pages_throw", -6.0)


func _nearest_anchor(near: Vector2) -> Vector2:
	var best := Vector2(near.x, floor_y() - 7.0 * T)
	var bd := INF
	for a in data.get("anchors", []):
		var p := WorldConst.tile_feet(int(a[0]), int(a[1])) + room.global_position - Vector2(0, T * 0.5)
		var d := absf(p.x - near.x)
		if d < bd:
			bd = d
			best = p
	return best


## Отзвук: прозрачная копия повторяет атаку с того места, где он её начинал.
func _step_echo(delta: float) -> void:
	_ghost_t = maxf(_ghost_t - delta, 0.0)
	var keep: Array = []
	for e in _echo_q:
		e["t"] -= delta
		if float(e["t"]) > 0.0:
			keep.append(e)
			continue
		var from: Vector2 = e["from"]
		_ghost = from
		_ghost_t = 0.9
		match String(e["what"]):
			"call", "thread":
				_rings.append({"c": from + Vector2(0, -30), "r": 6.0, "hit": false})
			"dash", "leap":
				hurt_rect(Rect2(from.x - 4.0 * U, floor_y() - 16.0, 8.0 * U, 16.0))
				_rings.append({"c": Vector2(from.x, floor_y() - 6.0), "r": 6.0, "hit": false, "flat": true})
		Audio.play_sfx_id("distant_bell", -8.0)
	_echo_q = keep


func _step_rings(delta: float) -> void:
	var keep: Array = []
	var pl := player()
	for r in _rings:
		r["r"] += 4.0 * U * delta
		if r["r"] > 3.5 * U:
			continue
		if pl and not r["hit"]:
			var pc: Vector2 = pl.global_position + Vector2(0, -28)
			var dd := pc.distance_to(r["c"])
			if dd < float(r["r"]) + 8.0 and dd > float(r["r"]) - 14.0:
				r["hit"] = hurt_rect(Rect2(pl.global_position + Vector2(-9, -56), Vector2(18, 56)))
		keep.append(r)
	_rings = keep


func _on_phase(n: int) -> void:
	_rings.clear()
	_echo_q.clear()
	global_position.y = floor_y()
	_vel = Vector2.ZERO
	invulnerable = true
	set_contact(false)
	act = A.TRANSITION
	_t = 1.3
	play("hurt")
	bark("threshold_bark_phase%d" % n, 2.6)
	var w := world()
	if w:
		w.flash_screen(Color(0.85, 0.9, 1.0), 0.3)


func _sub_defeat() -> void:
	_rings.clear()
	_echo_q.clear()
	global_position.y = floor_y()
	var tw := create_tween()
	tw.tween_property(self, "fade", 0.0, 1.6)


func _hold_anim(anim: String) -> bool:
	return anim == "death"


func _boss_draw() -> void:
	var o := global_position
	if sprite:
		sprite.modulate = Color(5, 5, 5, fade) if flash > 0.0 else Color(2.6, 2.9, 3.4, 0.82 * fade)
	if stage != Stage.FIGHT:
		return
	for tr in _trail:
		var p: Vector2 = tr["p"] - o
		draw_rect(Rect2(p + Vector2(-8, -54), Vector2(16, 54)), Color(0.7, 0.8, 1.0, 0.25 * float(tr["a"])))
	for r in _rings:
		var c: Vector2 = r["c"] - o
		var rr: float = r["r"]
		var a := 1.0 - rr / (3.5 * U)
		if r.get("flat", false):
			draw_line(c - Vector2(rr, 0), c + Vector2(rr, 0), Color(0.8, 0.88, 1.0, 0.8 * a), 3.0)
		else:
			draw_arc(c, rr, 0, TAU, 40, Color(0.8, 0.88, 1.0, 0.85 * a), 3.0)
	var fl := floor_y() - o.y
	if act == A.DASH_WIND:
		var k := 1.0 - clampf(_t / (0.55 * _k()), 0.0, 1.0)
		warn_rect(Rect2(minf(0.0, face * 3.4 * U), fl - 52.0, 3.4 * U, 52.0), k, Color(0.75, 0.85, 1.0))
	if act == A.LEAP:
		var sx := _target.x - o.x
		draw_rect(Rect2(sx - 14.0, fl - 3.0, 28.0, 3.0), Color(0, 0, 0, 0.5))
	if act == A.CALL_WIND:
		var k := 1.0 - clampf(_t / (0.7 * _k()), 0.0, 1.0)
		draw_arc(Vector2(0, -30), 3.5 * U, 0, TAU, 48, Color(0.8, 0.88, 1.0, 0.15 + 0.35 * k), 1.0)
	if act == A.THREAD:
		draw_line(Vector2(0, -30), _target - o, Color(0.85, 0.9, 1.0, 0.7), 1.0)
	if _ghost_t > 0.0 and _ghost != Vector2.INF:
		var g := _ghost - o
		draw_rect(Rect2(g + Vector2(-8, -54), Vector2(16, 54)), Color(0.8, 0.88, 1.0, 0.3 * _ghost_t))
