extends Node
## Запуск автопрогона: godot --headless --path . res://scenes/debug/story_test.tscn
## Сам прогон — story_runner.gd; он живёт в корне дерева и переживает смену сцен.

func _ready() -> void:
	var script: GDScript = load("res://scripts/debug/story_runner.gd")
	if script == null or not script.can_instantiate():
		print("STORY DONE ok=0 fail=1 (story_runner.gd не загрузился)")
		get_tree().quit(1)
		return
	var r: Node = script.new()
	r.name = "StoryRunner"
	get_tree().root.add_child.call_deferred(r)
