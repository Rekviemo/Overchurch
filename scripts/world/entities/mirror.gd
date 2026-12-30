extends InteractableEntity
## Зеркало для луча (light_beam): поворачивается ударом или кнопкой между «/» и «\».
## {"type":"mirror","x":..,"y":..,"slant":"/"|"\\","fixed":false}
## x,y — КЛЕТКА зеркала (не ноги).

var _slant := "/"
var _cell := Vector2i.ZERO
var _hit: Area2D
var _turn := 0.0


func setup() -> void:
	_cell = Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
	position = Vector2(_cell) * T + Vector2(T * 0.5, T)
	_slant = String(data.get("slant", "/"))
	prompt_key = "prompt_turn"
	if not bool(data.get("fixed", false)):
		super.setup()
		_hit = Area2D.new()
		_hit.collision_layer = WorldConst.LAYER_ENEMIES
		_hit.collision_mask = 0
		_hit.monitoring = false
		_hit.set_meta("hit_target", self)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(16, 16)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -T * 0.5)
		_hit.add_child(col)
		add_child(_hit)


func mirror_cell() -> Vector2i:
	return _cell


func slant() -> String:
	return _slant


func reflect(d: Vector2i) -> Vector2i:
	# «/»: вправо → вверх, вверх → вправо, влево → вниз, вниз → влево.
	if _slant == "/":
		return Vector2i(-d.y, -d.x)
	return Vector2i(d.y, d.x)


func turn() -> void:
	if bool(data.get("fixed", false)):
		return
	_slant = "\\" if _slant == "/" else "/"
	_turn = 0.15
	Audio.play_sfx_id("switch", -6.0, 1.4)
	queue_redraw()


func interact(_player: Player) -> void:
	turn()


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	turn()


func is_armored() -> bool:
	return true


func _process(delta: float) -> void:
	super._process(delta)
	if _turn > 0.0:
		_turn = maxf(0.0, _turn - delta)
		queue_redraw()


func _draw() -> void:
	var c := Vector2(0, -T * 0.5)
	draw_circle(c, 9.0, Color("#2c2a33"))
	draw_arc(c, 9.0, 0, TAU, 16, Color("#a8813a") if not bool(data.get("fixed", false)) else Color("#5e4620"), 2.0)
	var v := Vector2(7, -7) if _slant == "/" else Vector2(7, 7)
	draw_line(c - v, c + v, Color("#dfe6f0"), 3.0)
	draw_line(c - v * 0.6, c + v * 0.6, Color(1, 1, 1), 1.0)
