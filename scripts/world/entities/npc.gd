extends InteractableEntity
## NPC: {"type":"npc","x":..,"y":..,"dialogue":"id","sprite":"res://...json"?}
## Диалог — файл data/text/<язык>/dialogues/<dialogue>.json (тред сюжета).
## Реплики могут зависеть от флагов (if / if_flag), так печать Памяти
## может менять разговоры без правок кода.

var _sprite: AnimatedSprite2D


func setup() -> void:
	prompt_key = "prompt_talk"
	super.setup()
	_sprite = try_sprite(String(data.get("anim", "idle")))


func interact(player: Player) -> void:
	var id := String(data.get("dialogue", ""))
	if id == "" or Dialogue.is_active():
		return
	if _sprite:
		_sprite.scale.x = -1.0 if player.global_position.x < global_position.x else 1.0
	Dialogue.start(id)


func _draw() -> void:
	if _sprite:
		return
	# Заглушка: фигура в длинной рясе.
	var robe := Color(String(data.get("color", "#4a3a52")))
	draw_rect(Rect2(-11, -46, 22, 46), robe)
	draw_circle(Vector2(0, -50), 7, Color(0.78, 0.70, 0.62))
	draw_rect(Rect2(-9, -58, 18, 6), robe.darkened(0.3))
