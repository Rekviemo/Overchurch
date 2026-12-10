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


static func play(owner: Node2D, sprite: AnimatedSprite2D, dir: float, flying: bool) -> void:
	if sprite == null or not is_instance_valid(owner):
		return
	if sprite.sprite_frames and sprite.sprite_frames.has_animation("death"):
		sprite.speed_scale = 1.0
		sprite.play("death")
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
