extends CanvasLayer
## Затемнение экрана. await Screen.fade("black", 1.0) / await Screen.fade("scene", 1.0)

var _rect: ColorRect
var _tween: Tween


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


## to: "black" / "white" — затемнить в цвет, "scene" (или что угодно ещё) — обратно к сцене.
func fade(to: String, seconds: float) -> void:
	var target := 1.0 if to in ["black", "white"] else 0.0
	if to == "white":
		_rect.color = Color(1, 1, 1, _rect.color.a)
	elif to == "black":
		_rect.color = Color(0, 0, 0, _rect.color.a)
	if _tween and _tween.is_valid():
		_tween.kill()
	if seconds <= 0.0:
		_rect.color.a = target
		return
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", target, seconds)
	await _tween.finished
