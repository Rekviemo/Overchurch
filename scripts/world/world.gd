class_name World
extends Node2D
## Игровой мир: держит текущую комнату, путника, камеру и временный HUD.
## Отвечает за переходы между комнатами (по краям и через двери), смерть и
## возрождение у точки отдыха, показ писаний.
##
## Комнаты — data/rooms/<id>.json (см. Room). Сцена-обёртка:
## scenes/rooms/test_room.tscn (её грузит Flow после вступления).
##
## Отладка (только в debug-сборке): F1/F2/F3 — разрушить печать Порядка/
## Памяти/Времени, F4 — полное здоровье, F5 — показать/скрыть сведения.

const T := WorldConst.TILE

@export var start_room := "test_hall"
@export var start_spawn := "default"
@export var fade_time := 0.25

var room: Room
var player: Player
var camera: Camera2D
var _busy := false

var _ui: CanvasLayer
var _fade: ColorRect
var _toast: Label
var _toast_tween: Tween
var _pips: Control
var _reader: PanelContainer
var _reader_title: Label
var _reader_text: Label
var _reader_dim: ColorRect
var _debug: Label
var _map: MapView
var _shake := 0.0


func _ready() -> void:
	add_to_group("world")
	_build_ui()

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.died.connect(_on_player_died)
	player.damaged.connect(func() -> void: shake(0.18))
	Game.ability_granted.connect(_on_ability_granted)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.offset = Vector2(0, -T)
	player.add_child(camera)
	camera.make_current()

	var id := start_room
	var spawn := start_spawn
	if Game.respawn_room != "" and FileAccess.file_exists(Room.ROOMS_DIR + Game.respawn_room + ".json"):
		id = Game.respawn_room
		spawn = String(Game.respawn_spawn)
	_load_room(id, spawn)
	_fade.color.a = 1.0
	_fade_to(0.0)


# ---------------------------------------------------------------- комнаты

func _load_room(id: String, spawn: String) -> void:
	if room:
		room.queue_free()
		remove_child(room)
		room = null
	var r := Room.new()
	if not r.build(id):
		push_error("World: не удалось загрузить комнату " + id)
		r.free()
		return
	room = r
	add_child(room)
	move_child(room, 0)
	Game.room_entered.emit(id, String(room.data.get("location", "")))
	player.room = room
	player.reset_state(room.get_spawn(spawn))
	var rect := room.get_rect_px()
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)
	camera.reset_smoothing.call_deferred()
	Game.set_flag(StringName("visited_" + id))


## Переход с затемнением. Используется дверями и выходами по краям.
func change_room(id: String, spawn: String = "default") -> void:
	if _busy or id == "":
		return
	_busy = true
	Game.lock_input(&"room_transition")
	await _fade_to(1.0)
	_load_room(id, spawn)
	await get_tree().physics_frame
	await _fade_to(0.0)
	Game.unlock_input(&"room_transition")
	_busy = false


func _physics_process(_delta: float) -> void:
	if _busy or room == null:
		return
	_tick_hints()
	var rect := room.get_rect_px()
	var p := player.position
	var side := ""
	if p.x < rect.position.x:
		side = "left"
	elif p.x > rect.end.x:
		side = "right"
	elif p.y > rect.end.y + T:
		side = "down"
	elif p.y < rect.position.y - player.body_size.y:
		side = "up"
	if side == "":
		return
	var exit: Variant = room.exits.get(side)
	if exit is Dictionary:
		change_room(String(exit.get("room", "")), String(exit.get("spawn", "default")))
	elif side == "down":
		player.hit_hazard()   # пропасть без выхода
	else:
		player.position = p.clamp(rect.position, rect.end)


func _on_player_died() -> void:
	if _busy:
		return
	_busy = true
	Game.lock_input(&"death")
	await _fade_to(1.0, 0.8)
	Game.set_health(Game.max_health)
	var id := Game.respawn_room if Game.respawn_room != "" else start_room
	var spawn := String(Game.respawn_spawn) if Game.respawn_room != "" else start_spawn
	_load_room(id, spawn)
	await get_tree().create_timer(0.3).timeout
	await _fade_to(0.0, 0.6)
	Game.unlock_input(&"death")
	_busy = false


# ---------------------------------------------------------------- писания и подписи

func show_scripture(s: Dictionary) -> void:
	var cat := String(s.get("category", ""))
	var st: Dictionary = Paper.style(cat)
	_reader.add_theme_stylebox_override("panel", Paper.stylebox(cat))
	Paper.apply(_reader_title, "title", 14, st["title"])
	Paper.apply(_reader_text, "quote" if cat == "revelation" or cat == "prophecy" else "book", 11, st["text"])
	_reader_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if st["center"] else HORIZONTAL_ALIGNMENT_LEFT
	_reader_title.text = String(s.get("title", ""))
	_reader_text.text = String(s.get("text", ""))
	_reader_dim.visible = true
	_reader.visible = true
	Game.lock_input(&"scripture")


func _close_scripture() -> void:
	_reader.visible = false
	_reader_dim.visible = false
	Game.unlock_input(&"scripture")


## Вспышка экрана цветом c (разрушение печатей и т.п.).
func flash_screen(c: Color, seconds: float = 0.5) -> void:
	var rect := ColorRect.new()
	rect.color = c
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.get_parent().add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.0, seconds)
	tw.tween_callback(rect.queue_free)


# ---------------------------------------------------------------- подсказки обучения

## Один раз за игру, в момент, когда приём впервые пригодится (как надписи в Hollow Knight):
## спуск с уступа, удар вниз с отскоком, удар вверх по летуну. Флаги hint_* сохраняются.
var _hint_cool := 0.0
## Новые способности от печатей объявляются, когда сцена отпустит управление.
var _ability_news: Array[String] = []


func _on_ability_granted(id: StringName) -> void:
	var key := "toast_ability_" + String(id)
	if Dialogue.ui(key) != key:
		_ability_news.append(key)


func _tick_hints() -> void:
	if Game.is_input_locked() or player == null:
		return
	if not _ability_news.is_empty():
		var keys := {}
		for a in Game.ACTION_ORDER:
			keys[String(a)] = Game.key_name(a)
		toast(Dialogue.ui(_ability_news.pop_front(), keys), 6.0)
		_hint_cool = 6.0
		return
	_hint_cool = maxf(_hint_cool - get_physics_process_delta_time(), 0.0)
	if _hint_cool > 0.0:
		return
	if not Game.has_flag(&"hint_heal") and Game.wax >= Game.WAX_HEAL and Game.health < Game.max_health:
		_show_hint(&"hint_heal", {"heal": Game.key_name(&"heal")})
		return
	if not Game.has_flag(&"hint_drop") and player.is_on_floor() and player.call("_standing_on_one_way"):
		_show_hint(&"hint_drop", {"down": Game.key_name(&"move_down")})
		return
	var foes: Array = []
	for n in room.get_children():
		if n.has_method("take_hit") and n.get("body") is Node2D:
			foes.append((n.get("body") as Node2D).global_position)
	for fp in foes:
		var d: Vector2 = fp - player.global_position
		if not Game.has_flag(&"hint_pogo") and not player.is_on_floor() and d.y > 10.0 and d.y < 90.0 and absf(d.x) < 40.0:
			_show_hint(&"hint_pogo", {"down": Game.key_name(&"move_down"), "attack": Game.key_name(&"attack")})
			return
		if not Game.has_flag(&"hint_up") and player.is_on_floor() and d.y < -50.0 and d.y > -140.0 and absf(d.x) < 50.0:
			_show_hint(&"hint_up", {"up": Game.key_name(&"move_up"), "attack": Game.key_name(&"attack")})
			return


func _show_hint(flag: StringName, keys: Dictionary) -> void:
	Game.set_flag(flag)
	toast(Dialogue.ui(String(flag), keys), 4.0)
	_hint_cool = 6.0


## Стоп-кадр: мир почти замирает на seconds реальных секунд — удар «ощущается».
## Через Engine.time_scale (с запоминанием прежнего значения: его меняют автотесты).
var _stop_depth := 0
var _stop_saved := 1.0


func hit_stop(seconds: float) -> void:
	if seconds <= 0.0:
		return
	if _stop_depth == 0:
		_stop_saved = Engine.time_scale
		Engine.time_scale = _stop_saved * 0.05
	_stop_depth += 1
	await get_tree().create_timer(seconds, true, false, true).timeout
	_stop_depth -= 1
	if _stop_depth == 0:
		Engine.time_scale = _stop_saved


func _exit_tree() -> void:
	if _stop_depth > 0:
		_stop_depth = 0
		Engine.time_scale = _stop_saved


## Тряска камеры на seconds секунд (урон, удары босса, обрушения).
func shake(seconds: float) -> void:
	_shake = maxf(_shake, seconds)


func toast(text: String, seconds: float = 1.8) -> void:
	if text == "":
		return
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _close_map() -> void:
	_map.visible = false
	if room:
		room.process_mode = Node.PROCESS_MODE_INHERIT
	player.process_mode = Node.PROCESS_MODE_INHERIT
	Game.unlock_input(&"map")


func _unhandled_input(event: InputEvent) -> void:
	if _map.visible:
		if event.is_action_pressed(&"map") or event.is_action_pressed(&"pause") \
				or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"jump"):
			_close_map()
		elif not _map.handle_input(event):
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"map") and not Game.is_input_locked() and room:
		_map.current_room = room.room_id
		_map.player_pos = player.position
		_map.open()
		_map.visible = true
		_map.queue_redraw()
		Game.lock_input(&"map")
		# Пока открыта карта, комната и путник стоят: враги не бьют, таймеры не идут.
		room.process_mode = Node.PROCESS_MODE_DISABLED
		player.process_mode = Node.PROCESS_MODE_DISABLED
		get_viewport().set_input_as_handled()
		return
	if _reader.visible:
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump") \
				or event.is_action_pressed(&"attack") or event.is_action_pressed(&"pause"):
			_close_scripture()
			get_viewport().set_input_as_handled()
		return
	if not OS.is_debug_build() or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F1:
			Game.break_seal(&"order")
		KEY_F2:
			Game.break_seal(&"memory")
		KEY_F3:
			Game.break_seal(&"time")
		KEY_F4:
			Game.set_health(Game.max_health)
		KEY_F5:
			_debug.visible = not _debug.visible


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		var k := _shake * 24.0
		camera.offset = Vector2(0, -T) + Vector2(randf_range(-k, k), randf_range(-k, k))
	elif camera:
		camera.offset = Vector2(0, -T)
	if _debug.visible and room:
		_debug.text = "room: %s  pos: %s\nseals: %s\nabilities: %s\nhp: %d/%d  locked: %s" % [
			room.room_id, (player.position / T).floor(), Game.broken_seals, Game.abilities,
			Game.health, Game.max_health, Game.is_input_locked()]


# ---------------------------------------------------------------- временный интерфейс
# Оформление — работа интеграции/спрайтов; здесь только функциональная заглушка.

func _fade_to(alpha: float, time: float = -1.0) -> Signal:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, fade_time if time < 0.0 else time)
	return tw.finished


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	# Катсцены (например Sacred Space) прячут интерфейс через Game.set_ui_hidden.
	Game.ui_visibility_changed.connect(func(hidden: bool) -> void: _ui.visible = not hidden)

	_pips = HealthPips.new()
	_pips.position = Vector2(12, 10)
	_ui.add_child(_pips)

	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 10)
	_toast.add_theme_color_override("font_color", Color("e8d9a8"))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 3)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-160, 24)
	_toast.size = Vector2(320, 16)
	_toast.modulate.a = 0.0
	_ui.add_child(_toast)

	# Лист писания: вид бумаги зависит от категории (Paper), задаётся в show_scripture.
	_reader_dim = ColorRect.new()
	_reader_dim.color = Color(0.02, 0.02, 0.04, 0.55)
	_reader_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reader_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reader_dim.visible = false
	_ui.add_child(_reader_dim)
	_reader = PanelContainer.new()
	_reader.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reader.offset_left = 96
	_reader.offset_right = -96
	_reader.offset_top = 40
	_reader.offset_bottom = -40
	_reader.add_theme_stylebox_override("panel", Paper.stylebox("parable"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_reader.add_child(v)
	_reader_title = Label.new()
	_reader_title.add_theme_font_size_override("font_size", 12)
	_reader_title.add_theme_color_override("font_color", Color("#3a2a1c"))
	_reader_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reader_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_reader_title)
	_reader_text = Label.new()
	_reader_text.add_theme_font_size_override("font_size", 10)
	_reader_text.add_theme_color_override("font_color", Color("#2a1f16"))
	_reader_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reader_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_reader_text)
	_reader.visible = false
	_ui.add_child(_reader)

	_map = MapView.new()
	_map.visible = false
	_ui.add_child(_map)

	_debug = Label.new()
	_debug.add_theme_font_size_override("font_size", 8)
	_debug.position = Vector2(8, 300)
	_debug.visible = false
	_ui.add_child(_debug)

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 50
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(_fade)


class HealthPips extends Control:
	## Свечи здоровья (ui/health_full.png и health_empty.png); без них — ромбы.
	var _full: Texture2D
	var _empty: Texture2D

	func _ready() -> void:
		if ResourceLoader.exists("res://assets/sprites/ui/health_full.png"):
			_full = load("res://assets/sprites/ui/health_full.png")
		if ResourceLoader.exists("res://assets/sprites/ui/health_empty.png"):
			_empty = load("res://assets/sprites/ui/health_empty.png")
		Game.health_changed.connect(func(_h: int, _m: int) -> void: queue_redraw())
		Game.wax_changed.connect(func(_w: int, _m: int) -> void: queue_redraw())

	func _draw() -> void:
		for i in Game.max_health:
			if _full and _empty:
				draw_texture(_full if i < Game.health else _empty, Vector2(i * 14, 0))
				continue
			var c := Vector2(i * 14 + 6, 6)
			var pts := PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)])
			if i < Game.health:
				draw_colored_polygon(pts, Color("#c9a85a"))
			else:
				pts.append(pts[0])
				draw_polyline(pts, Color("#6b5a3a"), 1.0)
		_draw_wax()

	## Воск под свечами: по ячейке на свечу лечения, каждая из WAX_HEAL капель.
	func _draw_wax() -> void:
		var cells := Game.wax_max / Game.WAX_HEAL
		var y := 19.0
		for c in cells:
			var x := c * 22.0
			draw_rect(Rect2(x, y, 20, 5), Color(0.05, 0.04, 0.04, 0.7))
			var fill := clampi(Game.wax - c * Game.WAX_HEAL, 0, Game.WAX_HEAL)
			if fill > 0:
				var full := fill == Game.WAX_HEAL
				draw_rect(Rect2(x + 1, y + 1, 18.0 * fill / Game.WAX_HEAL, 3),
					Color("#f0d9a0") if full else Color("#a8916a"))
			draw_rect(Rect2(x, y, 20, 5), Color("#6b5a3a"), false, 1.0)
