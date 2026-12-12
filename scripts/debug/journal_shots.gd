extends Node
## Обёртка: запускает journal_shots_runner (снимки дневника и листов писаний).

func _ready() -> void:
	var r: Node = Node.new()
	r.set_script(load("res://scripts/debug/journal_shots_runner.gd"))
	get_tree().root.add_child.call_deferred(r)
