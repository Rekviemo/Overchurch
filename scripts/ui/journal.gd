extends CanvasLayer
## Дневник путника (клавиша «Дневник», по умолчанию S): раскрытая книга с тремя закладками —
## цели, прочитанные писания и способности.
## Цели — data/text/<язык>/journal.json, видимость и выполнение по флагам (Game.check_condition).
## Невыполненная цель с полем room отмечает комнату на карте (MapView берёт hinted_rooms()).
## Писания показываются на том же листе, что и при чтении в мире (Paper, по категории).
## Способности — data/text/<язык>/abilities.json: что делает, какие кнопки, сценка (AbilityDemo).
## Когда появляется новая цель — всплывает подсказка «Дневник обновлён».
## Картинки книги и листов: assets/ui/paper/ (генератор tools/art/paper.py).

const PATH := "res://data/text/%s/journal.json"
const ABILITIES := "res://data/text/%s/abilities.json"

const BOOK_POS := Vector2(32, 18)
const LEFT := Rect2(60, 30, 244, 300)       # левая страница (экранные координаты)
const RIGHT := Rect2(322, 28, 274, 304)     # правая страница
const MAX_ROWS := 15
const TAB_W := 92.0

enum Tab { GOALS, SCRIPTURES, ABILITIES }

var _goals: Array = []
var _abilities: Array = []
var _known: Dictionary = {}        # id цели → уже показана
var _panel: Control
var _tab_nodes: Array = []         # [{panel, label}]
var _heading: Label
var _count: Label
var _list: VBoxContainer
var _hint: Label
# Правая страница: три вида.
var _goal_view: RichTextLabel
var _scr_view: Control
var _scr_shadow: TextureRect
var _scr_sheet: PanelContainer
var _scr_title: Label
var _scr_text: RichTextLabel
var _ab_view: Control
var _ab_title: Label
var _ab_demo: AbilityDemo
var _ab_keys: HBoxContainer
var _ab_text: RichTextLabel
var _tab := 0
var _sel := 0
var _rows: Array = []


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH % Dialogue.locale))
	if d is Dictionary:
		_goals = d.get("goals", [])
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string(ABILITIES % Dialogue.locale))
	if a is Dictionary:
		_abilities = a.get("abilities", [])
	_build()
	Game.flags_changed.connect(_on_flags)
	Game.flag_changed.connect(func(_f, _v) -> void: _on_flags())
	_sync_known()


# ---------------------------------------------------------------- данные

func _cond(v: Variant) -> bool:
	if v == null:
		return false
	if v is Array:
		for c in v:
			if Game.check_condition(String(c)):
				return true
		return false
	return Game.check_condition(String(v))


## Цели, которые уже видны: [{goal, done}] в порядке файла, невыполненные — первыми.
func goals() -> Array:
	var open_goals: Array = []
	var closed: Array = []
	for g in _goals:
		if not _cond(g.get("when")):
			continue
		var done := _cond(g.get("done"))
		(closed if done else open_goals).append({"goal": g, "done": done})
	return open_goals + closed


## Комнаты, которые отмечены на карте невыполненными целями.
func hinted_rooms() -> Array:
	var out: Array = []
	for e in goals():
		if not e["done"] and e["goal"].has("room"):
			out.append(String(e["goal"]["room"]))
	return out


## Способности: [{ability, have}] в порядке файла.
func abilities() -> Array:
	var out: Array = []
	for ab in _abilities:
		var need := String(ab.get("need", ""))
		out.append({"ability": ab, "have": need == "" or Game.check_condition(need)})
	return out


func _sync_known() -> void:
	_known.clear()
	for e in goals():
		_known[String(e["goal"]["id"])] = true


func _on_flags() -> void:
	if Game.flags.is_empty():
		_known.clear()   # новая игра
	var fresh := false
	for e in goals():
		var id := String(e["goal"]["id"])
		if not _known.has(id):
			_known[id] = true
			if not e["done"]:
				fresh = true
	if fresh:
		var w := get_tree().get_first_node_in_group("world")
		if w:
			w.toast(Dialogue.ui("journal_updated", {"key": Game.key_name(&"journal")}))
	if _panel.visible:
		_refresh()


# ---------------------------------------------------------------- окно

func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


func _build() -> void:
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)
	# Закладки-вкладки торчат из-за верхнего края переплёта.
	var tab_keys := ["journal_goals", "journal_scriptures", "journal_abilities"]
	for i in tab_keys.size():
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text = Dialogue.ui(tab_keys[i])
		p.add_child(l)
		_place(p, Rect2(70 + i * (TAB_W + 6), 2, TAB_W, 20))
		var idx := i
		p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_set_tab(idx))
		_panel.add_child(p)
		_tab_nodes.append({"panel": p, "label": l})
	var book := TextureRect.new()
	book.texture = Paper.texture("book")
	book.position = BOOK_POS
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(book)
	# Левая страница: заголовок раздела и список.
	_heading = Label.new()
	_place(_heading, Rect2(LEFT.position, Vector2(LEFT.size.x, 22)))
	Paper.apply(_heading, "title", 16, Color("44191f"))
	_panel.add_child(_heading)
	var rule := ColorRect.new()
	rule.color = Color("a88a4e")
	_place(rule, Rect2(LEFT.position + Vector2(0, 23), Vector2(LEFT.size.x - 10, 1)))
	_panel.add_child(rule)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_place(_list, Rect2(LEFT.position + Vector2(0, 30), Vector2(LEFT.size.x - 10, LEFT.size.y - 50)))
	_panel.add_child(_list)
	_count = Label.new()
	_place(_count, Rect2(LEFT.position + Vector2(0, LEFT.size.y - 18), Vector2(LEFT.size.x - 10, 14)))
	Paper.apply(_count, "ui", 9, Paper.INK_FADED)
	_panel.add_child(_count)
	# Правая страница — цели.
	_goal_view = RichTextLabel.new()
	_goal_view.bbcode_enabled = true
	_goal_view.scroll_active = false
	_place(_goal_view, Rect2(RIGHT.position + Vector2(16, 4), Vector2(RIGHT.size.x - 40, RIGHT.size.y - 20)))
	Paper.apply(_goal_view, "book", 11, Paper.INK)
	_panel.add_child(_goal_view)
	# Правая страница — писание на своём листе.
	_scr_view = Control.new()
	_place(_scr_view, RIGHT)
	_scr_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_scr_view)
	_scr_shadow = TextureRect.new()
	_scr_shadow.modulate = Color(0, 0, 0, 0.35)
	_scr_shadow.position = Vector2(19, 16)
	_scr_view.add_child(_scr_shadow)
	_scr_sheet = PanelContainer.new()
	_place(_scr_sheet, Rect2(Vector2(16, 12), Paper.PAGE_SIZE))
	_scr_view.add_child(_scr_sheet)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	_scr_sheet.add_child(sv)
	_scr_title = Label.new()
	_scr_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(_scr_title)
	_scr_text = RichTextLabel.new()
	_scr_text.bbcode_enabled = true
	_scr_text.scroll_active = false
	_scr_text.fit_content = false
	_scr_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_scr_text)
	# Правая страница — способность.
	_ab_view = Control.new()
	_place(_ab_view, RIGHT)
	_ab_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_ab_view)
	_ab_title = Label.new()
	_place(_ab_title, Rect2(16, 2, 240, 20))
	Paper.apply(_ab_title, "title", 15, Color("44191f"))
	_ab_view.add_child(_ab_title)
	var plate := TextureRect.new()
	plate.texture = Paper.texture("plate")
	plate.position = Vector2(20, 26)
	_ab_view.add_child(plate)
	_ab_demo = AbilityDemo.new()
	_place(_ab_demo, Rect2(24, 30, 220, 104))
	_ab_view.add_child(_ab_demo)
	_ab_keys = HBoxContainer.new()
	_ab_keys.add_theme_constant_override("separation", 3)
	_place(_ab_keys, Rect2(20, 144, 240, 18))
	_ab_view.add_child(_ab_keys)
	_ab_text = RichTextLabel.new()
	_ab_text.bbcode_enabled = true
	_ab_text.scroll_active = false
	_place(_ab_text, Rect2(18, 168, 236, 124))
	Paper.apply(_ab_text, "book", 11, Paper.INK)
	_ab_view.add_child(_ab_text)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_hint, Rect2(0, 347, 640, 12))
	Paper.apply(_hint, "ui", 9, Color(0.78, 0.75, 0.68, 0.85))
	_panel.add_child(_hint)


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	_panel.visible = true
	_sel = 0
	_refresh()
	Game.lock_input(&"journal")


func close() -> void:
	_panel.visible = false
	Game.unlock_input(&"journal")


func _set_tab(i: int) -> void:
	_tab = posmod(i, 3)
	_sel = 0
	_refresh.call_deferred()


func _style_tabs() -> void:
	for i in _tab_nodes.size():
		var on := i == _tab
		var p: PanelContainer = _tab_nodes[i]["panel"]
		var st := StyleBoxFlat.new()
		st.bg_color = Color("e3d3ae") if on else Color("662630")
		st.border_color = Color("2a1f16") if on else Color("2a1117")
		st.set_border_width_all(1)
		st.border_width_bottom = 0
		st.corner_radius_top_left = 3
		st.corner_radius_top_right = 3
		st.content_margin_top = 1
		st.content_margin_bottom = 0
		p.add_theme_stylebox_override("panel", st)
		p.position.y = 1.0 if on else 5.0
		Paper.apply(_tab_nodes[i]["label"], "ui", 10, Color("44191f") if on else Color("d6c7a8"))


## Подпись клавиши: стрелки и пробел — по-человечески.
static func key_label(action: StringName) -> String:
	var k := Game.key_name(action)
	match k:
		"Up": return "↑"
		"Down": return "↓"
		"Left": return "←"
		"Right": return "→"
		"Space": return "Пробел"
		"Escape": return "Esc"
		"Shift": return "Shift"
	return k


func _refresh() -> void:
	_style_tabs()
	_rows = []
	var heading: String = ["journal_goals", "journal_scriptures", "journal_abilities"][_tab]
	_heading.text = Dialogue.ui(heading)
	_count.text = ""
	if _tab == Tab.GOALS:
		for e in goals():
			var g: Dictionary = e["goal"]
			var where := ""
			if g.has("room"):
				var loc := String(Room.load_data(String(g["room"])).get("location", ""))
				where = String(Dialogue.location(loc).get("name", ""))
			_rows.append({"title": String(g.get("title", "")), "text": String(g.get("text", "")),
				"done": e["done"], "where": where})
	elif _tab == Tab.SCRIPTURES:
		for id in _read_scriptures():
			var s := Dialogue.scripture(id)
			_rows.append({"title": String(s.get("title", id)), "text": String(s.get("text", "")),
				"done": false, "category": String(s.get("category", ""))})
	else:
		var have := 0
		for e in abilities():
			var ab: Dictionary = e["ability"]
			if e["have"]:
				have += 1
			_rows.append({"title": String(ab.get("title", "")) if e["have"] else "· · ·",
				"done": false, "locked": not e["have"], "ability": ab})
		_count.text = Dialogue.ui("journal_ability_count", {"n": have, "total": _rows.size()})
	_sel = clampi(_sel, 0, maxi(0, _rows.size() - 1))
	_fill_list()
	_goal_view.visible = _tab == Tab.GOALS or _rows.is_empty()
	_scr_view.visible = _tab == Tab.SCRIPTURES and not _rows.is_empty()
	_ab_view.visible = _tab == Tab.ABILITIES and not _rows.is_empty()
	if _rows.is_empty():
		_goal_view.text = ""
	elif _tab == Tab.GOALS:
		_show_goal(_rows[_sel])
	elif _tab == Tab.SCRIPTURES:
		_show_scripture(_rows[_sel])
	else:
		_show_ability(_rows[_sel])
	_hint.text = Dialogue.ui("journal_hint", {"key": Game.key_name(&"journal")})


func _fill_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	if _rows.is_empty():
		var l := Label.new()
		l.text = Dialogue.ui("journal_empty")
		Paper.apply(l, "book_italic", 11, Paper.INK_FADED)
		_list.add_child(l)
		return
	var first := clampi(_sel - MAX_ROWS + 3, 0, maxi(0, _rows.size() - MAX_ROWS))
	for i in range(first, mini(_rows.size(), first + MAX_ROWS)):
		var r: Dictionary = _rows[i]
		var l := Label.new()
		var mark := "› " if i == _sel else "   "
		if _tab == Tab.GOALS:
			mark = ("✓ " if r["done"] else "• ") if i != _sel else "› "
		l.text = mark + String(r["title"])
		l.clip_text = true
		l.custom_minimum_size = Vector2(0, 16)
		var col := Paper.INK
		if i == _sel:
			col = Paper.ACCENT
		elif r["done"] or r.get("locked", false):
			col = Paper.INK_FADED
		Paper.apply(l, "ui", 11, col)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		l.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_sel = idx
				_refresh.call_deferred())
		_list.add_child(l)


func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


func _show_goal(r: Dictionary) -> void:
	var body := "[font_size=15][color=#44191f]%s[/color][/font_size]\n\n%s" % [_esc(r["title"]), _esc(r["text"])]
	if r["done"]:
		body = "[color=#8a7a60]" + body + "[/color]"
	if r["where"] != "" and not r["done"]:
		body += "\n\n[color=#7a6236]%s: %s[/color]" % [Dialogue.ui("journal_where"), r["where"]]
	_goal_view.text = body


func _show_scripture(r: Dictionary) -> void:
	var cat := String(r.get("category", ""))
	var st: Dictionary = Paper.style(cat)
	_scr_shadow.texture = Paper.sheet(cat, true)
	_scr_sheet.add_theme_stylebox_override("panel", Paper.stylebox(cat, true))
	Paper.apply(_scr_title, "title", 13, st["title"])
	_scr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if st["center"] else HORIZONTAL_ALIGNMENT_LEFT
	_scr_title.text = String(r["title"])
	Paper.apply(_scr_text, "quote" if cat == "revelation" or cat == "prophecy" else "book", 10, st["text"])
	_scr_text.text = _esc(String(r["text"]))


func _show_ability(r: Dictionary) -> void:
	var ab: Dictionary = r["ability"]
	var locked: bool = r.get("locked", false)
	for c in _ab_keys.get_children():
		c.queue_free()
	var demo_key := ""
	if locked:
		_ab_title.text = "· · ·"
		_ab_text.text = "[color=#8a7a60]%s[/color]" % Dialogue.ui("journal_ability_locked")
	else:
		_ab_title.text = String(ab.get("title", ""))
		_ab_text.text = _esc(String(ab.get("text", "")))
		for k in ab.get("keys", []):
			var ks := String(k)
			if StringName(ks) in Game.INPUT_ACTIONS:
				demo_key = key_label(StringName(ks))
				_ab_keys.add_child(_key_cap(demo_key))
			else:
				var sep := Label.new()
				sep.text = ks
				Paper.apply(sep, "ui", 10, Paper.INK_SOFT)
				_ab_keys.add_child(sep)
		var note := String(ab.get("note", ""))
		if note != "":
			var nl := Label.new()
			nl.text = "  " + note
			Paper.apply(nl, "book_italic", 10, Paper.INK_FADED)
			_ab_keys.add_child(nl)
	_ab_demo.show_demo(String(ab.get("demo", "")), demo_key, locked)


func _key_cap(text: String) -> Control:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("efe3c4")
	st.border_color = Color("2a1f16")
	st.set_border_width_all(1)
	st.border_width_bottom = 2
	st.corner_radius_top_left = 2
	st.corner_radius_top_right = 2
	st.corner_radius_bottom_left = 2
	st.corner_radius_bottom_right = 2
	st.content_margin_left = 4
	st.content_margin_right = 4
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Paper.apply(l, "ui", 10, Paper.INK)
	p.add_child(l)
	return p


func _read_scriptures() -> Array:
	var out: Array = []
	var dir := "res://data/text/%s/scriptures" % Dialogue.locale
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json") and Game.has_flag(StringName("read_" + f.get_basename())):
			out.append(f.get_basename())
	out.sort()
	return out


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		if event.is_action_pressed(&"journal") and not Game.is_input_locked() \
				and get_tree().get_first_node_in_group("world") != null:
			open()
			get_viewport().set_input_as_handled()
		return
	var handled := true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_sel = mini(_sel + 1, maxi(0, _rows.size() - 1))
			_refresh()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_sel = maxi(_sel - 1, 0)
			_refresh()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			close()
		else:
			handled = false
	elif event.is_action_pressed(&"journal") or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(&"pause") or event.is_action_pressed(&"jump"):
		close()
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		_set_tab(_tab + 1)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left"):
		_set_tab(_tab - 1)
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		_sel = mini(_sel + 1, maxi(0, _rows.size() - 1))
		_refresh()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		_sel = maxi(_sel - 1, 0)
		_refresh()
	else:
		handled = event is InputEventKey or event is InputEventJoypadButton
	if handled:
		get_viewport().set_input_as_handled()
