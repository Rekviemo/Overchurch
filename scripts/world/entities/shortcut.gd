extends InteractableEntity
## Короткий путь (GDD §8.3): засов/решётка, которую можно открыть только
## с одной стороны. С другой стороны путник видит, что заперто.
## {"type":"shortcut","x":..,"y":..,"h":клеток (по умолчанию 4),
##  "open_side":"left"|"right", "prop":"res://...png"?}
## x,y — клетка у пола (как у двери); преграда растёт вверх на h клеток.
## Открыта навсегда после первого открытия (флаг open_<комната>_<id>).

var _body: StaticBody2D
var _h := 4
var _open := false


func setup() -> void:
	_h = int(data.get("h", 4))
	prompt_key = "prompt_open"
	zone_size = Vector2(3.0 * U, _h * T)
	_open = Game.has_flag(persistent_key("open"))
	super.setup()
	_body = StaticBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(T, _h * T)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -_h * T * 0.5)
	_body.add_child(col)
	add_child(_body)
	if _open:
		_body.process_mode = Node.PROCESS_MODE_DISABLED


func interact(player: Player) -> void:
	if _open:
		return
	var side := "left" if player.global_position.x < global_position.x else "right"
	var w := world()
	if side != String(data.get("open_side", "left")):
		if w:
			w.toast(Dialogue.ui("toast_locked_other_side"))
		return
	_open = true
	Game.set_flag(persistent_key("open"))
	_body.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	if _open and _prompt:
		_prompt.visible = false


func _draw() -> void:
	var h := _h * T
	if _open:
		# Поднятая решётка: только тёмный проём и край.
		draw_rect(Rect2(-T * 0.5, -h, T, 4), Color("#5b5f6e"))
		return
	var bars := Color("#5b5f6e")
	draw_rect(Rect2(-T * 0.5, -h, T, h), Color(0.08, 0.08, 0.1, 0.6))
	for i in 3:
		var x := -T * 0.5 + 2 + i * 6
		draw_rect(Rect2(x, -h, 2, h), bars)
	for j in range(1, _h):
		draw_rect(Rect2(-T * 0.5, -h + j * T, T, 2), bars)
	# Засов со стороны, откуда открывают.
	var sx := -T * 0.5 - 4 if String(data.get("open_side", "left")) == "left" else T * 0.5
	draw_rect(Rect2(sx, -h * 0.5 - 3, 4, 6), Color("#8a7346"))
