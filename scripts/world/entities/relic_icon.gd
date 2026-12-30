class_name RelicIcon
## Значки реликвий печатей: язык колокола (Порядок), индекс (Память), гиря часов (Время).


static func draw_icon(c: CanvasItem, kind: String, at: Vector2, lit: bool) -> void:
	var gold := Color("#e6c46e") if lit else Color("#4a4236")
	var dark := Color("#5e4620") if lit else Color("#2a2620")
	if lit:
		c.draw_circle(at, 12.0, Color(1.0, 0.85, 0.45, 0.18))
	match kind:
		"tongue":
			c.draw_line(at + Vector2(0, -9), at + Vector2(0, 3), dark, 3.0)
			c.draw_line(at + Vector2(0, -9), at + Vector2(0, 3), gold, 1.0)
			c.draw_circle(at + Vector2(0, 5), 4.0, gold)
			c.draw_circle(at + Vector2(0, -10), 2.0, dark)
		"index":
			c.draw_rect(Rect2(at + Vector2(-6, -8), Vector2(12, 15)), gold)
			c.draw_rect(Rect2(at + Vector2(-6, -8), Vector2(12, 15)), dark, false, 1.0)
			for i in 3:
				c.draw_line(at + Vector2(-4, -4 + i * 4), at + Vector2(4 - (i % 2) * 3, -4 + i * 4), dark, 1.0)
		"weight":
			c.draw_line(at + Vector2(0, -10), at + Vector2(0, -5), dark, 1.0)
			c.draw_rect(Rect2(at + Vector2(-4, -5), Vector2(8, 13)), gold)
			c.draw_rect(Rect2(at + Vector2(-4, -5), Vector2(8, 13)), dark, false, 1.0)
			c.draw_line(at + Vector2(-4, 4), at + Vector2(4, 4), dark, 1.0)
		_:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7), at + Vector2(6, 0), at + Vector2(0, 7), at + Vector2(-6, 0)]), gold)
