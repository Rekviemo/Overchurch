extends RoomEntity
## Закладка (способность «Нить», печать Памяти): светлая лента, к которой
## путник притягивается нитью. До печати видна тускло — место запоминается.
## {"type":"anchor","x":..,"y":..}  (клетка, где висит закладка; без опоры)
## "on_if":"условие"? — закладка держит нить только при условии (часовые закладки
## водовода: "aq1_h3"); "hint":[[часы, иконка], …]? — маленькие циферблаты под лентой.

var _t := 0.0


func setup() -> void:
	add_to_group("thread_anchor")


## Точка, к которой тянет нить (центр ленты).
func pull_point() -> Vector2:
	if not _on():
		return Vector2.INF
	return global_position + Vector2(0, -T * 0.5)


func _on() -> bool:
	return not data.has("on_if") or Game.check_condition(String(data["on_if"]))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var live := Game.has_ability(&"thread") and _on()
	var c := Vector2(0, -T * 0.5)
	var a := 0.95 if live else 0.35
	var sway := sin(_t * 2.0) * 1.5
	if live:
		draw_circle(c, 11.0 + sin(_t * 3.0), Color(0.85, 0.8, 1.0, 0.12))
	# Кольцо-скоба и свисающая лента.
	draw_arc(c, 5.0, 0.0, TAU, 12, Color(0.78, 0.72, 0.55, a), 1.5)
	var ribbon := PackedVector2Array([c + Vector2(-2, 4), c + Vector2(2, 4),
		c + Vector2(2 + sway, 16), c + Vector2(0 + sway, 13), c + Vector2(-2 + sway, 16)])
	draw_colored_polygon(ribbon, Color(0.62, 0.2, 0.24, a))
	var hints: Array = data.get("hint", [])
	for i in hints.size():
		var h: Array = hints[i]
		var at := c + Vector2(-float(hints.size() - 1) * 7.0 + i * 14.0, 26.0)
		draw_circle(at, 5.5, Color("#2a2420"))
		draw_circle(at, 4.5, Color("#c9bc9a") if live else Color("#6b6358"))
		var ang := float(int(h[0])) * TAU / 12.0 - PI * 0.5
		draw_line(at, at + Vector2(cos(ang), sin(ang)) * 3.5, Color("#1d1c22"), 1.0)
		if h.size() > 1:
			# Метка циферблата: точка сверху (1) или две (2) — какой из двух часов.
			for k in int(h[1]):
				draw_circle(at + Vector2(-2.0 * (int(h[1]) - 1) + k * 4.0, -8.0), 1.0, Color("#d8c8a0"))
