extends RoomEntity
## Босс: Хранитель колокольни (часть I, сцена 7). Служитель, ставший частью
## механизма Колокола: кукла на цепях, которая бьёт, потому что иначе не может,
## и всё время «ведёт счёт». Весь бой построен вокруг счёта ударов, цепей и
## самого Колокола (docs/story/PART1_ORDER.md).
##
## {"type":"bell_warden","x":..,"y":..,"arena":[x0,x1] (клетки),
##  "start_x": клетка, с которой начинается встреча, "ceiling": клеток до потолка,
##  "dialogue_before":"part1_08_bell_warden_before",
##  "dialogue_after":"part1_09_bell_warden_after",
##  "bell_x":клетка, "bell_y":клетка (центр Колокола), "hp":30,
##  "sprite":"res://assets/sprites/enemies/bell_warden/bell_warden.json"?,
##  "bell_prop":"res://assets/sprites/props/bell_tower/great_bell.png"?}
##
## Ход встречи:
##  1) Путник заходит за start_x → диалог «до» (первый раз) или сразу бой.
##  2) Событие сцены boss_bell_warden_start → бой, флаг bell_warden_fight
##     (им закрыта арена: gate с "open_if": "!bell_warden_fight").
##  3) Победа → флаг bell_warden_defeated, диалог «после». В нём события
##     bell_warden_fades (Хранитель растворяется) и bell_break (Колокол
##     раскалывается; печать ломает сам диалог событием break_seal).
##
## Три фазы (по трети здоровья). Каждая атака заранее читается: замах с бликом
## на молоте, натянутые светящиеся цепи, римские цифры счёта, тень приземления.
## После каждой тяжёлой атаки есть окно для ответных ударов.
##
##  Фаза I «Счёт»:
##   • Молот — замах (блик на бойке), удар об пол и короткая волна вперёд.
##   • Звон — цепи натягиваются и светятся, Колокол качается, волны по полу
##     в обе стороны: перепрыгнуть.
##   • Шаг — идёт к путнику и бьёт молотом.
##  Фаза II «Удар. Удар. Удар.» — Колокол раскачан, всё быстрее:
##   • Счёт — над головой загораются цифры I, II, III: столько волн придёт,
##     ровно в ритме цифр.
##   • Цепной прыжок — цепи вздёргивают его под потолок, тень на полу следит
##     за путником, краснеет и замирает — через миг он обрушивается туда
##     с ударной волной и сыплется камень. Потом долго поднимается — окно.
##   • Двойной молот — удар, разворот, второй удар.
##  Фаза III «Час» — каждые несколько атак:
##   • Час — цепи поднимают его к Колоколу (недосягаем), он бьёт трижды:
##     волны идут от стен к центру, с потолка падает камень (тени).
##     После третьего удара цепи бросают его — он падает на колени
##     и несколько секунд беззащитен.

enum S { WAIT, INTRO, IDLE, WALK, SLAM_WINDUP, SLAM, TOLL_WINDUP, TOLL,
	LEAP_UP, LEAP_AIM, LEAP_LOCK, LEAP_FALL, LEAP_LAND, HOUR_UP, HOUR, HOUR_DROP,
	KNEEL, TRANSITION, STAGGER, DEBRIS, CHARGE_WINDUP, CHARGE, WALL_STUN, RESOUND, DEAD, GONE }

const SIZE := Vector2(44, 88)
## Цепи в листе bell_warden.json уходят за верх кадра: x относительно опоры.
const CHAIN_X := [-14.0, 6.0, 22.0]
const WAVE_SPEED := [5.0, 5.8, 6.5]   # U/с по фазам
const ROMAN := ["I", "II", "III", "IV"]
## Кадры листа strike: 0-1 молот за спиной, 2 взмах, 3 удар об пол, 4-5 возврат.
const F_RAISED := 1
const F_IMPACT := 3

var hp := 30
var max_hp := 30
var state: S = S.WAIT
var phase := 1
var facing := -1
var _t := 0.0
var _flash := 0.0
var _x0 := 0.0
var _x1 := 0.0
var _floor_y := 0.0      # y опоры на полу (координаты комнаты)
var _ceiling_y := 0.0
var _fade := 1.0
var _bell_pos := Vector2.ZERO
var _bell_broken := false
var _bell_sprite: Sprite2D
var _bell_swing := 0.0   # текущий угол качания
var _bell_amp := 0.0     # амплитуда (затухает)
var _bell_t := 0.0

var _history: Array[String] = []
var _since_hour := 0
var _count := 0          # счёт: сколько волн в серии
var _count_shown := 0    # сколько цифр уже горит
var _combo := 0          # оставшиеся удары двойного молота
var _lift := 0.0         # насколько поднят цепями (px вверх)
var _shadow_x := 0.0
var _hour_strikes := 0
var _hour_side := 1      # с какой стороны Колокола висит в «Часе»
var _glow := 0.0         # свечение цепей 0..1
var _bark := ""
var _bark_t := 0.0
## Таран: разгон через арену до стены, удар о стену оглушает его.
var _charge_dir := 1
## Колокол гудит после звона, тарана и падения — если путник ударит по нему
## в это время, Колокол отвечает и оглушает Хранителя (если тот рядом).
const HUM_TIME := 2.6
const RESOUND_REACH := 8.5   # U по горизонтали от Колокола
var _hum := 0.0
var _resound_ring := 0.0
var _bell_area: Area2D
var _bell_hint_shown := false

var _hit_area: Area2D
var _contact: Area2D
var _slam_area: Area2D
var _bar: CanvasLayer
var _bar_ctrl: Control
var _sprite: AnimatedSprite2D

var _rig: Node2D          # тело: спрайт и зоны; двигается оно, а не сам узел (Колокол стоит на месте)


func setup() -> void:
	max_hp = int(data.get("hp", 30))
	hp = max_hp
	var arena: Array = data.get("arena", [2, 38])
	# Границы арены в координатах комнаты (пиксели).
	_x0 = float(arena[0]) * T
	_x1 = float(int(arena[1]) + 1) * T
	_floor_y = position.y
	_ceiling_y = -float(data.get("ceiling", 18)) * T
	_bell_pos = Vector2(float(data.get("bell_x", 20)) * T + T * 0.5, float(data.get("bell_y", 5)) * T) - position
	_bell_broken = Game.has_flag(&"seal_order_broken") or Game.is_seal_broken(&"order")
	Game.set_flag(&"bell_warden_fight", false)
	_make_bell_sprite()

	_rig = Node2D.new()
	add_child(_rig)

	if Game.has_flag(&"bell_warden_defeated"):
		state = S.GONE
		queue_redraw()
		return

	# Цель для удара путника.
	_hit_area = Area2D.new()
	_hit_area.collision_layer = WorldConst.LAYER_ENEMIES
	_hit_area.collision_mask = 0
	_hit_area.monitoring = false
	_hit_area.set_meta("hit_target", self)
	_hit_area.add_child(_rect_shape(SIZE, Vector2(0, -SIZE.y * 0.5)))
	_rig.add_child(_hit_area)

	# Урон касанием (только в бою).
	_contact = Area2D.new()
	_contact.collision_layer = 0
	_contact.collision_mask = 0
	_contact.monitoring = false
	_contact.set_meta("damage", 1)
	_contact.add_child(_rect_shape(SIZE - Vector2(12, 12), Vector2(0, -SIZE.y * 0.5 + 6)))
	_rig.add_child(_contact)

	# Зона удара молотом / приземления.
	_slam_area = Area2D.new()
	_slam_area.collision_layer = 0
	_slam_area.collision_mask = 0
	_slam_area.monitoring = false
	_slam_area.set_meta("damage", 1)
	_slam_area.add_child(_rect_shape(Vector2(64, 40), Vector2(0, -20)))
	_rig.add_child(_slam_area)

	_sprite = try_sprite("idle")
	if _sprite:
		remove_child(_sprite)
		_rig.add_child(_sprite)
		_sprite.animation_finished.connect(_on_anim_finished)
	Dialogue.event_fired.connect(_on_event)
	_build_bar()
	# Колокол — цель для удара путника (см. _bell_struck).
	if not _bell_broken:
		_bell_area = Area2D.new()
		_bell_area.collision_layer = 0
		_bell_area.collision_mask = 0
		_bell_area.monitoring = false
		var bt := BellTarget.new()
		bt.warden = self
		_bell_area.add_child(bt)
		_bell_area.set_meta("hit_target", bt)
		_bell_area.add_child(_rect_shape(Vector2(96, 100), _bell_pos + Vector2(0, 6)))
		add_child(_bell_area)


func _rect_shape(size: Vector2, at: Vector2) -> CollisionShape2D:
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = at
	return col


## Позиция ног тела в координатах комнаты.
func body_pos() -> Vector2:
	return position + _rig.position


# ---------------------------------------------------------------- события сцены

func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	match String(ev.get("id", "")):
		"boss_bell_warden_start":
			_start_fight()
		"bell_warden_fades":
			var tw := create_tween()
			tw.tween_property(self, "_fade", 0.0, 1.5)
			tw.tween_callback(func() -> void: state = S.GONE)
		"bell_break":
			_bell_broken = true
			_bell_amp = 0.0
			_apply_bell_broken()
			var w := world()
			if w:
				w.shake(0.6)
			Audio.play_sfx_id("bell_break")
			queue_redraw()


func _start_fight() -> void:
	if state != S.WAIT and state != S.INTRO:
		return
	Game.set_flag(&"met_bell_warden")
	Game.set_flag(&"bell_warden_fight", true)
	_set_contact(true)
	_bar.visible = true
	if _bell_area:
		_bell_area.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES)
	_go(S.IDLE, 0.8)
	RoomMusic.boss_started("boss_bell_warden_start")


func _set_contact(on: bool) -> void:
	_contact.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES if on else 0)


func _set_active_damage(on: bool) -> void:
	_set_contact(on)
	if not on:
		_slam_area.set_deferred("collision_layer", 0)


# ---------------------------------------------------------------- поведение

func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Ускорение по фазам: фаза I — 1.0, II — 0.82, III — 0.72 от базового времени.
func _k() -> float:
	return [1.0, 0.82, 0.72][phase - 1]


func _go(s: S, t: float = 0.0) -> void:
	state = s
	_t = t
	if _sprite == null:
		queue_redraw()
		return
	_sprite.rotation = 0.0
	match s:
		S.SLAM_WINDUP, S.TOLL_WINDUP:
			_pose("strike", 0 if s == S.TOLL_WINDUP else F_RAISED)
		S.SLAM, S.TOLL, S.LEAP_LAND:
			_pose("strike", F_IMPACT)
		S.STAGGER, S.TRANSITION:
			_play("hurt")
		S.KNEEL, S.WALL_STUN, S.RESOUND:
			_pose("death", 2)
		S.CHARGE_WINDUP:
			_pose("strike", 0)
		S.CHARGE:
			_pose("strike", 2)
		S.LEAP_UP, S.HOUR_UP:
			_pose("strike", 0)
		S.IDLE, S.WALK:
			_play("idle")
	queue_redraw()


func _play(anim: String, speed: float = 1.0) -> void:
	if _sprite and _sprite.sprite_frames.has_animation(anim):
		_sprite.speed_scale = speed
		_sprite.stop()
		_sprite.play(anim)


## Держит конкретный кадр (замах, удар): так замах длится столько, сколько нужно бою.
func _pose(anim: String, frame: int) -> void:
	if _sprite and _sprite.sprite_frames.has_animation(anim):
		if _sprite.animation != anim:
			_sprite.play(anim)
		_sprite.pause()
		_sprite.frame = mini(frame, _sprite.sprite_frames.get_frame_count(anim) - 1)


func _on_anim_finished() -> void:
	if state != S.DEAD and state != S.GONE and _sprite.animation != &"death":
		_play("idle")


func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_update_bell(delta)
	match state:
		S.GONE, S.DEAD:
			queue_redraw()
			return
		S.WAIT:
			var pl := _player()
			if pl and pl.global_position.x >= float(data.get("start_x", 10)) * T and not Game.is_input_locked():
				if Game.has_flag(&"met_bell_warden"):
					_start_fight()
				else:
					state = S.INTRO
					Dialogue.start(String(data.get("dialogue_before", "part1_08_bell_warden_before")))
			return
		S.INTRO:
			return
	if Game.is_input_locked():
		return   # диалог/переход: бой замирает

	_t -= delta
	_bark_t = maxf(_bark_t - delta, 0.0)
	_glow = maxf(_glow - delta * 2.0, 0.0)
	_hum = maxf(_hum - delta, 0.0)
	_resound_ring = maxf(_resound_ring - delta, 0.0)
	if _hum > 0.0 and not _bell_hint_shown and not Game.has_flag(&"hint_bell_resound"):
		_bell_hint_shown = true
		Game.set_flag(&"hint_bell_resound")
		var hw := world()
		if hw:
			hw.toast(Dialogue.ui("hint_bell_resound"), 3.5)
	var p := _player()
	var px: float = p.global_position.x - get_parent().global_position.x if p else body_pos().x
	var dx: float = px - body_pos().x
	if state in [S.IDLE, S.WALK] and absf(dx) > 4.0:
		facing = 1 if dx > 0.0 else -1

	match state:
		S.IDLE:
			if _t <= 0.0:
				_choose_attack(absf(dx))
		S.WALK:
			_rig.position.x += facing * [1.4, 2.0, 2.4][phase - 1] * U * delta
			_clamp_to_arena()
			if _t <= 0.0 or absf(dx) < 56.0:
				_go(S.SLAM_WINDUP, 0.65 * _k())
		S.SLAM_WINDUP:
			_glow = 0.0
			if _sprite:
				# Последняя треть замаха — дрожь: «сейчас ударит».
				_sprite.position.x = sin(_t * 70.0) * 1.2 if _t < 0.25 else 0.0
			if _t <= 0.0:
				if _sprite:
					_sprite.position.x = 0.0
				_do_slam()
		S.SLAM:
			if _t <= 0.0:
				_slam_area.set_deferred("collision_layer", 0)
				if _combo > 0:
					_combo -= 1
					facing = 1 if dx > 0.0 else -1
					_go(S.SLAM_WINDUP, 0.45 * _k())
				else:
					# Окно для ответа: молот в полу, он вытаскивает его.
					_play("strike", 1.0)
					if _sprite:
						_sprite.frame = 4
					_go_keep_anim(S.IDLE, 0.75 * _k())
		S.TOLL_WINDUP:
			_glow = 1.0
			# Счёт: цифры загораются по одной.
			var shown := _count - int(ceilf(_t / _beat()))
			_count_shown = clampi(shown, 0, _count)
			if _t <= 0.0:
				_count_shown = _count
				_do_toll()
		S.TOLL:
			if _t <= 0.0:
				if _count > 0:
					_do_toll()
				else:
					_count_shown = 0
					_hum = HUM_TIME
					_go(S.IDLE, 0.7 * _k())
		S.LEAP_UP:
			_lift = lerpf(_lift, 340.0, 1.0 - exp(-delta * 7.0))
			_rig.position.y = -_lift
			if _t <= 0.0:
				_shadow_x = body_pos().x
				_go(S.LEAP_AIM, 1.0 * _k())
		S.LEAP_AIM:
			# Тень на полу догоняет путника, но не мгновенно.
			_shadow_x = move_toward(_shadow_x, clampf(px, _x0 + 30.0, _x1 - 30.0), 7.0 * U * delta)
			_rig.position.x = _shadow_x - position.x
			if _t <= 0.0:
				Audio.play_sfx_id("bell_bearer_windup")
				_go(S.LEAP_LOCK, 0.42)
		S.LEAP_LOCK:
			if _t <= 0.0:
				_go(S.LEAP_FALL, 0.0)
		S.LEAP_FALL:
			_lift = maxf(_lift - 1400.0 * delta, 0.0)
			_rig.position.y = -_lift
			if _lift <= 0.0:
				_do_land()
		S.LEAP_LAND:
			if _t <= 0.0:
				_slam_area.set_deferred("collision_layer", 0)
				_go(S.IDLE, 0.3)
		S.HOUR_UP:
			# Висит сбоку от Колокола, над краем деревянного уступа: с уступа до него
			# можно допрыгнуть — риск ради лишних ударов.
			var target := _bell_pos + position + Vector2(_hour_side * 72.0, 108.0)
			facing = -_hour_side
			_rig.position.x = move_toward(_rig.position.x, target.x - position.x, 300.0 * delta)
			_lift = move_toward(_lift, position.y - target.y, 260.0 * delta)
			_rig.position.y = -_lift
			if _sprite:
				_sprite.rotation = sin(_bell_t * 2.0) * 0.08
			if _t <= 0.0 and absf(_rig.position.x - (target.x - position.x)) < 2.0:
				_hour_strikes = 3
				_count = 3
				_count_shown = 0
				_set_contact(true)
				_go(S.HOUR, 0.6)
		S.HOUR:
			if _sprite:
				_sprite.rotation = sin(_bell_t * 2.0) * 0.08
			_glow = 1.0
			if _t <= 0.0:
				if _hour_strikes > 0:
					_hour_strike()
				else:
					_go(S.HOUR_DROP, 0.0)
					Audio.play_sfx_id("door_unbolt")
		S.HOUR_DROP:
			_lift = maxf(_lift - 900.0 * delta, 0.0)
			_rig.position.y = -_lift
			if _lift <= 0.0:
				var w := world()
				if w:
					w.shake(0.35)
				Audio.play_sfx_id("hammer_slam")
				_dust_at(body_pos())
				_count_shown = 0
				_go(S.KNEEL, 2.6)
				_set_contact(false)
		S.KNEEL:
			if _t <= 0.0:
				_set_contact(true)
				_go(S.IDLE, 0.4)
		S.TRANSITION:
			if _t <= 0.0:
				_set_contact(true)
				_go(S.IDLE, 0.3)
		S.DEBRIS:
			if _t <= 0.0:
				_go(S.IDLE, 0.6)
		S.STAGGER:
			if _t <= 0.0:
				_go(S.IDLE, 0.3)
		S.CHARGE_WINDUP:
			# Роет пол, цепи оттянуты назад: «сейчас пойдёт».
			_glow = 0.6
			if _sprite:
				_sprite.position.x = sin(_t * 60.0) * 1.0
				_sprite.rotation = -0.12 * _charge_dir
			if int(_t * 10.0) % 3 == 0:
				_dust_at(body_pos() + Vector2(-_charge_dir * 14.0, 0))
			if _t <= 0.0:
				if _sprite:
					_sprite.position.x = 0.0
				Audio.play_sfx_id("bell_bearer_attack")
				_go(S.CHARGE, 0.0)
		S.CHARGE:
			facing = _charge_dir
			_rig.position.x += _charge_dir * [10.0, 11.5, 12.5][phase - 1] * U * delta
			if _sprite:
				_sprite.rotation = 0.18 * _charge_dir
			var half := SIZE.x * 0.5
			var hit_wall := (_charge_dir > 0 and body_pos().x >= _x1 - half) or (_charge_dir < 0 and body_pos().x <= _x0 + half)
			_clamp_to_arena()
			if int(_bell_t * 20.0) % 2 == 0:
				_dust_at(body_pos() + Vector2(-_charge_dir * 18.0, 0))
			if hit_wall:
				_wall_crash()
		S.WALL_STUN:
			if _t <= 0.0:
				_set_contact(true)
				_go(S.IDLE, 0.35)
		S.RESOUND:
			if _sprite:
				_sprite.position.x = sin(_bell_t * 40.0) * 1.5 * clampf(_t, 0.0, 1.0)
			if _t <= 0.0:
				if _sprite:
					_sprite.position.x = 0.0
				_set_contact(true)
				_go(S.IDLE, 0.3)
	queue_redraw()


## Таран упёрся в стену: башня вздрагивает, сверху камни, Колокол гудит.
func _wall_crash() -> void:
	if _sprite:
		_sprite.rotation = 0.0
	_set_contact(false)
	var w := world()
	if w:
		w.shake(0.5)
	Audio.play_sfx_id("hammer_slam")
	Audio.play_sfx_id("bell_toll", -10.0)
	_ring_bell(0.06)
	_dust_at(body_pos() + Vector2(_charge_dir * SIZE.x * 0.5, -30))
	# Камень — подальше от него: окно у стены для ответа не должно быть ловушкой.
	if phase >= 2:
		var xs: Array[float] = [body_pos().x - _charge_dir * randf_range(230.0, 300.0)]
		_rubble(xs, 0.45)
	_hum = HUM_TIME
	_go(S.WALL_STUN, 1.5 * _k())


## Путник ударил по Колоколу. Гудящий Колокол отвечает: звон оглушает
## Хранителя, если тот рядом и на полу. Молчащий — глухо стукнет.
func _bell_struck() -> void:
	if state in [S.WAIT, S.INTRO, S.DEAD, S.GONE, S.TRANSITION] or _bell_broken:
		return
	if _hum <= 0.0:
		_ring_bell(0.02)
		return
	_hum = 0.0
	_resound_ring = 0.9
	_ring_bell(0.14)
	Audio.play_sfx_id("bell_toll", 2.0)
	var w := world()
	if w:
		w.shake(0.3)
		w.flash_screen(Color(1, 0.95, 0.8, 0.3), 0.25)
	var near := absf(body_pos().x - (position.x + _bell_pos.x)) <= RESOUND_REACH * U
	var grounded := _lift <= 1.0 and state not in [S.LEAP_UP, S.LEAP_AIM, S.LEAP_LOCK, S.LEAP_FALL, S.HOUR_UP, S.HOUR, S.HOUR_DROP]
	if near and grounded:
		_slam_area.set_deferred("collision_layer", 0)
		_set_contact(false)
		_combo = 0
		_count = 0
		_count_shown = 0
		hp -= 2
		_flash = 0.2
		if _bar_ctrl:
			_bar_ctrl.queue_redraw()
		if hp <= 0:
			_defeat()
			return
		_bark = Dialogue.ui("bw_bark_resound")
		_bark_t = 1.6
		_go(S.RESOUND, 2.4)
		var want := 3 if hp <= int(max_hp / 3.0) else (2 if hp <= int(max_hp * 2.0 / 3.0) else 1)
		if want > phase:
			_change_phase(want)


func _go_keep_anim(s: S, t: float) -> void:
	state = s
	_t = t


func _beat() -> float:
	return 0.42 * _k()


func _clamp_to_arena() -> void:
	var half := SIZE.x * 0.5
	_rig.position.x = clampf(_rig.position.x, _x0 + half - position.x, _x1 - half - position.x)


## Выбор атаки: по фазе и расстоянию, без трёх одинаковых подряд.
func _choose_attack(dist: float) -> void:
	var close := dist < 80.0
	var options: Dictionary = {}
	match phase:
		1:
			options = {"slam": 5, "toll": 3, "charge": 2} if close else {"charge": 5, "toll": 3, "walk": 2}
		_:
			if close:
				options = {"combo": 4, "count": 3, "leap": 2, "charge": 2}
			else:
				options = {"leap": 3, "count": 3, "charge": 4}
	if phase == 3 and _since_hour >= 2:
		_since_hour = 0
		_begin_hour()
		return
	if _history.size() >= 2 and _history[-1] == _history[-2]:
		options.erase(_history[-1])
	var total := 0
	for k in options:
		total += int(options[k])
	var roll := randi() % maxi(total, 1)
	var a := ""
	for k in options:
		roll -= int(options[k])
		if roll < 0:
			a = String(k)
			break
	_history.append(a)
	if _history.size() > 4:
		_history.pop_front()
	_since_hour += 1
	match a:
		"walk":
			_go(S.WALK, 1.6)
		"slam":
			_combo = 0
			_go(S.SLAM_WINDUP, 0.65 * _k())
		"combo":
			_combo = 1
			_go(S.SLAM_WINDUP, 0.55 * _k())
		"toll":
			_count = 1
			_count_shown = 0
			_go(S.TOLL_WINDUP, 0.8 * _k())
		"count":
			_count = 2 + (randi() % 2)
			_count_shown = 0
			_go(S.TOLL_WINDUP, _count * _beat() + 0.25)
		"leap":
			Audio.play_sfx_id("door_creak", -4.0)
			_set_contact(false)
			_go(S.LEAP_UP, 0.55)
		"charge":
			# Разгон к дальней от него стене, через путника.
			var p := _player()
			var px: float = p.global_position.x - get_parent().global_position.x if p else (_x0 + _x1) * 0.5
			_charge_dir = 1 if px > body_pos().x else -1
			if absf(px - body_pos().x) < 40.0:
				_charge_dir = 1 if body_pos().x < (_x0 + _x1) * 0.5 else -1
			facing = _charge_dir
			Audio.play_sfx_id("bell_bearer_windup")
			_go(S.CHARGE_WINDUP, 0.8 * _k())


func _do_slam() -> void:
	_slam_area.position = Vector2(facing * 44.0, 0)
	_slam_area.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES)
	var w := world()
	if w:
		w.shake(0.2)
	Audio.play_sfx_id("hammer_slam")
	_spawn_wave(body_pos() + Vector2(facing * SIZE.x * 0.5, 0), facing, 0.6)
	_dust_at(body_pos() + Vector2(facing * 44.0, 0))
	_go(S.SLAM, 0.2)


func _do_toll() -> void:
	_count -= 1
	var w := world()
	if w:
		w.shake(0.25)
	Audio.play_sfx_id("bell_toll")
	_ring_bell(0.05 if phase == 1 else 0.08)
	_spawn_wave(body_pos() + Vector2(-SIZE.x * 0.5, 0), -1, 1.0)
	_spawn_wave(body_pos() + Vector2(SIZE.x * 0.5, 0), 1, 1.0)
	if _sprite:
		_pose("strike", F_IMPACT)
	# Между волнами серии — не меньше полного прыжка (~0.7 с), чтобы каждую можно
	# было перепрыгнуть, не попадая в ритм «короткими подскоками».
	_go_keep_anim(S.TOLL, 0.82 if phase < 3 else 0.76)


func _do_land() -> void:
	_rig.position.y = 0.0
	_lift = 0.0
	_set_contact(true)
	_slam_area.position = Vector2.ZERO
	(_slam_area.get_child(0) as CollisionShape2D).shape.size = Vector2(80, 40)
	_slam_area.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES)
	var w := world()
	if w:
		w.shake(0.45)
	Audio.play_sfx_id("hammer_slam")
	_dust_at(body_pos())
	for d in [-1, 1]:
		_spawn_wave(body_pos() + Vector2(d * SIZE.x * 0.5, 0), d, 0.45)
	# Сверху сыплется камень — в стороне от места падения, путник видит тени.
	_rubble([body_pos().x + randf_range(70.0, 140.0) * (1 if randf() < 0.5 else -1)], 0.5)
	_hum = HUM_TIME * 0.8
	_go(S.LEAP_LAND, 1.1 * _k())
	(_slam_area.get_child(0) as CollisionShape2D).set_deferred("shape", _slam_shape_default())


func _slam_shape_default() -> RectangleShape2D:
	var sh := RectangleShape2D.new()
	sh.size = Vector2(64, 40)
	return sh


func _begin_hour() -> void:
	_set_contact(false)   # поднимаясь, проходит сквозь путника — это не удар
	_hour_side = -_hour_side
	Audio.play_sfx_id("door_creak", -2.0)
	_history.clear()
	_go(S.HOUR_UP, 0.8)


## Удар часа: Колокол бьёт, волны идут от стен к центру, сверху камни.
func _hour_strike() -> void:
	_hour_strikes -= 1
	_count_shown = 3 - _hour_strikes
	if _sprite:
		_pose("strike", 2)
	var w := world()
	if w:
		w.shake(0.35)
	Audio.play_sfx_id("bell_toll")
	_ring_bell(0.12)
	var floor_y := position.y
	_spawn_wave(Vector2(_x0 + 10.0, floor_y), 1, 1.6)
	_spawn_wave(Vector2(_x1 - 10.0, floor_y), -1, 1.6)
	var p := _player()
	var xs: Array[float] = []
	if p:
		xs.append(p.global_position.x - get_parent().global_position.x)
	xs.append(randf_range(_x0 + 24.0, _x1 - 24.0))
	_rubble(xs, 0.75)
	_go_keep_anim(S.HOUR, 1.25)


func _spawn_wave(at: Vector2, dir: int, scale_len: float) -> void:
	var wave := Wave.new()
	wave.position = at
	wave.dir = dir
	wave.speed = WAVE_SPEED[phase - 1] * U
	wave.life = 3.0 * scale_len
	wave.min_x = _x0
	wave.max_x = _x1
	get_parent().add_child(wave)


func _rubble(xs: Array[float], delay: float) -> void:
	for i in xs.size():
		var r := Rubble.new()
		r.position = Vector2(clampf(xs[i], _x0 + 16.0, _x1 - 16.0), position.y)
		r.ceiling_y = position.y + _ceiling_y
		r.delay = delay + i * 0.22
		get_parent().add_child(r)


func _do_debris() -> void:
	var p := _player()
	var xs: Array[float] = []
	if p:
		xs.append(p.global_position.x - get_parent().global_position.x)
	for i in 3:
		xs.append(randf_range(_x0 + 24.0, _x1 - 24.0))
	_rubble(xs, 0.7)
	var w := world()
	if w:
		w.shake(0.3)
	_go(S.DEBRIS, 1.6)


func _dust_at(at: Vector2) -> void:
	var d := Player.Dust.new()
	d.position = at
	d.strength = 1.0
	get_parent().add_child(d)


func _ring_bell(amp: float) -> void:
	_bell_amp = maxf(_bell_amp, amp)


func _update_bell(delta: float) -> void:
	_bell_t += delta
	var floor_amp := 0.0
	if state not in [S.WAIT, S.INTRO, S.DEAD, S.GONE] and phase >= 2 and not _bell_broken:
		floor_amp = 0.03   # со второй фазы Колокол раскачан и не успокаивается
	_bell_amp = maxf(_bell_amp - delta * 0.03, floor_amp)
	_bell_swing = sin(_bell_t * 2.4) * _bell_amp
	if _bell_sprite and not _bell_broken:
		_bell_sprite.rotation = _bell_swing


func is_armored() -> bool:
	return true


func take_hit(amount: int, _from_pos: Vector2) -> void:
	if state in [S.WAIT, S.INTRO, S.DEAD, S.GONE, S.TRANSITION, S.LEAP_UP, S.LEAP_AIM, S.LEAP_LOCK, S.HOUR_UP]:
		return
	hp -= amount
	_flash = 0.1
	if _bar_ctrl:
		_bar_ctrl.queue_redraw()
	if hp <= 0:
		_defeat()
		return
	var want := 3 if hp <= int(max_hp / 3.0) else (2 if hp <= int(max_hp * 2.0 / 3.0) else 1)
	if want > phase:
		_change_phase(want)


func _change_phase(to: int) -> void:
	phase = to
	_combo = 0
	_count = 0
	_count_shown = 0
	_history.clear()
	_since_hour = 2   # третья фаза начинается с «Часа»
	_slam_area.set_deferred("collision_layer", 0)
	_lift = 0.0
	_rig.position.y = 0.0
	if _sprite:
		_sprite.rotation = 0.0
		_sprite.position.x = 0.0
	_bark = Dialogue.ui("bw_bark_phase%d" % to)
	_bark_t = 2.0
	_ring_bell(0.12)
	Audio.play_sfx_id("bell_toll")
	var w := world()
	if w:
		w.shake(0.5)
		w.flash_screen(Color(1, 0.95, 0.8, 0.35), 0.4)
	_go(S.TRANSITION, 1.3)


func _defeat() -> void:
	state = S.DEAD
	_set_active_damage(false)
	_hum = 0.0
	if _bell_area:
		_bell_area.set_deferred("collision_layer", 0)
	_bar.visible = false
	_count_shown = 0
	Game.set_flag(&"bell_warden_fight", false)
	Game.set_flag(&"bell_warden_defeated")
	for n in get_parent().get_children():
		if n is Wave or n is Rubble:
			n.queue_free()
	# Если победили в воздухе — тело опускается на пол.
	if _lift > 0.0:
		var tw := create_tween()
		tw.tween_property(_rig, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_lift = 0.0
	if _sprite:
		_sprite.rotation = 0.0
	_play("death")
	await get_tree().create_timer(1.0).timeout
	Dialogue.start(String(data.get("dialogue_after", "part1_09_bell_warden_after")))


# ---------------------------------------------------------------- полоса здоровья

func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.layer = 6
	_bar.visible = false
	add_child(_bar)
	_bar_ctrl = Control.new()
	_bar_ctrl.position = Vector2(120, 330)
	_bar_ctrl.size = Vector2(400, 20)
	_bar_ctrl.draw.connect(_draw_bar)
	_bar.add_child(_bar_ctrl)
	Game.ui_visibility_changed.connect(func(hidden: bool) -> void: _bar_ctrl.visible = not hidden)


func _draw_bar() -> void:
	var font := ThemeDB.fallback_font
	_bar_ctrl.draw_string(font, Vector2(0, 0), Dialogue.speaker_name("bell_warden"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#d8c8a0"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color(0.05, 0.05, 0.07, 0.85))
	var k := clampf(float(hp) / max_hp, 0.0, 1.0)
	_bar_ctrl.draw_rect(Rect2(1, 5, 398 * k, 4), Color("#8a2f35"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color("#b89b5e"), false, 1.0)


# ---------------------------------------------------------------- графика

func _draw() -> void:
	_draw_bell()
	if state == S.GONE or _fade <= 0.0:
		if _sprite:
			_sprite.visible = false
		return
	var o := _rig.position
	_draw_shadow()
	if _sprite:
		_sprite.scale.x = float(facing)
		var tint := Color(1, 1, 1, _fade)
		if state == S.KNEEL:
			tint = Color(0.75, 0.72, 0.8, _fade)
		_sprite.modulate = Color(3, 3, 3, _fade) if _flash > 0.0 else tint
		var top := o.y - float(_sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_height()) + 2.0
		var chain_c := Color(0.05, 0.047, 0.067, _fade).lerp(Color(1.0, 0.8, 0.4, _fade), _glow * (0.6 + 0.4 * sin(_bell_t * 30.0)))
		var jitter := sin(_bell_t * 50.0) * 1.5 * _glow
		for cx in CHAIN_X:
			var x: float = o.x + cx * facing
			var slack := 0.0 if state in [S.LEAP_UP, S.LEAP_AIM, S.LEAP_LOCK, S.HOUR_UP, S.HOUR] else 1.0
			# Обрыв цепей при падении после «Часа» — цепи провисают.
			if state == S.KNEEL:
				draw_line(Vector2(x, top), Vector2(x + 6.0 * facing, top - 60.0), chain_c, 3.0)
				continue
			draw_line(Vector2(x + jitter * slack, top), Vector2(x, top - 420.0), chain_c, 3.0)
		_draw_glint(o)
		_draw_count(o + Vector2(0, -SIZE.y - 28.0))
		_draw_bark(o + Vector2(0, -SIZE.y - 46.0))
		return
	var a := _fade
	var robe := Color(0.32, 0.30, 0.36, a) if _flash <= 0.0 else Color(1, 0.95, 0.85, a)
	draw_rect(Rect2(o + Vector2(-SIZE.x * 0.5, -SIZE.y * 0.82), Vector2(SIZE.x, SIZE.y * 0.82)), robe)
	draw_circle(o + Vector2(facing * 4, -SIZE.y * 0.86), 9, Color(0.22, 0.2, 0.24, a))
	_draw_glint(o)
	_draw_count(o + Vector2(0, -SIZE.y - 28.0))
	_draw_bark(o + Vector2(0, -SIZE.y - 46.0))


## Блик на бойке молота в замахе — главный сигнал «сейчас ударит».
func _draw_glint(o: Vector2) -> void:
	if state != S.SLAM_WINDUP:
		return
	var k := clampf(1.0 - _t / 0.4, 0.0, 1.0)
	var c := o + Vector2(-facing * 30.0, -SIZE.y - 2.0)
	var r := 3.0 + 5.0 * k
	var col := Color(1.0, 0.95, 0.7, 0.5 + 0.5 * k)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), col, 2.0)
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), col, 2.0)
	draw_circle(c, 1.5 + k, col)


## Тень на полу: где он приземлится. Краснеет, когда место выбрано.
func _draw_shadow() -> void:
	if state not in [S.LEAP_AIM, S.LEAP_LOCK, S.LEAP_FALL]:
		return
	var x := _shadow_x - position.x
	var w := 38.0
	var col := Color(0, 0, 0, 0.45)
	if state != S.LEAP_AIM:
		col = Color(0.75, 0.12, 0.1, 0.55 + 0.35 * sin(_bell_t * 40.0))
		w = 44.0
	draw_set_transform(Vector2(x, -2.0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, w, col)
	draw_set_transform(Vector2.ZERO)
	if state == S.LEAP_LOCK:
		draw_line(Vector2(x, -4.0), Vector2(x, -300.0), Color(0.8, 0.2, 0.15, 0.25), 2.0)


## Счёт: римские цифры над головой (или над Колоколом в «Часе»).
func _draw_count(at: Vector2) -> void:
	if _count_shown <= 0:
		return
	var font := ThemeDB.fallback_font
	var n := mini(_count_shown, ROMAN.size())
	var text := ""
	for i in n:
		text += ("·" if i > 0 else "") + ROMAN[i]
	if state == S.HOUR:
		at = _bell_pos + Vector2(0, -78.0)
	var col := Color(1.0, 0.85, 0.45, _fade)
	var size := 14
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0.05, 0.04, 0.03, 0.9 * _fade))
	draw_string(font, at + Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_bark(at: Vector2) -> void:
	if _bark_t <= 0.0 or _bark == "":
		return
	var font := ThemeDB.fallback_font
	var a := clampf(_bark_t, 0.0, 1.0) * _fade
	var w := font.get_string_size(_bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string_outline(font, at + Vector2(-w * 0.5, 0), _bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0.05, 0.04, 0.03, 0.9 * a))
	draw_string(font, at + Vector2(-w * 0.5, 0), _bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.86, 0.72, a))


func _make_bell_sprite() -> void:
	var path := String(data.get("bell_prop", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	_bell_sprite = Sprite2D.new()
	_bell_sprite.texture = load(path)
	# Опора качания — верх Колокола (подвес), а не центр.
	var hh := _bell_sprite.texture.get_height() * 0.5
	_bell_sprite.offset = Vector2(0, hh)
	_bell_sprite.position = _bell_pos - Vector2(0, hh)
	_bell_sprite.z_index = -1
	add_child(_bell_sprite)
	if _bell_broken:
		_apply_bell_broken()


func _apply_bell_broken() -> void:
	if not _bell_sprite:
		return
	# Расколотый Колокол: темнеет, оседает и кренится.
	_bell_sprite.modulate = Color(0.55, 0.5, 0.45)
	_bell_sprite.rotation = 0.12
	_bell_sprite.position = _bell_pos - Vector2(0, _bell_sprite.texture.get_height() * 0.5) + Vector2(6, 10)


func _draw_bell() -> void:
	if (_hum > 0.0 or _resound_ring > 0.0) and not _bell_broken:
		var bc := _bell_pos + Vector2(0, 10)
		if _hum > 0.0:
			# Гудит: золотое свечение и дрожащие кольца — «ударь меня».
			var k := clampf(_hum / HUM_TIME, 0.0, 1.0)
			var pulse := 0.5 + 0.5 * sin(_bell_t * 12.0)
			draw_circle(bc, 70.0, Color(1.0, 0.85, 0.45, (0.10 + 0.08 * pulse) * k))
			for i in 2:
				var r := 58.0 + fmod(_bell_t * 40.0 + i * 20.0, 40.0)
				draw_arc(bc, r, 0.0, TAU, 36, Color(1.0, 0.9, 0.6, 0.35 * k * (1.0 - (r - 58.0) / 40.0)), 1.5)
		if _resound_ring > 0.0:
			var q := 1.0 - _resound_ring / 0.9
			var rr := 40.0 + q * RESOUND_REACH * U
			draw_arc(bc, rr, 0.0, TAU, 64, Color(1.0, 0.95, 0.75, 0.8 * (1.0 - q)), 3.0)
	if _bell_sprite:
		var top := _bell_sprite.position
		draw_line(top, top + Vector2(0, -200), Color("#2a2622"), 3.0)
		if _bell_broken:
			var c0 := _bell_sprite.position + Vector2(0, _bell_sprite.texture.get_height() * 0.5)
			draw_polyline(PackedVector2Array([c0 + Vector2(-4, -50), c0 + Vector2(4, -20), c0 + Vector2(-2, 10), c0 + Vector2(6, 50)]), Color(0.05, 0.04, 0.03), 2.0)
		return
	var c := _bell_pos
	var col := Color("#8a7346") if not _bell_broken else Color("#4a4034")
	var pts := PackedVector2Array([
		c + Vector2(-22, -40), c + Vector2(22, -40), c + Vector2(30, 0),
		c + Vector2(44, 22), c + Vector2(-44, 22), c + Vector2(-30, 0)])
	if not _bell_broken:
		draw_colored_polygon(pts, col)
		draw_line(c + Vector2(0, -40), c + Vector2(0, -90), Color("#3a3530"), 3.0)
		var hint := Color(0.1, 0.08, 0.06, 0.5)
		draw_polyline(PackedVector2Array([c + Vector2(30, 0), c + Vector2(24, 8), c + Vector2(28, 14)]), hint, 1.0)
	else:
		# Расколотый Колокол: две половины лежат криво.
		var left := PackedVector2Array([pts[0], c + Vector2(-2, -40), c + Vector2(4, 22), pts[4], pts[5]])
		var right := PackedVector2Array([c + Vector2(2, -40), pts[1], pts[2], pts[3], c + Vector2(8, 22)])
		draw_colored_polygon(left, col)
		draw_set_transform(Vector2(6, 8), 0.08)
		draw_colored_polygon(right, col)
		draw_set_transform(Vector2.ZERO, 0.0)


# ---------------------------------------------------------------- снаряды

## Звуковая волна по полу: путник должен её перепрыгнуть.
class Wave extends Area2D:
	var dir := 1
	var speed := 160.0
	var life := 3.0
	var min_x := -INF
	var max_x := INF
	var _age := 0.0

	func _ready() -> void:
		collision_layer = WorldConst.LAYER_ENEMIES
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14, 18)
		var col := CollisionShape2D.new()
		col.shape = shape
		col.position = Vector2(0, -9)
		add_child(col)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		_age += delta
		position.x += dir * speed * delta
		if _age >= life or position.x < min_x or position.x > max_x:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := clampf(1.0 - _age / life, 0.2, 1.0)
		var c := Color(0.95, 0.85, 0.55, 0.85 * a)
		for i in 3:
			draw_arc(Vector2(-dir * i * 5, 0), 10.0 + i * 3, PI, TAU, 10, c, 2.0)


## Камень с потолка: тень-предупреждение, потом падение.
class Rubble extends Area2D:
	var delay := 0.8
	var ceiling_y := -300.0
	var _y := 0.0
	var _vy := 0.0
	var _falling := false
	var _done := 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		set_meta("damage", 1)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18, 18)
		var col := CollisionShape2D.new()
		col.shape = shape
		add_child(col)
		_y = ceiling_y - position.y
		(get_child(0) as Node2D).position = Vector2(0, _y)

	func _physics_process(delta: float) -> void:
		if Game.is_input_locked():
			return
		if _done > 0.0:
			_done -= delta
			if _done <= 0.0:
				queue_free()
			queue_redraw()
			return
		delay -= delta
		if delay <= 0.0 and not _falling:
			_falling = true
			collision_layer = WorldConst.LAYER_ENEMIES
		if _falling:
			_vy += 900.0 * delta
			_y += _vy * delta
			if _y >= -9.0:
				_y = -9.0
				_done = 0.25
				collision_layer = 0
		(get_child(0) as Node2D).position = Vector2(0, _y)
		queue_redraw()

	func _draw() -> void:
		var shadow := clampf(1.0 - delay, 0.15, 0.6)
		if _done <= 0.0:
			draw_rect(Rect2(-10, -2, 20, 3), Color(0, 0, 0, shadow))
		draw_rect(Rect2(-9, _y - 9, 18, 18), Color("#5a5650"))
		draw_rect(Rect2(-9, _y - 9, 18, 3), Color("#77736a"))


## Колокол как цель удара: передаёт удар Хранителю.
class BellTarget extends Node2D:
	var warden: Node = null

	func is_armored() -> bool:
		return true

	func take_hit(_amount: int, _from_pos: Vector2) -> void:
		if is_instance_valid(warden):
			warden._bell_struck()
