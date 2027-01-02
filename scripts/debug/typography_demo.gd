extends Control
## Типографическая демонстрация OVERCHURCH (только для проверки шрифтов, в игру не входит).
## Листать: ←/→ (или A/D), Esc — выход.
## Снимки всех страниц:  godot --path . res://scenes/debug/typography_demo.tscn -- shots=/abs/dir
## (кадры 640×360 — ровно то, что игра потом увеличивает целым числом до 1280×720 / 1920×1080).

const UI := "res://assets/sprites/ui/"
const BG := "res://assets/sprites/backgrounds/"

var _page := 0
var _pages: Array[Callable] = []
var _root: Control


func _ready() -> void:
	Fonts.install_default_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_pages = [_p_location, _p_boss, _p_dialogue, _p_archive, _p_item, _p_menu, _p_settings,
		_p_specimen_a, _p_specimen_b]
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	if shots != "":
		_shoot_all.call_deferred(shots)
	else:
		_show(0)


func _shoot_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for i in _pages.size():
		_show(i)
		for _f in 4:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join("typo_%02d.png" % (i + 1)))
	print("TYPO SHOTS ", _pages.size())
	get_tree().quit()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_right") or e.is_action_pressed(&"move_right"):
		_show((_page + 1) % _pages.size())
	elif e.is_action_pressed(&"ui_left") or e.is_action_pressed(&"move_left"):
		_show((_page - 1 + _pages.size()) % _pages.size())
	elif e.is_action_pressed(&"ui_cancel"):
		get_tree().quit()


func _show(i: int) -> void:
	_page = i
	if _root:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_pages[i].call()
	var n := _lbl(Fonts.ui(), 8, Color(1, 1, 1, 0.35), "%d / %d   ← →" % [i + 1, _pages.size()])
	n.position = Vector2(588, 348)


# --- помощники -----------------------------------------------------------------

func _bg(area: String, dim: float = 0.35) -> void:
	for layer in ["far", "mid", "near"]:
		var p := BG + "%s/%s.png" % [area, layer]
		if ResourceLoader.exists(p):
			var t := TextureRect.new()
			t.texture = load(p)
			t.set_anchors_preset(Control.PRESET_FULL_RECT)
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_root.add_child(t)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.04, dim)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)


func _lbl(font: Font, size: int, color: Color, text: String, parent: Node = null) -> Label:
	var l := Label.new()
	Fonts.apply(l, font, size, color)
	l.text = text
	(parent if parent else _root).add_child(l)
	return l


func _outline(l: Label, px: int = 4) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", px)


func _centered(font: Font, size: int, color: Color, text: String, y: float) -> Label:
	var l := _lbl(font, size, color, text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(640, size + 8)
	return l


func _rule(x: float, y: float, w: float, color: Color) -> void:
	var r := ColorRect.new()
	r.color = color
	r.position = Vector2(x, y)
	r.size = Vector2(w, 1)
	_root.add_child(r)


func _panel(rect: Rect2, bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", s)
	p.position = rect.position
	p.size = rect.size
	_root.add_child(p)
	return p


func _rich(parent: Node, size: int, bb: String, width: float, gap: int = 2) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(width, 0)
	Fonts.apply_book_rich(r, size, gap)
	r.text = bb
	parent.add_child(r)
	return r


func _caption(text: String) -> void:
	var l := _lbl(Fonts.ui(), 8, Color(0.85, 0.82, 0.74, 0.55), text)
	l.position = Vector2(8, 4)


# --- страницы ------------------------------------------------------------------

func _p_location() -> void:
	_bg("reading_rooms", 0.25)
	_caption("Заголовок локации: Oranienbaum 26 + Cormorant полужирный курсив 15")
	var t := _centered(Fonts.title(), Fonts.SIZE_TITLE, Color("e8d9a8"), "Читальные залы", 56)
	_outline(t)
	_rule(260, 92, 120, Color(0.79, 0.66, 0.42, 0.7))
	var s := _centered(Fonts.quote_strong(), Fonts.SIZE_QUOTE, Fonts.PARCHMENT,
		"Храм не помнит, кто возвёл его стены.", 98)
	_outline(s, 3)


func _p_boss() -> void:
	_bg("bell_tower", 0.45)
	_caption("Имя босса: Ponomar (надпись) + Oranienbaum вразрядку 20 + Golos на полосе здоровья")
	var r := _centered(Fonts.rune(), Fonts.SIZE_RUNE, Color(0.79, 0.66, 0.42, 0.85), "Хранитель памяти", 120)
	_outline(r, 3)
	var b := _centered(Fonts.title_spaced(), Fonts.SIZE_BOSS + 8, Color("e8d9a8"), "АРХИВАРИУС", 140)
	_outline(b)
	var q := _centered(Fonts.quote_strong(), 14, Fonts.ASH,
		"Архивариус помнит даже то, чего никогда не было.", 182)
	_outline(q, 3)
	# полоса здоровья, как в бою
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.05, 0.04, 0.03, 0.85)
	bar_bg.position = Vector2(170, 318)
	bar_bg.size = Vector2(300, 6)
	_root.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.color = Color("7a2a24")
	bar.position = Vector2(171, 319)
	bar.size = Vector2(210, 4)
	_root.add_child(bar)
	var n := _lbl(Fonts.title(), 13, Color("d8c8a0"), "Безликий Архивариус")
	n.position = Vector2(170, 300)
	_outline(n, 3)
	var ph := _lbl(Fonts.ui(), 9, Fonts.DIM, "фаза II")
	ph.position = Vector2(436, 304)


func _p_dialogue() -> void:
	_bg("reading_rooms", 0.3)
	_caption("Диалог: имя — Oranienbaum 13, текст — Literata 12, мысли — Literata курсив, выбор — Literata")
	var p := PanelContainer.new()
	if ResourceLoader.exists(UI + "dialogue_frame.png"):
		var tex := StyleBoxTexture.new()
		tex.texture = load(UI + "dialogue_frame.png")
		tex.texture_margin_left = 16
		tex.texture_margin_right = 16
		tex.texture_margin_top = 16
		tex.texture_margin_bottom = 16
		tex.set_content_margin_all(12)
		p.add_theme_stylebox_override("panel", tex)
	p.position = Vector2(24, 224)
	p.size = Vector2(592, 120)
	_root.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var por := TextureRect.new()
	por.texture = load(UI + "portrait_archivist.png")
	por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(por)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_lbl(Fonts.title(), 13, Fonts.GOLD, "Архивариус", v)
	_rich(v, Fonts.SIZE_BODY,
		"Ты ищешь дверь, через которую вошёл. Её больше нет. Некоторые вещи лучше оставить забытыми, путник.",
		480)
	_rich(v, Fonts.SIZE_BODY, "[i][color=#c9c2b0]Он говорит так, будто читает по памяти.[/color][/i]", 480)
	var c1 := _lbl(Fonts.book(), Fonts.SIZE_BODY, Fonts.GOLD_BRIGHT, "›  Кто построил Храм?", v)
	c1.add_theme_constant_override("line_spacing", 0)
	_lbl(Fonts.book(), Fonts.SIZE_BODY, Fonts.PARCHMENT, "    Мне нужно идти.", v)


func _p_archive() -> void:
	_bg("reading_rooms", 0.55)
	_caption("Архивная запись: Ponomar (шапка) + Cormorant 17 (название) + Literata 11 (текст)")
	var p := _panel(Rect2(112, 22, 416, 316), Color("d8cba6"), Color("5b4630"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var r := _lbl(Fonts.rune(), 12, Fonts.INK_RED, "Списокъ четвёртый", v)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t := _lbl(Fonts.quote_bold(), 18, Fonts.INK, "О последнем звоне", v)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := ColorRect.new()
	line.color = Color(0.36, 0.27, 0.19, 0.6)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var body := _rich(v, Fonts.SIZE_BODY_SMALL,
		"[color=#2a1f16]Писцы нижних залов спорят, был ли звон один или их было три. Сходятся они лишь в одном: [i]«И когда последний звон умолк, двери перестали существовать».[/i]\n\nС тех пор каждый, кто входит, приносит свою дверь в памяти — и теряет её у порога. Архивариус, говорят, записывает и эти двери, хотя их никто не видел.\n\nЁмкость архива неизвестна: счёт томам прервали на № 40 017.[/color]",
		390, 3)
	body.add_theme_color_override("default_color", Fonts.INK)
	var f := _lbl(Fonts.quote_italic(), 12, Color(0.23, 0.16, 0.1, 0.8), "— из записей Ноэмы, переписчицы", v)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint := _lbl(Fonts.ui(), Fonts.SIZE_UI_SMALL, Color(0.23, 0.16, 0.1, 0.7), "C — закрыть", v)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _p_item() -> void:
	_bg("reading_rooms", 0.6)
	_caption("Описание предмета: Cormorant 18 (название) + Golos (категория, свойства) + Literata 11 (описание)")
	var p := _panel(Rect2(150, 70, 340, 220), Color(0.05, 0.05, 0.08, 0.94), Color("b89b5e"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	_lbl(Fonts.ui_caps(), 8, Fonts.DIM, "РЕЛИКВИЯ · ПЕЧАТЬ", v)
	_lbl(Fonts.quote_bold(), 18, Fonts.GOLD_BRIGHT, "Язык умолкшего колокола", v)
	var line := ColorRect.new()
	line.color = Color(0.72, 0.6, 0.37, 0.4)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	_rich(v, Fonts.SIZE_BODY_SMALL,
		"[color=#e8dcc0]Тяжёлый, холодный, со следами воска. Если приложить к уху, слышно, как где-то далеко ещё звонят.[/color]\n[i][color=#b8b2a2]«Некоторые вещи лучше оставить забытыми».[/color][/i]",
		314, 2)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	v.add_child(g)
	for row in [["Колокольный зов", "открывает звонницы"], ["Урон зова", "12"], ["Восковые свечи", "× 3"]]:
		_lbl(Fonts.ui(), 10, Fonts.ASH, row[0], g)
		_lbl(Fonts.ui_bold(), 10, Fonts.PARCHMENT, row[1], g)


func _p_menu() -> void:
	_bg("temple_hall", 0.6)
	_caption("Главное меню: Oranienbaum 40 (название) + Cormorant (девиз, пункты 17) + Golos 9 (подсказка)")
	var t := _centered(Fonts.title_spaced(), Fonts.SIZE_TITLE_HUGE, Color("b89b5e"), "OVERCHURCH", 60)
	_outline(t)
	var s := _centered(Fonts.quote_strong(), 15, Fonts.PARCHMENT, "Храм не помнит, кто возвёл его стены", 112)
	_outline(s, 3)
	var items := ["Продолжить", "Новая игра", "Настройки", "Выход"]
	for i in items.size():
		var active := i == 0
		var l := _centered(Fonts.quote_bold(), 17,
			Fonts.GOLD_BRIGHT if active else Fonts.ASH, ("›  %s  ‹" if active else "%s") % items[i], 168 + i * 22)
		_outline(l, 3)
	var h := _centered(Fonts.ui(), Fonts.SIZE_UI_SMALL, Fonts.DIM, "↑↓ — выбор    Z / Enter — подтвердить    Esc — назад", 330)
	_outline(h, 2)


func _p_settings() -> void:
	_bg("reading_rooms", 0.75)
	_caption("Пауза и настройки: Oranienbaum 22 (заголовок) + Golos 11 (пункты, значения) + Golos 9 (подсказки)")
	var t := _centered(Fonts.title(), 22, Color("b89b5e"), "Настройки", 34)
	_outline(t)
	_rule(250, 66, 140, Color(0.72, 0.6, 0.37, 0.5))
	var rows := [["Громкость музыки", "▮▮▮▮▮▮▮▮▯▯  8"], ["Громкость эффектов", "▮▮▮▮▮▮▯▯▯▯  6"],
		["Во весь экран", "да"], ["Раскладка", "классическая"], ["Прыжок", "Z"], ["Удар", "X"],
		["Действие", "C"], ["Журнал", "S"], ["Назад", ""]]
	for i in rows.size():
		var active := i == 2
		var col := Fonts.GOLD_BRIGHT if active else Fonts.ASH
		var a := _lbl(Fonts.ui_bold() if active else Fonts.ui(), Fonts.SIZE_UI, col, rows[i][0])
		a.position = Vector2(180, 80 + i * 22)
		var b := _lbl(Fonts.ui(), Fonts.SIZE_UI, Fonts.PARCHMENT if active else Fonts.ASH, rows[i][1])
		b.position = Vector2(340, 80 + i * 22)
		b.size = Vector2(120, 16)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_centered(Fonts.ui(), Fonts.SIZE_UI_SMALL, Fonts.DIM, "←/→ — изменить    Esc — назад    Ёмкость сохранения: 3 ячейки, № 1", 300)


func _specimen(rows: Array, title: String) -> void:
	var bg := ColorRect.new()
	bg.color = Color("0d0c10")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	_caption(title)
	var y := 18
	for r in rows:
		var name_l := _lbl(Fonts.ui(), 8, Color(0.6, 0.58, 0.52), r[0])
		name_l.position = Vector2(8, y + 2)
		var l := _lbl(r[1], r[2], Fonts.PARCHMENT, r[3])
		l.position = Vector2(110, y)
		y += int(r[2]) + 10


func _p_specimen_a() -> void:
	var ab := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
	var ab2 := "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
	_specimen([
		["Oranienbaum 26", Fonts.title(), 26, "Храм не помнит, кто возвёл"],
		["Oranienbaum 16", Fonts.title(), 16, ab],
		["Cormorant 15 курсив", Fonts.quote_italic(), 15, "И когда последний звон умолк, двери перестали существовать."],
		["Cormorant 15", Fonts.quote(), 15, ab2 + " «» — … №"],
		["Literata 12", Fonts.book(), 12, "Некоторые вещи лучше оставить забытыми. Ёж, щёлк, съешь ещё."],
		["Literata 11", Fonts.book(), 11, ab + " " + ab2],
		["Literata 10", Fonts.book(), 10, "Архивариус помнит даже то, чего никогда не было. «Ёлки» — «ёлки»…"],
		["Literata 11 курсив", Fonts.book_italic(), 11, "Архивариус помнит даже то, чего никогда не было."],
	], "Образцы 1/2: заголовки, цитаты, книжный текст (буква Ё, кавычки «ёлочки», тире, многоточие)")


func _p_specimen_b() -> void:
	var ab := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
	var ab2 := "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
	_specimen([
		["Ponomar 14", Fonts.rune(), 14, "Храм не помнит, кто возвёл его стены"],
		["Ponomar 12", Fonts.rune(), 12, ab + " " + ab2],
		["Golos 13", Fonts.ui(), 13, "Продолжить · Новая игра · Настройки · Выход"],
		["Golos 11", Fonts.ui(), 11, ab + " " + ab2],
		["Golos 11 полужирный", Fonts.ui_bold(), 11, "Громкость музыки 8 · Во весь экран: да · № 3"],
		["Golos 9", Fonts.ui(), 9, "↑↓ выбор  ←→ изменить  ✓ готово  • цель  ▲▼ ещё  «» — … № 0123456789"],
		["Golos 8 прописные", Fonts.ui_caps(), 8, "РЕЛИКВИЯ · ПЕЧАТЬ · ЖУРНАЛ · СПОСОБНОСТИ"],
		["Пунктуация", Fonts.book(), 12, "«Ёлочки» „лапки“ — тире – дефис - … № § ! ? ; : ( ) · ×"],
	], "Образцы 2/2: Ponomar (только короткие надписи), Golos Text (интерфейс), значки и пунктуация")
