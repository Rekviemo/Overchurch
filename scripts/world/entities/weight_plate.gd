extends RoomEntity
## Нажимная плита: нажата, пока на ней стоит путник, ящик или призрак Отзвука.
## {"type":"weight_plate","x":..,"y":..,"w":2,"flag":"pl_a","mode":"hold"|"latch",
##  "who":"any"|"weight"} — "weight": путник не годится (слишком лёгкий), нужен ящик или призрак.
## hold — флаг снят, когда плиту отпустили; latch — остаётся навсегда.

var _flag: StringName
var _w := 32.0
var _down := false


func setup() -> void:
	_flag = StringName(String(data.get("flag", entity_id())))
	_w = float(int(data.get("w", 2))) * T
	if String(data.get("mode", "hold")) == "hold":
		Game.set_flag(_flag, false)
	z_index = -1


func _zone() -> Rect2:
	return Rect2(global_position + Vector2(-_w * 0.5 + 2.0, -8.0), Vector2(_w - 4.0, 12.0))


func pressed_now() -> bool:
	var z := _zone()
	if String(data.get("who", "any")) != "weight":
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p and z.has_point(p.global_position):
			return true
	for c in get_tree().get_nodes_in_group("crates"):
		var cr: Rect2 = c.rect()
		cr.position += room.global_position
		if cr.end.y > z.position.y and cr.end.y < z.end.y and cr.end.x > z.position.x and cr.position.x < z.end.x:
			return true
	for g in get_tree().get_nodes_in_group("echo_ghost"):
		if z.has_point((g as Node2D).global_position):
			return true
	return false


func _physics_process(_delta: float) -> void:
	var now := pressed_now()
	if now == _down:
		return
	_down = now
	queue_redraw()
	Audio.play_sfx_id("switch", -8.0, 0.8 if now else 0.65)
	if String(data.get("mode", "hold")) == "latch":
		if now:
			Game.set_flag(_flag)
	else:
		Game.set_flag(_flag, now)


func _draw() -> void:
	var on := _down or (String(data.get("mode", "hold")) == "latch" and Game.has_flag(_flag))
	var dy := 1.0 if on else -2.0
	draw_rect(Rect2(-_w * 0.5, dy, _w, 3.0 - dy), Color("#3a3640"))
	draw_rect(Rect2(-_w * 0.5 + 2, dy - 1.0, _w - 4, 2.0), Color("#c8a85a") if on else Color("#6d6250"))
	if String(data.get("who", "any")) == "weight":
		draw_rect(Rect2(-3, dy - 1.0, 6, 2), Color("#2a2420"))
