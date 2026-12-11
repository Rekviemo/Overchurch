class_name BellCall
extends Node2D
## Колокольный зов (способность bell_call, печать Порядка): звенящая волна
## вокруг путника. Ранит врагов (DAMAGE) и оглушает наземных, будит немые
## колокольчики (chime), рушит треснувшие стены (breakable) в радиусе.
## Стоит Game.WAX_HEAL воска — тот же воск, что и для лечения: выбор в бою.

const RADIUS := 3.5 * WorldConst.MOVE_UNIT
const GROW := 0.22
const LIFE := 0.5
const DAMAGE := 2
const STUN := 1.4

var room: Node = null
var _t := 0.0
var _done := false


func _ready() -> void:
	z_index = 20
	Audio.play_sfx_id("bell_toll", -2.0)


func _physics_process(delta: float) -> void:
	_t += delta
	if not _done and _t >= GROW:
		_done = true
		_strike()
	if _t >= LIFE:
		queue_free()
	queue_redraw()


func _strike() -> void:
	if room == null:
		return
	var at := global_position
	for n in room.get_children():
		if n == self or not is_instance_valid(n):
			continue
		if n.has_method("bell_call"):
			if _near(n, at):
				n.bell_call(at)
			continue
		if not n.has_method("take_hit"):
			continue
		if n.get_script() == Room.BREAKABLE_SCRIPT:
			# Треснувшая стена: рушится сразу, если хоть одна клетка в радиусе.
			var cells: Array = n.get("_cells")
			for c in cells:
				var cp := Vector2((c.x + 0.5) * WorldConst.TILE, (c.y + 0.5) * WorldConst.TILE)
				if cp.distance_to(at + Vector2(0, -24)) <= RADIUS + 8.0:
					for i in 3:
						if is_instance_valid(n):
							n.take_hit(1, at)
					break
			continue
		# Только живые (у кого есть hp): книги-переключатели и прочее зов не трогает.
		if "hp" in n and _near(n, at):
			n.take_hit(DAMAGE, at)
			if is_instance_valid(n) and n.has_method("bell_stun"):
				n.bell_stun(STUN)


func _near(n: Node, at: Vector2) -> bool:
	var p: Vector2 = (n as Node2D).global_position
	var b: Variant = n.get("body")
	if b is Node2D:
		p = (b as Node2D).global_position
	elif n.has_method("body_pos"):
		p = n.body_pos()
	return p.distance_to(at) <= RADIUS + 12.0 or (p + Vector2(0, -30)).distance_to(at + Vector2(0, -24)) <= RADIUS


func _draw() -> void:
	var k := clampf(_t / GROW, 0.0, 1.0)
	var fade := 1.0 - clampf((_t - GROW) / (LIFE - GROW), 0.0, 1.0)
	var c := Vector2(0, -24)
	var r := RADIUS * (0.25 + 0.75 * k)
	draw_arc(c, r, 0.0, TAU, 48, Color(1.0, 0.88, 0.55, 0.85 * fade), 2.5)
	draw_arc(c, r * 0.8, 0.0, TAU, 40, Color(1.0, 0.92, 0.7, 0.35 * fade), 1.5)
	draw_circle(c, r, Color(1.0, 0.85, 0.5, 0.08 * fade))
