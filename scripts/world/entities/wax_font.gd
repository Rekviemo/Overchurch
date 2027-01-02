extends InteractableEntity
## Свечник: зажечь — воск до полного. Для головоломок с Колокольным зовом в мирных
## комнатах, где воск не с кого взять. {"type":"wax_font","x":..,"y":..}

var _t := 0.0


func setup() -> void:
	prompt_key = "prompt_light"
	super.setup()


func interact(_player: Player) -> void:
	Game.set_wax(Game.wax_max)
	Audio.play_sfx_id("wax_drop", -4.0)
	_t = 0.8


func _process(delta: float) -> void:
	super._process(delta)
	_t = maxf(0.0, _t - delta)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-2, -26, 4, 26), Color("#4a3e2c"))
	draw_rect(Rect2(-10, -28, 20, 3), Color("#6b5a3a"))
	for i in 3:
		var x := -8.0 + i * 8.0
		draw_rect(Rect2(x - 1.5, -36, 3, 8), Color("#e8dcc0"))
		var f := 1.0 + sin(Time.get_ticks_msec() * 0.01 + i) * 0.3 + _t
		draw_circle(Vector2(x, -38 - f), 1.5 + f * 0.5, Color(1.0, 0.8, 0.4, 0.9))
