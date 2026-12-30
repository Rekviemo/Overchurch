extends InteractableEntity
## Рычаг сброса головоломки: снимает флаги из "flags" (колокольчики снова немы и т.п.).
## {"type":"reset_lever","x":..,"y":..,"flags":["fg_a","fg_bad"],"lock_if":"условие"?}
## После "lock_if" (головоломка решена) рычаг не действует.

var _pull := 0.0


func setup() -> void:
	prompt_key = "prompt_reset"
	super.setup()


func interact(_player: Player) -> void:
	if data.has("lock_if") and Game.check_condition(String(data["lock_if"])):
		return
	for f in data.get("flags", []):
		Game.set_flag(StringName(String(f)), false)
	_pull = 0.6
	Audio.play_sfx_id("switch", -4.0, 0.8)


func _process(delta: float) -> void:
	super._process(delta)
	if _pull > 0.0:
		_pull = maxf(0.0, _pull - delta)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-6, -6, 12, 6), Color("#3a3640"))
	var a := -0.6 + _pull * 2.0
	var tip := Vector2(sin(a), -cos(a)) * 18.0 + Vector2(0, -4)
	draw_line(Vector2(0, -4), tip, Color("#6b5a3a"), 2.0)
	draw_circle(tip, 3.0, Color("#a8813a"))
