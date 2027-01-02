class_name Room
extends Node2D
## Комната, собранная из data/rooms/<id>.json.
##
## Формат (подробно в docs/MECHANICS.md):
##   "map": строки одинаковой длины, символ = клетка размером WorldConst.TILE
##       '#' стена/пол   '=' односторонняя платформа   '^' шипы
##       'B' стена, которую можно разбить ударом (секрет; связные клетки = одна стена)
##   "hollow": [[x,y],...] — клетки 'B' полой стены: её рушит только Колокольный зов
##       'P' точка появления "default"   '.' или ' ' пусто
##   "exits": {"left"|"right"|"up"|"down": {"room": id, "spawn": id}}
##   "entities": [{"type": ..., "x": клетка, "y": клетка, ...}]
##   "background": "#rrggbb" — цвет фона, если нет параллакса
##   "tileset": "res://assets/sprites/tiles/<область>/tileset.json" — чем рисовать
##       '#' и '=' (формат треда спрайтов). Без него — плоская заглушка.
##   "ledge_tile": "ledge_broken" — каким тайлом рисовать '=' (по умолчанию ledge_wood)
##   "parallax": [{"texture": "res://...png", "scroll": [x, y], "alpha": 1.0}]
##       — слои фона от дальнего к ближнему; scroll 0 = неподвижен на экране;
##       "z": 10 у слоя fg кладёт его поверх героя.
##
## Коллизии строятся слиянием клеток в горизонтальные полосы. Если позже
## комнаты начнут рисовать в редакторе (TileMapLayer), логика не меняется:
## is_solid_at и spawns остаются.

const T := WorldConst.TILE
const ROOMS_DIR := "res://data/rooms/"

const ENTITY_SCRIPTS := {
	"npc": preload("res://scripts/world/entities/npc.gd"),
	"scripture": preload("res://scripts/world/entities/scripture.gd"),
	"door": preload("res://scripts/world/entities/door.gd"),
	"rest_point": preload("res://scripts/world/entities/rest_point.gd"),
	"gate": preload("res://scripts/world/entities/gate.gd"),
	"pickup": preload("res://scripts/world/entities/pickup.gd"),
	"trigger": preload("res://scripts/world/entities/trigger.gd"),
	"enemy_walker": preload("res://scripts/world/entities/enemy_walker.gd"),
	"inspect": preload("res://scripts/world/entities/inspect.gd"),
	"prop": preload("res://scripts/world/entities/prop.gd"),
	"use": preload("res://scripts/world/entities/use.gd"),
	"shortcut": preload("res://scripts/world/entities/shortcut.gd"),
	"lift": preload("res://scripts/world/entities/lift.gd"),
	"bell_warden": preload("res://scripts/world/entities/bell_warden.gd"),
	"enemy_floater": preload("res://scripts/world/entities/enemy_floater.gd"),
	"switch": preload("res://scripts/world/entities/switch.gd"),
	"plate": preload("res://scripts/world/entities/plate.gd"),
	"boss_archivist": preload("res://scripts/world/entities/boss_archivist.gd"),
	"boss_singer": preload("res://scripts/world/entities/boss_singer.gd"),
	"boss_hookman": preload("res://scripts/world/entities/boss_hookman.gd"),
	"boss_ringers": preload("res://scripts/world/entities/boss_ringers.gd"),
	"boss_binder": preload("res://scripts/world/entities/boss_binder.gd"),
	"boss_pendulum": preload("res://scripts/world/entities/boss_pendulum.gd"),
	"boss_threshold": preload("res://scripts/world/entities/boss_threshold.gd"),
	"pendulum_trap": preload("res://scripts/world/entities/pendulum_trap.gd"),
	"boss_nameless": preload("res://scripts/world/entities/boss_nameless.gd"),
	"boss_clockwork": preload("res://scripts/world/entities/boss_clockwork.gd"),
	"crate": preload("res://scripts/world/entities/crate.gd"),
	"weight_plate": preload("res://scripts/world/entities/weight_plate.gd"),
	"dial": preload("res://scripts/world/entities/dial.gd"),
	"light_beam": preload("res://scripts/world/entities/light_beam.gd"),
	"mirror": preload("res://scripts/world/entities/mirror.gd"),
	"beam_target": preload("res://scripts/world/entities/beam_target.gd"),
	"tone_bell": preload("res://scripts/world/entities/tone_bell.gd"),
	"melody": preload("res://scripts/world/entities/melody.gd"),
	"echo_stone": preload("res://scripts/world/entities/echo_stone.gd"),
	"water": preload("res://scripts/world/entities/water.gd"),
	"float_plank": preload("res://scripts/world/entities/float_plank.gd"),
	"relic_door": preload("res://scripts/world/entities/relic_door.gd"),
	"music_box": preload("res://scripts/world/entities/music_box.gd"),
	"reset_lever": preload("res://scripts/world/entities/reset_lever.gd"),
	"wax_font": preload("res://scripts/world/entities/wax_font.gd"),
	"ambush": preload("res://scripts/world/entities/ambush.gd"),
	"final_trial": preload("res://scripts/world/entities/final_trial.gd"),
	"acolyte": preload("res://scripts/world/entities/enemy_foe.gd"),
	"drowned": preload("res://scripts/world/entities/enemy_foe.gd"),
	"bell_bearer": preload("res://scripts/world/entities/enemy_foe.gd"),
	"scribe": preload("res://scripts/world/entities/enemy_foe.gd"),
	"candle_wisp": preload("res://scripts/world/entities/candle_wisp.gd"),
	"chime": preload("res://scripts/world/entities/chime.gd"),
	"anchor": preload("res://scripts/world/entities/anchor.gd"),
	"echo_bridge": preload("res://scripts/world/entities/echo_bridge.gd"),
}

const FG_SHADER := preload("res://assets/shaders/fg_seethrough.gdshader")
var _fg_mats: Array[ShaderMaterial] = []
const BREAKABLE_SCRIPT := preload("res://scripts/world/entities/breakable.gd")

var room_id := ""
var data: Dictionary = {}
var grid: PackedStringArray = []
var width := 0    # в клетках
var height := 0
var spawns: Dictionary = {}   # id -> Vector2 (ноги)
var exits: Dictionary = {}
var _conditional: Array[RoomEntity] = []
var _broken: Dictionary = {}   # Vector2i -> true, разбитые клетки 'B'
var _bg_color := Color("#1b1d26")
var _tiles_tex: Texture2D
var _tiles_size := 16
var _tiles_cols := 8
var _tiles_idx: Dictionary = {}
var _has_parallax := false
var _spikes_tex: Texture2D
const SPIKES_PATH := "res://assets/sprites/props/common/spikes.png"


static func load_data(id: String) -> Dictionary:
	var path := ROOMS_DIR + id + ".json"
	if not FileAccess.file_exists(path):
		push_error("Room: нет файла " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Room: не удалось разобрать " + path)
		return {}
	return parsed


func build(id: String) -> bool:
	room_id = id
	name = "Room_" + id
	data = load_data(id)
	if data.is_empty():
		return false
	for line in data.get("map", []):
		grid.append(String(line))
	height = grid.size()
	for line in grid:
		width = maxi(width, line.length())
	exits = data.get("exits", {})
	if data.has("background"):
		_bg_color = Color(String(data["background"]))
	_load_tileset(String(data.get("tileset", "")))
	if ResourceLoader.exists(SPIKES_PATH):
		_spikes_tex = load(SPIKES_PATH)
	_build_parallax(data.get("parallax", []))
	_build_terrain()
	_build_breakables()
	_build_entities()
	_build_ambient()
	Game.flags_changed.connect(_refresh_conditions)
	queue_redraw()
	return true


## Воздух комнаты (этап 2): редкие пылинки, споры, пепел — по местности.
## В Галерее без часов и Неподвижных садах пыль висит неподвижно, пока цела
## печать Времени; после неё — медленно оседает. "ambient": "none" отключает.
const AMBIENT := {
	"temple": {"color": Color(1.0, 0.88, 0.6, 0.32), "vel": Vector2(0, -3), "spread": 180.0, "speed": 5.0},
	"spores": {"color": Color(0.72, 0.88, 0.72, 0.3), "vel": Vector2(0, -6), "spread": 40.0, "speed": 6.0},
	"tower": {"color": Color(0.78, 0.76, 0.74, 0.3), "vel": Vector2(0, 7), "spread": 30.0, "speed": 8.0},
	"mist": {"color": Color(0.62, 0.76, 0.92, 0.22), "vel": Vector2(4, 0), "spread": 60.0, "speed": 4.0},
	"ash": {"color": Color(0.7, 0.68, 0.66, 0.3), "vel": Vector2(14, 4), "spread": 20.0, "speed": 12.0},
	"frozen": {"color": Color(0.95, 0.9, 0.75, 0.4), "vel": Vector2.ZERO, "spread": 0.0, "speed": 0.0},
}
const AMBIENT_BY_LOCATION := {
	"lower_galleries": "spores", "bell_tower": "tower", "cistern_halls": "mist", "wasteland": "ash",
	"hourless_gallery": "frozen", "still_gardens": "frozen", "lantern_village": "none",
}


func _build_ambient() -> void:
	var kind := String(data.get("ambient", AMBIENT_BY_LOCATION.get(String(data.get("location", "")), "temple")))
	if kind == "frozen" and Game.is_seal_broken(&"time"):
		kind = "tower"   # время пошло: пыль оседает
	if not AMBIENT.has(kind):
		return
	var cfg: Dictionary = AMBIENT[kind]
	var r := get_rect_px()
	var p := CPUParticles2D.new()
	p.name = "Ambient"
	p.position = r.get_center()
	p.amount = clampi(int(r.size.x * r.size.y / 9000.0), 12, 120)
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = r.size * 0.5
	var v: Vector2 = cfg["vel"]
	p.direction = v.normalized() if v != Vector2.ZERO else Vector2.UP
	p.spread = float(cfg["spread"])
	p.initial_velocity_min = float(cfg["speed"]) * 0.5
	p.initial_velocity_max = float(cfg["speed"])
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.6
	var g := Gradient.new()
	var c: Color = cfg["color"]
	g.set_color(0, Color(c, 0.0))
	g.set_color(1, Color(c, 0.0))
	g.add_point(0.25, c)
	g.add_point(0.75, c)
	p.color_ramp = g
	p.z_index = 1
	add_child(p)
	p.emitting = true


func get_rect_px() -> Rect2:
	return Rect2(0, 0, width * T, height * T)


func cell(x: int, y: int) -> String:
	if y < 0 or y >= height or x < 0:
		return "#"
	var line := grid[y]
	if x >= line.length():
		return "."
	return line[x]


func cell_at(p: Vector2) -> String:
	return cell(floori(p.x / T), floori(p.y / T))


## Стоять можно на '#', '=' и целой 'B'.
func is_solid_at(p: Vector2) -> bool:
	var c := _vis_cell(floori(p.x / T), floori(p.y / T))
	return c == "#" or c == "="


## Клетка, как её видно: целая 'B' выглядит как '#', разбитая — как пусто.
func _vis_cell(x: int, y: int) -> String:
	var c := cell(x, y)
	if c == "B":
		return "." if _broken.has(Vector2i(x, y)) else "#"
	return c


func mark_broken(cells: Array) -> void:
	for c in cells:
		_broken[c] = true
	queue_redraw()


func is_hazard_near(p: Vector2, radius: float) -> bool:
	var r := ceili(radius / T)
	var cx := floori(p.x / T)
	var cy := floori((p.y - 1.0) / T)
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if cell(x, y) == "^":
				return true
	return false


func get_spawn(id: String) -> Vector2:
	if spawns.has(id):
		return spawns[id]
	if spawns.has("default"):
		return spawns["default"]
	push_warning("Room %s: нет точки появления '%s'" % [room_id, id])
	return Vector2(T * 2, T * 2)


# ---------------------------------------------------------------- построение

func _build_terrain() -> void:
	var solid := StaticBody2D.new()
	solid.name = "Solid"
	solid.collision_layer = WorldConst.LAYER_WORLD
	solid.collision_mask = 0
	add_child(solid)

	for y in height:
		var x := 0
		while x < width:
			var c := cell(x, y)
			if c == "P":
				spawns["default"] = WorldConst.tile_feet(x, y)
				x += 1
				continue
			if c != "#" and c != "=" and c != "^":
				x += 1
				continue
			var start := x
			while x < width and cell(x, y) == c:
				x += 1
			var run := x - start
			match c:
				"#":
					_add_rect(solid, Rect2(start * T, y * T, run * T, T), false)
				"=":
					var plat := StaticBody2D.new()
					plat.collision_layer = WorldConst.LAYER_WORLD
					plat.collision_mask = 0
					plat.add_to_group("one_way")
					add_child(plat)
					_add_rect(plat, Rect2(start * T, y * T, run * T, T * 0.25), true)
				"^":
					var spikes := Area2D.new()
					spikes.collision_layer = WorldConst.LAYER_HAZARDS
					spikes.collision_mask = 0
					spikes.monitoring = false
					spikes.set_meta("hazard", true)
					spikes.set_meta("pogo", true)
					add_child(spikes)
					_add_rect(spikes, Rect2(start * T + 2, y * T + T * 0.5, run * T - 4, T * 0.5), false)


func _build_breakables() -> void:
	var seen: Dictionary = {}
	# Полые стены: клетки 'B', перечисленные в "hollow" (меч их не берёт, рушит Колокольный зов).
	var hollow: Dictionary = {}
	for h in data.get("hollow", []):
		hollow[Vector2i(int(h[0]), int(h[1]))] = true
	for y in height:
		for x in width:
			var start := Vector2i(x, y)
			if cell(x, y) != "B" or seen.has(start):
				continue
			var region: Array[Vector2i] = []
			var stack: Array[Vector2i] = [start]
			seen[start] = true
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				region.append(c)
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = c + d
					if not seen.has(n) and cell(n.x, n.y) == "B":
						seen[n] = true
						stack.append(n)
			var b: RoomEntity = BREAKABLE_SCRIPT.new()
			b.name = "breakable_%d_%d" % [x, y]
			b.room = self
			var is_hollow := false
			for c in region:
				if hollow.has(c):
					is_hollow = true
			b.data = {"id": String(b.name), "cells": region, "hollow": is_hollow}
			add_child(b)
			b.setup()


func _add_rect(owner_node: CollisionObject2D, r: Rect2, one_way: bool) -> void:
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = r.get_center()
	col.one_way_collision = one_way
	owner_node.add_child(col)


func _build_entities() -> void:
	var counter := 0
	for raw in data.get("entities", []):
		var d: Dictionary = raw
		var type := String(d.get("type", ""))
		if not d.has("id"):
			d["id"] = "%s_%d" % [type, counter]
		counter += 1
		var pos := WorldConst.tile_feet(int(d.get("x", 0)), int(d.get("y", 0)))
		if type == "spawn":
			spawns[String(d["id"])] = pos
			continue
		if not ENTITY_SCRIPTS.has(type):
			push_warning("Room %s: неизвестный тип сущности '%s'" % [room_id, type])
			continue
		var e: RoomEntity = ENTITY_SCRIPTS[type].new()
		e.position = pos
		e.name = String(d["id"])
		e.room = self
		e.data = d
		add_child(e)
		e.setup()
		if d.has("if"):
			_conditional.append(e)
	_refresh_conditions()


var _conditions_ready := false


func _refresh_conditions() -> void:
	for e in _conditional:
		if not is_instance_valid(e):
			continue
		var on := Game.check_condition(String(e.data["if"]))
		if not on and e.visible and _conditions_ready:
			# Посреди игры (например после диалога) сущность не пропадает рывком, а тает.
			e.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
			# Твин держит комната: у выключенной сущности твин стоял бы на паузе,
			# и она оставалась бы видимой рядом со своей сменщицей (дубли NPC).
			var tw := create_tween()
			tw.tween_property(e, "modulate:a", 0.0, 0.8)
			tw.tween_callback(func() -> void:
				if not Game.check_condition(String(e.data["if"])):
					e.set_active(false)
				e.modulate.a = 1.0)
		else:
			e.set_active(on)
	_conditions_ready = true


# ---------------------------------------------------------------- графика

func _load_tileset(path: String) -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return
	var png := path.get_base_dir().path_join(String(d.get("image", "tileset.png")))
	if not ResourceLoader.exists(png):
		return
	_tiles_tex = load(png)
	_tiles_size = int(d.get("tile_size", 16))
	_tiles_cols = int(d.get("columns", 8))
	_tiles_idx = d.get("tiles", {})


func _build_parallax(layers: Array) -> void:
	var z := -100
	for raw in layers:
		var l: Dictionary = raw
		var path := String(l.get("texture", ""))
		# "if" у слоя: например фон после печати Времени ("seal:time") вместо обычного ("!seal:time").
		if not ResourceLoader.exists(path) or (l.has("if") and not Game.check_condition(String(l["if"]))):
			continue
		var tex: Texture2D = load(path)
		var px := Parallax2D.new()
		var sc: Array = l.get("scroll", [0.2, 0.0])
		px.scroll_scale = Vector2(float(sc[0]), float(sc[1]))
		px.repeat_size = Vector2(tex.get_width(), 0)
		px.repeat_times = 3
		# "z" в слое: например 10 для переднего плана (fg) поверх героя и врагов.
		px.z_index = int(l.get("z", z))
		z += 1
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.modulate.a = float(l.get("alpha", 1.0))
		if px.z_index > 0:
			# Передний план становится прозрачным вокруг путника (не прячет бой).
			var mat := ShaderMaterial.new()
			mat.shader = FG_SHADER
			spr.material = mat
			_fg_mats.append(mat)
		px.add_child(spr)
		add_child(px)
		_has_parallax = true
		_add_glass(path, px.scroll_scale, spr.modulate.a)


## Витраж («<слой>_glass.png» рядом со слоем) рисуется отдельным слоем поверх ближних планов
## (флаги, люстры), но под передним планом и миром: он всегда виден целиком.
func _add_glass(path: String, scroll: Vector2, alpha: float) -> void:
	var gpath := path.get_basename() + "_glass.png"
	if not ResourceLoader.exists(gpath):
		return
	var tex: Texture2D = load(gpath)
	var px := Parallax2D.new()
	px.scroll_scale = scroll
	px.repeat_size = Vector2(tex.get_width(), 0)
	px.repeat_times = 3
	px.z_index = -60
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	# слой под ним мог быть полупрозрачным: тот же тон, но непрозрачно, чтобы флаги не просвечивали
	var k := alpha + (1.0 - alpha) * 0.3
	spr.modulate = Color(k, k, k, 1.0)
	px.add_child(spr)
	add_child(px)


func _tile(name_key: String, fallback: String = "") -> int:
	# "tile_prefix" в JSON комнаты: тайлсеты пустоши (ground_*) и церкви (wood_*).
	var prefix := String(data.get("tile_prefix", ""))
	if prefix != "":
		name_key = name_key.replace("floor_", prefix + "_")
		fallback = fallback.replace("floor_", prefix + "_")
	if _tiles_idx.has(name_key):
		return int(_tiles_idx[name_key])
	if fallback != "" and _tiles_idx.has(fallback):
		return int(_tiles_idx[fallback])
	return -1


func _draw_tile(idx: int, p: Vector2) -> void:
	if idx < 0:
		return
	var src := Rect2((idx % _tiles_cols) * _tiles_size, (idx / _tiles_cols) * _tiles_size, _tiles_size, _tiles_size)
	draw_texture_rect_region(_tiles_tex, Rect2(p, Vector2(T, T)), src)


func _draw() -> void:
	var r := get_rect_px()
	if not _has_parallax:
		draw_rect(r, _bg_color)
	if _tiles_tex:
		_draw_tiled()
		return

	var wall := Color("#3a3d4a")
	var wall_top := Color("#5a5d6e")
	var plat := Color("#8a7346")
	var spike := Color("#b9b4a8")
	for y in height:
		for x in width:
			var c := _vis_cell(x, y)
			var p := Vector2(x * T, y * T)
			match c:
				"#":
					draw_rect(Rect2(p, Vector2(T, T)), wall)
					if _vis_cell(x, y - 1) != "#":
						draw_rect(Rect2(p, Vector2(T, 3)), wall_top)
				"=":
					draw_rect(Rect2(p, Vector2(T, T * 0.25)), plat)
				"^":
					var n := 3
					var w := float(T) / n
					for i in n:
						var bx := p.x + i * w
						draw_colored_polygon(PackedVector2Array([
							Vector2(bx, p.y + T), Vector2(bx + w * 0.5, p.y + T * 0.45), Vector2(bx + w, p.y + T)
						]), spike)


func _draw_tiled() -> void:
	var spike := Color("#b9b4a8")
	for y in height:
		for x in width:
			var c := _vis_cell(x, y)
			var p := Vector2(x * T, y * T)
			match c:
				"#":
					var open_top := _vis_cell(x, y - 1) != "#"
					if open_top:
						var l := _vis_cell(x - 1, y) != "#"
						var rr := _vis_cell(x + 1, y) != "#"
						var key := "floor_top_left" if l and not rr else ("floor_top_right" if rr and not l else "floor_top_%d" % ((x * 7 + y * 3) % 3))
						_draw_tile(_tile(key, "floor_top_0"), p)
					else:
						_draw_tile(_tile("floor_fill_%d" % ((x * 5 + y * 11) % 3), "floor_fill_0"), p)
				"=":
					_draw_tile(_tile(String(data.get("ledge_tile", "ledge_wood")), "ledge_wood"), p)
				"^":
					if _spikes_tex:
						draw_texture_rect(_spikes_tex, Rect2(p, Vector2(T, T)), false)
						continue
					var n := 2
					var w := float(T) / n
					for i in n:
						var bx := p.x + i * w
						draw_colored_polygon(PackedVector2Array([
							Vector2(bx, p.y + T), Vector2(bx + w * 0.5, p.y + T * 0.3), Vector2(bx + w, p.y + T)
						]), spike)


func _process(_delta: float) -> void:
	if _fg_mats.is_empty():
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	# Центры — грудь путника и ближайших живых врагов в пикселях экрана
	# (с учётом камеры и масштаба окна).
	var vp := get_viewport()
	var ct: Transform2D = vp.get_canvas_transform()
	var k: float = vp.get_visible_rect().size.x
	var scale_px: float = 1.0
	if k > 0.0:
		scale_px = float(vp.get_texture().get_width()) / k
	var holes: Array[Vector4] = []
	var pp: Vector2 = p.global_position + Vector2(0, -28)
	holes.append(_hole(ct * pp, 64.0, scale_px))
	var foes: Array[Vector2] = []
	for n in get_children():
		var b: Variant = n.get("body")
		if b is CollisionObject2D and (b as CollisionObject2D).collision_layer & 4:
			var at: Vector2 = (b as Node2D).global_position + Vector2(0, -24)
			if at.distance_to(pp) < 400.0:
				foes.append(at)
	foes.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.distance_to(pp) < c.distance_to(pp))
	for i in mini(3, foes.size()):
		holes.append(_hole(ct * foes[i], 48.0, scale_px))
	while holes.size() < 4:
		holes.append(Vector4.ZERO)
	for m in _fg_mats:
		m.set_shader_parameter("holes", holes)


func _hole(at: Vector2, r: float, scale_px: float) -> Vector4:
	return Vector4(at.x * scale_px, at.y * scale_px, r * scale_px, 0.0)
