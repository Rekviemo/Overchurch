class_name BossBase
extends RoomEntity
## Общая основа боссов (часть II и дальше; Хранитель колокольни написан
## отдельно и работает сам). Берёт на себя ход встречи:
##
##  1) путник проходит "start_x" → первый раз диалог "dialogue_before",
##     потом бой начинается сразу;
##  2) событие сцены "start_event" (например boss_archivist_start) → бой,
##     флаг "<flag>_fight" на время боя (им закрывают арену: gate с
##     "open_if": "!<flag>_fight");
##  3) здоровье 0 → флаг "<flag>_defeated", через секунду диалог
##     "dialogue_after"; событие сцены "fade_event" (если задано) растворяет
##     босса. Повторно побеждённый босс не появляется.
##
## Общие поля JSON: "flag", "hp", "start_x", "arena": [x0, x1] (клетки),
## "dialogue_before", "dialogue_after", "start_event", "fade_event",
## "speaker" (ключ speakers.json для полосы здоровья), "sprite".
##
## Подкласс переопределяет: _boss_setup(), _fight(delta), _on_phase2(),
## _boss_draw(), _hurtbox_size(). Состояние боя — в подклассе.

enum Stage { WAIT, INTRO, FIGHT, DEAD, GONE }

var stage: Stage = Stage.WAIT
var hp := 20
var max_hp := 20
var phase2 := false
## Номер фазы (1..phase_count). phase2 = phase >= 2 — для старого кода.
var phase := 1
var invulnerable := false
var fade := 1.0
var flash := 0.0
var arena_x0 := 0.0
var arena_x1 := 0.0
var sprite: AnimatedSprite2D

var _hit_area: Area2D
var _contact: Area2D
var _bar: CanvasLayer
var _bar_ctrl: Control
var _flag := ""
var _bark := ""
var _bark_t := 0.0


func setup() -> void:
	_flag = String(data.get("flag", entity_id()))
	max_hp = Game.boss_hp(int(data.get("hp", 20)))
	hp = max_hp
	var arena: Array = data.get("arena", [2, 37])
	arena_x0 = float(arena[0]) * T
	arena_x1 = float(int(arena[1]) + 1) * T
	Game.set_flag(StringName(_flag + "_fight"), false)
	if Game.has_flag(StringName(_flag + "_defeated")):
		stage = Stage.GONE
		_boss_setup()
		queue_redraw()
		return

	var size := _hurtbox_size()
	_hit_area = Area2D.new()
	_hit_area.collision_layer = WorldConst.LAYER_ENEMIES
	_hit_area.collision_mask = 0
	_hit_area.monitoring = false
	_hit_area.set_meta("hit_target", self)
	_hit_area.add_child(rect_shape(size, Vector2(0, -size.y * 0.5)))
	add_child(_hit_area)

	_contact = Area2D.new()
	_contact.collision_layer = 0
	_contact.collision_mask = 0
	_contact.monitoring = false
	_contact.set_meta("damage", 1)
	_contact.add_child(rect_shape(size - Vector2(10, 10), Vector2(0, -size.y * 0.5 + 5)))
	add_child(_contact)

	sprite = try_sprite("idle")
	if sprite:
		sprite.animation_finished.connect(_on_anim_finished)
	Dialogue.event_fired.connect(_on_event)
	Dialogue.line_shown.connect(_on_line_shown)
	_build_bar()
	_boss_setup()


# ---------------------------------------------------------------- для подклассов

func _boss_setup() -> void:
	pass


func _fight(_delta: float) -> void:
	pass


func _on_phase2() -> void:
	pass


## Сколько фаз у босса: 2 — граница на половине здоровья, 3 — на третях.
func _phase_count() -> int:
	return 2


## Смена фазы (n = 2, 3). По умолчанию — старый _on_phase2().
func _on_phase(n: int) -> void:
	if n == 2:
		_on_phase2()


## Короткая реплика над головой босса во время боя (ключ ui.json).
func bark(key: String, seconds: float = 2.2) -> void:
	_bark = Dialogue.ui(key)
	_bark_t = seconds


func _boss_draw() -> void:
	pass


func _hurtbox_size() -> Vector2:
	return Vector2(40, 80)


## Неуязвимый босс звенит при ударе (искры и звук «брони»).
func is_armored() -> bool:
	return invulnerable


func is_gone() -> bool:
	return stage == Stage.GONE


func player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func shake(t: float) -> void:
	var w := world()
	if w:
		w.shake(t)


func rect_shape(size: Vector2, at: Vector2) -> CollisionShape2D:
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = at
	return col


func play(anim: String, speed: float = 1.0) -> void:
	if sprite and sprite.sprite_frames.has_animation(anim):
		sprite.speed_scale = speed
		sprite.stop()
		sprite.play(anim)


## Разовые анимации (cast, hurt...) возвращаются в idle; «конечные»
## (death, sit_quiet, vanish) остаются на последнем кадре.
func _hold_anim(anim: String) -> bool:
	return anim in ["death", "sit_quiet", "vanish"]


func _on_anim_finished() -> void:
	if sprite == null or _hold_anim(String(sprite.animation)):
		return
	if stage == Stage.DEAD or stage == Stage.GONE:
		return
	play("idle")


## В диалоге босс «говорит», если у листа есть анимация talk.
func _on_line_shown(line: Dictionary, _choices: Array) -> void:
	if sprite == null or stage == Stage.DEAD or stage == Stage.GONE or stage == Stage.FIGHT:
		return
	if not sprite.sprite_frames.has_animation("talk") or _hold_anim(String(sprite.animation)):
		return
	var speaking := String(line.get("speaker", "")) == String(data.get("speaker", _flag))
	var want := "talk" if speaking else "idle"
	if String(sprite.animation) != want:
		play(want)


## Снаряды и эффекты кладём в комнату, чтобы они не двигались вместе с боссом.
func spawn(node: Node2D) -> void:
	get_parent().add_child(node)


## Касание тела босса ранит, пока тело видно и уязвимо.
func set_contact(on: bool) -> void:
	if _contact == null:   # побеждённый босс (GONE): тела нет
		return
	_contact.set_deferred("collision_layer", WorldConst.LAYER_ENEMIES if on else 0)


# ---------------------------------------------------------------- ход встречи

func _on_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "scene":
		return
	var id := String(ev.get("id", ""))
	if id == String(data.get("start_event", "")):
		_start_fight()
	elif id != "" and id == String(data.get("fade_event", "")):
		var tw := create_tween()
		tw.tween_property(self, "fade", 0.0, 1.5)
		tw.tween_callback(func() -> void: stage = Stage.GONE)
	else:
		_on_scene_event(id)


## Прочие события сцены (например разрушение печати) — для подклассов.
func _on_scene_event(_id: String) -> void:
	pass


func _start_fight() -> void:
	if stage != Stage.WAIT and stage != Stage.INTRO:
		return
	Game.set_flag(StringName(_flag + "_met"))
	Game.set_flag(StringName(_flag + "_fight"), true)
	set_contact(true)
	_bar.visible = true
	stage = Stage.FIGHT
	RoomMusic.boss_started(String(data.get("start_event", "")))


func _physics_process(delta: float) -> void:
	flash = maxf(flash - delta, 0.0)
	_bark_t = maxf(_bark_t - delta, 0.0)
	match stage:
		Stage.GONE:
			return
		Stage.DEAD:
			queue_redraw()
			return
		Stage.WAIT:
			var pl := player()
			if pl and pl.global_position.x >= float(data.get("start_x", 10)) * T and not Game.is_input_locked():
				if Game.has_flag(StringName(_flag + "_met")) or not data.has("dialogue_before"):
					_start_fight()
				else:
					stage = Stage.INTRO
					Dialogue.start(String(data["dialogue_before"]))
			return
		Stage.INTRO:
			return
	if Game.is_input_locked():
		return
	_fight(delta)
	queue_redraw()


func take_hit(amount: int, _from_pos: Vector2) -> void:
	if stage != Stage.FIGHT or invulnerable:
		return
	hp -= amount
	flash = 0.1
	if sprite and hp > 0 and String(sprite.animation) in ["idle", "talk"]:
		play("hurt")
	_bar_ctrl.queue_redraw()
	var n := _phase_count()
	var want := 1
	for i in range(1, n):
		if hp <= max_hp * (n - i) / n:
			want = i + 1
	if want > phase and hp > 0:
		phase = want
		phase2 = true
		shake(0.4)
		_on_phase(phase)
	if hp <= 0:
		_defeat()


func _defeat() -> void:
	stage = Stage.DEAD
	set_contact(false)
	_bar.visible = false
	Game.set_flag(StringName(_flag + "_fight"), false)
	Game.set_flag(StringName(_flag + "_defeated"))
	for n in get_parent().get_children():
		if n.has_meta("boss_projectile"):
			n.queue_free()
	play("death")
	_on_defeat()
	await get_tree().create_timer(1.0).timeout
	if data.has("dialogue_after"):
		Dialogue.start(String(data["dialogue_after"]))


func _on_defeat() -> void:
	pass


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
	var font := Fonts.title()
	var title := Dialogue.speaker_name(String(data.get("speaker", _flag)))
	_bar_ctrl.draw_string_outline(font, Vector2(0, -1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.05, 0.04, 0.03, 0.85))
	_bar_ctrl.draw_string(font, Vector2(0, -1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d8c8a0"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color(0.05, 0.05, 0.07, 0.85))
	var k := clampf(float(hp) / max_hp, 0.0, 1.0)
	_bar_ctrl.draw_rect(Rect2(1, 5, 398 * k, 4), Color("#8a2f35"))
	_bar_ctrl.draw_rect(Rect2(0, 4, 400, 6), Color("#b89b5e"), false, 1.0)


func _draw() -> void:
	if stage == Stage.GONE or fade <= 0.0:
		if sprite:
			sprite.visible = false
		return
	if sprite:
		sprite.modulate = Color(3, 3, 3, fade) if flash > 0.0 else Color(1, 1, 1, fade)
	_boss_draw()
	_draw_bark()


## Высота реплики над ногами: выше головы спрайта.
func _bark_height() -> float:
	var h := _hurtbox_size().y + 30.0
	if sprite:
		h = maxf(h, -sprite.offset.y * absf(sprite.scale.y) + 4.0)
	return h


func _draw_bark() -> void:
	if _bark_t <= 0.0 or _bark == "" or stage != Stage.FIGHT:
		return
	var font := Fonts.quote_strong()
	var a := clampf(_bark_t, 0.0, 1.0) * fade
	var at := Vector2(0, -_bark_height())
	var w := font.get_string_size(_bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string_outline(font, at + Vector2(-w * 0.5, 0), _bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.05, 0.04, 0.03, 0.9 * a))
	draw_string(font, at + Vector2(-w * 0.5, 0), _bark, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.86, 0.72, a))
