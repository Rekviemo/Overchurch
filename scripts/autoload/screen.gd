extends CanvasLayer
## Затемнение экрана. await Screen.fade("black", 1.0) / await Screen.fade("scene", 1.0)
## fade() закрывает всё, включая окно диалога (переходы между сценами).
## backdrop() — заливка ПОД окном диалога: событие диалога {"type":"fade"} рисует её,
## чтобы реплики на белом/чёрном экране оставались видны (раньше эпилог «Выхода»
## показывал только белый экран: заливка лежала поверх текста).

var _rect: ColorRect
var _tween: Tween
var _back_layer: CanvasLayer
var _back: ColorRect
var _back_tween: Tween


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	_back_layer = CanvasLayer.new()
	_back_layer.layer = 9       # окно диалога — слой 10
	add_child(_back_layer)
	_back = ColorRect.new()
	_back.color = Color(0, 0, 0, 0)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_layer.add_child(_back)
	# Заливка под диалогом принадлежит сцене: при смене сцены снимается.
	Game.scene_changed.connect(func(_p: String) -> void: backdrop("scene", 0.0))


## to: "black" / "white" — затемнить в цвет, "scene" (или что угодно ещё) — обратно к сцене.
func fade(to: String, seconds: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = _fade_rect(_rect, to, seconds)
	if _tween:
		await _tween.finished


## То же, что fade(), но под окном диалога: текст поверх заливки виден.
func backdrop(to: String, seconds: float) -> void:
	if _back_tween and _back_tween.is_valid():
		_back_tween.kill()
	_back_tween = _fade_rect(_back, to, seconds)
	if _back_tween:
		await _back_tween.finished


func _fade_rect(rect: ColorRect, to: String, seconds: float) -> Tween:
	var target := 1.0 if to in ["black", "white"] else 0.0
	if to == "white":
		rect.color = Color(1, 1, 1, rect.color.a)
	elif to == "black":
		rect.color = Color(0, 0, 0, rect.color.a)
	if seconds <= 0.0:
		rect.color.a = target
		return null
	var tw := create_tween()
	tw.tween_property(rect, "color:a", target, seconds)
	return tw
