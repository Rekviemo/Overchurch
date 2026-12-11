extends InteractableEntity
## Отзвук (способность "echo", печать Времени): у обрушенного моста путник
## вспоминает его — мост возвращается на ACTIVE секунд, потом снова тает.
## До печати видны только призрачные доски: место запоминается.
## {"type":"echo_bridge","x":..,"y":.. (где стоит путник),
##  "dx": смещение начала моста в клетках, "dy": ряд моста относительно y (0 — на уровне ног),
##  "w": ширина в клетках}

const ACTIVE := 7.0
const WARN := 1.5

var _body: StaticBody2D
var _left := 0.0
var _t := 0.0


func setup() -> void:
	prompt_key = "prompt_echo"
	super.setup()
	_body = StaticBody2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.add_to_group("one_way")
	var shape := RectangleShape2D.new()
	shape.size = Vector2(_w() * T, 6)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.one_way_collision = true
	col.position = _start() + Vector2(_w() * T * 0.5, 3)
	_body.add_child(col)
	add_child(_body)


func _w() -> int:
	return int(data.get("w", 6))


## Левый верхний край моста относительно ног путника на точке.
func _start() -> Vector2:
	return Vector2(float(data.get("dx", 1)) * T, float(data.get("dy", 0)) * T)


func is_active() -> bool:
	return _left > 0.0


func interact(_player: Player) -> void:
	if not Game.has_ability(&"echo") or is_active():
		return
	_left = ACTIVE
	_body.collision_layer = WorldConst.LAYER_WORLD
	Audio.play_sfx_id("time_break", -8.0)


func _process(delta: float) -> void:
	super._process(delta)
	if _prompt and (not Game.has_ability(&"echo") or is_active()):
		_prompt.visible = false
	_t += delta
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_body.collision_layer = 0
			Audio.play_sfx_id("pages_rustle", -8.0)
	queue_redraw()


func _draw() -> void:
	var s := _start()
	var w := _w()
	var live := is_active()
	var a := 0.16
	if live:
		a = 1.0
		if _left < WARN:
			a = 0.35 + 0.65 * absf(sin(_t * 14.0))   # мост тает: мигает
	elif Game.has_ability(&"echo"):
		a = 0.22 + 0.08 * sin(_t * 2.0)
	var plank := Color(0.55, 0.43, 0.3, a) if live else Color(0.75, 0.8, 0.95, a)
	for i in w:
		var x := s.x + i * T
		if not live and i % 3 == 1:
			continue   # обрушенный — в досках прорехи
		draw_rect(Rect2(x + 1, s.y, T - 2, 5), plank)
		draw_line(Vector2(x + 2, s.y + 2), Vector2(x + T - 3, s.y + 2), Color(0.2, 0.15, 0.1, a * 0.6), 1.0)
	# Опоры по краям.
	for x in [s.x, s.x + w * T]:
		draw_line(Vector2(x, s.y), Vector2(x, s.y + 14), Color(0.4, 0.33, 0.25, maxf(a, 0.3)), 2.0)
	if live:
		draw_rect(Rect2(s.x, s.y - 2, w * T, 9), Color(0.85, 0.9, 1.0, 0.08))
