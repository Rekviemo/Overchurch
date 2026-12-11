class_name DeathFx
extends RefCounted
## Смерть врага без кадров «просто посерел»: тело валится набок (или падает вниз,
## если враг летает), оседает пылью и тает. Кадры death, если они есть, играют поверх.
## await DeathFx.play(self, _sprite, dir, false)

const FALL_TIME := 0.32
const LIE_TIME := 0.25
const FADE_TIME := 0.45


## Падать от путника: dir — куда валиться (+1 вправо, -1 влево).
static func away_from_player(owner: Node2D) -> float:
	var p := owner.get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return 1.0
	var me: Vector2 = owner.global_position
	for c in owner.get_children():
		if c is CharacterBody2D:
			me = (c as Node2D).global_position
	return 1.0 if me.x >= p.global_position.x else -1.0


## Убирает мёртвое тело из физики, НЕ выключая обработку узла.
## Раньше тело выключали через process_mode = DISABLED — вместе с ним «засыпал»
## и спрайт внутри: кадры смерти стояли на месте, а огонёк, ждавший конца
## анимации, так и висел в воздухе серым навсегда.
static func disarm(body: CollisionObject2D) -> void:
	if body == null:
		return
	body.set_deferred("collision_layer", 0)
	body.set_deferred("collision_mask", 0)
	for c in body.get_children():
		if c is Area2D:
			(c as Area2D).set_deferred("collision_layer", 0)
			(c as Area2D).set_deferred("monitoring", false)


static func play(owner: Node2D, sprite: AnimatedSprite2D, dir: float, flying: bool, style: String = "") -> void:
	if sprite == null or not is_instance_valid(owner):
		return
	sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("death"):
		sprite.speed_scale = 1.0
		sprite.play("death")
	if style == "flame":
		await _flame_out(owner, sprite)
		return
	var side := 1.0 if dir >= 0.0 else -1.0
	var tw := owner.create_tween()
	if flying:
		# Летун теряет силу и падает вниз, кувыркаясь.
		tw.set_parallel(true)
		tw.tween_property(sprite, "position:y", sprite.position.y + 40.0, FALL_TIME + 0.2) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sprite, "rotation", side * PI, FALL_TIME + 0.2)
		tw.set_parallel(false)
	else:
		# Отшатнулся назад (от удара) и рухнул набок — вращение вокруг ступней.
		tw.tween_property(sprite, "rotation", -side * 0.12, 0.08)
		tw.tween_property(sprite, "rotation", side * PI * 0.5, FALL_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sprite, "rotation", side * PI * 0.44, 0.07)
		tw.tween_property(sprite, "rotation", side * PI * 0.5, 0.07)
	await tw.finished
	if not is_instance_valid(owner):
		return
	var base: Vector2 = sprite.position
	var par := sprite.get_parent() as Node2D
	if par and par != owner:
		base += par.position
	_dust(owner, base)
	var tw2 := owner.create_tween()
	tw2.tween_interval(LIE_TIME)
	tw2.set_parallel(true)
	tw2.tween_property(owner, "modulate:a", 0.0, FADE_TIME)
	tw2.tween_property(sprite, "scale:y", sprite.scale.y * 0.3, FADE_TIME)
	await tw2.finished


## Огонёк гаснет: кадры death (пламя сникает, тело бледнеет), лёгкий подъём,
## искры и дымок, затем растворение. Не зависит от того, дошла ли анимация до конца.
static func _flame_out(owner: Node2D, sprite: AnimatedSprite2D) -> void:
	var base: Vector2 = sprite.position
	var par := sprite.get_parent() as Node2D
	if par and par != owner:
		base += par.position
	_sparks(owner, base + Vector2(0, -6))
	var dur := 0.5
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("death"):
		var fps := maxf(sprite.sprite_frames.get_animation_speed("death"), 1.0)
		dur = sprite.sprite_frames.get_frame_count("death") / fps
	var tw := owner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "position:y", sprite.position.y - 6.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "scale", sprite.scale * Vector2(1.0, 0.9), dur)
	tw.set_parallel(false)
	tw.tween_callback(func() -> void: _dust(owner, base + Vector2(0, -8)))
	tw.tween_property(owner, "modulate:a", 0.0, 0.3)
	await tw.finished


## Искры попадания: короткий веер в сторону удара. parent — комната.
static func hit_sparks(parent: Node, at: Vector2, dir: Vector2, armored: bool = false) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.amount = 10 if armored else 7
	p.lifetime = 0.22
	p.explosiveness = 1.0
	p.direction = dir if dir != Vector2.ZERO else Vector2.RIGHT
	p.spread = 55.0
	p.gravity = Vector2(0, 200)
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 190.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var ramp := Gradient.new()
	if armored:
		ramp.set_color(0, Color(1.0, 0.92, 0.6, 1.0))
		ramp.set_color(1, Color(1.0, 0.6, 0.2, 0.0))
	else:
		ramp.set_color(0, Color(1.0, 0.97, 0.9, 1.0))
		ramp.set_color(1, Color(0.85, 0.3, 0.3, 0.0))
	p.color_ramp = ramp
	p.z_index = 5
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _sparks(owner: Node2D, at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 120)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 90.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	ramp.set_color(1, Color(1.0, 0.5, 0.2, 0.0))
	p.color_ramp = ramp
	p.z_index = 3
	owner.add_child(p)
	p.emitting = true


static func _dust(owner: Node2D, at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at + Vector2(0, -4)
	p.one_shot = true
	p.amount = 22
	p.lifetime = 0.8
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(14, 4)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.gravity = Vector2(0, 60)
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.62, 0.58, 0.52, 0.9))
	ramp.set_color(1, Color(0.35, 0.33, 0.32, 0.0))
	p.color_ramp = ramp
	p.z_index = 2
	owner.add_child(p)
	p.emitting = true
