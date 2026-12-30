extends RoomEntity
## Подбираемый предмет/артефакт. Подбирается касанием, один раз за игру.
## {"type":"pickup","x":..,"y":..,
##   "ability":"id"?  — выдать способность (Game.grant_ability)
##   "flag":"name"?   — поставить флаг
##   "item":"id"?     — положить предмет в инвентарь (Game.give_item)
##   "max_health":1?  — увеличить запас здоровья
##   "wax_max":3?     — увеличить запас воска
##   "message":"ui_key"? — строка интерфейса для всплывающей подписи
##   "icon":"bubenets|barrel|book|seed"? — значок предмета поручения
##   "if":"условие"? — появляется только при условии (поручение взято)
##   "reach_with":"dash,thread"? — reach_check проверяет, что до предмета можно дойти с этими способностями}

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
		if data.has("item"):
			keys["have"] = str(Game.item_count(StringName(data["item"])))
		w.toast(Dialogue.ui(String(data["message"]), keys), 4.0)
	queue_free()


var _ring := 1.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	# Бубенцы звенят сами; с «Ухом» (награда ребёнка) звенят и тайники здоровья и воска.
	var rings := String(data.get("icon", "")) == "bubenets" \
		or (Game.has_flag(&"perk_listen") and (data.has("max_health") or data.has("wax_max")))
	if not rings:
		return
	_ring -= delta
	if _ring > 0.0:
		return
	_ring = 2.2
	var w := world()
	if w == null or w.player == null:
		return
	var d := w.player.global_position.distance_to(global_position)
	if d < 10.0 * U:
		Audio.play_sfx_id("bell_toll", lerpf(-8.0, -26.0, d / (10.0 * U)), 2.6)


func _draw() -> void:
	var y := -U * 0.6 + sin(_t * 3.0) * 3.0
	if data.has("relic") or data.has("icon"):
		RelicIcon.draw_icon(self, String(data.get("relic", data.get("icon", ""))), Vector2(0, y), true)
		return
	var pts := PackedVector2Array([Vector2(0, y - 7), Vector2(6, y), Vector2(0, y + 7), Vector2(-6, y)])
	draw_circle(Vector2(0, y), 10, Color(1.0, 0.85, 0.45, 0.18))
	draw_colored_polygon(pts, Color("#e6c46e"))
