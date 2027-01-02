extends Node
## Прогон кат-сцен концовок с автопрокруткой диалога и снимками экрана.
##   godot --path . res://scenes/debug/ending_shots.tscn -- exit|keeper [shots=/папка] [every=1.0]
## Видео: добавить перед "--" ключи Godot  --write-movie /путь/out.avi --fixed-fps 30
## Печатает "ENDING <имя> credits=true t=…". Без окна (--headless) — только проверка, что дошли до титров.

var _which := "exit"
var _dir := ""
var _every := 1.0
var _t := 0.0
var _next_shot := 0.0
var _n := 0
var _credits := false
var _manual := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a == "manual":
			_manual = true   # реплики листает игрок (запуск концовки с ПК: «Концовка ….bat»)
		elif a.begins_with("every="):
			_every = float(a.substr(6))
		else:
			_which = a
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
	# Переживаем смену сцены: живём в корне дерева.
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	_go.call_deferred()


func _go() -> void:
	if not is_inside_tree():
		await tree_entered
	Game.saving_disabled = true   # титры сохраняют игру: сохранения игрока не трогаем
	Game.new_game()
	for f in ["met_tessa", "tessa_remembered", "comforted_la", "abbot_vedran_reconciled"]:
		Game.set_flag(StringName(f))
	if not _manual:
		Dialogue.line_shown.connect(func(l: Dictionary, choices: Array) -> void:
			# Время на печать и чтение: как будто читает человек.
			var n := str(l.get("text", "")).length()
			await get_tree().create_timer(1.4 + n / 42.0 + n / 30.0).timeout
			Dialogue.advance(0 if not choices.is_empty() else -1))
	var scene: String = Endings.CUTSCENES["epilogue_" + _which]
	if _which == "exit":
		Screen.fade("white", 0.0)
	Game.change_scene(scene)


func _process(delta: float) -> void:
	_t += delta
	var cur := get_tree().current_scene
	# Просмотр с ПК: после титров просто закрываемся (сохранения в этом запуске выключены).
	if _manual and _credits and cur and cur.scene_file_path != Endings.CREDITS_SCENE:
		get_tree().quit(0)
		return
	if not _credits and cur and cur.scene_file_path == Endings.CREDITS_SCENE:
		_credits = true
		print("ENDING %s credits=true t=%.1f" % [_which, _t])
		if not _manual:
			get_tree().create_timer(2.0).timeout.connect(func(): get_tree().quit(0))
	if _t > 240.0 and not _credits and not _manual:
		print("ENDING %s credits=false t=%.1f" % [_which, _t])
		get_tree().quit(1)
	if _dir != "" and _t >= _next_shot and not _credits:
		_next_shot = _t + _every
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("%s/%s_%03d.png" % [_dir, _which, _n])
			_n += 1
