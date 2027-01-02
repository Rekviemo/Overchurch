extends Node
## Отладка зависания карты: грузит сохранение игрока (только чтение), входит в его комнату,
## открывает и закрывает карту через ввод и печатает состояние. Сохранение не перезаписывает.
## godot --path . res://scenes/debug/map_repro.tscn   (с окном или --headless)

func _ready() -> void:
	var r: Node = Node.new()
	r.set_script(load("res://scripts/debug/map_repro_runner.gd"))
	get_tree().root.add_child.call_deferred(r)
