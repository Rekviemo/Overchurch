extends InteractableEntity
## Камень Отзвука (печать Времени): запоминает, как путник шёл SECONDS секунд,
## потом бледный призрак повторяет этот путь и стоит в конце HOLD секунд.
## Призрак жмёт нажимные плиты (weight_plate), так что две плиты можно держать
## одному. {"type":"echo_stone","x":..,"y":..,"need":"ability:echo"?}

const SECONDS := 6.0
const HOLD := 12.0

enum S { IDLE, REC, PLAY }

var state: S = S.IDLE
var _rec: Array = []     # [pos, flip, anim]
var _t := 0.0
var _ghost: Node2D
var _sprite: AnimatedSprite2D


func setup() -> void:
	prompt_key = "prompt_echo_stone"
	super.setup()


func _need_ok() -> bool:
	return not data.has("need") or Game.check_condition(String(data["need"]))


func interact(_player: Player) -> void:
	if not _need_ok():
		var w := world()
		if w:
			w.toast(Dialogue.ui("echo_stone_silent"), 2.0)
		return
	if state == S.REC:
		_start_play()
		return
	_clear_ghost()
	state = S.REC
	_rec.clear()
	_t = 0.0
	Audio.play_sfx_id("time_break", -10.0, 1.3)


func _physics_process(delta: float) -> void:
	match state:
		S.REC:
			_t += delta
			var p := get_tree().get_first_node_in_group("player") as Player
			if p:
				var spr := p.get("_sprite") as AnimatedSprite2D
				var anim := "idle"
				var flip := p.facing < 0
				if spr:
					anim = String(spr.animation)
					flip = spr.flip_h
				_rec.append([p.global_position, flip, anim])
			if _t >= SECONDS:
				_start_play()
		S.PLAY:
			_t += delta
			var i := int(_t * 60.0)
			if _ghost and i < _rec.size():
				var r: Array = _rec[i]
				_ghost.global_position = r[0]
				if _sprite:
					_sprite.flip_h = bool(r[1])
					var a := String(r[2])
					if _sprite.sprite_frames.has_animation(a) and _sprite.animation != a:
						_sprite.play(a)
			elif _ghost and i >= _rec.size() + int(HOLD * 60.0):
				_clear_ghost()
				state = S.IDLE
			elif _ghost and _sprite and _sprite.animation != "idle":
				_sprite.play("idle")
	queue_redraw()


func _start_play() -> void:
	if _rec.is_empty():
		state = S.IDLE
		return
	state = S.PLAY
	_t = 0.0
	_ghost = Node2D.new()
	_ghost.add_to_group("echo_ghost")
	var sh := SpriteFramesLoader.load_sheet("res://assets/sprites/hero/hero.json")
	if not sh.is_empty():
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = sh["frames"]
		_sprite.centered = false
		_sprite.offset = sh["offset"]
		_sprite.modulate = Color(2.4, 2.7, 3.2, 0.55)
		_ghost.add_child(_sprite)
		_sprite.play("idle")
	room.add_child(_ghost)
	_ghost.global_position = _rec[0][0]
	Audio.play_sfx_id("keeper_vanish", -8.0, 1.2)


func _clear_ghost() -> void:
	if _ghost and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_sprite = null


func _exit_tree() -> void:
	_clear_ghost()


func _draw() -> void:
	var glow := 0.0
	if state == S.REC:
		glow = 0.5 + 0.5 * sin(_t * 10.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(-7, -22), Vector2(0, -28), Vector2(7, -22), Vector2(10, 0)]), Color("#3d3b48"))
	draw_polyline(PackedVector2Array([Vector2(-4, -6), Vector2(0, -20), Vector2(4, -6)]), Color(0.7, 0.85, 1.0, 0.4 + 0.6 * glow), 2.0)
	if state == S.REC:
		var k := 1.0 - _t / SECONDS
		draw_arc(Vector2(0, -14), 16.0, -PI * 0.5, -PI * 0.5 + TAU * k, 24, Color(0.7, 0.85, 1.0, 0.9), 2.0)
