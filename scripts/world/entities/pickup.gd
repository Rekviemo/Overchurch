extends RoomEntity
## Подбираемый предмет/артефакт. Подбирается касанием, один раз за игру.
## {"type":"pickup","x":..,"y":..,
##   "ability":"id"?  — выдать способность (Game.grant_ability)
##   "flag":"name"?   — поставить флаг
##   "item":"id"?     — положить предмет в инвентарь (Game.give_item)
##   "max_health":1?  — увеличить запас здоровья
##   "wax_max":3?     — увеличить запас воска
##   "message":"ui_key"? — строка интерфейса для всплывающей подписи}

var _t := 0.0


func setup() -> void:
	if Game.has_flag(persistent_key("taken")):
		queue_free()
		return
	var zone := make_area(Vector2(U, U), 0, WorldConst.LAYER_PLAYER)
	zone.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if not body is Player:
		return
	Game.set_flag(persistent_key("taken"))
	if data.has("ability"):
		Game.grant_ability(StringName(data["ability"]))
	if data.has("flag"):
		Game.set_flag(StringName(data["flag"]))
	if data.has("item"):
		Game.give_item(StringName(data["item"]))
	if data.has("max_health"):
		Game.set_max_health(Game.max_health + int(data["max_health"]))
	if data.has("wax_max"):
		Game.wax_max += int(data["wax_max"])
		Game.set_wax(Game.wax_max)
	var w := world()
	if w and data.has("message"):
		var keys := {}
		for a in Game.ACTION_ORDER:
			keys[String(a)] = Game.key_name(a)
		w.toast(Dialogue.ui(String(data["message"]), keys), 4.0)
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var y := -U * 0.6 + sin(_t * 3.0) * 3.0
	if data.has("relic"):
		RelicIcon.draw_icon(self, String(data["relic"]), Vector2(0, y), true)
		return
	var pts := PackedVector2Array([Vector2(0, y - 7), Vector2(6, y), Vector2(0, y + 7), Vector2(-6, y)])
	draw_circle(Vector2(0, y), 10, Color(1.0, 0.85, 0.45, 0.18))
	draw_colored_polygon(pts, Color("#e6c46e"))
