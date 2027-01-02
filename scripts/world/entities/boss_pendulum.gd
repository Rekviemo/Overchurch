extends SubBoss
## Подбосс Часовни маятников: Маятник. Служитель, который когда-то заводил
## часы Храма и врос в диск их маятника. Он качается, пока качается.
##
## {"type":"boss_pendulum","flag":"pendulum","hp":24,"arena":[x0,x1],"start_x":..,
##  "pivot_h": высота оси над полом в клетках (15), "speaker":"pendulum",
##  "sprite":"res://assets/sprites/enemies/pendulum/pendulum.json",
##  "start_event":..,"dialogue_before":..,"dialogue_after":..}
## Сущность стоит в клетке пола под осью.
##
## Качание: внизу диск проходит у самого пола (перепрыгнуть или переждать у
## стены — на краях он высоко над головой).
##  Песок — с диска сыплется струя песка: сначала тонкая линия, потом поток.
##  Остановка — раз в несколько качаний он замирает в верхней точке (часы
##     останавливаются): диск светится, его можно бить с уступа или в прыжке.
##  II — стрелки часов вылетают из стены: низко (прыгать) или высоко (стоять).
##  III — «Назад»: диск вспыхивает и вдруг качается обратно.

enum A { SWING, FREEZE, TRANSITION }

const R := 26.0
const FREEZE_TIME := 1.7

var act: A = A.SWING
var _theta := 0.0
var _dir := 1.0
var _amp := 0.95
var _omega := TAU / 2.8
var _len := 200.0
var _pivot := Vector2.ZERO        # локально
var _bob := Vector2.ZERO          # локально
var _swings := 0
var _last_cos := 1.0
var _freeze_t := 0.0
var _sand_t := 0.6
var _sands: Array = []    # {x, t}
var _hands: Array = []    # {x, dir, y, warn}
var _hand_t := 2.5
var _rewind_warn := 0.0
var _t := 0.0
var _fall := 0.0


func _hurtbox_size() -> Vector2:
	return Vector2(R * 2.0, R * 2.0)


func _phase_count() -> int:
	return 3


func _boss_setup() -> void:
	var ph := float(data.get("pivot_h", 15)) * T
	_pivot = Vector2(0, -ph)
	_len = ph - R - 6.0
	_theta = PI * 0.5      # начинает справа, в верхней точке
	_update_bob()
	if sprite:
		sprite.position = _bob


func _update_bob() -> void:
	var ang := _amp * sin(_theta)
	_bob = _pivot + Vector2(sin(ang), cos(ang)) * _len
	if _hit_area:
		_hit_area.position = _bob + Vector2(0, R)
	if _contact:
		_contact.position = _bob + Vector2(0, R)
	if sprite:
		sprite.position = _bob


func _fight(delta: float) -> void:
	_t += delta
	_step_sand(delta)
	_step_hands(delta)
	match act:
		A.TRANSITION:
			_freeze_t -= delta
			if _freeze_t <= 0.0:
				invulnerable = false
				set_contact(true)
				act = A.SWING
		A.FREEZE:
			_freeze_t -= delta
			if _freeze_t <= 0.0:
				act = A.SWING
				play("idle")
		A.SWING:
			_swing(delta)


func _swing(delta: float) -> void:
	if _rewind_warn > 0.0:
		_rewind_warn -= delta
		if _rewind_warn <= 0.0:
			_dir = -_dir
			Audio.play_sfx_id("switch", -2.0)
	_theta += _omega * _dir * delta * (1.0 + 0.12 * (phase - 1))
	var c := cos(_theta)
	# Верхняя точка: cos меняет знак.
	if signf(c) != signf(_last_cos) and _last_cos != 0.0:
		_swings += 1
		Audio.play_sfx_id("door_knock", -12.0)
		if _swings % (4 if phase == 1 else 3) == 0:
			act = A.FREEZE
			_freeze_t = FREEZE_TIME * (1.0 if phase < 3 else 0.85)
			play("freeze")
			Audio.play_sfx_id("time_break", -14.0)
	_last_cos = c
	_update_bob()
	# Песок с диска.
	_sand_t -= delta
	if _sand_t <= 0.0:
		_sand_t = 1.0 if phase == 1 else 0.75
		_sands.append({"x": global_position.x + _bob.x, "t": 0.0})
	# Стрелки из стен.
	if phase >= 2:
		_hand_t -= delta
		if _hand_t <= 0.0:
			_hand_t = 3.0 if phase == 2 else 2.3
			var from_left := randf() < 0.5
			_hands.append({"x": arena_x0 if from_left else arena_x1, "dir": 1.0 if from_left else -1.0,
				"y": floor_y() - (84.0 if randf() < 0.5 else 14.0), "warn": 0.8})
	# Назад: раз в несколько секунд в III.
	if phase >= 3 and _rewind_warn <= 0.0 and absf(c) > 0.85 and randf() < delta * 0.35:
		_rewind_warn = 0.45


func _step_sand(delta: float) -> void:
	var keep: Array = []
	for s in _sands:
		s["t"] += delta
		var t: float = s["t"]
		if t > 0.5 and t < 0.85:
			hurt_rect(Rect2(float(s["x"]) - 6.0, floor_y() - 13.0 * T, 12.0, 13.0 * T))
		if t < 0.9:
			keep.append(s)
	_sands = keep


func _step_hands(delta: float) -> void:
	var keep: Array = []
	for h in _hands:
		if float(h["warn"]) > 0.0:
			h["warn"] -= delta
			keep.append(h)
			continue
		h["x"] += float(h["dir"]) * 13.0 * U * delta
		var x: float = h["x"]
		hurt_rect(Rect2(x - 22.0, float(h["y"]) - 4.0, 44.0, 8.0))
		if x > arena_x0 - 30.0 and x < arena_x1 + 30.0:
			keep.append(h)
	_hands = keep


func is_armored() -> bool:
	return invulnerable


func take_hit(amount: int, from_pos: Vector2) -> void:
	# В остановке удар вдвое ощутимее: часы стоят, диск открыт.
	super.take_hit(amount * (2 if act == A.FREEZE else 1), from_pos)


func _on_phase(n: int) -> void:
	_sands.clear()
	_hands.clear()
	invulnerable = true
	set_contact(false)
	act = A.TRANSITION
	_freeze_t = 1.4
	play("hurt")
	bark("pendulum_bark_phase%d" % n, 2.6)
	_amp = 0.95 + 0.08 * (n - 1)
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.95, 0.8), 0.3)
	Audio.play_sfx_id("time_break", -8.0)


func _sub_defeat() -> void:
	_sands.clear()
	_hands.clear()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_fall = k
		_bob.y = lerpf(_bob.y, -R, k)
		if sprite:
			sprite.position = _bob
		queue_redraw(), 0.0, 1.0, 1.0)


func _hold_anim(anim: String) -> bool:
	return anim in ["death", "freeze"]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if stage == Stage.WAIT or stage == Stage.INTRO:
		# До боя маятник медленно качается.
		_theta += _omega * 0.5 * delta
		_update_bob()
		queue_redraw()


func _boss_draw() -> void:
	var a := fade
	# Ось и шестерня.
	draw_circle(_pivot, 10.0, Color(0.42, 0.34, 0.2, a))
	draw_circle(_pivot, 4.0, Color(0.2, 0.17, 0.12, a))
	# Штанга.
	if stage != Stage.DEAD and stage != Stage.GONE:
		draw_line(_pivot, _bob, Color(0.55, 0.45, 0.28, a), 3.0)
		draw_line(_pivot + Vector2(1, 0), _bob + Vector2(1, 0), Color(0.82, 0.7, 0.45, 0.6 * a), 1.0)
	if stage != Stage.FIGHT:
		return
	var fl := local_floor()
	if act == A.FREEZE:
		draw_arc(_bob, R + 6.0 + 3.0 * sin(_t * 10.0), 0, TAU, 32, Color(1, 0.92, 0.7, 0.6), 2.0)
	if _rewind_warn > 0.0:
		draw_circle(_bob, R + 4.0, Color(1, 1, 1, 0.35))
	for s in _sands:
		var x: float = float(s["x"]) - global_position.x
		var t: float = s["t"]
		if t < 0.5:
			draw_line(Vector2(x, _bob.y + R), Vector2(x, fl), Color(0.95, 0.85, 0.55, 0.15 + 0.5 * t), 1.0)
		else:
			var k := (t - 0.5) / 0.4
			draw_rect(Rect2(x - 6.0, fl - 13.0 * T, 12.0, 13.0 * T), Color(0.9, 0.78, 0.5, 0.55 * (1.0 - k * 0.6)))
			for i in 6:
				draw_circle(Vector2(x + randf_range(-5, 5), fl - randf() * 13.0 * T), 1.0, Color(1, 0.95, 0.75, 0.8))
	for h in _hands:
		var x: float = float(h["x"]) - global_position.x
		var y: float = float(h["y"]) - global_position.y
		if float(h["warn"]) > 0.0:
			var k := 1.0 - float(h["warn"]) / 0.8
			draw_line(Vector2(arena_x0 - global_position.x, y), Vector2(arena_x1 - global_position.x, y), Color(1, 0.9, 0.6, 0.15 + 0.4 * k), 1.0)
		else:
			var d := float(h["dir"])
			draw_line(Vector2(x - d * 22.0, y), Vector2(x + d * 16.0, y), Color(0.25, 0.2, 0.15, 1.0), 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x + d * 16.0, y - 6.0), Vector2(x + d * 26.0, y), Vector2(x + d * 16.0, y + 6.0)]),
				Color(0.3, 0.24, 0.16, 1.0))
			draw_line(Vector2(x - d * 22.0, y - 1), Vector2(x + d * 16.0, y - 1), Color(0.75, 0.62, 0.38, 1.0), 1.0)
