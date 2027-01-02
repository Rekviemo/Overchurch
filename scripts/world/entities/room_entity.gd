class_name RoomEntity
extends Node2D
## Базовый класс сущности комнаты. Room создаёт её из записи в "entities",
## выставляет position (ноги в клетке x,y), room и data, затем зовёт setup().
## Необязательное поле "if" — условие Game.check_condition: пока ложно,
## сущность скрыта и не участвует в физике.

const T := WorldConst.TILE
const U := WorldConst.MOVE_UNIT

var room: Room
var data: Dictionary = {}


func setup() -> void:
	pass


func set_active(active: bool) -> void:
	visible = active
	# Отложенно: условие может смениться внутри физического колбэка.
	set_deferred("process_mode", Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED)


func world() -> World:
	return get_tree().get_first_node_in_group("world") as World


func entity_id() -> String:
	return String(data.get("id", name))


## Уникальный ключ для флагов «уже подобрано/сработало».
func persistent_key(prefix: String) -> StringName:
	return StringName("%s_%s_%s" % [prefix, room.room_id if room else "", entity_id()])


## Прямоугольная зона в пикселях с низом-центром в начале координат узла.
func make_area(size: Vector2, layer: int, mask: int) -> Area2D:
	var a := Area2D.new()
	a.collision_layer = layer
	a.collision_mask = mask
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(0, -size.y * 0.5)
	a.add_child(col)
	add_child(a)
	return a


const PROP_SINK := 3.0


## Картинка-пропс из data["prop"] (PNG), низом-центром в точке опоры.
func try_prop() -> Sprite2D:
	var path := String(data.get("prop", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	# На PROP_SINK пикселей в пол: у героя и NPC ступни тоже заходят на 2 px ниже опоры,
	# без этого двери и аналои рядом с ними кажутся висящими над полом.
	s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height() + (PROP_SINK if float(data.get("oy", 0)) == 0.0 else 0.0))
	# "modulate": [r, g, b] — затемнить реквизит (дома Затворённого города).
	var m: Array = data.get("modulate", [])
	if m.size() >= 3:
		s.modulate = Color(float(m[0]), float(m[1]), float(m[2]))
	add_child(s)
	_add_doorway(path, s)
	return s


const DOOR_PROPS := ["door_closed.png", "door_open.png", "gate.png"]
const DOORWAYS := "res://assets/sprites/props/doorways/"


## Дверь посреди зала стоит в каменном портале, утопленном в заднюю стену: форма проёма
## повторяет саму дверь (арка у двери, прямой проём у решётки), цвета — камень этой локации
## (tools/art/v5/doorways2.py). В посёлке и Затворённом городе — домик того же вида, что и
## декоративные дома. Отключить: "doorway": false у сущности.
func _add_doorway(path: String, door: Sprite2D) -> void:
	if not bool(data.get("doorway", true)) or not path.get_file() in DOOR_PROPS:
		return
	var loc := String(room.data.get("location", "")) if room else ""
	if loc in ["little_church", "wasteland"]:
		return   # в церкви пролога дверь и так в стене
	var kind := "gate" if path.get_file() == "gate.png" else "door"
	var wall_path := DOORWAYS + "%s_%s.png" % [_doorway_style(loc), kind]
	if not ResourceLoader.exists(wall_path):
		wall_path = DOORWAYS + "temple_hall_%s.png" % kind
		if not ResourceLoader.exists(wall_path):
			return
	var w := Sprite2D.new()
	w.texture = load(wall_path)
	w.centered = false
	w.offset = Vector2(-w.texture.get_width() * 0.5, -w.texture.get_height() + PROP_SINK)
	w.position = door.position
	w.show_behind_parent = true
	add_child(w)
	move_child(w, 0)


## Чей камень у портала: посёлок — домик; иначе папка фона комнаты (parallax).
func _doorway_style(loc: String) -> String:
	if loc in ["lantern_village", "sealed_city"]:
		return "village"
	if room:
		for l in room.data.get("parallax", []):
			var tex := String(l.get("texture", "")) if l is Dictionary else ""
			if tex.contains("/backgrounds/"):
				return tex.get_base_dir().get_file()
	return "temple_hall"


## Подключает лист спрайтов, если в data есть "sprite" и файл существует.
func try_sprite(default_anim: String = "idle") -> AnimatedSprite2D:
	var path := String(data.get("sprite", ""))
	if path == "" or not FileAccess.file_exists(path):
		return null
	var sheet := SpriteFramesLoader.load_sheet(path)
	if sheet.is_empty():
		return null
	var s := AnimatedSprite2D.new()
	s.sprite_frames = sheet["frames"]
	s.centered = false
	s.offset = sheet["offset"]
	add_child(s)
	if s.sprite_frames.has_animation(default_anim):
		s.play(default_anim)
	return s
