class_name InteractableEntity
extends RoomEntity
## Сущность, с которой говорят/читают/входят по кнопке interact.
## Игрок сам выбирает ближайшую из тех, в чью зону он вошёл.
## Подсказка над объектом — строка интерфейса Dialogue.ui(prompt_key).

var prompt_key := "prompt_interact"
var zone_size := Vector2(2.0, 2.5) * WorldConst.MOVE_UNIT
var _prompt: Label
var _player_inside := false


func setup() -> void:
	var zone := make_area(zone_size, WorldConst.LAYER_INTERACTABLES, WorldConst.LAYER_PLAYER)
	zone.body_entered.connect(_on_body_entered)
	zone.body_exited.connect(_on_body_exited)
	_prompt = Label.new()
	_prompt.text = Dialogue.ui(String(data.get("prompt", prompt_key)))
	_prompt.add_theme_font_size_override("font_size", 10)
	_prompt.add_theme_color_override("font_color", Color("e8d9a8"))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt.add_theme_constant_override("outline_size", 3)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(U * 6, 14)
	_prompt.position = Vector2(-U * 3, -zone_size.y - 16)
	_prompt.visible = false
	add_child(_prompt)


## Ведёт в другую комнату: такие проходы открываются ещё и стрелкой вверх/вниз.
func is_passage() -> bool:
	return false


func _process(_delta: float) -> void:
	if _prompt:
		var p := get_tree().get_first_node_in_group("player") as Player
		_prompt.visible = _player_inside and p != null and p.get_current_interactable() == self \
				and not Game.is_input_locked()
		if _prompt.visible:
			# Подсказка с клавишей: «Войти [C]» — видно, что нажимать.
			var t: String = "%s [%s]" % [Dialogue.ui(String(data.get("prompt", prompt_key))), Game.key_name(&"interact")]
			if _prompt.text != t:
				_prompt.text = t


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_inside = true
		(body as Player).register_interactable(self)


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_inside = false
		(body as Player).unregister_interactable(self)


func interact(_player: Player) -> void:
	pass
