extends SubBoss
## Подбосс Часовни: Часовой ход. Механизм во всю стену, который держит время
## Храма: маятник качается, а стрелки нигде не двигаются. Заводчики ушли,
## ход заводит себя сам. Не живое существо, а машина.
##
## {"type":"boss_clockwork","flag":"pendulum","hp":42,"arena":[x0,x1],"start_x":..,
##  "speaker":"pendulum","pins":[[dx,dy],...] клетки стопоров от центра (x) и ног (y),
##  "start_event":"boss_pendulum_start","dialogue_before":..,"dialogue_after":..,
##  "fade_event":"pendulum_stops"}
## Сущность стоит на полу под осью маятника (середина арены).
##
## Бой — головоломка на время:
##  Машину бить бесполезно. Есть три стопора (слева на мостках, справа на мостках,
##  в полу под маятником). Удар ставит стопор на PIN_TIME секунд. Если все три
##  стоят одновременно — ход заклинивает: маятник замирает, ядро (баланс) опускается
##  к полу на JAM_TIME секунд, по нему проходят удары. Потом ход вырывается.
##  Всё время:   маятник-лезвие (у пола — на высоте груди, перепрыгнуть),
##               зубья из пола через один (стоять на тёмных плитах).
##  II:          молоты бьют по колоколам у стен, по полу идёт волна (прыжок).
##  III:         ход идёт рывками и вдруг обратно; минутная стрелка метёт по кругу.

enum A { RUN, JAM, RECOVER, TRANSITION }

const PIVOT_H := 16.0      # клеток от ног до оси
const ROD := 13.0          # клеток длина маятника
const AMP := 0.9           # рад
const SLOT_W := 2          # клеток на зуб
const PIN_TIME := [0.0, 7.0, 6.0, 5.0]
const JAM_TIME := 4.5
const JAM_HITS := 8        # столько ударов выдерживает ядро за одно заклинивание
const HAND_LEN := 17.0

var act: A = A.RUN
var _t := 0.0
var _swing := 0.0          # фаза маятника, рад
var _dir := 1.0
var _rev_t := 5.0
var _rev_warn := 0.0
var _gear := 0.0
var _core_y := 0.0         # 0 — наверху, 1 — у пола
var _pins: Array = []      # Pin
var _teeth_t := 3.0
var _teeth: Dictionary = {}   # {parity, t}
var _hammer_t := 4.0
var _hammer_side := -1.0
var _hammers: Array = []   # {side, t}
var _waves: Array = []     # {x, dir}
var _hand := 0.0
var _tick := 0.0
var _jam_hits := 0


class Pin extends Node2D:
	var boss
	var set_t := 0.0
	var _hit: Area2D

	func build() -> void:
		_hit = Area2D.new()
		_hit.collision_layer = WorldConst.LAYER_ENEMIES
		_hit.collision_mask = 0
		_hit.monitoring = false
		_hit.set_meta("hit_target", self)
		var sh := RectangleShape2D.new()
		sh.size = Vector2(22, 34)
		var col := CollisionShape2D.new()
		col.shape = sh
		col.position = Vector2(0, -17)
		_hit.add_child(col)
		add_child(_hit)

	func take_hit(_amount: int, _from: Vector2) -> void:
		if boss.stage != BossBase.Stage.FIGHT or boss.act != A.RUN:
			return
		var fresh := set_t <= 0.0
		set_t = float(PIN_TIME[boss.phase])
		Audio.play_sfx_id("switch" if fresh else "door_knock", -2.0)
		boss.pin_set()


func _hurtbox_size() -> Vector2:
	return Vector2(44, 44)


func _phase_count() -> int:
	return 3


func _boss_setup() -> void:
	set_contact(false)
	invulnerable = true
	var pins: Array = data.get("pins", [[-18, -7], [18, -7], [0, 0]])
	for p in pins:
		var pin := Pin.new()
		pin.boss = self
		pin.position = Vector2(float(p[0]) * T, float(p[1]) * T)
		add_child(pin)
		pin.build()
		_pins.append(pin)
	_place_core()


func _start_fight() -> void:
	super._start_fight()
	set_contact(false)
	invulnerable = true
	act = A.RUN
	_t = 0.0


func pivot() -> Vector2:
	return Vector2(0, -PIVOT_H * T)


func bob_local() -> Vector2:
	var a := AMP * sin(_swing)
	return pivot() + Vector2(sin(a), cos(a)) * ROD * T


func core_local() -> Vector2:
	return Vector2(0, lerpf(-9.0 * T, -1.6 * T, _core_y))


func _place_core() -> void:
	if _hit_area:
		_hit_area.position = core_local() + Vector2(0, 22)


func pins_set() -> int:
	var n := 0
	for p in _pins:
		if p.set_t > 0.0:
			n += 1
	return n


func pin_set() -> void:
	if act == A.RUN and pins_set() >= _pins.size():
		_jam()


func _jam() -> void:
	act = A.JAM
	_t = JAM_TIME
	_jam_hits = 0
	invulnerable = false
	_teeth.clear()
	_waves.clear()
	_hammers.clear()
	shake(0.4)
	Audio.play_sfx_id("time_break", -4.0)
	var w := world()
	if w:
		w.toast(Dialogue.ui("clockwork_jammed"), 1.6)


func take_hit(amount: int, from_pos: Vector2) -> void:
	if act != A.JAM:
		super.take_hit(amount, from_pos)
		return
	super.take_hit(amount, from_pos)
	_jam_hits += amount
	if act == A.JAM and _jam_hits >= JAM_HITS:
		_t = 0.0


func _fight(delta: float) -> void:
	_t -= delta
	match act:
		A.RUN:
			_run(delta)
		A.JAM:
			_core_y = minf(1.0, _core_y + delta * 3.0)
			if _t <= 0.0:
				act = A.RECOVER
				_t = 1.2
				invulnerable = true
				for p in _pins:
					p.set_t = 0.0
				Audio.play_sfx_id("door_unbolt", -2.0)
		A.RECOVER:
			_core_y = maxf(0.0, _core_y - delta * 1.5)
			_gear += delta * 6.0
			if _t <= 0.0:
				act = A.RUN
				_core_y = 0.0
		A.TRANSITION:
			_core_y = maxf(0.0, _core_y - delta * 1.5)
			if _t <= 0.0:
				act = A.RUN
	_place_core()
	_step_waves(delta)


func _run(delta: float) -> void:
	var speed: float = [0.0, 1.0, 1.12, 1.25][phase]
	var period: float = 3.2 / speed
	_swing += _dir * delta * TAU / period
	_gear += _dir * delta * 1.2 * speed
	_tick += delta
	if _tick >= period * 0.5:
		_tick = 0.0
		Audio.play_sfx_id("door_knock", -14.0)
	for p in _pins:
		p.set_t = maxf(0.0, p.set_t - delta)
	# лезвие
	var b := bob_local() + global_position
	hurt_rect(Rect2(b - Vector2(14, 12), Vector2(28, 24)))
	# зубья
	_teeth_t -= delta
	if _teeth.is_empty() and _teeth_t <= 0.0:
		_teeth = {"parity": randi() % 2, "t": 0.0}
	if not _teeth.is_empty():
		_teeth["t"] = float(_teeth["t"]) + delta
		var tt: float = _teeth["t"]
		if tt >= 0.8 and tt < 1.4:
			for r in _teeth_rects(int(_teeth["parity"])):
				hurt_rect(r)
			if tt - delta < 0.8:
				Audio.play_sfx_id("hammer_slam", -10.0)
		if tt >= 1.5:
			_teeth.clear()
			_teeth_t = [0.0, 4.5, 4.0, 3.6][phase]
	# молоты
	if phase >= 2:
		_hammer_t -= delta
		if _hammer_t <= 0.0:
			_hammer_t = 4.2 if phase == 2 else 3.4
			_hammers.append({"side": _hammer_side, "t": 0.0})
			_hammer_side = -_hammer_side
		var keep: Array = []
		for h in _hammers:
			h["t"] = float(h["t"]) + delta
			if float(h["t"]) >= 0.7 and float(h["t"]) - delta < 0.7:
				var side: float = h["side"]
				var x := (arena_x0 + 2.0 * T) if side < 0.0 else (arena_x1 - 2.0 * T)
				_waves.append({"x": x, "dir": -side})
				Audio.play_sfx_id("bell_toll", -6.0)
				shake(0.15)
			if float(h["t"]) < 1.1:
				keep.append(h)
		_hammers = keep
	# III: рывки обратно и стрелка
	if phase >= 3:
		_rev_t -= delta
		if _rev_t <= 0.6 and _rev_warn <= 0.0:
			_rev_warn = 0.6
		if _rev_warn > 0.0:
			_rev_warn -= delta
		if _rev_t <= 0.0:
			_dir = -_dir
			_rev_t = randf_range(4.0, 7.0)
			_rev_warn = 0.0
			Audio.play_sfx_id("time_break", -10.0)
		_hand += delta * TAU / 8.0
		var piv := pivot() + global_position
		var v := Vector2(sin(_hand), -cos(_hand))
		var r := 5.0 * T
		while r <= HAND_LEN * T:
			var p := piv + v * r
			if p.y < floor_y() + 4.0:
				hurt_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)))
			r += 8.0


func _teeth_rects(parity: int) -> Array:
	var out: Array = []
	var x := arena_x0
	var i := 0
	while x + SLOT_W * T <= arena_x1:
		if i % 2 == parity:
			out.append(Rect2(x + 2.0, floor_y() - 18.0, SLOT_W * T - 4.0, 18.0))
		x += SLOT_W * T
		i += 1
	return out


func _step_waves(delta: float) -> void:
	var keep: Array = []
	for w in _waves:
		w["x"] = float(w["x"]) + float(w["dir"]) * 8.0 * U * delta
		var x: float = w["x"]
		if x > arena_x0 and x < arena_x1:
			hurt_rect(Rect2(x - 7.0, floor_y() - 16.0, 14.0, 16.0))
			keep.append(w)
	_waves = keep


func _on_phase(n: int) -> void:
	act = A.TRANSITION
	_t = 1.6
	invulnerable = true
	for p in _pins:
		p.set_t = 0.0
	_teeth.clear()
	_waves.clear()
	_hammers.clear()
	bark("pendulum_bark_phase%d" % n, 2.2)
	Audio.play_sfx_id("bell_toll", -2.0)


func _sub_defeat() -> void:
	_teeth.clear()
	_waves.clear()
	_hammers.clear()
	_core_y = 1.0


func _draw() -> void:
	if _back:
		_back.queue_redraw()
	var stopped := stage == Stage.GONE or fade <= 0.0
	_draw_front(stopped)
	if not stopped:
		_draw_bark()


func _bark_height() -> float:
	return PIVOT_H * T + 30.0


const BRASS := Color("#a8813a")
const BRASS_L := Color("#d9b566")
const BRASS_D := Color("#5e4620")
const IRON := Color("#1d1c22")
const IRON_M := Color("#2c2a33")
const IRON_L := Color("#4a4755")
const FACE := Color("#c9bc9a")
const GLOW := Color("#ffd27a")

var _back: Node2D


class Back extends Node2D:
	var boss
	func _draw() -> void:
		boss.draw_back(self)


func _ready() -> void:
	_back = Back.new()
	_back.boss = self
	_back.z_index = -1
	add_child(_back)


func _dimc(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)


func _draw_gear(c: CanvasItem, at: Vector2, r: float, teeth: int, a0: float, k: float) -> void:
	var pts := PackedVector2Array()
	for i in teeth * 4:
		var a := a0 + float(i) / float(teeth * 4) * TAU
		var rr := r + (5.0 if (i % 4) == 1 or (i % 4) == 2 else 0.0)
		pts.append(at + Vector2(cos(a), sin(a)) * rr)
	pts.append(pts[0])
	c.draw_colored_polygon(pts, _dimc(BRASS, k))
	c.draw_polyline(pts, _dimc(BRASS_D, k), 2.0)
	c.draw_arc(at, r - 3.0, PI * 1.05, PI * 1.6, 12, _dimc(BRASS_L, k), 2.0)
	c.draw_circle(at, r * 0.66, _dimc(BRASS_D, k))
	c.draw_circle(at, r * 0.56, _dimc(IRON_M, k))
	for i in 5:
		var a := a0 + i * TAU / 5.0
		c.draw_line(at + Vector2(cos(a), sin(a)) * r * 0.2, at + Vector2(cos(a), sin(a)) * r * 0.6, _dimc(BRASS, k), 4.0)
	c.draw_circle(at, r * 0.22, _dimc(BRASS, k))
	c.draw_circle(at, r * 0.1, _dimc(BRASS_D, k))


## Задник: рама, трубы, шестерни, циферблат без стрелок (рисуется за путником).
func draw_back(c: CanvasItem) -> void:
	var stopped := stage == Stage.GONE or fade <= 0.0
	var k := 0.6 if stopped else 1.0
	var frame := Rect2(-12.0 * T, -22.0 * T, 24.0 * T, 19.0 * T)
	c.draw_rect(frame, _dimc(IRON, k))
	for x in [-12.0, -6.0, 6.0, 11.0]:
		c.draw_rect(Rect2(x * T, -22.0 * T, T, 19.0 * T), _dimc(IRON_M, k))
		c.draw_line(Vector2(x * T + 2, -22.0 * T), Vector2(x * T + 2, -3.0 * T), _dimc(IRON_L, k), 1.0)
	for y in [-22.0, -4.0]:
		c.draw_rect(Rect2(-12.0 * T, y * T, 24.0 * T, T), _dimc(IRON_M, k))
		for i in 13:
			c.draw_circle(Vector2(-11.5 * T + i * 2.0 * T, y * T + T * 0.5), 1.5, _dimc(IRON_L, k))
	# трубы с паром
	c.draw_rect(Rect2(-10.0 * T, -20.0 * T, 6.0, 15.0 * T), _dimc(BRASS_D, k))
	c.draw_rect(Rect2(9.2 * T, -20.0 * T, 6.0, 15.0 * T), _dimc(BRASS_D, k))
	var g := _gear_a()
	_draw_gear(c, Vector2(-7.0 * T, -9.0 * T), 2.4 * T, 10, -g * 1.7, k * 0.8)
	_draw_gear(c, Vector2(7.0 * T, -9.5 * T), 2.8 * T, 12, -g * 1.45, k * 0.8)
	_draw_gear(c, Vector2(-4.5 * T, -17.5 * T), 1.8 * T, 8, -g * 2.2, k * 0.7)
	_draw_gear(c, Vector2(4.8 * T, -17.0 * T), 2.0 * T, 9, -g * 2.0, k * 0.7)
	_draw_gear(c, pivot(), 4.4 * T, 18, g, k)
	# циферблат: деления есть, стрелок нет
	var dc := pivot() + Vector2(0, 0)
	c.draw_circle(dc, 3.4 * T, _dimc(FACE, k))
	c.draw_arc(dc, 3.4 * T, 0, TAU, 40, _dimc(BRASS_D, k), 2.0)
	for i in 12:
		var a := i * TAU / 12.0
		var r0 := 2.7 * T if i % 3 == 0 else 3.0 * T
		c.draw_line(dc + Vector2(cos(a), sin(a)) * r0, dc + Vector2(cos(a), sin(a)) * 3.25 * T, _dimc(IRON, k), 2.0 if i % 3 == 0 else 1.0)
	# ядро-баланс на цепи
	var core := core_local()
	c.draw_line(Vector2(0, -12.0 * T), core, _dimc(IRON_L, k), 2.0)


func _gear_a() -> float:
	return _gear


func _draw_front(stopped: bool) -> void:
	var k := 0.6 if stopped else 1.0
	var piv := pivot()
	# стрелка (III) — единственная, что вдруг пошла
	if phase >= 3 and stage == Stage.FIGHT and not stopped:
		var v := Vector2(sin(_hand), -cos(_hand))
		draw_line(piv, piv + v * HAND_LEN * T, IRON, 6.0)
		draw_line(piv + v * 5.0 * T, piv + v * HAND_LEN * T, Color(GLOW.r, GLOW.g, GLOW.b, 0.9), 2.0)
		draw_colored_polygon(PackedVector2Array([piv + v * (HAND_LEN * T + 8.0), piv + v * HAND_LEN * T + Vector2(-v.y, v.x) * 5.0, piv + v * HAND_LEN * T - Vector2(-v.y, v.x) * 5.0]), GLOW)
	# ядро
	var core := core_local()
	var jam := act == A.JAM and not stopped
	c_core(core, jam, k)
	# маятник
	var bob := bob_local() if not stopped else piv + Vector2(0, ROD * T)
	var rev := _rev_warn > 0.0
	var dirv := (bob - piv).normalized()
	var side := Vector2(-dirv.y, dirv.x)
	draw_line(piv, bob - dirv * 10.0, _dimc(IRON_L, k), 6.0)
	draw_line(piv, bob - dirv * 10.0, _dimc(BRASS, k), 3.0)
	draw_circle(bob - dirv * 12.0, 11.0, _dimc(BRASS_D, k))
	draw_circle(bob - dirv * 12.0, 8.0, _dimc(BRASS, k))
	draw_arc(bob - dirv * 12.0, 8.0, PI * 1.1, PI * 1.6, 6, _dimc(BRASS_L, k), 2.0)
	var steel := Color(0.72, 0.74, 0.8) if not rev else Color(1, 0.45, 0.4)
	var blade := PackedVector2Array()
	for i in 13:
		var a := -PI * 0.5 + PI * float(i) / 12.0
		blade.append(bob + side * sin(a) * 22.0 + dirv * (cos(a) * 12.0))
	for i in 13:
		var a := PI * 0.5 - PI * float(i) / 12.0
		blade.append(bob + side * sin(a) * 16.0 + dirv * (cos(a) * 2.0 - 2.0))
	draw_colored_polygon(blade, _dimc(steel, k))
	var edge := PackedVector2Array()
	for i in 13:
		edge.append(blade[i])
	draw_polyline(edge, Color(1, 1, 1, 0.9 * k), 1.0)
	draw_circle(piv, 7.0, _dimc(BRASS_D, k))
	draw_circle(piv, 3.0, _dimc(BRASS_L, k))
	# колокола и молоты у стен
	if phase >= 2 or stopped:
		for s in [-1.0, 1.0]:
			_bell_hammer(s, k)
	if stopped:
		return
	for p in _pins:
		_pin_draw(p)
	if not _teeth.is_empty():
		var tt: float = _teeth["t"]
		for r0 in _teeth_rects(int(_teeth["parity"])):
			var r: Rect2 = r0
			r.position -= global_position
			if tt < 0.8:
				warn_rect(Rect2(r.position.x, r.end.y - 3.0, r.size.x, 3.0), tt / 0.8, Color(1, 0.75, 0.4))
			elif tt < 1.4:
				var up := clampf((tt - 0.8) / 0.08, 0.0, 1.0)
				var n := int(r.size.x / 7.0)
				for i in n:
					var x0 := r.position.x + i * 7.0 + 1.0
					var top := r.end.y - r.size.y * up
					draw_colored_polygon(PackedVector2Array([Vector2(x0, r.end.y), Vector2(x0 + 3.5, top), Vector2(x0 + 7.0, r.end.y)]), BRASS)
					draw_line(Vector2(x0 + 3.5, top), Vector2(x0 + 1.0, r.end.y), BRASS_L, 1.0)
	for w in _waves:
		var x: float = float(w["x"]) - global_position.x
		draw_arc(Vector2(x, 0), 12.0, PI, TAU, 12, Color(GLOW.r, GLOW.g, GLOW.b, 0.8), 3.0)
		draw_arc(Vector2(x, 0), 7.0, PI, TAU, 10, Color(1, 1, 1, 0.6), 2.0)


func c_core(core: Vector2, jam: bool, k: float) -> void:
	draw_circle(core, 19.0, _dimc(IRON, k))
	draw_arc(core, 18.0, 0, TAU, 28, _dimc(BRASS, k), 3.0)
	for i in 6:
		var a := _gear * 3.0 + i * TAU / 6.0
		draw_line(core + Vector2(cos(a), sin(a)) * 6.0, core + Vector2(cos(a), sin(a)) * 16.0, _dimc(BRASS_D, k), 2.0)
	var cg := GLOW if jam else Color(0.45, 0.34, 0.18)
	draw_circle(core, 7.0 + (2.0 * sin(Time.get_ticks_msec() * 0.02) if jam else 0.0), cg)
	if jam:
		draw_arc(core, 24.0 + 3.0 * sin(Time.get_ticks_msec() * 0.015), 0, TAU, 28, Color(GLOW.r, GLOW.g, GLOW.b, 0.5), 2.0)
	if flash > 0.0:
		draw_circle(core, 20.0, Color(1, 1, 1, 0.6))


func _bell_hammer(s: float, k: float) -> void:
	var bx := ((arena_x0 + 2.0 * T) if s < 0.0 else (arena_x1 - 2.0 * T)) - global_position.x
	draw_line(Vector2(bx, -70), Vector2(bx, -44), _dimc(IRON_L, k), 2.0)
	var bell := PackedVector2Array([Vector2(bx - 8, -44), Vector2(bx + 8, -44), Vector2(bx + 11, -26), Vector2(bx + 15, -18), Vector2(bx - 15, -18), Vector2(bx - 11, -26)])
	draw_colored_polygon(bell, _dimc(BRASS, k))
	draw_line(Vector2(bx - 15, -18), Vector2(bx + 15, -18), _dimc(BRASS_D, k), 2.0)
	draw_line(Vector2(bx - 6, -40), Vector2(bx - 9, -24), _dimc(BRASS_L, k), 1.0)
	var swing := 0.0
	for h in _hammers:
		if float(h["side"]) == s:
			var t: float = h["t"]
			swing = clampf(t / 0.7, 0.0, 1.0) if t < 0.7 else clampf(1.0 - (t - 0.7) / 0.4, 0.0, 1.0)
	var hinge := Vector2(bx - s * 34.0, -60.0)
	var ang := lerpf(-1.3, 0.25, swing)
	var dirh := Vector2(cos(ang) * -s * -1.0, sin(ang))
	var head := hinge + dirh * 28.0
	draw_line(hinge, head, _dimc(IRON_L, k), 3.0)
	draw_rect(Rect2(head - Vector2(6, 8), Vector2(12, 16)), _dimc(IRON_M, k))
	draw_rect(Rect2(head - Vector2(6, 8), Vector2(12, 16)), _dimc(BRASS, k), false, 1.0)


func _pin_draw(p: Node2D) -> void:
	var pos: Vector2 = p.position
	var on: bool = p.get("set_t") > 0.0
	draw_rect(Rect2(pos + Vector2(-11, -7), Vector2(22, 7)), IRON_M)
	draw_rect(Rect2(pos + Vector2(-11, -7), Vector2(22, 7)), IRON_L, false, 1.0)
	var lever := pos + Vector2(0, -6)
	var tip := lever + (Vector2(0, -26) if on else Vector2(15, -21))
	draw_line(lever, tip, IRON, 5.0)
	draw_line(lever, tip, GLOW if on else BRASS, 3.0)
	draw_circle(tip, 4.5, GLOW if on else BRASS_D)
	if on:
		var kk := float(p.get("set_t")) / float(PIN_TIME[phase])
		draw_arc(pos + Vector2(0, -16), 15.0, -PI * 0.5, -PI * 0.5 + TAU * kk, 24, Color(GLOW.r, GLOW.g, GLOW.b, 0.85), 2.0)
	elif act == A.RUN and stage == Stage.FIGHT:
		var pulse := 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.008)
		draw_arc(pos + Vector2(0, -16), 15.0, 0, TAU, 24, Color(1, 1, 1, pulse), 1.0)
