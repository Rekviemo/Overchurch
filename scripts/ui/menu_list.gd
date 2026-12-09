class_name MenuList
extends VBoxContainer
## Простое вертикальное меню для клавиатуры и геймпада.
## move_up/move_down — выбор, interact/jump — подтвердить, move_left/right — изменить значение,
## pause — назад.
##   var m := MenuList.new(); add_child(m)
##   m.set_items([{"id": "new", "text": "Новая игра"}, ...])
##   m.chosen.connect(func(id): ...)

signal chosen(id: String)
signal adjusted(id: String, direction: int)
signal back

var items: Array = []
var selected: int = 0
var font_size: int = 14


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
	for i in items.size():
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", font_size)
		var active := i == selected
		l.text = ("›  %s  ‹" if active else "%s") % str(items[i].get("text", ""))
		l.add_theme_color_override("font_color", Color("e8b860") if active else Color("b8b2a2"))
		add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or items.is_empty():
		return
	var handled := true
	if event.is_action_pressed(&"move_down"):
		selected = (selected + 1) % items.size()
		_render()
	elif event.is_action_pressed(&"move_up"):
		selected = (selected - 1 + items.size()) % items.size()
		_render()
	elif event.is_action_pressed(&"move_left"):
		adjusted.emit(str(items[selected].get("id")), -1)
	elif event.is_action_pressed(&"move_right"):
		adjusted.emit(str(items[selected].get("id")), 1)
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		chosen.emit(str(items[selected].get("id")))
	elif event.is_action_pressed(&"pause"):
		back.emit()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
