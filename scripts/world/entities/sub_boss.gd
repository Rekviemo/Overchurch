class_name SubBoss
extends BossBase
## Общая основа подбоссов расширения (docs/EXPANSION.md).
## Поверх BossBase: пол арены, разворот к путнику, урон прямоугольником,
## телеграф-рисовалки, призыв обычных врагов, награда после победы.
##
## Поля JSON сверх BossBase: "reward_flag" (ставится после победы),
## "floor_dy" (на сколько клеток пол арены ниже ног, обычно 0).

var face := 1.0          # 1 — смотрит вправо
var _summoned: Array[Node] = []


func floor_y() -> float:
	return global_position.y + float(data.get("floor_dy", 0)) * T


func local_floor() -> float:
	return float(data.get("floor_dy", 0)) * T


func face_player() -> void:
	var pl := player()
	if pl == null:
		return
	face = 1.0 if pl.global_position.x >= global_position.x else -1.0
	if sprite:
		sprite.flip_h = face < 0.0


func dist_to_player() -> float:
	var pl := player()
	if pl == null:
		return 9999.0
	return absf(pl.global_position.x - global_position.x)


## Урон путнику, если его тело пересекает прямоугольник (в глобальных координатах).
## Area2D со сменой слоя не замечает стоящего игрока — поэтому считаем руками.
func hurt_rect(r: Rect2, dmg: int = 1) -> bool:
	var p := player()
	if p == null or p.is_invulnerable():
		return false
	var feet: Vector2 = p.global_position
	var body := Rect2(feet + Vector2(-p.body_size.x * 0.5 + 1.0, -p.body_size.y + 2.0), p.body_size - Vector2(2, 4))
	if body.intersects(r):
		p.take_damage(dmg, Vector2(r.get_center().x, r.get_center().y))
		return true
	return false


## Обычный враг из таблицы комнаты (drowned, acolyte...), живёт до конца боя.
func summon(type: String, x_px: float, extra: Dictionary = {}) -> Node:
	if room == null or not Room.ENTITY_SCRIPTS.has(type):
		return null
	var e: RoomEntity = Room.ENTITY_SCRIPTS[type].new()
	var d := {"type": type, "id": "%s_summon_%d" % [entity_id(), _summoned.size()]}
	d.merge(extra)
	e.data = d
	e.room = room
	e.name = String(d["id"])
	e.global_position = Vector2(x_px, floor_y())
	room.add_child(e)
	e.position = room.to_local(Vector2(x_px, floor_y()))
	e.setup()
	_summoned.append(e)
	return e


func _on_defeat() -> void:
	for e in _summoned:
		if is_instance_valid(e):
			var tw := e.create_tween()
			tw.tween_property(e, "modulate:a", 0.0, 0.8)
			tw.tween_callback(e.queue_free)
	_summoned.clear()
	if data.has("reward_flag"):
		Game.set_flag(StringName(String(data["reward_flag"])))
	var w := world()
	if w:
		w.flash_screen(Color(1, 0.95, 0.85), 0.4)
	shake(0.5)
	_sub_defeat()


func _sub_defeat() -> void:
	pass


## Пульсирующая полоса-предупреждение (локальные координаты узла).
func warn_rect(r: Rect2, k: float, col: Color = Color(1, 0.85, 0.6)) -> void:
	var a := 0.12 + 0.35 * k + 0.1 * sin(Time.get_ticks_msec() * 0.03)
	draw_rect(r, Color(col.r, col.g, col.b, a))
	draw_rect(r, Color(col.r, col.g, col.b, 0.5 + 0.4 * k), false, 1.0)


func to_local_rect(r: Rect2) -> Rect2:
	return Rect2(r.position - global_position, r.size)
