extends Node
## Точка входа. Пока сюжетных сцен нет — временный титульный экран
## с переходом в сцену Sacred Space и дальше в первую комнату.
## Порядок вступления (GDD §12) задаётся в scripts/autoload/flow.gd.

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("0d0e13")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box := VBoxContainer.new()
	center.add_child(box)
	var title := Label.new()
	title.text = "OVERCHURCH"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("b89b5e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var hint := Label.new()
	hint.text = Dialogue.ui("press_to_start")
	hint.add_theme_font_size_override("font_size", 10)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		Flow.start_intro()
