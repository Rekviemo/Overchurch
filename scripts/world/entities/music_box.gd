extends InteractableEntity
## Шкатулка: по кнопке играет мелодию из сущности melody ("melody": id) колокольчиками
## тех же высот, что tone_bell. Над шкатулкой бегут точки: выше точка — выше нота
## (для тех, кто не слышит; колокольчики тоже различаются размером).
## {"type":"music_box","x":..,"y":..,"melody":"id","prop":"res://…png"?}

const GAP := 0.6
var _queue: Array = []
var _t := 0.0
var _shown: Array = []   # [нота, возраст]


func setup() -> void:
	prompt_key = "prompt_listen"
	super.setup()


func interact(_player: Player) -> void:
	if not _queue.is_empty():
		return
	var m := room.get_node_or_null(String(data.get("melody", "")))
	if m == null:
		return
	_queue = (m.data.get("sequence", []) as Array).duplicate()
	_shown.clear()
	_t = 0.3


func _process(delta: float) -> void:
	super._process(delta)
	for s in _shown:
		s[1] += delta
	if not _queue.is_empty():
		_t -= delta
		if _t <= 0.0:
			var n := int(_queue.pop_front())
			var pitch: float = [0.75, 0.84, 0.94, 1.0, 1.12, 1.26, 1.41][clampi(n, 0, 6)]
			Audio.play_sfx_id("bell_toll", -6.0, pitch * 1.5)
			_shown.append([n, 0.0])
			_t = GAP
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-10, -12, 20, 12), Color("#5e4620"))
	draw_rect(Rect2(-9, -11, 18, 4), Color("#8a6a3a"))
	draw_rect(Rect2(-10, -12, 20, 12), Color("#2e2014"), false, 1.0)
	if _shown.is_empty():
		return
	var n := _shown.size()
	for i in n:
		var s: Array = _shown[i]
		var age: float = s[1]
		var a := clampf(1.0 - (age - 4.0) / 2.0, 0.0, 1.0)
		if a <= 0.0:
			continue
		var x := -float(n - 1) * 7.0 + i * 14.0
		var y := -30.0 - float(s[0]) * 5.0
		draw_circle(Vector2(x, y), 3.0, Color(1.0, 0.85, 0.5, a))
