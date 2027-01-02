class_name MenuList
extends VBoxContainer
## Простое вертикальное меню для клавиатуры и геймпада.
## Стрелки (ui_*) и move_up/move_down — выбор, Enter (ui_accept)/interact/jump — подтвердить,
## ←/→ — изменить значение, Esc — назад. Мышь: наведение выбирает, ЛКМ — подтвердить,
## ПКМ — изменить значение в обратную сторону. Фиксированные ui_* работают при любой раскладке.
##   var m := MenuList.new(); add_child(m)
##   m.set_items([{"id": "new", "text": "Новая игра"}, ...])
##   m.chosen.connect(func(id): ...)

signal chosen(id: String)
signal adjusted(id: String, direction: int)
signal back

var items: Array = []
var selected: int = 0
var font_size: int = 14
## Шрифт пунктов: по умолчанию Golos Text (интерфейс); главное меню и пауза
## ставят Fonts.quote_bold() — см. docs/TYPOGRAPHY.md.
var font: Font = null
## Сколько пунктов видно сразу; длинный список (управление) листается за выбором.
var max_visible: int = 10
var _first: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	alignment = BoxContainer.ALIGNMENT_CENTER


func set_items(new_items: Array, keep_selection: bool = false) -> void:
	items = new_items
	if not keep_selection:
		selected = 0
	selected = clampi(selected, 0, maxi(0, items.size() - 1))
	_render()


func _render() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var last := items.size()
	if max_visible > 0 and items.size() > max_visible:
		if selected < _first:
			_first = selected
		elif selected >= _first + max_visible:
			_first = selected - max_visible + 1
		_first = clampi(_first, 0, items.size() - max_visible)
		last = _first + max_visible
	else:
		_first = 0
	if _first > 0:
		add_child(_more("▲"))
	for i in range(_first, last):
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font if font else Fonts.ui())
		l.add_theme_font_size_override("font_size", font_size)
		var active := i == selected
		l.text = ("›  %s  ‹" if active else "%s") % str(items[i].get("text", ""))
		l.add_theme_color_override("font_color", Color("e8b860") if active else Color("b8b2a2"))
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.gui_input.connect(_on_item_mouse.bind(i))
		add_child(l)
	if last < items.size():
		add_child(_more("▼"))


func _more(mark: String) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Fonts.ui())
	l.add_theme_font_size_override("font_size", font_size - 4)
	l.add_theme_color_override("font_color", Color("6b6558"))
	l.text = mark
	return l


func _on_item_mouse(event: InputEvent, i: int) -> void:
	if event is InputEventMouseMotion and selected != i:
		selected = i
		_render()
	elif event is InputEventMouseButton and event.pressed:
		selected = i
		var id := str(items[i].get("id"))
		if event.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit(id)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			adjusted.emit(id, -1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjusted.emit(id, 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjusted.emit(id, -1)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or items.is_empty():
		return
	var handled := true
	if event is InputEventMouse:
		return   # мышь обрабатывают сами пункты
	if event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		selected = (selected + 1) % items.size()
		_render()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		selected = (selected - 1 + items.size()) % items.size()
		_render()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"move_left"):
		adjusted.emit(str(items[selected].get("id")), -1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"move_right"):
		adjusted.emit(str(items[selected].get("id")), 1)
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		back.emit()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		chosen.emit(str(items[selected].get("id")))
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
