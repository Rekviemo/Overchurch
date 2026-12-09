extends Node2D
## Раскрытие внутреннего мира под Sacred Space (GDD §3.4, §12.5).
## Тексты и порядок событий — диалог prologue_05c_reveal (тред сюжета):
##   sfx door_open_heavy, hide_ui, camera reveal_pan, play_music sacred_space,
##   wait until reveal_pan_done, реплика героя, show_ui.
## Эта сцена отвечает только за событие camera "reveal_pan": дверь открывается в свет,
## камера отъезжает от маленького путника к огромному залу, затем notify("reveal_pan_done").
## Музыкальный файл не обрезается и не меняется. Точный монтаж не утверждён — параметры ниже.

## Через сколько секунд после старта музыки вернуть управление (минимум). Не утверждено.
@export var control_return_time: float = 25.0
## Длительность отъезда камеры.
@export var pan_duration: float = 14.0
@export var zoom_start: float = 3.0
const DIALOGUE_ID := "prologue_05c_reveal"

@onready var cam: Camera2D = $Camera2D
@onready var hero: AnimatedSprite2D = $Hero
@onready var mid: Sprite2D = $Mid
@onready var light: Sprite2D = $Light
@onready var dark: ColorRect = $Door/Dark
@onready var glow: ColorRect = $Door/Glow
@onready var leaf: ColorRect = $Door/Leaf

var _music_started_at := -1.0
var _done := false


func _ready() -> void:
	Game.lock_input(&"cutscene")
	var sheet := SpriteFramesLoader.load_sheet("res://assets/sprites/hero/hero.json")
	if not sheet.is_empty():
		hero.sprite_frames = sheet.frames
		hero.offset = sheet.offset
		hero.play(&"idle")
	cam.zoom = Vector2.ONE * zoom_start
	cam.position = hero.position + Vector2(0, -28)
	Dialogue.event_fired.connect(_on_event)
	Dialogue.dialogue_finished.connect(_on_dialogue_finished)
	Audio.music_started.connect(_on_music_started)
	await get_tree().create_timer(1.0).timeout
	if Dialogue.get_dialogue(DIALOGUE_ID).is_empty():
		# Без текста: всё равно проигрываем сцену.
		Audio.play_music_id("sacred_space")
		await _reveal_pan()
		_on_dialogue_finished(DIALOGUE_ID)
	else:
		Dialogue.start(DIALOGUE_ID)


func _on_music_started(_path: String) -> void:
	if _music_started_at < 0.0:
		_music_started_at = Time.get_ticks_msec() / 1000.0


func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type")) == "camera" and str(ev.get("id")) == "reveal_pan":
		await _reveal_pan()
		Dialogue.notify("reveal_pan_done")


func _reveal_pan() -> void:
	# 1. Дверь распахивается в свет.
	var t := create_tween()
	t.tween_property(glow, "color:a", 1.0, 1.2)
	t.parallel().tween_property(leaf, "size:x", 0.0, 2.0).set_trans(Tween.TRANS_QUAD)
	# 2. Свет заливает экран и уходит, открывая зал.
	t.tween_property(dark, "color:a", 0.0, 1.5)
	t.parallel().tween_property(glow, "color:a", 0.0, 1.5)
	# 3. Отъезд камеры: путник становится крошечным на фоне зала.
	t.tween_property(cam, "zoom", Vector2.ONE, pan_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(cam, "position", Vector2.ZERO, pan_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(mid, "position:x", -12.0, pan_duration)
	t.parallel().tween_property(light, "modulate:a", 0.6, pan_duration * 0.5)\
		.set_trans(Tween.TRANS_SINE)
	await t.finished


func _on_dialogue_finished(id: String) -> void:
	if id != DIALOGUE_ID or _done:
		return
	_done = true
	if _music_started_at >= 0.0:
		var left := control_return_time - (Time.get_ticks_msec() / 1000.0 - _music_started_at)
		if left > 0.0:
			await get_tree().create_timer(left).timeout
	Game.unlock_input(&"cutscene")
	Game.set_flag(&"saw_sacred_space")
	Flow.next()
