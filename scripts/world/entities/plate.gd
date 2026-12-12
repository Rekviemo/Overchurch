extends RoomEntity
## Табличка-подсказка для головоломки: показывает символы, без слов.
## {"type":"plate","x":..,"y":..,"text":"I · III","oy":-40?}
## Текст — только знаки (метки переключателей, точки, черты); если нужна
## фраза, её пишет тред текстов через сущность inspect.


func setup() -> void:
	z_index = -1


func _draw() -> void:
	var oy := float(data.get("oy", -40))
	var text := String(data.get("text", ""))
	var font := Fonts.title()  # знаки и римские цифры — голосом Храма
	var w := maxf(32.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0)
	draw_rect(Rect2(-w * 0.5, oy - 12, w, 16), Color("#2a2420"))
	draw_rect(Rect2(-w * 0.5, oy - 12, w, 16), Color("#8a7346"), false, 1.0)
	draw_string(font, Vector2(-w * 0.5, oy), text, HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color("#d8c8a0"))
