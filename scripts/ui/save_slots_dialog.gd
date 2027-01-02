class_name SaveSlotsDialog
extends CanvasLayer
## Окно выбора ячейки поверх игры (место отдыха): затемнение, заголовок, три иконки, подсказка.
## Ставит игру на паузу и блокирует ввод, пока открыто.
##   var d := SaveSlotsDialog.open_in(self, "save", Game.current_slot)
##   var slot: int = await d.done    # 0 — отказался

signal done(slot: int)

var slots: SaveSlots
var _title_key := "slots_title_save"
var _hint_key := "slots_hint_save"


static func open_in(parent: Node, mode: String, slot: int) -> SaveSlotsDialog:
	var d := SaveSlotsDialog.new()
	d._title_key = "slots_title_" + mode
	d._hint_key = "slots_hint_" + mode
	parent.get_tree().root.add_child(d)
	d.slots.mode = mode
	d.slots.refresh()
	d.slots.select(slot)
	return d


func _init() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	slots = SaveSlots.new()


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.04, 0.78)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	var title := Label.new()
	title.text = Dialogue.ui(_title_key)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Fonts.apply(title, Fonts.title(), Fonts.SIZE_HEADING + 4, Fonts.GOLD)
	col.add_child(title)
	var sub := Label.new()
	sub.text = Dialogue.ui("slots_difficulty_now", {"name": Game.difficulty_name()})
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Fonts.apply(sub, Fonts.ui(), Fonts.SIZE_UI_SMALL, Fonts.DIM)
	col.add_child(sub)
	col.add_child(slots)
	var hint := Label.new()
	hint.text = Dialogue.ui(_hint_key)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Fonts.apply(hint, Fonts.ui(), Fonts.SIZE_UI_SMALL, Fonts.DIM)
	col.add_child(hint)
	slots.chosen.connect(_finish)
	slots.back.connect(_finish.bind(0))
	Game.lock_input(&"save_slots")
	get_tree().paused = true


var _closing := false


func _finish(slot: int) -> void:
	if _closing:
		return
	_closing = true
	visible = false
	slots.visible = false
	get_tree().paused = false
	done.emit(slot)
	# Та же клавиша (Действие) не должна сразу снова «отдохнуть» — ввод отпускаем чуть позже.
	await get_tree().create_timer(0.2).timeout
	Game.unlock_input(&"save_slots")
	queue_free()
