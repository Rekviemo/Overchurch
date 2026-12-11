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


func _ready() -> void:
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	Dialogue.event_fired.connect(_on_event)


func _on_dialogue_finished(id: String) -> void:
	match id:
		"part4_01_keeper_exit":
			for flag in EPILOGUES:
				if Game.has_flag(flag):
					Dialogue.start.call_deferred(EPILOGUES[flag])
					return
		"part4_02_keeper_after_trial":
			Dialogue.start.call_deferred("epilogue_exit")


func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) == "scene" and str(ev.get("id")) == "credits":
		Game.save_game()
		Game.change_scene(CREDITS_SCENE)
