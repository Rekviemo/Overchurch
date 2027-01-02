extends RoomEntity
## Мелодия из колокольчиков (tone_bell). Помнит последние ноты; если они совпали
## с "sequence" — ставит флаг. Мелодию путник слышит в другом месте: подсказка —
## шкатулка или надпись ("hint" — табличка из точек над этим местом).
## {"type":"melody","x":..,"y":..,"sequence":[2,0,4,1],"flag":"melody_a","hint":"·· · ····· ·"?}

var _heard: Array = []
var _flag: StringName


func setup() -> void:
	_flag = StringName(String(data.get("flag", entity_id())))


func heard(n: int) -> void:
	if Game.has_flag(_flag):
		return
	_heard.append(n)
	var seq: Array = data.get("sequence", [])
	while _heard.size() > seq.size():
		_heard.pop_front()
	if _heard.size() == seq.size():
		var ok := true
		for i in seq.size():
			if int(seq[i]) != int(_heard[i]):
				ok = false
		if ok:
			Game.set_flag(_flag)
			Audio.play_sfx_id("door_unbolt")
			var w := world()
			if w:
				w.flash_screen(Color(1, 0.95, 0.8), 0.25)
	queue_redraw()


func _draw() -> void:
	if not data.has("hint"):
		return
	var font := Fonts.title()
	var text := String(data["hint"])
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
	draw_rect(Rect2(-w * 0.5, -52, w, 16), Color("#2a2420"))
	draw_rect(Rect2(-w * 0.5, -52, w, 16), Color("#8a7346"), false, 1.0)
	draw_string(font, Vector2(-w * 0.5, -40), text, HORIZONTAL_ALIGNMENT_CENTER, w, 10, Color("#d8c8a0") if not Game.has_flag(_flag) else Color("#ffd27a"))
