extends RoomEntity
## Луч фонаря для головоломок. Идёт по клеткам от источника, пока не упрётся в
## стену ('#', 'B') или ящик; зеркала (mirror) поворачивают его на 90°,
## приёмники (beam_target) от него загораются.
## {"type":"light_beam","x":..,"y":..,"dir":"right"|"left"|"up"|"down","if":"условие"?}
## x,y — КЛЕТКА источника (не ноги). "on_if" — луч горит только при условии
## (например, фонарь зажгли: "lamp_lit").

const DIRS := {"right": Vector2i(1, 0), "left": Vector2i(-1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}

var _cell := Vector2i.ZERO
var _dir := Vector2i(1, 0)
var _path: Array = []    # точки ломаной в координатах комнаты
var _t := 0.0


func setup() -> void:
	_cell = Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	position = Vector2(_cell) * T + Vector2(T, T) * 0.5
	_dir = DIRS.get(String(data.get("dir", "right")), Vector2i(1, 0))
	z_index = 2


func _on() -> bool:
	return not data.has("on_if") or Game.check_condition(String(data["on_if"]))


func _blocked(c: Vector2i) -> bool:
	if room._vis_cell(c.x, c.y) == "#":
		return true
	var p := Vector2(c) * T + Vector2(T, T) * 0.5
	for cr in get_tree().get_nodes_in_group("crates"):
		if (cr.rect() as Rect2).has_point(p):
			return true
	for g in get_tree().get_nodes_in_group("beam_gates"):
		if g.blocks_cell(c):
			return true
	return false


func _physics_process(delta: float) -> void:
	_t += delta
	var mirrors := {}
	var targets := {}
	for n in room.get_children():
		if n.has_method("mirror_cell"):
			mirrors[n.mirror_cell()] = n
		elif n.has_method("target_cell"):
			targets[n.target_cell()] = n
	for tnode in targets.values():
		tnode.lit_by[self] = false
	_path.clear()
	if not _on():
		queue_redraw()
		return
	var c := _cell
	var d := _dir
	_path.append(Vector2(c) * T + Vector2(T, T) * 0.5)
	for i in 300:
		var nc := c + d
		if nc.x < 0 or nc.y < 0 or nc.x >= room.width or nc.y >= room.height or _blocked(nc):
			_path.append(Vector2(c) * T + Vector2(T, T) * 0.5 + Vector2(d) * T * 0.5)
			break
		c = nc
		if targets.has(c):
			targets[c].lit_by[self] = true
			_path.append(Vector2(c) * T + Vector2(T, T) * 0.5)
			break
		if mirrors.has(c):
			_path.append(Vector2(c) * T + Vector2(T, T) * 0.5)
			d = mirrors[c].reflect(d)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color("#3a3036"))
	draw_circle(Vector2.ZERO, 4.0, Color("#ffd27a") if _on() else Color("#5a4a30"))
	if _path.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in _path:
		pts.append(p - position)
	var a := 0.55 + 0.15 * sin(_t * 9.0)
	draw_polyline(pts, Color(1.0, 0.85, 0.45, a * 0.5), 5.0)
	draw_polyline(pts, Color(1.0, 0.95, 0.75, a + 0.3), 2.0)
