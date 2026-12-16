extends Node
## Концовки (docs/story/PART4_EXIT.md).
## После part4_01_keeper_exit по флагу ending_*_chosen запускает эпилог.
## Концовка «Выход»: финальное испытание делают механики (scene-событие final_trial_start внутри
## part4_01), после него они запускают part4_02_keeper_after_trial; затем здесь — epilogue_exit.
## Событие scene "credits" в эпилогах → титры → главное меню (или пролог для «Последней страницы»).

const EPILOGUES := {
	&"ending_keeper_chosen": "epilogue_keeper",
	&"ending_liberation_chosen": "epilogue_liberation",
	&"ending_last_page_chosen": "epilogue_last_page",
}
const CREDITS_SCENE := "res://scenes/cutscenes/credits.tscn"
## Концовки с кат-сценой: эпилог идёт в своей сцене, она сама запускает диалог.
const CUTSCENES := {
	"epilogue_exit": "res://scenes/cutscenes/ending_exit.tscn",
	"epilogue_keeper": "res://scenes/cutscenes/ending_keeper.tscn",
}


func _ready() -> void:
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	Dialogue.event_fired.connect(_on_event)


func _on_dialogue_finished(id: String) -> void:
	match id:
		"part4_01_keeper_exit":
			for flag in EPILOGUES:
				if Game.has_flag(flag):
					_epilogue.call_deferred(EPILOGUES[flag])
					return
		"part4_02_keeper_after_trial":
			_epilogue.call_deferred("epilogue_exit")


func _epilogue(id: String) -> void:
	var scene: String = CUTSCENES.get(id, "")
	if scene != "" and ResourceLoader.exists(scene):
		Game.lock_input(&"cutscene")
		await Screen.fade("black", 1.2 if id == "epilogue_keeper" else 0.0)
		Game.change_scene(scene)
	else:
		Dialogue.start(id)


func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) == "scene" and str(ev.get("id")) == "credits":
		Game.save_game()
		Game.change_scene(CREDITS_SCENE)
