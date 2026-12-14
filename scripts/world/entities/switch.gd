extends InteractableEntity
## Переключатель-книга для головоломок каталога (Архив, GDD §8.4 «головоломки»).
## Переключается кнопкой interact или ударом. Состояние — флаг Game, поэтому
## его видят условия gate ("open_if": "cat_a !cat_b cat_c") и диалоги.
## {"type":"switch","x":..,"y":..,"flag":"cat_a","mark":"I",
##  "mode":"toggle"|"once","lock_if":"условие"? (после — не переключается)}
## mark — короткая метка (символы, не текст): по ней игрок сверяет подсказку
## на табличке (сущность "plate").

var _hit: Area2D
var _flag: StringName


func setup() -> void:
	prompt_key = "prompt_interact"
	_flag = StringName(String(data.get("flag", entity_id())))
	super.setup()
	_hit = Area2D.new()
	_hit.collision_layer = WorldConst.LAYER_ENEMIES
	_hit.collision_mask = 0
	_hit.monitoring = false
	_hit.set_meta("hit_target", self)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 24)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -30)
	_hit.add_child(col)
	add_child(_hit)
	Game.flags_changed.connect(queue_redraw)


func _locked() -> bool:
	if data.has("lock_if") and Game.check_condition(String(data["lock_if"])):
		return true
	return String(data.get("mode", "toggle")) == "once" and Game.has_flag(_flag)


func _flip() -> void:
	if _locked():
		return
	Game.set_flag(_flag, not Game.has_flag(_flag))
	Audio.play_sfx_id("switch")


func interact(_player: Player) -> void:
	_flip()


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	_flip()


func _draw() -> void:
	# Заглушка: полка с одной книгой; выдвинутая книга = включено.
	var on := Game.has_flag(_flag)
	draw_rect(Rect2(-12, -44, 24, 4), Color("#4b3a2a"))
	draw_rect(Rect2(-12, -14, 24, 4), Color("#4b3a2a"))
	var book := Rect2(-5 + (6 if on else 0), -40, 10, 26)
	draw_rect(book, Color("#7a2f35") if on else Color("#3d3448"))
	draw_rect(Rect2(book.position + Vector2(0, 4), Vector2(10, 2)), Color("#b89b5e"))
	var font := Fonts.title()  # знаки и римские цифры — голосом Храма
	draw_string(font, Vector2(-12, -48), String(data.get("mark", "")), HORIZONTAL_ALIGNMENT_CENTER, 24, 10, Color("#d8c8a0"))
