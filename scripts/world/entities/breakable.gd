extends RoomEntity
## Разрушаемая стена (секретный проход, GDD §8.3). Создаётся комнатой сама
## из связных клеток 'B' в карте — в "entities" её писать не нужно.
## Выглядит как обычная стена с едва заметной трещиной. После нужного числа
## ударов исчезает навсегда (флаг broken_<комната>_<id>).
##
## Полая стена ("hollow": true): без трещины, меч её не берёт — удар отзывается
## глухим стуком. Рушит её только Колокольный зов (печать Порядка). Когда зов
## уже есть и путник рядом, стена тихо гудит: с неё сыплется пыль и расходятся
## бледные кольца — заметит тот, кто смотрит.

const HITS := 3

var _cells: Array = []
var _body: StaticBody2D
var _hp := HITS
var _shake := 0.0
var _hollow := false
var _hum_t := 0.0
var _ring := -1.0      # 0..1 — бледное кольцо гула
var _motes: Array = []  # [pos, vel, life]


func setup() -> void:
	_cells = data.get("cells", [])
	_hollow = bool(data.get("hollow", false))
	if Game.has_flag(persistent_key("broken")):
		room.mark_broken(_cells)
		queue_free()
		return
	_body = StaticBody2D.new()
	_body.collision_layer = WorldConst.LAYER_WORLD
	_body.collision_mask = 0
	_body.set_meta("hit_target", self)
	for c in _cells:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(T, T)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(c.x * T + T * 0.5, c.y * T + T * 0.5)
		_body.add_child(col)
	add_child(_body)


func take_hit(_amount: int, _from_pos: Vector2) -> void:
	if _hollow:
		# Глухой стук: за стеной пусто, но мечом её не взять.
		_shake = 0.1
		Audio.play_sfx_id("door_knock", -6.0)
		return
	_hp -= 1
	_shake = 0.15
	if _hp > 0:
		queue_redraw()
		return
	Game.set_flag(persistent_key("broken"))
	room.mark_broken(_cells)
	queue_free()


## Колокольный зов: рушит и полую, и треснувшую стену сразу.
func bell_break() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	if _hollow:
		Audio.play_sfx_id("door_break", -2.0)
		var w := get_tree().get_first_node_in_group("world")
		if w and w.has_method("shake"):
			w.shake(0.25)
		_dust_burst()
	Game.set_flag(persistent_key("broken"))
	room.mark_broken(_cells)
	queue_free()


func _center() -> Vector2:
	var c := Vector2.ZERO
	for cell in _cells:
		c += Vector2((cell.x + 0.5) * T, (cell.y + 0.5) * T)
	return c / maxf(1.0, _cells.size())


## Обломки при обрушении (частицы в комнате, переживают саму стену).
func _dust_burst() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var cpu := CPUParticles2D.new()
	cpu.position = _center()
	cpu.amount = 24
	cpu.one_shot = true
	cpu.explosiveness = 0.9
	cpu.lifetime = 0.9
	cpu.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cpu.emission_rect_extents = Vector2(T * 0.5, T * 0.5 * _cells.size())
	cpu.direction = Vector2(0, -1)
	cpu.spread = 80.0
	cpu.initial_velocity_min = 30.0
	cpu.initial_velocity_max = 90.0
	cpu.gravity = Vector2(0, 260)
	cpu.scale_amount_min = 1.5
	cpu.scale_amount_max = 3.0
	cpu.color = Color(0.42, 0.4, 0.44)
	parent.add_child(cpu)
	cpu.emitting = true
	get_tree().create_timer(1.5).timeout.connect(cpu.queue_free)


func _process(delta: float) -> void:
	if _hollow:
		_hum(delta)
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		position = Vector2(randf_range(-1.5, 1.5), 0) if _shake > 0.0 else Vector2.ZERO


## Гул полой стены: только когда зов уже есть и путник в пяти шагах.
func _hum(delta: float) -> void:
	if _ring >= 0.0:
		_ring += delta / 1.2
		if _ring >= 1.0:
			_ring = -1.0
	for m in _motes:
		m[0] += m[1] * delta
		m[2] -= delta
	_motes = _motes.filter(func(m: Array) -> bool: return m[2] > 0.0)
	if not Game.has_ability(&"bell_call"):
		queue_redraw()
		return
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if pl == null or pl.global_position.distance_to(global_position + _center()) > 5.0 * U:
		queue_redraw()
		return
	_hum_t -= delta
	if _hum_t <= 0.0:
		_hum_t = 2.6
		_ring = 0.0
		Audio.play_sfx_id("distant_bell", -20.0)
		for i in 4:
			var c: Vector2i = _cells[randi() % _cells.size()]
			_motes.append([Vector2((c.x + randf()) * T, c.y * T + randf() * T), Vector2(randf_range(-4, 4), randf_range(14, 26)), 1.2])
	queue_redraw()


func _draw() -> void:
	if _hollow:
		if _ring >= 0.0:
			var a := 0.35 * (1.0 - _ring)
			draw_arc(_center(), 8.0 + 22.0 * _ring, 0.0, TAU, 24, Color(0.85, 0.8, 0.62, a), 1.0)
		for m in _motes:
			draw_rect(Rect2(m[0], Vector2(1, 1)), Color(0.7, 0.66, 0.6, clampf(m[2], 0.0, 1.0) * 0.8))
		return
	# Трещина-подсказка на верхней левой клетке; с каждым ударом заметнее.
	if _cells.is_empty():
		return
	var c: Vector2i = _cells[0]
	var p := Vector2(c.x * T, c.y * T)
	var a := 0.18 + 0.25 * (HITS - _hp)
	var col := Color(0.05, 0.05, 0.07, a)
	draw_polyline(PackedVector2Array([p + Vector2(4, 2), p + Vector2(8, 7), p + Vector2(6, 11), p + Vector2(11, 15)]), col, 1.0)
