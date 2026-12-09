extends Node
## Запуск автопрогона: godot --headless --path . res://scenes/debug/story_test.tscn
## Сам прогон — story_runner.gd; он живёт в корне дерева и переживает смену сцен.

func _ready() -> void:
	var r: Node = load("res://scripts/debug/story_runner.gd").new()
	r.name = "StoryRunner"
	get_tree().root.add_child.call_deferred(r)
