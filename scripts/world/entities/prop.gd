extends RoomEntity
## Декорация без взаимодействия (тред интеграции):
## {"type":"prop","x":..,"y":..,"prop":"res://...png" | "sprite":"res://...json",
##  "anim":"idle"? (анимация листа, например "spin" у шестерён),
##  "ox":px?, "oy":px?, "flip":bool?, "z":int?, "chain":px?, "if":"условие"?}
## chain — цепь вверх от точки подвеса (для фонарей и колокольчиков), длина в пикселях.
## ox/oy — сдвиг в пикселях (например, хлеб на столе: "oy": -26).


func setup() -> void:
	var node: Node2D = try_prop()
	if node == null:
		node = try_sprite(String(data.get("anim", "idle")))
	if node == null:
		return
	node.position = Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	if bool(data.get("flip", false)):
		node.scale.x = -1.0
	z_index = int(data.get("z", -1))
	if data.has("chain"):
		queue_redraw()
	if node is Sprite2D:
		_add_glow(node as Sprite2D)


## Свечи и жаровни дышат светом (этап 2): мягкое мерцающее пятно над пламенем.
const GLOW_PROPS := {"candle_stand.png": 26.0, "candle_single.png": 18.0, "candles_floor.png": 24.0,
	"brazier.png": 34.0}


func _add_glow(s: Sprite2D) -> void:
	var file := String(data.get("prop", "")).get_file()
	if not GLOW_PROPS.has(file):
		return
	var g := Glow.new()
	g.radius = float(GLOW_PROPS[file])
	g.position = s.position + Vector2(0, s.offset.y + 4.0)
	g.seed_t = randf() * 10.0
	add_child(g)


class Glow extends Node2D:
	var radius := 24.0
	var seed_t := 0.0
	var _t := 0.0

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		z_index = 1

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# Два несоизмеримых синуса — неровное, «живое» мерцание без рывков.
		var f := 0.85 + 0.1 * sin((_t + seed_t) * 7.3) + 0.05 * sin((_t + seed_t) * 17.9)
		for i in 4:
			var k := 1.0 - i / 4.0
			draw_circle(Vector2.ZERO, radius * f * (0.35 + 0.65 * (1.0 - k)), Color(1.0, 0.72, 0.38, 0.05 * k + 0.02))


func _draw() -> void:
	if not data.has("chain"):
		return
	var top := Vector2(float(data.get("ox", 0)), float(data.get("oy", 0)))
	var step := 4.0
	var length := float(data["chain"])
	var y := 0.0
	while y < length:
		draw_rect(Rect2(top + Vector2(-1, -y - 3), Vector2(2, 3)), Color("8a7a5a"))
		y += step
