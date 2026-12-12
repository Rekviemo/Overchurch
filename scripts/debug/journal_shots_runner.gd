extends Node
## Снимки дневника и листов писаний: все вкладки, все способности (по три кадра сценки),
## лист каждой категории при чтении в мире. Кадры 640×360 в папку shots=<dir> или user://shots/journal.
## godot --path . res://scenes/debug/journal_shots.tscn -- shots=/tmp/js   (только с окном)

var _dir := ""


func _f(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _f(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "/" + tag + ".png")
	print("SHOT " + tag)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dir = ProjectSettings.globalize_path("user://shots/journal")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_dir)
	await _f(2)
	Game.new_game()
	Game.change_scene("res://scenes/rooms/test_room.tscn")
	await _f(20)
	var w := get_tree().get_first_node_in_group("world") as World
	w._load_room("lantern_village", "default")
	await _f(10)
	for i in 300:
		if not Dialogue.is_active():
			break
		Dialogue.advance(0)
		await _f(2)
	# Писания по одному на категорию.
	var seen := {}
	for f in DirAccess.get_files_at("res://data/text/ru/scriptures"):
		var id := f.get_basename()
		if id.begins_with("test_"):
			continue
		Game.set_flag(StringName("read_" + id))
		var s := Dialogue.scripture(id)
		var cat := String(s.get("category", ""))
		if not seen.has(cat):
			seen[cat] = id
			w.show_scripture(s)
			await _shot("reader_" + cat)
			w._close_scripture()
	Game.grant_ability(&"dash")
	Game.grant_ability(&"bell_call")
	Journal.open()
	await _shot("tab_goals")
	Journal._set_tab(1)
	await _f(2)
	await _shot("tab_scriptures")
	var rows: Array = Journal.get("_rows")
	for i in rows.size():
		var cat := String(rows[i].get("category", ""))
		if seen.has(cat) and seen[cat] != "":
			Journal.set("_sel", i)
			Journal._refresh()
			await _shot("page_" + cat)
			seen[cat] = ""
	Journal._set_tab(2)
	await _f(2)
	for i in 9:
		Journal.set("_sel", i)
		Journal._refresh()
		for k in 3:
			await get_tree().create_timer(0.45).timeout
			await _shot("ability_%d_%d" % [i, k])
	Journal.close()
	print("JOURNAL SHOTS DONE " + _dir)
	get_tree().quit()
