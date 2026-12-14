extends RoomEntity
## Засада: волны врагов, пока путник в арене. Решётки закрываются флагом
## "<flag>_fight" (gate с "open_if": "!<flag>_fight"), после последней
## волны ставится "<flag>_defeated" и засада больше не повторяется.
##
## {"type":"ambush","flag":"town_hall","start_x":..,"waves":[[{враг}, ...], ...],
##  "title": ключ ui.json (надпись при начале), "done": ключ ui.json (при победе)}
## Враги — обычные записи комнаты ("type":"acolyte" и т.п., x,y в клетках).
## Каждая волна выходит из дыма (кольцо) через 0.6 с после предупреждения.

var _flag := ""
var _wave := -1
var _alive: Array = []
var _t := 0.0
var _active := false
var _smoke: Array = []    # {p, t}


func setup() -> void:
	_flag = String(data.get("flag", entity_id()))
	Game.set_flag(StringName(_flag + "_fight"), false)
	if Game.has_flag(StringName(_flag + "_defeated")):
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	for s in _smoke:
		s["t"] += delta
	_smoke = _smoke.filter(func(s: Dictionary) -> bool: return float(s["t"]) < 0.9)
	queue_redraw()
	if Game.is_input_locked():
		return
	if not _active:
		var pl := get_tree().get_first_node_in_group("player") as Node2D
		if pl and pl.global_position.x >= float(data.get("start_x", 10)) * T + room.global_position.x:
			_active = true
			Game.set_flag(StringName(_flag + "_fight"), true)
			var w := world()
			if w and data.has("title"):
				w.toast(Dialogue.ui(String(data["title"])), 2.2)
			Audio.play_sfx_id("bell_toll", -4.0)
			_t = 1.0
		return
	_alive = _alive.filter(func(e: Node) -> bool: return is_instance_valid(e) and int(e.get("hp")) > 0)
	if not _alive.is_empty():
		return
	_t -= delta
	if _t > 0.0:
		return
	var waves: Array = data.get("waves", [])
	_wave += 1
	if _wave >= waves.size():
		_finish()
		return
	for raw in waves[_wave]:
		_spawn(raw)
	_t = 1.2


func _spawn(raw: Dictionary) -> void:
	var d := raw.duplicate(true)
	var type := String(d.get("type", ""))
	if not Room.ENTITY_SCRIPTS.has(type):
		return
	d["id"] = "%s_w%d_%d" % [entity_id(), _wave, _alive.size()]
	var e: RoomEntity = Room.ENTITY_SCRIPTS[type].new()
	e.data = d
	e.room = room
	e.name = String(d["id"])
	e.position = WorldConst.tile_feet(int(d.get("x", 0)), int(d.get("y", 0)))
	room.add_child(e)
	e.setup()
	_alive.append(e)
	_smoke.append({"p": e.position - position, "t": 0.0})
	Audio.play_sfx_id("drowned_rise", -8.0)


func _finish() -> void:
	set_physics_process(false)
	Game.set_flag(StringName(_flag + "_fight"), false)
	Game.set_flag(StringName(_flag + "_defeated"))
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.95, 0.85), 0.4)
		if data.has("done"):
			w.toast(Dialogue.ui(String(data["done"])), 2.5)
	Audio.play_sfx_id("door_unbolt")


func _draw() -> void:
	for s in _smoke:
		var p: Vector2 = s["p"]
		var k: float = float(s["t"]) / 0.9
		draw_arc(p + Vector2(0, -24), 10.0 + 26.0 * k, 0, TAU, 24, Color(0.55, 0.5, 0.6, 0.7 * (1.0 - k)), 3.0)
		draw_circle(p + Vector2(0, -24), 14.0 * (1.0 - k), Color(0.12, 0.1, 0.14, 0.6 * (1.0 - k)))
