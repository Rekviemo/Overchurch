extends CanvasLayer
## Дневник путника (клавиша «Дневник», по умолчанию S): цели и прочитанные писания.
## Цели — data/text/<язык>/journal.json, видимость и выполнение по флагам (Game.check_condition).
## Невыполненная цель с полем room отмечает комнату на карте (MapView берёт hinted_rooms()).
## Когда появляется новая цель — всплывает подсказка «Дневник обновлён».

const PATH := "res://data/text/%s/journal.json"

var _goals: Array = []
var _known: Dictionary = {}        # id цели → уже показана
var _panel: PanelContainer
var _tabs: Label
var _list: VBoxContainer
var _detail: RichTextLabel
var _tab := 0                      # 0 — цели, 1 — писания
var _sel := 0
var _rows: Array = []              # [{title, text}]
var _reading := false


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH % Dialogue.locale))
	if d is Dictionary:
		_goals = d.get("goals", [])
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
	var open: Array = []
	var closed: Array = []
	for g in _goals:
		if not _cond(g.get("when")):
			continue
		var done := _cond(g.get("done"))
		(closed if done else open).append({"goal": g, "done": done})
	return open + closed


## Комнаты, которые отмечены на карте невыполненными целями.
func hinted_rooms() -> Array:
	var out: Array = []
	for e in goals():
		if not e["done"] and e["goal"].has("room"):
			out.append(String(e["goal"]["room"]))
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

func _build() -> void:
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.055, 0.07, 0.96)
	st.border_color = Color("b89b5e")
	st.set_border_width_all(1)
	st.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", st)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 40
	_panel.offset_right = -40
	_panel.offset_top = 24
	_panel.offset_bottom = -24
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_tabs = Label.new()
	_tabs.add_theme_font_size_override("font_size", 12)
	_tabs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tabs.mouse_filter = Control.MOUSE_FILTER_STOP
	_tabs.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_tab = 1 - _tab
			_sel = 0
			_refresh.call_deferred())
	v.add_child(_tabs)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(190, 0)
	h.add_child(_list)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 11)
	_detail.add_theme_font_size_override("bold_font_size", 12)
	h.add_child(_detail)
	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62, 0.8))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.name = "Hint"
	v.add_child(hint)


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


func _refresh() -> void:
	var names := [Dialogue.ui("journal_goals"), Dialogue.ui("journal_scriptures")]
	_tabs.text = "‹  %s  |  %s  ›" % [("[ %s ]" % names[0]) if _tab == 0 else names[0], ("[ %s ]" % names[1]) if _tab == 1 else names[1]]
	_rows = []
	if _tab == 0:
		for e in goals():
			var g: Dictionary = e["goal"]
			var where := ""
			if g.has("room"):
				var loc := String(Room.load_data(String(g["room"])).get("location", ""))
				where = String(Dialogue.location(loc).get("name", ""))
			_rows.append({"title": ("✓ " if e["done"] else "• ") + String(g.get("title", "")),
				"text": String(g.get("text", "")), "done": e["done"], "where": where})
	else:
		for id in _read_scriptures():
			var s := Dialogue.scripture(id)
			_rows.append({"title": String(s.get("title", id)), "text": String(s.get("text", "")), "done": false, "where": ""})
	_sel = clampi(_sel, 0, maxi(0, _rows.size() - 1))
	for c in _list.get_children():
		c.queue_free()
	if _rows.is_empty():
		var l := Label.new()
		l.text = Dialogue.ui("journal_empty")
		l.add_theme_font_size_override("font_size", 11)
		_list.add_child(l)
	for i in _rows.size():
		var l := Label.new()
		l.text = _rows[i]["title"]
		l.clip_text = true
		l.add_theme_font_size_override("font_size", 11)
		var col := Color("e8b860") if i == _sel else (Color(0.5, 0.48, 0.44) if _rows[i]["done"] else Color("c8c0ae"))
		l.add_theme_color_override("font_color", col)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_sel = i
				_refresh.call_deferred())
		_list.add_child(l)
	if _rows.is_empty():
		_detail.text = ""
	else:
		var r: Dictionary = _rows[_sel]
		var body := "[b]%s[/b]\n\n%s" % [String(r["title"]).substr(2) if _tab == 0 else r["title"], String(r["text"]).replace("[", "[lb]")]
		if r["where"] != "" and not r["done"]:
			body += "\n\n[color=#b89b5e]%s: %s[/color]" % [Dialogue.ui("journal_where"), r["where"]]
		_detail.text = body
	(_panel.find_child("Hint", true, false) as Label).text = Dialogue.ui("journal_hint", {
		"key": Game.key_name(&"journal")})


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
	elif event.is_action_pressed(&"journal") or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(&"pause") or event.is_action_pressed(&"jump"):
		close()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right") \
			or event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_right"):
		_tab = 1 - _tab
		_sel = 0
		_refresh()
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
