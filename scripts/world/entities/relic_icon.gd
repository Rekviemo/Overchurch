class_name RelicIcon
## Значки реликвий печатей: язык колокола (Порядок), индекс (Память), гиря часов (Время),
## и предметов поручений: бубенец, бочонок, книга, семя.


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
		"bubenets":
			c.draw_line(at + Vector2(0, -9), at + Vector2(0, -5), dark, 1.0)
			c.draw_circle(at + Vector2(0, 0), 5.0, gold)
			c.draw_arc(at + Vector2(0, 0), 5.0, 0, TAU, 12, dark, 1.0)
			c.draw_line(at + Vector2(-3, 1), at + Vector2(3, 1), dark, 1.0)
			c.draw_circle(at + Vector2(0, 3), 1.2, dark)
		"barrel":
			c.draw_rect(Rect2(at + Vector2(-5, -7), Vector2(10, 14)), Color("#9a6a3a") if lit else dark)
			c.draw_rect(Rect2(at + Vector2(-5, -7), Vector2(10, 14)), dark, false, 1.0)
			for yy in [-4, 3]:
				c.draw_line(at + Vector2(-5, yy), at + Vector2(5, yy), gold, 1.0)
			c.draw_circle(at + Vector2(0, -8), 1.5, gold)
		"book":
			c.draw_rect(Rect2(at + Vector2(-7, -6), Vector2(14, 11)), Color("#7a3a32") if lit else dark)
			c.draw_rect(Rect2(at + Vector2(-7, -6), Vector2(14, 11)), dark, false, 1.0)
			c.draw_line(at + Vector2(0, -6), at + Vector2(0, 5), gold, 1.0)
			c.draw_line(at + Vector2(-7, 5), at + Vector2(7, 5), gold, 1.0)
		"seed":
			c.draw_circle(at + Vector2(0, 1), 4.0, Color("#b08a4a") if lit else dark)
			c.draw_line(at + Vector2(0, -3), at + Vector2(0, -9), Color("#7fae5a") if lit else dark, 1.5)
			c.draw_line(at + Vector2(0, -7), at + Vector2(4, -10), Color("#7fae5a") if lit else dark, 1.5)
		_:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7), at + Vector2(6, 0), at + Vector2(0, 7), at + Vector2(-6, 0)]), gold)
