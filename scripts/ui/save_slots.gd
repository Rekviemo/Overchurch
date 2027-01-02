class_name SaveSlots
extends Control
## Три ячейки сохранения в виде иконок: арка со свечой. В занятой ячейке свеча горит,
## под иконкой — область, сложность, время в игре и три кольца печатей (сломанные — золотые).
## Режимы:
##   "save" — у места отдыха: выбрать, куда сохранить (любая ячейка);
##   "load" — главное меню: только занятые ячейки;
##   "new"  — новая игра: в какую ячейку пойдёт прохождение (занятую перезапишет первое сохранение).
## ←/→ (и A/D, мышь) — выбор, Enter/действие/ЛКМ — выбрать, Esc/ПКМ вне иконок — назад.
##   var s := SaveSlots.new(); s.mode = "load"; add_child(s); s.chosen.connect(...)

signal chosen(slot: int)
signal back

const CARD := Vector2(132, 176)
const GAP := 22.0
const ICON_H := 92.0

var mode := "load"
var selected := 1
var _info: Array = []          # [0] не используется; 1..3 — Game.slot_info()
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(CARD.x * Game.SLOT_COUNT + GAP * (Game.SLOT_COUNT - 1), CARD.y + 6)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()


func refresh() -> void:
	_info = [{}]
	for i in range(1, Game.SLOT_COUNT + 1):
		_info.append(Game.slot_info(i))
	if not _allowed(selected):
		selected = _first_allowed(1, 1)
	queue_redraw()


func select(slot: int) -> void:
	selected = clampi(slot, 1, Game.SLOT_COUNT)
	if not _allowed(selected):
		selected = _first_allowed(selected, 1)
	queue_redraw()


func _allowed(slot: int) -> bool:
	if slot < 1 or slot > Game.SLOT_COUNT or _info.size() <= slot:
		return false
	return mode != "load" or not bool(_info[slot].get("empty", true))


func _first_allowed(from: int, dir: int) -> int:
	for k in Game.SLOT_COUNT:
		var s := wrapi(from - 1 + k * dir, 0, Game.SLOT_COUNT) + 1
		if _allowed(s):
			return s
	return from


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _card_rect(slot: int) -> Rect2:
	var x0 := (size.x - custom_minimum_size.x) * 0.5
	return Rect2(Vector2(x0 + (slot - 1) * (CARD.x + GAP), 3), CARD)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		for i in range(1, Game.SLOT_COUNT + 1):
			if _card_rect(i).has_point(event.position) and _allowed(i) and selected != i:
				selected = i
				queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			for i in range(1, Game.SLOT_COUNT + 1):
				if _card_rect(i).has_point(event.position) and _allowed(i):
					selected = i
					chosen.emit(i)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			back.emit()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	var handled := true
	if event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		selected = _first_allowed(selected % Game.SLOT_COUNT + 1, 1)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left"):
		selected = _first_allowed(wrapi(selected - 2, 0, Game.SLOT_COUNT) + 1, -1)
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		back.emit()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		if _allowed(selected):
			chosen.emit(selected)
	else:
		handled = false
	if handled:
		queue_redraw()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- рисование

const ROMAN := ["", "I", "II", "III"]


func _draw() -> void:
	for i in range(1, Game.SLOT_COUNT + 1):
		_draw_card(i, _card_rect(i))


func _draw_card(slot: int, r: Rect2) -> void:
	var info: Dictionary = _info[slot] if _info.size() > slot else {"empty": true}
	var empty := bool(info.get("empty", true))
	var active := slot == selected
	var usable := _allowed(slot)
	var a := 1.0 if usable else 0.4
	var gold := Fonts.GOLD_BRIGHT if active else Fonts.GOLD
	gold.a = a

	# Подложка карточки.
	draw_rect(r, Color(0.05, 0.045, 0.06, 0.88 * a))
	draw_rect(r, Color(gold, 0.9 if active else 0.35 * a), false, 2.0 if active else 1.0)
	if active:
		var glow := Color(1.0, 0.75, 0.35, 0.10 + 0.04 * sin(_t * 3.0))
		draw_rect(r.grow(3), glow, false, 3.0)

	# Иконка: стрельчатая арка.
	var cx := r.position.x + r.size.x * 0.5
	var top := r.position.y + 10.0
	var w := 58.0
	var base_y := top + ICON_H
	var arch := _arch_points(cx, top, w, ICON_H)
	draw_colored_polygon(arch, Color(0.10, 0.10, 0.14, a) if empty else Color(0.16, 0.12, 0.10, a))
	if not empty:
		# Тёплый свет изнутри.
		var glow_c := Color(1.0, 0.72, 0.32, (0.16 + 0.05 * sin(_t * 5.3 + slot)) * a)
		draw_circle(Vector2(cx, base_y - 40), 26, glow_c)
		draw_circle(Vector2(cx, base_y - 40), 15, Color(glow_c, glow_c.a * 1.4))
	var outline := arch.duplicate()
	outline.append(arch[0])
	draw_polyline(outline, Color(gold, a * (0.95 if active else 0.7)), 2.0)
	# Внутренняя рамка арки.
	var inner := _arch_points(cx, top + 6, w - 12, ICON_H - 6)
	inner.append(inner[0])
	draw_polyline(inner, Color(gold, a * 0.3), 1.0)
	# Подоконник.
	draw_rect(Rect2(cx - w * 0.5 - 4, base_y, w + 8, 4), Color(gold, a * 0.75))

	# Свеча.
	var ch := 30.0 if not empty else 12.0
	var cr := Rect2(cx - 5, base_y - ch, 10, ch)
	draw_rect(cr, Color(0.91, 0.86, 0.74, a) if not empty else Color(0.45, 0.43, 0.40, a))
	draw_rect(Rect2(cr.position.x + 7, cr.position.y, 3, ch), Color(0.75, 0.68, 0.55, a * 0.8))
	# Потёк воска.
	draw_rect(Rect2(cr.position.x + 1, cr.position.y, 3, 7), Color(0.98, 0.95, 0.86, a))
	draw_line(Vector2(cx, cr.position.y), Vector2(cx, cr.position.y - 4), Color(0.15, 0.12, 0.1, a), 1.0)
	if not empty:
		var fl := 1.0 + 0.12 * sin(_t * 9.0 + slot * 2.0)
		var fy := cr.position.y - 5
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, fy - 13 * fl), Vector2(cx + 4.5, fy - 3), Vector2(cx, fy + 1), Vector2(cx - 4.5, fy - 3)]),
			Color(1.0, 0.72, 0.28, a))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, fy - 7 * fl), Vector2(cx + 2, fy - 2), Vector2(cx, fy), Vector2(cx - 2, fy - 2)]),
			Color(1.0, 0.95, 0.75, a))
	else:
		# Струйка дыма над потухшей свечой.
		for k in 3:
			var yy := cr.position.y - 6 - k * 6
			draw_arc(Vector2(cx + (2 if k % 2 == 0 else -2), yy), 3, PI * 0.5, PI * 1.5 if k % 2 == 0 else -PI * 0.5,
				6, Color(0.6, 0.6, 0.65, 0.25 * a), 1.0)

	# Номер ячейки на арке.
	var f := Fonts.title()
	var num := String(ROMAN[slot])
	var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(f, Vector2(cx - nw * 0.5, top + 26), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(gold, a))

	# Подписи.
	var y := base_y + 18
	var fu := Fonts.ui()
	if empty:
		_center_text(fu, Dialogue.ui("slot_empty"), cx, y + 6, 11, Color(Fonts.ASH, a * 0.8), r.size.x - 8)
		if mode == "new":
			_center_text(fu, Dialogue.ui("slot_new_here"), cx, y + 22, 9, Color(Fonts.DIM, a), r.size.x - 8)
		return
	var loc := String(info.get("location", ""))
	var loc_name := String(Dialogue.location(loc).get("name", loc)) if loc != "" else "—"
	_center_text(Fonts.ui_bold(), loc_name, cx, y, 11, Color(Fonts.PARCHMENT, a), r.size.x - 8)
	var diff := Game.difficulty_name(int(info.get("difficulty", Game.DIFFICULTY_NORMAL)))
	_center_text(fu, diff, cx, y + 14, 9, Color(_difficulty_color(int(info.get("difficulty", 1))), a), r.size.x - 8)
	var line := "%s  ·  %d/%d" % [_fmt_time(float(info.get("play_time", 0.0))),
		int(info.get("health", 0)), int(info.get("max_health", 0))]
	_center_text(fu, line, cx, y + 27, 9, Color(Fonts.ASH, a), r.size.x - 8)
	# Три кольца печатей.
	var seals := int(info.get("seals", 0))
	for k in 3:
		var p := Vector2(cx - 14 + k * 14, y + 40)
		if k < seals:
			draw_circle(p, 4, Color(gold, a))
		draw_arc(p, 4, 0, TAU, 12, Color(gold, a * 0.8), 1.0)
	if mode == "save" and slot != Game.current_slot:
		_center_text(fu, Dialogue.ui("slot_overwrite"), cx, r.end.y - 3, 8, Color(Fonts.INK_RED.lightened(0.35), a), r.size.x - 8)


func _arch_points(cx: float, top: float, w: float, h: float) -> PackedVector2Array:
	# Стрельчатая (готическая) арка: две дуги радиусом w из противоположных пят свода.
	var pts := PackedVector2Array()
	var half := w * 0.5
	var spring := top + w * 0.866
	pts.append(Vector2(cx - half, top + h))
	var steps := 10
	for i in range(0, steps + 1):
		var ang := PI - PI / 3.0 * float(i) / steps
		pts.append(Vector2(cx + half + w * cos(ang), spring - w * sin(ang)))
	for i in range(steps - 1, -1, -1):
		var ang := PI / 3.0 * float(i) / steps
		pts.append(Vector2(cx - half + w * cos(ang), spring - w * sin(ang)))
	pts.append(Vector2(cx + half, top + h))
	return pts


func _center_text(f: Font, text: String, cx: float, y: float, fs: int, c: Color, max_w: float) -> void:
	var t := text
	while t.length() > 3 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		t = t.substr(0, t.length() - 2) + "…"
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(cx - w * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


static func _fmt_time(sec: float) -> String:
	var m := int(sec / 60.0)
	return "%d:%02d" % [m / 60, m % 60]


static func _difficulty_color(i: int) -> Color:
	match i:
		0:
			return Color("9fc2a0")
		2:
			return Color("d9a066")
		3:
			return Color("d0605a")
	return Color("c9c1ad")
