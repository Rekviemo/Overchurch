extends Node
## Небольшие сюжетные моменты (события "scene" из диалогов), которые не принадлежат
## ни одной сущности комнаты: звук, вспышка, затемнение. Боссы и печати ловят свои события сами.

func _ready() -> void:
	Dialogue.event_fired.connect(_on_event)


func _world() -> Node:
	return get_tree().get_first_node_in_group("world")


func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	var w := _world()
	match String(ev.get("id", "")):
		"church_door_open_slow":
			# Дверь медленно открывается: тёплый свет изнутри.
			Audio.play_sfx_id("door_creak")
			if w:
				w.flash_screen(Color(1.0, 0.78, 0.45, 0.55), 1.6)
		"door_leads_elsewhere":
			# За дверью не та комната: короткое затемнение.
			await Screen.fade("black", 0.5)
			await get_tree().create_timer(0.4).timeout
			await Screen.fade("scene", 0.6)
		"keeper_vanish":
			# Сам служитель тает (его "if" гаснет); здесь только тихий звук и отблеск.
			Audio.play_sfx_id("keeper_vanish")
			if w:
				w.flash_screen(Color(0.95, 0.9, 0.8, 0.25), 1.2)
