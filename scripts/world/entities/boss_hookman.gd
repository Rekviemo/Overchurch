extends SubBoss
## Подбосс Сточных ходов: Багорщик. Бывший смотритель шлюза; Кара оставила
## ему только работу — вытаскивать из воды всё, что в неё попало.
##
## {"type":"boss_hookman","flag":"hookman","hp":24,"arena":[x0,x1],"start_x":..,
##  "speaker":"hookman","sprite":"res://assets/sprites/enemies/hookman/hookman.json",
##  "start_event":"boss_hookman_start","dialogue_before":..,"dialogue_after":..}
##
## Атаки (всё читается заранее):
##  Бросок — замах, блик на крюке; крюк летит на высоте груди к стене.
##     Перепрыгнуть или отойти за спину. Крюк застревает в стене — он тянет
##     цепь (окно для удара), потом крюк возвращается по полу: перепрыгнуть.
##  Круг — вблизи: крюк на цепи описывает круг у самых ног. Перепрыгнуть.
##  Нырок (II+) — уходит под воду, по воде к путнику бежит рябь, вспыхивает,
##     и он встаёт снизу с ударом. Шаг или рывок в сторону.
##  II — поднимает двух утопленников. III — бросает дважды, ныряет чаще.

enum A { WALK, WINDUP, THROW, STUCK, RETRACT, SWEEP_WIND, SWEEP, SINK, RIPPLE, RISE, RECOVER, TRANSITION }

const SIZE := Vector2(46, 84)
const HOOK_SPEED := 15.0
const RETRACT_SPEED := 11.0

var act: A = A.WALK
var _t := 0.0
var _hook := Vector2.ZERO       # глобальная позиция крюка
var _hook_dir := 1.0
var _hand := Vector2.ZERO
var _ripple_x := 0.0
var _count := 0
var _throws_left := 0
var _water_t := 0.0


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
	_water_t += delta
	match act:
		A.TRANSITION:
			if _t <= 0.0:
				invulnerable = false
				set_contact(true)
				_go_walk(0.4)
		A.WALK:
			face_player()
			var d := dist_to_player()
			if d > 2.2 * U:
				_move(face * 1.7 * U * delta)
				play_if("walk")
			else:
				play_if("idle")
			if _t <= 0.0:
				_choose()
		A.WINDUP:
			if _t <= 0.0:
				_throw()
		A.THROW:
			_hook.x += _hook_dir * HOOK_SPEED * U * delta
			hurt_rect(Rect2(_hook - Vector2(12, 9), Vector2(24, 18)))
			var wall := arena_x1 - 4.0 if _hook_dir > 0 else arena_x0 + 4.0
			if (_hook_dir > 0 and _hook.x >= wall) or (_hook_dir < 0 and _hook.x <= wall):
				_hook.x = wall
				Audio.play_sfx_id("door_knock", -2.0)
				shake(0.15)
				act = A.STUCK
				_t = 1.25 * _k()
				play("pull")
		A.STUCK:
			if _t <= 0.0:
				act = A.RETRACT
				Audio.play_sfx_id("door_creak", -4.0)
				_hook.y = floor_y() - 10.0
		A.RETRACT:
			var home := global_position.x + face * 20.0
			var step := RETRACT_SPEED * U * delta
			if absf(_hook.x - home) <= step:
				_throws_left -= 1
				if _throws_left > 0:
					face_player()
					_windup()
				else:
					_recover(0.9)
			else:
				_hook.x += signf(home - _hook.x) * step
				hurt_rect(Rect2(_hook - Vector2(12, 8), Vector2(24, 16)))
		A.SWEEP_WIND:
			if _t <= 0.0:
				act = A.SWEEP
				_t = 0.55
				play("sweep")
				Audio.play_sfx_id("drowned_attack", -1.0)
		A.SWEEP:
			hurt_rect(Rect2(global_position.x - 3.3 * U, floor_y() - 22.0, 6.6 * U, 22.0))
			if _t <= 0.0:
				_recover(0.8)
		A.SINK:
			if _t <= 0.0:
				act = A.RIPPLE
				_t = 1.3 * _k()
				_ripple_x = global_position.x
				visible_body(false)
		A.RIPPLE:
			var pl := player()
			if _t > 0.5 and pl:
				_ripple_x = move_toward(_ripple_x, pl.global_position.x, 7.5 * U * delta)
			_ripple_x = clampf(_ripple_x, arena_x0 + 30.0, arena_x1 - 30.0)
			if _t <= 0.0:
				_rise()
		A.RISE:
			if _t > 0.15:
				hurt_rect(Rect2(global_position.x - 26.0, floor_y() - 100.0, 52.0, 100.0))
			if _t <= 0.0:
				_recover(1.1)
		A.RECOVER:
			if _t <= 0.0:
				_go_walk(0.5)


func play_if(anim: String) -> void:
	if sprite and String(sprite.animation) != anim and not String(sprite.animation) in ["hurt"]:
		play(anim)


func _move(dx: float) -> void:
	var nx := clampf(global_position.x + dx, arena_x0 + 28.0, arena_x1 - 28.0)
	global_position.x = nx


func visible_body(on: bool) -> void:
	invulnerable = not on
	set_contact(on)
	if sprite:
		sprite.visible = on
	if _hit_area:
		_hit_area.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES if on else 0)


func _go_walk(t: float) -> void:
	act = A.WALK
	_t = t
	play("walk")


func _recover(t: float) -> void:
	act = A.RECOVER
	_t = t * _k()
	play("idle")


func _choose() -> void:
	_count += 1
	var d := dist_to_player()
	if phase >= 2 and _count % (3 if phase == 2 else 2) == 0:
		_sink()
	elif d < 3.0 * U:
		_sweep()
	else:
		_throws_left = 2 if phase >= 3 else 1
		_windup()


func _windup() -> void:
	face_player()
	act = A.WINDUP
	_t = 0.65 * _k()
	play("windup")
	Audio.play_sfx_id("drowned_windup", -2.0)


func _throw() -> void:
	act = A.THROW
	play("throw")
	_hook_dir = face
	_hook = global_position + Vector2(face * 34.0, -(SIZE.y * 0.5) + 6.0)
	_hook.y = floor_y() - 34.0
	Audio.play_sfx_id("drowned_attack")


func _sweep() -> void:
	face_player()
	act = A.SWEEP_WIND
	_t = 0.5 * _k()
	play("windup")
	Audio.play_sfx_id("drowned_windup", -2.0)


func _sink() -> void:
	act = A.SINK
	_t = 0.5
	play("sink")
	Audio.play_sfx_id("drowned_rise", -2.0)
	set_contact(false)


func _rise() -> void:
	global_position.x = _ripple_x
	visible_body(true)
	face_player()
	act = A.RISE
	_t = 0.45
	play("rise")
	Audio.play_sfx_id("drowned_rise")
	shake(0.25)


func _on_phase(n: int) -> void:
	invulnerable = true
	set_contact(false)
	if sprite:
		sprite.visible = true
	act = A.TRANSITION
	_t = 1.4
	play("hurt")
	bark("hookman_bark_phase%d" % n, 2.6)
	var w := world()
	if w:
		w.flash_screen(Color(0.7, 0.85, 0.95), 0.3)
	# Из воды поднимаются утопленники.
	if n == 2:
		summon("drowned", arena_x0 + 40.0, {"lurk": true, "hp": 3})
		summon("drowned", arena_x1 - 40.0, {"lurk": true, "hp": 3})
	elif n == 3:
		summon("drowned", (arena_x0 + arena_x1) * 0.5, {"lurk": true, "hp": 3})


func _hold_anim(anim: String) -> bool:
	return anim in ["death", "sink"]


func _on_anim_finished() -> void:
	if sprite == null:
		return
	var a := String(sprite.animation)
	if a in ["throw", "windup"] and act in [A.THROW, A.STUCK, A.WINDUP, A.SWEEP_WIND]:
		return
	super._on_anim_finished()


func _boss_draw() -> void:
	var a := fade
	var fl := local_floor()
	# Вода по щиколотку на всю арену.
	var x0 := arena_x0 - global_position.x
	var x1 := arena_x1 - global_position.x
	draw_rect(Rect2(x0, fl - 5.0, x1 - x0, 5.0), Color(0.22, 0.33, 0.4, 0.35 * a))
	for i in 24:
		var wx := x0 + fmod(i * 53.0 + _water_t * 14.0 * (1 if i % 2 else -1), x1 - x0)
		draw_line(Vector2(wx, fl - 5.0), Vector2(wx + 6.0, fl - 5.0), Color(0.6, 0.75, 0.8, 0.35 * a), 1.0)
	if stage != Stage.FIGHT:
		return
	# Цепь и крюк.
	if act in [A.THROW, A.STUCK, A.RETRACT]:
		var hand := Vector2(face * 30.0, -SIZE.y * 0.62)
		var hk := _hook - global_position
		var n := int(hand.distance_to(hk) / 6.0)
		var sag := 10.0 if act == A.STUCK else 4.0
		for i in n:
			var k := float(i) / maxf(n, 1)
			var p := hand.lerp(hk, k) + Vector2(0, sin(k * PI) * sag)
			draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.55, 0.53, 0.6, a), false, 1.0)
		_draw_hook(hk, a)
	# Блик на крюке во время замаха.
	if act == A.WINDUP or act == A.SWEEP_WIND:
		var k := 1.0 - clampf(_t / (0.65 * _k()), 0.0, 1.0)
		var at := Vector2(-face * 26.0, -SIZE.y * 0.95)
		draw_circle(at, 3.0 + 4.0 * k, Color(0.9, 0.97, 1.0, 0.3 + 0.6 * k))
		draw_line(at - Vector2(8 * k, 0), at + Vector2(8 * k, 0), Color(1, 1, 1, 0.8 * k), 1.0)
		if act == A.SWEEP_WIND:
			warn_rect(Rect2(-3.3 * U, fl - 22.0, 6.6 * U, 22.0), k, Color(0.7, 0.85, 0.95))
	# Рябь к путнику.
	if act == A.RIPPLE:
		var rx := _ripple_x - global_position.x
		var k := clampf(1.0 - _t / (1.3 * _k()), 0.0, 1.0)
		for r in 3:
			var rr := 8.0 + r * 8.0 + fmod(_water_t * 20.0, 8.0)
			draw_arc(Vector2(rx, fl - 3.0), rr, PI, TAU, 16, Color(0.75, 0.9, 1.0, 0.6 - r * 0.15), 1.0)
		if _t < 0.5:
			warn_rect(Rect2(rx - 26.0, fl - 100.0, 52.0, 100.0), 1.0 - _t / 0.5, Color(0.7, 0.9, 1.0))
		for i in 4:
			var bx := rx + sin(_water_t * 9.0 + i * 2.0) * 14.0
			draw_circle(Vector2(bx, fl - 6.0 - fmod(_water_t * 30.0 + i * 7.0, 14.0)), 1.5, Color(0.8, 0.9, 1.0, 0.7 * k + 0.2))
	if act == A.RISE:
		for i in 10:
			var ang := -PI * (0.1 + 0.8 * i / 9.0)
			var p := Vector2.from_angle(ang) * (30.0 + (0.45 - _t) * 120.0) + Vector2(0, fl - 10.0)
			draw_circle(p, 2.0, Color(0.75, 0.88, 0.95, clampf(_t * 2.0, 0.0, 1.0)))


func _draw_hook(p: Vector2, a: float) -> void:
	var c := Color(0.72, 0.7, 0.76, a)
	var dir := _hook_dir if act != A.RETRACT else -_hook_dir
	draw_line(p + Vector2(-dir * 8, 0), p + Vector2(dir * 6, 0), c, 3.0)
	draw_arc(p + Vector2(dir * 6, 5), 5.0, -PI * 0.5 if dir > 0 else PI * 0.5, PI * 0.5 if dir > 0 else PI * 1.5, 8, c, 2.0)
	draw_circle(p + Vector2(dir * 2, 9), 1.5, Color(0.95, 0.95, 1.0, a))
