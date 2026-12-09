extends InteractableEntity
## Объект осмотра: {"type":"inspect","x":..,"y":..,"inspect":"id","prop":"res://...png"?}
## Текст — ключ id в data/text/<язык>/inspect.json, показывает Dialogue.inspect.

var _prop: Sprite2D


func setup() -> void:
	prompt_key = "prompt_inspect"
	super.setup()
	_prop = try_prop()


func interact(_player: Player) -> void:
	var id := String(data.get("inspect", ""))
	if id == "" or Dialogue.is_active():
		return
	Dialogue.inspect(id)
