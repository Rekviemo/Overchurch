extends Node
## Обёртка: запускает ui_shots_runner (снимки интерфейса в окне и во весь экран).
## godot --path . res://scenes/debug/ui_shots.tscn   (только с окном)

func _ready() -> void:
	var r: Node = Node.new()
	r.set_script(load("res://scripts/debug/ui_shots_runner.gd"))
	get_tree().root.add_child.call_deferred(r)
