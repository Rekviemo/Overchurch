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
const DOORWAY_TEMPLE := "res://assets/sprites/props/common/doorway_temple.png"
const DOORWAY_VILLAGE := "res://assets/sprites/props/lantern_village/doorway_village.png"


## Дверь посреди зала стоит в проёме стены, а не сама по себе («двери в воздухе»).
## Отключить: "doorway": false у сущности.
func _add_doorway(path: String, door: Sprite2D) -> void:
	if not bool(data.get("doorway", true)) or not path.get_file() in DOOR_PROPS:
		return
	var loc := String(room.data.get("location", "")) if room else ""
	if loc in ["little_church", "wasteland"]:
		return   # в церкви пролога дверь и так в стене
	var wall_path := DOORWAY_VILLAGE if loc == "lantern_village" else DOORWAY_TEMPLE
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
	if wall_path == DOORWAY_TEMPLE:
		_add_doorway_wall(w)


const DOORWAY_TEMPLE_WALL := "res://assets/sprites/props/common/doorway_temple_wall.png"


## Над порталом — кусок стены до потолка комнаты (тайловая полоса), чтобы проём
## был в стене, а не «каменным квадратиком в воздухе».
func _add_doorway_wall(portal: Sprite2D) -> void:
	if room == null or not ResourceLoader.exists(DOORWAY_TEMPLE_WALL):
		return
	var tex: Texture2D = load(DOORWAY_TEMPLE_WALL)
	var top_local := portal.offset.y   # верх портала относительно ног двери
	var top_y := position.y + top_local
	var tx := int(floor(position.x / WorldConst.TILE))
	var ty := int(floor((top_y - 1.0) / WorldConst.TILE))
	var ceil_y := 0.0
	while ty >= 0:
		if room.cell(tx, ty) == "#":
			ceil_y = (ty + 1) * WorldConst.TILE
			break
		ty -= 1
	var h := top_y - ceil_y
	if h <= 1.0:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, -h, tex.get_width(), h)   # низ полосы стыкуется с карнизом портала
	s.offset = Vector2(-tex.get_width() * 0.5, top_local - h)
	s.show_behind_parent = true
	add_child(s)
	move_child(s, 0)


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
