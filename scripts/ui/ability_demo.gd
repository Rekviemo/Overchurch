class_name AbilityDemo
extends Control
## Маленькая сценка-гравюра в дневнике: путник показывает способность по кругу.
## Рисуется поверх рамки plate.png. demo — id сценки (см. data/text/<язык>/abilities.json),
## key — подпись клавиши, которая «нажимается» в сценке.

const HERO := "res://assets/sprites/hero/hero.png"
const FW := 112
const PIVOT := Vector2(44, 93)
const FLOOR := 96.0
## Ряды листа героя (assets/sprites/hero/hero.json).
const ROW := {"idle": [0, 4, 4.0], "walk": [1, 8, 10.0], "run": [2, 8, 14.0], "jump": [3, 1, 1.0],
	"fall": [4, 1, 1.0], "land": [5, 1, 1.0], "attack": [6, 7, 14.0], "attack_up": [7, 5, 14.0],
	"attack_down": [8, 5, 14.0], "hurt": [9, 2, 10.0]}
const PERIOD := {"jump": 1.9, "attack": 1.3, "pogo": 1.7, "drop": 1.9, "heal": 2.4, "dash": 1.6,
	"bell_call": 2.2, "thread": 2.0, "echo": 2.6}

const C_FLOOR := Color("4a3b22")
const C_FLOOR_TOP := Color("7a6236")
const C_STONE := Color("474452")
const C_STONE_D := Color("2e2c38")
const C_STONE_L := Color("6e6a7a")
const C_WOOD := Color("564939")
const C_WOOD_D := Color("2b241f")
const C_WOOD_L := Color("8a7a60")
const C_GOLD := Color("d1b574")
const C_FLAME := Color("f4c56a")
const C_FLAME_HOT := Color("fff0c2")
const C_LIGHT := Color("8aa6b8")
const C_BONE := Color("d6cfc2")
const C_BLOOD := Color("8a3a3f")
const C_DUST := Color(0.84, 0.81, 0.76, 0.8)

var demo := "jump"
var key := ""
var locked := false
var _t := 0.0
var _tex: Texture2D


func _ready() -> void:
	_tex = load(HERO) if ResourceLoader.exists(HERO) else null
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_demo(id: String, key_label: String, is_locked: bool) -> void:
	demo = id
	key = key_label
	locked = is_locked
	_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


# ---------------------------------------------------------------- помощники

static func _arc(a: float, b: float, h: float, u: float) -> float:
	return lerpf(a, b, u) - 4.0 * h * u * (1.0 - u)


static func _seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


func _frame(anim: String, t: float, loop: bool = true) -> Vector2i:
	var r: Array = ROW[anim]
	var n := int(r[1])
	var f := int(t * float(r[2]))
	f = posmod(f, n) if loop else mini(f, n - 1)
	return Vector2i(f, int(r[0]))


## Путник ногами в точке feet.
func _hero(anim: String, t: float, feet: Vector2, mod: Color = Color.WHITE, loop: bool = true, flip: bool = false) -> void:
	if _tex == null:
		draw_rect(Rect2(feet + Vector2(-8, -52), Vector2(16, 52)), Color(0.1, 0.09, 0.1, mod.a))
		return
	var fr := _frame(anim, t, loop)
	var src := Rect2(fr.x * FW, fr.y * FW, FW, FW)
	var pos := feet - PIVOT
	var sz := Vector2(FW, FW)
	if flip:
		pos = feet - Vector2(FW - PIVOT.x, PIVOT.y)
		sz.x = -FW
		pos.x += FW
	draw_texture_rect_region(_tex, Rect2(pos.round(), sz), src, mod)


func _floor(x0: float, x1: float) -> void:
	draw_rect(Rect2(x0, FLOOR, x1 - x0, size.y - FLOOR), C_STONE_D)
	draw_rect(Rect2(x0, FLOOR, x1 - x0, 1), C_FLOOR_TOP)
	draw_rect(Rect2(x0, FLOOR + 1, x1 - x0, 1), C_FLOOR)
	var x := x0 + 6.0
	while x < x1 - 2:
		draw_rect(Rect2(x, FLOOR + 3, 1, 3), C_STONE)
		x += 13.0


func _dust(at: Vector2, u: float) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var c := C_DUST
	c.a *= 1.0 - u
	for s in [-1.0, 1.0]:
		draw_circle(at + Vector2(s * (4.0 + 12.0 * u), -2.0 - 3.0 * u), 2.0 + 2.0 * u, c)


func _spark(at: Vector2, u: float, col: Color = C_GOLD) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var c := col
	c.a = 1.0 - u
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var d := Vector2(cos(a), sin(a))
		draw_line(at + d * (3.0 + 8.0 * u), at + d * (6.0 + 12.0 * u), c, 1.0)


func _key_cap(pressed: bool) -> void:
	if key == "":
		return
	var font := ThemeDB.fallback_font
	var fs := 9
	var w := maxf(14.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0)
	var r := Rect2(size.x - w - 6.0, 6.0 + (1.0 if pressed else 0.0), w, 13.0)
	if not pressed:
		draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.45))
	draw_rect(r, C_GOLD if pressed else C_BONE)
	draw_rect(r, Color("2a1f16"), false, 1.0)
	draw_string(font, r.position + Vector2(4, 10), key, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("2a1f16"))


func _spikes(x0: float, x1: float) -> void:
	var x := x0
	while x < x1:
		draw_colored_polygon(PackedVector2Array([Vector2(x, FLOOR), Vector2(x + 4, FLOOR - 11), Vector2(x + 8, FLOOR)]), C_STONE_L)
		draw_line(Vector2(x + 4, FLOOR - 11), Vector2(x + 8, FLOOR), C_STONE_D)
		x += 8.0


## Маленький враг-силуэт (ходок).
func _foe(at: Vector2, t: float, mod: Color = Color.WHITE) -> void:
	var bob := sin(t * 9.0) * 1.0
	var body := Color(0.16, 0.13, 0.16, mod.a)
	draw_rect(Rect2(at + Vector2(-7, -18 + bob), Vector2(14, 16)), body)
	draw_rect(Rect2(at + Vector2(-5, -24 + bob), Vector2(10, 7)), body)
	draw_rect(Rect2(at + Vector2(1, -22 + bob), Vector2(3, 2)), Color(C_FLAME.r, C_FLAME.g, C_FLAME.b, mod.a))
	draw_rect(Rect2(at + Vector2(-6, -2), Vector2(3, 2)), body)
	draw_rect(Rect2(at + Vector2(3, -2), Vector2(3, 2)), body)


# ---------------------------------------------------------------- сценки

func _draw() -> void:
	if locked:
		_draw_locked()
		return
	var p: float = PERIOD.get(demo, 2.0)
	var t := fmod(_t, p)
	var n := int(_t / p)
	match demo:
		"jump": _d_jump(t)
		"attack": _d_attack(t, n)
		"pogo": _d_pogo(t)
		"drop": _d_drop(t)
		"heal": _d_heal(t)
		"dash": _d_dash(t)
		"bell_call": _d_bell(t)
		"thread": _d_thread(t)
		"echo": _d_echo(t)
		_:
			_floor(0, size.x)
			_hero("idle", t, Vector2(110, FLOOR))


func _draw_locked() -> void:
	_floor(0, size.x)
	var c := Color(0, 0, 0, 0.55)
	_hero("idle", _t, Vector2(110, FLOOR), Color(0.05, 0.05, 0.08, 0.7))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 40), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.5 + 0.2 * sin(_t * 2.0)))
	draw_rect(Rect2(Vector2.ZERO, size), c)


func _d_jump(t: float) -> void:
	_floor(0, size.x)
	# Уступ справа — туда и прыгает.
	draw_rect(Rect2(150, 70, 70, 26), C_STONE_D)
	draw_rect(Rect2(150, 70, 70, 2), C_FLOOR_TOP)
	var air := _seg(t, 0.3, 1.05)
	var feet := Vector2(80, FLOOR)
	var anim := "idle"
	if t >= 0.3 and t < 1.05:
		feet = Vector2(lerpf(80, 172, air), _arc(FLOOR, 70, 24, air))
		anim = "jump" if air < 0.5 else "fall"
	elif t >= 1.05:
		feet = Vector2(172, 70)
		anim = "land" if t < 1.2 else "idle"
	_hero(anim, t, feet)
	_dust(Vector2(80, FLOOR), _seg(t, 0.3, 0.6))
	_dust(Vector2(172, 70), _seg(t, 1.05, 1.4))
	_key_cap(t >= 0.25 and t < 0.7)


func _d_attack(t: float, n: int) -> void:
	_floor(0, size.x)
	var up := n % 2 == 1
	var feet := Vector2(86, FLOOR)
	var st := t - 0.2
	var anim := "idle"
	if st >= 0.0 and st < 0.5:
		anim = "attack_up" if up else "attack"
	var hit := st >= 2.0 / 14.0 and st < 4.0 / 14.0
	if up:
		# Летучая моль над головой.
		var mp := Vector2(96 + sin(_t * 3.0) * 4.0, 22 + cos(_t * 5.0) * 2.0)
		var shake := Vector2(randf_range(-1, 1), 0) if hit else Vector2.ZERO
		var wing := 4.0 + 3.0 * absf(sin(_t * 14.0))
		var mc := C_BLOOD if hit else Color("23334a")
		draw_colored_polygon(PackedVector2Array([mp + shake + Vector2(-wing - 4, -2), mp + shake, mp + shake + Vector2(-3, 3)]), mc)
		draw_colored_polygon(PackedVector2Array([mp + shake + Vector2(wing + 4, -2), mp + shake, mp + shake + Vector2(3, 3)]), mc)
		draw_circle(mp + shake, 3.0, Color("172233"))
		if hit:
			draw_arc(feet + Vector2(8, -52), 22, -PI * 0.95, -PI * 0.15, 10, C_GOLD, 2.0)
		_spark(mp, _seg(st, 3.0 / 14.0, 0.5))
	else:
		# Соломенное чучело.
		var dx := 136.0 + (2.0 if hit else 0.0)
		draw_rect(Rect2(dx - 1, 56, 3, 40), C_WOOD_D)
		draw_rect(Rect2(dx - 9, 60, 18, 22), C_WOOD_L if not hit else C_BONE)
		draw_rect(Rect2(dx - 9, 60, 18, 22), C_WOOD, false, 1.0)
		draw_line(Vector2(dx - 9, 70), Vector2(dx + 9, 70), C_WOOD)
		draw_circle(Vector2(dx, 52), 6.0, C_WOOD_L)
		if hit:
			draw_arc(feet + Vector2(18, -30), 26, -PI * 0.55, PI * 0.35, 10, C_GOLD, 2.0)
		_spark(Vector2(dx - 6, 70), _seg(st, 3.0 / 14.0, 0.5))
		# Капля воска летит к путнику.
		var w := _seg(st, 0.3, 0.75)
		if w > 0.0 and w < 1.0:
			var at := Vector2(lerpf(dx - 4, feet.x + 4, w), _arc(70, 50, 16, w))
			draw_circle(at, 2.0, C_FLAME)
			draw_circle(at + Vector2(0, -1), 1.0, C_FLAME_HOT)
	_hero(anim, maxf(st, 0.0), feet, Color.WHITE, false)
	_key_cap(st >= -0.05 and st < 0.25)


func _d_pogo(t: float) -> void:
	_floor(0, size.x)
	_spikes(86, 150)
	var s := _seg(t, 0.15, 1.45)
	var feet := Vector2(40, FLOOR)
	var anim := "idle"
	const HIT := 0.48
	if t >= 0.15 and t < 1.45:
		feet.x = lerpf(40, 186, s)
		if s < HIT:
			feet.y = _arc(FLOOR, 68, 40, s / HIT)
			anim = "attack_down" if s > HIT * 0.6 else ("jump" if s < HIT * 0.4 else "fall")
		else:
			var u := (s - HIT) / (1.0 - HIT)
			feet.y = _arc(68, FLOOR, 36, u)
			anim = "jump" if u < 0.45 else "fall"
	elif t >= 1.45:
		feet.x = 186
		anim = "land" if t < 1.58 else "idle"
	var at := s - HIT * 0.6
	_hero(anim, at if anim == "attack_down" else t, feet, Color.WHITE, anim != "attack_down")
	_spark(Vector2(lerpf(40, 186, HIT), FLOOR - 12), _seg(s, HIT, HIT + 0.2))
	_dust(Vector2(186, FLOOR), _seg(t, 1.45, 1.7))
	_key_cap(s > HIT * 0.55 and s < HIT + 0.05)


func _d_drop(t: float) -> void:
	_floor(0, size.x)
	# Деревянный уступ на столбах.
	const LEDGE := 58.0
	draw_rect(Rect2(66, LEDGE, 96, 4), C_WOOD)
	draw_rect(Rect2(66, LEDGE, 96, 1), C_WOOD_L)
	draw_rect(Rect2(66, LEDGE + 4, 96, 1), C_WOOD_D)
	for x in [70.0, 156.0]:
		draw_rect(Rect2(x, LEDGE + 5, 3, FLOOR - LEDGE - 5), C_WOOD_D)
	var x := 112.0
	var y := LEDGE
	var anim := "idle"
	var f := _seg(t, 0.7, 1.05)
	if t >= 0.7 and t < 1.05:
		y = lerpf(LEDGE, FLOOR, f * f)
		anim = "fall"
	elif t >= 1.05:
		y = FLOOR
		anim = "land" if t < 1.2 else "idle"
	_hero(anim, t, Vector2(x, y))
	if t >= 0.2 and t < 0.75:
		var a := 0.5 + 0.5 * sin(t * 14.0)
		draw_string(ThemeDB.fallback_font, Vector2(x + 16, LEDGE - 30), "↓", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, a))
	_dust(Vector2(x, FLOOR), _seg(t, 1.05, 1.4))
	_key_cap(t >= 0.55 and t < 0.8)


func _d_heal(t: float) -> void:
	_floor(0, size.x)
	var feet := Vector2(96, FLOOR)
	var hold := _seg(t, 0.25, 1.15)
	var lit := t >= 1.15
	# Запас воска — три капли в углу, гаснут по одной.
	for i in 3:
		var gone := hold >= float(i + 1) / 3.0 or lit
		var c := C_FLAME if not gone else Color(0.3, 0.28, 0.3, 0.6)
		var at := Vector2(12 + i * 9, 14)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(3, 1), at + Vector2(-3, 1)]), c)
		draw_circle(at + Vector2(0, 1), 3.0, c)
	# Свеча.
	var cx := 128.0
	draw_rect(Rect2(cx - 3, FLOOR - 14, 6, 14), C_BONE)
	draw_rect(Rect2(cx - 3, FLOOR - 14, 6, 14), Color("a88a4e"), false, 1.0)
	draw_line(Vector2(cx, FLOOR - 14), Vector2(cx, FLOOR - 17), Color("1c1a23"))
	if hold > 0.0 and not lit:
		draw_arc(Vector2(cx, FLOOR - 8), 12, -PI * 0.5, -PI * 0.5 + TAU * hold, 20, C_FLAME, 2.0)
	if lit:
		var fl := 1.0 + 0.25 * sin(_t * 23.0) + 0.15 * sin(_t * 37.0)
		var glow := Color(C_FLAME.r, C_FLAME.g, C_FLAME.b, 0.16)
		draw_circle(Vector2(cx, FLOOR - 22), 22.0 * fl, glow)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, FLOOR - 28 * fl), Vector2(cx + 3, FLOOR - 19), Vector2(cx, FLOOR - 16), Vector2(cx - 3, FLOOR - 19)]), C_FLAME)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, FLOOR - 23 * fl), Vector2(cx + 1.5, FLOOR - 19), Vector2(cx - 1.5, FLOOR - 19)]), C_FLAME_HOT)
		# Сердце поднимается над путником.
		var u := _seg(t, 1.2, 2.1)
		if u < 1.0:
			var hc := Color(C_BLOOD.r, C_BLOOD.g, C_BLOOD.b, 1.0 - u * u)
			var hp := Vector2(feet.x + 4, 34 - 14 * u)
			draw_circle(hp + Vector2(-3, 0), 3.5, hc)
			draw_circle(hp + Vector2(3, 0), 3.5, hc)
			draw_colored_polygon(PackedVector2Array([hp + Vector2(-6.5, 1), hp + Vector2(6.5, 1), hp + Vector2(0, 8)]), hc)
			draw_string(ThemeDB.fallback_font, hp + Vector2(9, 5), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(C_BONE.r, C_BONE.g, C_BONE.b, hc.a))
	var warm := Color(1.0, 0.92 + 0.08 * (1.0 - hold), 0.85 + 0.15 * (1.0 - hold)) if hold > 0.0 and not lit else Color.WHITE
	_hero("idle", t, feet, warm)
	_key_cap(hold > 0.0 and not lit)


func _d_dash(t: float) -> void:
	_floor(0, size.x)
	const A := 36.0
	const B := 178.0
	var d := _seg(t, 0.4, 0.58)
	var fade := 1.0 - _seg(t, 1.3, 1.55)
	fade *= _seg(t, 0.0, 0.12)
	_foe(Vector2(108, FLOOR), _t, Color(1, 1, 1, 1))
	var x := A if t < 0.4 else lerpf(A, B, d)
	if t >= 0.4 and t < 0.75:
		for i in range(3, 0, -1):
			var gx := maxf(A, x - float(i) * 16.0)
			_hero("run", 0.2, Vector2(gx, FLOOR), Color(0.55, 0.65, 0.8, 0.45 / float(i) * (1.0 - _seg(t, 0.58, 0.75))))
		for i in 4:
			var ly := FLOOR - 14 - i * 9
			draw_line(Vector2(x - 40 - i * 5, ly), Vector2(x - 14, ly), Color(C_BONE.r, C_BONE.g, C_BONE.b, 0.5 * (1.0 - _seg(t, 0.58, 0.75))), 1.0)
	var anim := "run" if t >= 0.4 and t < 0.6 else "idle"
	_hero(anim, 0.2 if anim == "run" else t, Vector2(x, FLOOR), Color(1, 1, 1, fade))
	_dust(Vector2(A, FLOOR), _seg(t, 0.4, 0.7))
	_key_cap(t >= 0.35 and t < 0.6)


func _d_bell(t: float) -> void:
	_floor(0, size.x)
	var feet := Vector2(70, FLOOR)
	# Треснувшая стена справа: рушится, когда до неё доходит звон.
	const WX := 168.0
	var br := _seg(t, 1.0, 1.7)
	if t < 1.0:
		var sh := Vector2(randf_range(-1, 1), 0) if t > 0.85 else Vector2.ZERO
		draw_rect(Rect2(Vector2(WX, 40) + sh, Vector2(28, 56)), C_STONE)
		draw_rect(Rect2(Vector2(WX, 40) + sh, Vector2(28, 56)), C_STONE_D, false, 1.0)
		for yy in [54.0, 68.0, 82.0]:
			draw_line(Vector2(WX, yy) + sh, Vector2(WX + 28, yy) + sh, C_STONE_D)
		draw_polyline(PackedVector2Array([Vector2(WX + 8, 42), Vector2(WX + 13, 55), Vector2(WX + 9, 66), Vector2(WX + 16, 80), Vector2(WX + 12, 94)]), C_STONE_D, 1.0)
	elif br < 1.0:
		for i in 8:
			var px := WX + 4 + (i % 3) * 9 + br * (i - 4) * 4.0
			var py := 44 + (i / 3) * 16 + br * br * 50.0
			if py < FLOOR - 4:
				draw_rect(Rect2(px, py, 7, 6), C_STONE)
				draw_rect(Rect2(px, py, 7, 6), C_STONE_D, false, 1.0)
		_dust(Vector2(WX + 14, FLOOR), br)
	else:
		for i in 4:
			draw_rect(Rect2(WX + i * 7, FLOOR - 4 + (i % 2), 6, 4), C_STONE)
	# Звон: кольца от путника.
	var center := feet + Vector2(4, -34)
	for k in 3:
		var u := _seg(t, 0.3 + k * 0.15, 1.2 + k * 0.15)
		if u > 0.0 and u < 1.0:
			draw_arc(center, 8.0 + 112.0 * u, 0, TAU, 40, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.85 * (1.0 - u)), 2.0 if k == 0 else 1.0)
	# Колокольчик над головой.
	if t >= 0.2 and t < 1.3:
		var bp := feet + Vector2(4, -66 + sin(t * 20.0) * 1.0)
		draw_colored_polygon(PackedVector2Array([bp + Vector2(-2, -6), bp + Vector2(2, -6), bp + Vector2(6, 4), bp + Vector2(-6, 4)]), C_GOLD)
		draw_circle(bp + Vector2(0, 5), 1.5, Color("a88a4e"))
	_hero("attack_up" if t >= 0.25 and t < 0.6 else "idle", maxf(t - 0.25, 0.0), feet, Color.WHITE, false)
	_key_cap(t >= 0.2 and t < 0.45)


func _d_thread(t: float) -> void:
	_floor(0, size.x)
	# Пропасть посередине — через неё нить и переносит.
	draw_rect(Rect2(84, FLOOR, 64, size.y - FLOOR), Color("0d0c11"))
	_spikes(86, 146)
	draw_rect(Rect2(150, 66, 70, 30), C_STONE_D)
	draw_rect(Rect2(150, 66, 70, 2), C_FLOOR_TOP)
	# Закладка: светлая лента на крюке.
	var anc := Vector2(150, 18)
	draw_line(anc + Vector2(0, -12), anc, C_STONE_L)
	var sway := sin(_t * 4.0) * 2.0
	draw_colored_polygon(PackedVector2Array([anc, anc + Vector2(4 + sway, 12), anc + Vector2(sway, 10), anc + Vector2(-4 + sway, 12)]), C_BONE)
	draw_circle(anc, 2.0, C_LIGHT)
	var start := Vector2(48, FLOOR)
	var pull := _seg(t, 0.45, 0.9)
	var fly := _seg(t, 0.9, 1.3)
	var feet := start
	var anim := "idle"
	if t >= 0.45 and t < 0.9:
		feet = start.lerp(anc + Vector2(-6, 44), pull * pull)
		anim = "jump"
	elif t >= 0.9 and t < 1.3:
		var from := anc + Vector2(-6, 44)
		feet = Vector2(lerpf(from.x, 180, fly), _arc(from.y, 66, 22, fly))
		anim = "jump" if fly < 0.5 else "fall"
	elif t >= 1.3:
		feet = Vector2(180, 66)
		anim = "land" if t < 1.45 else "idle"
	if t >= 0.3 and t < 0.92:
		var hand := feet + Vector2(6, -38)
		var grow := _seg(t, 0.3, 0.45)
		var tip := hand.lerp(anc, grow)
		var shimmer := 0.7 + 0.3 * sin(_t * 30.0)
		draw_line(hand, tip, Color(C_BONE.r, C_BONE.g, C_BONE.b, shimmer), 1.0)
		draw_line(hand + Vector2(0, 1), tip + Vector2(0, 1), Color(C_LIGHT.r, C_LIGHT.g, C_LIGHT.b, 0.5), 1.0)
	var fade := 1.0 - _seg(t, 1.75, 1.95)
	_hero(anim, t, feet, Color(1, 1, 1, fade))
	_dust(Vector2(180, 66), _seg(t, 1.3, 1.6))
	_key_cap(t >= 0.25 and t < 0.5)


func _d_echo(t: float) -> void:
	const G0 := 82.0
	const G1 := 150.0
	_floor(0, G0)
	_floor(G1, size.x)
	draw_rect(Rect2(G0, FLOOR + 2, G1 - G0, size.y - FLOOR), Color("0d0c11"))
	# Обломки старого моста на дне.
	for i in 3:
		draw_rect(Rect2(G0 + 8 + i * 20, size.y - 4 - (i % 2) * 2, 12, 3), C_WOOD_D)
	var rise := _seg(t, 0.35, 0.7)
	var gone := _seg(t, 1.9, 2.25)
	var a := rise * (1.0 - gone)
	if gone > 0.0 and gone < 1.0:
		a *= 0.6 + 0.4 * absf(sin(_t * 30.0))
	if a > 0.0:
		for i in 7:
			var px := G0 + i * 10.0
			var off := (1.0 - rise) * (12.0 + float(i % 3) * 6.0)
			var col := Color(C_LIGHT.r, C_LIGHT.g, C_LIGHT.b, a * 0.35).lerp(Color(C_WOOD_L.r, C_WOOD_L.g, C_WOOD_L.b, a), rise)
			draw_rect(Rect2(px + 1, FLOOR + off, 9, 3), col)
			draw_rect(Rect2(px + 1, FLOOR + 3 + off, 9, 1), Color(C_WOOD_D.r, C_WOOD_D.g, C_WOOD_D.b, a))
		draw_arc(Vector2((G0 + G1) * 0.5, FLOOR), 40.0 + 10.0 * rise, PI, TAU, 24, Color(C_LIGHT.r, C_LIGHT.g, C_LIGHT.b, 0.35 * a * (1.0 - rise * 0.5)), 1.0)
	var walk := _seg(t, 0.8, 1.8)
	var x := lerpf(56, 182, walk)
	var anim := "walk" if t >= 0.8 and t < 1.8 else "idle"
	var fade := 1.0 - _seg(t, 2.3, 2.55)
	_hero(anim, t, Vector2(x, FLOOR), Color(1, 1, 1, fade))
	_key_cap(t >= 0.25 and t < 0.45)
