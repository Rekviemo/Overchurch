extends InteractableEntity
## Сюжетный объект по кнопке (тред интеграции): стук в дверь, лечь на скамью, взять хлеб.
## {"type":"use","x":..,"y":..,"prompt":"prompt_knock",
##  "dialogue":"id"? | "inspect":"id"?, "prop":"res://...png"? | "sprite":"res://...json"?,
##  "ox":px?, "oy":px?,
##  "then_room":"id"?, "then_spawn":"id"?,   — после диалога перейти в комнату
##  "then_flow":true?,                       — после диалога следующий этап Flow
##  "if":"условие"?}
## Без dialogue/inspect действие выполняется сразу.

var _waiting := ""


func setup() -> void:
	prompt_key = "prompt_interact"
	super.setup()
	var node: Node2D = try_prop()
	if node == null:
		node = try_sprite()
	if node:
		node.position += Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)


func is_passage() -> bool:
	return data.has("then_room") and not data.has("dialogue") and not data.has("inspect")


func interact(_player: Player) -> void:
	if Dialogue.is_active() or _waiting != "":
		return
	if data.has("dialogue"):
		_waiting = String(data["dialogue"])
		Dialogue.start(_waiting)
	elif data.has("inspect"):
		_waiting = "inspect:" + String(data["inspect"])
		Dialogue.inspect(String(data["inspect"]))
	else:
		_then()


func _on_dialogue_finished(id: String) -> void:
	if _waiting == "" or id != _waiting:
		return
	_waiting = ""
	_then()


func _then() -> void:
	if data.has("then_room"):
		var target := String(data["then_room"])
		if not FileAccess.file_exists(Room.ROOMS_DIR + target + ".json"):
			push_warning("use: комнаты %s ещё нет" % target)
			var w0 := world()
			if w0:
				w0.toast(Dialogue.ui("toast_path_closed"))
			return
		var w := world()
		if w:
			w.change_room(String(data["then_room"]), String(data.get("then_spawn", "default")))
	elif bool(data.get("then_flow", false)):
		Flow.next()
