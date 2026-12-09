extends Node2D
## Сцена раскрытия внутреннего мира под Sacred Space (GDD §3.4, §12.5).
## ВРЕМЕННАЯ ВИЗУАЛИЗАЦИЯ: вместо арта — геометрические заглушки колонн и арок.
## Когда тред спрайтов даст фоны, заменить _draw() на слои Parallax2D.
## Музыкальный файл не обрезается и не меняется: только точка входа и время возврата управления.
##
## Постановка: тишина/шаги -> дверь открывается -> камера поднимается и раскрывает масштаб,
## на раскрытии стартует музыка -> интерфейса нет -> через control_return_time управление
## возвращается (Flow.next()), музыка продолжает играть.

## Через сколько секунд после старта музыки вернуть управление. Точное значение не утверждено.
@export var control_return_time: float = 25.0
## Длительность подъёма камеры.
@export var pan_duration: float = 18.0
## Откуда начать трек (сек). 0 — с начала; не утверждено.
@export var music_start_at: float = 0.0

const HALL_HEIGHT := 2400.0
const HALL_WIDTH := 1600.0

@onready var cam: Camera2D = $Camera2D
var _door_open := 0.0
var _fade := 1.0
var _can_skip := false
var _done := false


func _ready() -> void:
	Game.lock_input(&"cutscene")
	cam.position = Vector2(0, -180)
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_method(_set_door, 0.0, 1.0, 2.5)
	t.tween_callback(_reveal)
	t.tween_method(_set_fade, 1.0, 0.0, 1.5)
	t.tween_property(cam, "position:y", -HALL_HEIGHT + 180.0, pan_duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_door(v: float) -> void:
	_door_open = v
	queue_redraw()


func _set_fade(v: float) -> void:
	_fade = v
	queue_redraw()


func _reveal() -> void:
	Audio.play_music(Audio.MUSIC_SACRED_SPACE, 0.0, music_start_at)
	get_tree().create_timer(control_return_time).timeout.connect(_finish)
	get_tree().create_timer(4.0).timeout.connect(func(): _can_skip = true)


func _finish() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	Game.unlock_input(&"cutscene")
	Game.set_flag(&"saw_sacred_space")
	Flow.next()


func _unhandled_input(event: InputEvent) -> void:
	# Пропуск для отладки (в релизе решить отдельно).
	if _can_skip and OS.is_debug_build() and event.is_action_pressed(&"pause"):
		_finish()


func _draw() -> void:
	# Небо храма: холодный градиент сверху вниз.
	var bands := 24
	for i in bands:
		var y := -HALL_HEIGHT + i * HALL_HEIGHT / bands
		var c := Color("0e1424").lerp(Color("2a3550"), float(i) / bands)
		draw_rect(Rect2(-HALL_WIDTH, y, HALL_WIDTH * 2, HALL_HEIGHT / bands + 1), c)
	# Дальние колонны и арки, уходящие вверх.
	for depth in 3:
		var col := Color("1b2236").lerp(Color("4a5670"), depth / 3.0)
		var w := 18.0 + depth * 10.0
		var step := 140.0 - depth * 30.0
		var x := -HALL_WIDTH
		while x < HALL_WIDTH:
			draw_rect(Rect2(x, -HALL_HEIGHT, w, HALL_HEIGHT), col)
			var y := -200.0 - depth * 60.0
			while y > -HALL_HEIGHT:
				draw_arc(Vector2(x + step / 2.0 + w / 2.0, y), step / 2.0, PI, TAU, 16, col, 3.0)
				y -= 320.0 - depth * 40.0
			x += step
	# Тёплые окна.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 80:
		var p := Vector2(rng.randf_range(-HALL_WIDTH, HALL_WIDTH), rng.randf_range(-HALL_HEIGHT, -100))
		draw_rect(Rect2(p, Vector2(3, 5)), Color("e8b860", 0.8))
	# Пол и маленький путник у двери.
	draw_rect(Rect2(-HALL_WIDTH, 0, HALL_WIDTH * 2, 200), Color("0b0c10"))
	draw_rect(Rect2(-3, -14, 6, 14), Color("c9c2b0"))
	# Дверь (заслоняет вид, пока не открыта) и затемнение.
	if _fade > 0.0:
		draw_rect(Rect2(-HALL_WIDTH, -HALL_HEIGHT, HALL_WIDTH * 2, HALL_HEIGHT + 200), Color(0.02, 0.02, 0.03, _fade))
		var dw := 60.0 * (1.0 - _door_open)
		draw_rect(Rect2(-30, -100, dw, 100), Color("3a2a1c", _fade))
		draw_rect(Rect2(-30 + dw, -100, 60.0 - dw, 100), Color("f0e2c0", _fade * _door_open))
