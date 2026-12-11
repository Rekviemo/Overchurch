extends RoomEntity
## Закладка (способность «Нить», печать Памяти): светлая лента, к которой
## путник притягивается нитью. До печати видна тускло — место запоминается.
## {"type":"anchor","x":..,"y":..}  (клетка, где висит закладка; без опоры)

var _t := 0.0


func setup() -> void:
	add_to_group("thread_anchor")


## Точка, к которой тянет нить (центр ленты).
func pull_point() -> Vector2:
	return global_position + Vector2(0, -T * 0.5)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var live := Game.has_ability(&"thread")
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
