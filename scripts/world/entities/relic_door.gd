extends InteractableEntity
## Дверь печати на реликвиях: открывается, когда собраны все "need".
## {"type":"relic_door","x":..,"y":..,"w":2,"h":5,"relic":"tongue"|"index"|"weight",
##  "need":["tongue_drains","tongue_weights","tongue_lamp"],"hint":"ui-ключ"}
## x,y — ЛЕВАЯ ВЕРХНЯЯ клетка (как у gate). Гнёзда на двери показывают, что уже есть.
## "seen_flag" — ставится, когда путник подошёл (цель в дневнике); "open_if" — открыта и так.
## Кнопка interact — подсказка, где искать (строка hint).

var _body: StaticBody2D
var _size := Vector2.ZERO
var _open := 0.0
var _opened := false


func setup() -> void:
	_size = Vector2(int(data.get("w", 2)), int(data.get("h", 5))) * T
	position = Vector2(int(data.get("x", 0)), int(data.get("y", 0))) * T
	prompt_key = "prompt_inspect"
	z_index = 11   # поверх переднего плана (колонны параллакса), чтобы гнёзда было видно
	zone_size = Vector2(_size.x + 3.0 * U, _size.y)
	super.setup()
	(get_child(0) as Node2D).position = Vector2(_size.x * 0.5, _size.y)
	_prompt.position = Vector2(_size.x * 0.5 - U * 3, -16)
	_body = StaticBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = _size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = _size * 0.5
	_body.add_child(col)
	add_child(_body)
	if _all():
		_opened = true
		_open = 1.0
		_body.process_mode = Node.PROCESS_MODE_DISABLED
		_body.collision_layer = 0


func _need() -> Array:
	return data.get("need", [])


func have() -> int:
	var n := 0
	for f in _need():
		if Game.has_flag(StringName(String(f))):
			n += 1
	return n


func _all() -> bool:
	if data.has("open_if") and Game.check_condition(String(data["open_if"])):
		return true
	return have() >= _need().size()


func interact(_player: Player) -> void:
	var w := world()
	if w == null:
		return
	if _opened:
		return
	w.toast(Dialogue.ui(String(data.get("hint", "relic_door_hint")), {"have": str(have()), "need": str(_need().size())}), 4.0)


func _process(delta: float) -> void:
	super._process(delta)
	if _player_inside and data.has("seen_flag") and not Game.has_flag(StringName(String(data["seen_flag"]))):
		Game.set_flag(StringName(String(data["seen_flag"])))
	if not _opened and _all():
		_opened = true
		_body.set_deferred("collision_layer", 0)
		Audio.play_sfx_id("door_open_heavy")
		var w := world()
		if w:
			w.shake(0.3)
	if _opened and _open < 1.0:
		_open = minf(1.0, _open + delta * 0.6)
		queue_redraw()


func _draw() -> void:
	var h := _size.y * (1.0 - _open)
	if h > 1.0:
		var r := Rect2(Vector2(0, 0), Vector2(_size.x, h))
		draw_rect(r, Color("#2c2a33"))
		draw_rect(r, Color("#6b5a3a"), false, 2.0)
		draw_line(Vector2(_size.x * 0.5, 0), Vector2(_size.x * 0.5, h), Color("#1d1c22"), 1.0)
	var n := _need().size()
	for i in n:
		var at := Vector2(_size.x * 0.5, _size.y - 74.0 + i * 20.0 - _size.y * _open)
		if at.y < -10.0:
			continue
		var lit := Game.has_flag(StringName(String(_need()[i])))
		RelicIcon.draw_icon(self, String(data.get("relic", "")), at, lit)
