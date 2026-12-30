extends Node2D
## Проверка проходимости комнат настоящей физикой путника.
##
## Для каждой комнаты: от каждой точки появления (spawn) ищет в ширину все
## места, где путник может стоять. Из каждого найденного места пробует набор
## приёмов — шаг, бег, прыжки разной силы и с разным моментом рывка вбок,
## спрыгивание сквозь платформу, а если способность к этому времени уже есть —
## рывок, прыжок с рывком, Нить. Приёмы исполняет настоящий Player
## (player.gd, те же скорости, гравитация, койот-тайм, столкновения),
## клонами: все клоны одного шага получают один и тот же ввод.
## Цели: выходы по краям комнаты (exits), двери и проходы «use» с then_room. Если от какой-то точки
## появления не достижим какой-то выход или дверь — FAIL, кроме записанных
## в ALLOW исключений с причиной.
##
## Подъёмники заменены их остановками (односторонняя площадка внизу и вверху,
## встал на одну — можешь оказаться на другой). Переключатели (switch) —
## по-настоящему: дошёл до переключателя — флаг меняется, ворота-фазы
## (gate с open_if) встают иначе, поиск продолжается в новом состоянии.
## Сюжетные флаги, которые к моменту ухода из комнаты уже стоят (например,
## Ведран рассказал о пути в башню), заданы в PRESET.
##
## Чего проверка НЕ делает: не дерётся (враги, боссы, NPC, триггеры диалогов
## и подбираемые предметы убраны), не разбивает стены (тайники не обязательны). Приёмы — конечный набор: найденный путь точно
## проходим, но «не найден» может означать очень хитрый прыжок, которого
## в наборе нет (тогда стоит посмотреть место руками).
##
## Запуск: godot --headless --path . --fixed-fps 60 res://scenes/debug/reach_check.tscn [-- room_id ...]
## Итог: "REACH DONE ok=N fail=M".

const T := WorldConst.TILE

## Способности к первому посещению (по ходу сюжета). Комнаты не из списка — без способностей.
const PART2 := ["archive_stairs", "archive_halls", "archive_heart", "reading_rooms", "copyists_quarter",
	"bindery_1", "bindery_2", "bindery_3", "bindery_pages", "copyists_choir", "forgotten_1", "forgotten_2", "forgotten_3"]
const PART3 := ["hourless_gallery", "still_gardens", "singer_loft", "eternal_nave", "stacks_1", "stacks_2",
	"aqueduct_1", "aqueduct_2", "chapel_1", "chapel_2", "aq_anchors", "chapel_phases", "orangery_1", "orangery_2"]
const PART4 := ["the_exit", "wasteland_end", "final_trial", "exit_steps_1", "exit_steps_2", "city_1", "city_2", "city_3"]
## Расширение, часть I после рывка (Сточные ходы, Противовесы).
const PART1_DASH := ["drains_1", "drains_2", "drains_3", "drains_sluice"]

## Флаги, которые стоят к моменту, когда игрок идёт дальше (сюжет внутри комнаты).
const PRESET := {
	"galleries_deep": ["knows_tower_path"],   # Ведран в этой же комнате рассказывает о пути
	"counterweights_2": ["ringers_defeated"], # решётка к колокольне открывается победой над звонарями
	"drains_3": ["hookman_defeated"],
	# Головоломки части I: двери решены (саму головоломку проходит бот playtest relics1).
	"lamp_1": ["lamp1_solved"],
	"lamp_2": ["lamp2_shutter", "lamp2_solved"],
	"lamp_3": ["lamp3_solved"],
	"bell_tower": ["tongue_lamp", "tongue_drains", "tongue_weights"],
	"bindery_3": ["binder_defeated", "index_pages", "index_choir", "index_forgotten"],
	"forgotten_1": ["forgotten1_solved"],
	"forgotten_2": ["forgotten2_solved"],
	"aq_anchors": ["aq1_h9", "aq2_h3"],
	"orangery_1": ["orangery1_solved"],
	"chapel_2": ["pendulum_defeated", "weight_aqueduct", "weight_chapel", "weight_orangery"],
	"exit_steps_2": ["threshold_defeated"],
	"city_3": ["nameless_defeated"],
}

## Комнаты, где полая стена стоит на обязательном пути (рушится Колокольным
## зовом, способность к этому времени уже есть): стены убираем сразу.
const BREAK_ON_PATH := ["bindery_1", "exit_steps_1", "city_1"]

## Комнаты, где мост Отзвука стоит на обязательном пути: мост считаем
## постоянной односторонней площадкой (7 секунд хватает с запасом).
const ECHO_ON_PATH := ["exit_steps_1"]

## Известные односторонние/сюжетные места: [комната, точка появления, цель] → причина.
const ALLOW := {
	# Часовня трёх часов: подъём меняет час по дороге (связанные циферблаты), поиск этого
	# не умеет. Подъём целиком проходит бот playtest relics3.
	"chapel_phases|from_chapel|use:top_out": "час меняется по дороге — проверяет playtest relics3",
	# Дверь в Стеллажи — в нише, куда без Нити (печать Памяти) не попасть: так задумано.
	"bindery_2|from_press|door:to_stacks": "только Нитью, после печати Памяти",
	"bindery_2|from_arena|door:to_stacks": "только Нитью, после печати Памяти",
	"bindery_2|rest_bench|door:to_stacks": "только Нитью, после печати Памяти",
	"bindery_2|from_pages|door:to_stacks": "только Нитью, после печати Памяти",
	# Бубенец в шлюзе: с карниза языка (полная вода, доска) — Нитью. Воду поиск не знает,
	# путь проходит бот playtest quests.
	"drains_sluice|quest|bub_sluice": "вода и доска — проверяет playtest quests",
}

const REMOVE_TYPES := ["trigger", "npc", "pickup", "acolyte", "scribe", "bell_bearer", "drowned",
	"enemy_walker", "enemy_floater", "candle_wisp", "enemy_foe", "boss_archivist", "boss_singer", "boss_hookman", "boss_ringers", "boss_binder", "boss_pendulum", "boss_threshold", "pendulum_trap", "boss_nameless", "ambush", "boss_clockwork",
	"bell_warden", "final_trial", "lift", "switch", "dial"]

var ok := 0
var fail := 0
var room: Room
var _clones: Array[Player] = []
var _bad: Dictionary = {}       # клон -> true (ранен шипами/пропастью)
var _exit_hit: Dictionary = {}  # клон -> "exit:left" и т.п.
var _lifts: Array = []          # [A, B, полуширина]
var _switches: Array = []       # [точка, флаг]
var _quest: Array = []          # предметы поручений: [id, точка, способности, точка появления]


## Подъёмник = две остановки (односторонние площадки) и переезд между ними.
func _add_lift_stops(d: Dictionary) -> void:
	var a := WorldConst.tile_feet(int(d["x"]), int(d["y"]))
	var b := WorldConst.tile_feet(int(d.get("to_x", d["x"])), int(d.get("to_y", d["y"])))
	var w := float(d.get("w", 3)) * T
	for p in [a, b]:
		var body := StaticBody2D.new()
		body.collision_layer = WorldConst.LAYER_WORLD
		body.add_to_group("one_way")
		var sh := RectangleShape2D.new()
		sh.size = Vector2(w, 6)
		var col := CollisionShape2D.new()
		col.shape = sh
		col.one_way_collision = true
		col.position = p + Vector2(0, 3)
		body.add_child(col)
		room.add_child(body)
	_lifts.append([a, b, w * 0.5])


func _add_echo_plank(d: Dictionary) -> void:
	var at := WorldConst.tile_feet(int(d["x"]), int(d["y"])) + Vector2(float(d.get("dx", 1)) * T, float(d.get("dy", 0)) * T)
	var w := float(d.get("w", 6)) * T
	var body := StaticBody2D.new()
	body.collision_layer = WorldConst.LAYER_WORLD
	body.add_to_group("one_way")
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, 6)
	var col := CollisionShape2D.new()
	col.shape = sh
	col.one_way_collision = true
	col.position = at + Vector2(w * 0.5, 3)
	body.add_child(col)
	room.add_child(body)


func _ready() -> void:
	Engine.max_fps = 0
	var ids: Array[String] = []
	var args := OS.get_cmdline_user_args()
	for a in args:
		if not a.contains("="):
			ids.append(a)
	if ids.is_empty():
		for f in DirAccess.get_files_at(Room.ROOMS_DIR):
			if f.ends_with(".json") and not f.begins_with("test_"):
				ids.append(f.get_basename())
	ids.sort()
	var t0 := Time.get_ticks_msec()
	for id in ids:
		await _check_room(id)
	print("REACH DONE ok=%d fail=%d (%d s)" % [ok, fail, (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit()


func _abilities_for(id: String) -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("abil="):
			var r: Array = []
			for x in a.substr(5).split(",", false):
				r.append(StringName(x))
			return r
	if id in PART4:
		return [&"dash", &"bell_call", &"thread", &"echo"]
	if id in PART3:
		return [&"dash", &"bell_call", &"thread"]
	if id in PART2:
		return [&"dash", &"bell_call"]
	if id in PART1_DASH:
		return [&"dash"]
	return []


func _check_room(id: String) -> void:
	Game.new_game()
	for a in _abilities_for(id):
		Game.grant_ability(a)
	for f in PRESET.get(id, []):
		Game.set_flag(StringName(f))
	await get_tree().physics_frame
	room = Room.new()
	if not room.build(id):
		room.free()
		return
	add_child(room)
	_lifts.clear()
	_switches.clear()
	_quest.clear()
	for c in room.get_children():
		if id in BREAK_ON_PATH and String(c.name).begins_with("breakable_"):
			c.queue_free()
			continue
		var d: Variant = c.get("data")
		if not d is Dictionary:
			continue
		var dd: Dictionary = d
		var ty := String(dd.get("type", ""))
		if ty == "lift":
			_add_lift_stops(dd)
		elif ty == "echo_bridge" and id in ECHO_ON_PATH:
			_add_echo_plank(dd)
		elif ty == "switch":
			_switches.append([WorldConst.tile_feet(int(dd["x"]), int(dd["y"])), StringName(String(dd.get("flag", "")))])
		if ty == "pickup" and dd.has("reach_with"):
			_quest.append([String(dd.get("id", c.name)), (c as Node2D).position, String(dd["reach_with"]), String(dd.get("reach_from", "")), String(dd.get("reach_flags", ""))])
		if ty in REMOVE_TYPES:
			c.queue_free()
	await get_tree().physics_frame
	# Циферблаты при сборке комнаты ставят свои флаги — заданные флаги возвращаем.
	for f in PRESET.get(id, []):
		Game.set_flag(StringName(f))
	await get_tree().physics_frame
	var targets := _targets()
	var spawns: Dictionary = room.spawns
	if spawns.is_empty() or targets.is_empty():
		room.queue_free()
		return
	for sp in spawns:
		var reached := await _explore(spawns[sp])
		for tg in targets:
			var key := "%s|%s|%s" % [id, sp, tg]
			if reached.has(tg):
				ok += 1
			elif ALLOW.has(key):
				ok += 1
				print("REACH skip %s: %s" % [key, ALLOW[key]])
			else:
				fail += 1
				print("REACH FAIL %s: от %s не дойти до %s" % [id, sp, tg])
		print("REACH %s от %s: %s" % [id, sp, ", ".join(PackedStringArray(reached.keys()))])
	await _check_quest(id, spawns)
	room.queue_free()
	await get_tree().physics_frame


## Предметы поручений: с их способностями дойти до каждого от первой (или заданной) точки появления.
func _check_quest(id: String, spawns: Dictionary) -> void:
	for q in _quest:
		var qk := "%s|quest|%s" % [id, q[0]]
		if ALLOW.has(qk):
			ok += 1
			print("REACH skip %s: %s" % [qk, ALLOW[qk]])
			continue
		for a in String(q[2]).split(",", false):
			if a != "-":
				Game.grant_ability(StringName(a))
		if String(q[2]).contains("bell_call"):
			for c in room.get_children():
				if String(c.name).begins_with("breakable_"):
					c.queue_free()
			await get_tree().physics_frame
		for f in String(q[4]).split(" ", false):
			Game.set_flag(StringName(f))
		var sp: String = q[3] if q[3] != "" else String(spawns.keys()[0])
		var seen := await _explore_seen(spawns[sp])
		var at: Vector2 = q[1]
		var got := false
		for k in seen:
			var p := Vector2(k) * T
			if absf(p.x - at.x) < 1.5 * T and at.y > p.y - 7.0 * T and at.y < p.y + 0.6 * T:
				got = true
				break
		if got:
			ok += 1
			print("REACH %s: предмет %s достаётся (%s)" % [id, q[0], q[2]])
		else:
			fail += 1
			print("REACH FAIL %s: от %s не достать предмет %s (%s)" % [id, sp, q[0], q[2]])


## Поиск мест по всем состояниям переключателей (без учёта целей).
func _explore_seen(start: Vector2) -> Dictionary:
	var all := {}
	var base := {}
	for sw in _switches:
		base[sw[1]] = PRESET.get(room.room_id, []).has(String(sw[1]))
	var states: Array = [[base, [start]]]
	var done := {}
	var dummy := {}
	while not states.is_empty():
		var st: Array = states.pop_front()
		var flags: Dictionary = st[0]
		var key := str(flags)
		if done.has(key):
			continue
		for f in flags:
			Game.set_flag(f, bool(flags[f]))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var seen := await _explore_positions(st[1], dummy)
		done[key] = true
		all.merge(seen)
		for sw in _switches:
			var spos: Vector2 = sw[0]
			for k in seen:
				var p: Vector2 = Vector2(k) * T
				if absf(p.x - spos.x) < 2.5 * T and p.y - spos.y > -T and p.y - spos.y < 6.0 * T:
					var nf := flags.duplicate()
					nf[sw[1]] = not bool(flags[sw[1]])
					states.append([nf, [p]])
					break
	return all


## Цели комнаты: выходы по краям и двери (по положению ступней у двери).
func _targets() -> Dictionary:
	var r := {}
	for side in room.exits:
		r["exit:" + String(side)] = true
	for c in room.get_children():
		var d: Variant = c.get("data")
		var dk := _passage_key(d)
		if dk != "":
			r[dk] = (c as Node2D).position
	return r


## Проход в другую комнату: дверь или «use» с then_room (двери в нефе, садах и т.п.).
func _passage_key(d: Variant) -> String:
	if not d is Dictionary:
		return ""
	var dd: Dictionary = d
	var ty := String(dd.get("type", ""))
	if ty == "door":
		return "door:" + String(dd.get("id", ""))
	if ty == "use" and dd.has("then_room"):
		return "use:" + String(dd.get("id", ""))
	return ""


# ---------------------------------------------------------------- поиск

func _node_key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / T), roundi(p.y / T))


## Поиск по состояниям переключателей: в каждом состоянии — поиск мест.
func _explore(start: Vector2) -> Dictionary:
	var reached := {}
	var base := {}
	for sw in _switches:
		base[sw[1]] = PRESET.get(room.room_id, []).has(String(sw[1]))
	var states: Array = [[base, [start]]]
	var done := {}
	while not states.is_empty():
		var st: Array = states.pop_front()
		var flags: Dictionary = st[0]
		var key := str(flags)
		var known: Dictionary = done.get(key, {})
		var fresh: Array = []
		for sd in st[1]:
			if not known.has(_node_key(sd)):
				fresh.append(sd)
		if fresh.is_empty():
			continue
		for f in flags:
			Game.set_flag(f, bool(flags[f]))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var seen := await _explore_positions(fresh, reached, known)
		done[key] = seen
		if OS.get_cmdline_user_args().has("verbose=1"):
			var ys := {}
			for k in seen:
				ys[k.y] = true
			print("  состояние ", flags, " ярусы: ", ys.keys(), " верх: ", seen.keys().filter(func(k: Vector2i) -> bool: return k.y < 20))
		# Дошёл до переключателя (в пределах удара, в том числе в прыжке) — новое состояние.
		for sw in _switches:
			var sp: Vector2 = sw[0]
			for k in seen:
				var p: Vector2 = Vector2(k) * T
				if absf(p.x - sp.x) < 2.5 * T and p.y - sp.y > -T and p.y - sp.y < 6.0 * T:
					var nf := flags.duplicate()
					nf[sw[1]] = not bool(flags[sw[1]])
					# Переключатель бьют и в прыжке: новое состояние наступает и в воздухе,
					# у вершины прыжка (путник падает и ловит то, что появилось).
					var seeds: Array = [p]
					for off in [Vector2(0, -5 * T), Vector2(2 * T, -5 * T), Vector2(-2 * T, -5 * T)]:
						var q: Vector2 = p + off
						if not room.is_solid_at(q + Vector2(0, -T)) and not room.is_solid_at(q + Vector2(0, -3 * T)):
							seeds.append(q)
					states.append([nf, seeds])
					break
	return reached


func _explore_positions(seeds: Array, reached: Dictionary, known: Dictionary = {}) -> Dictionary:
	var seen := known.duplicate()
	var frontier: Array[Vector2] = []
	for s0 in seeds:
		frontier.append(s0)
		seen[_node_key(s0)] = true
	var start: Vector2 = seeds[0]
	var doors := {}
	for c in room.get_children():
		var d: Variant = c.get("data")
		var dk := _passage_key(d)
		if dk != "":
			doors[dk] = (c as Node2D).position
	_mark_doors(start, doors, reached)
	var rounds := 0
	while not frontier.is_empty() and rounds < 200:
		rounds += 1
		var next: Array[Vector2] = []
		for m in _maneuvers():
			var ends := await _run(frontier, m)
			for e in ends:
				if e is String:
					reached[e] = true
					continue
				var p: Vector2 = e
				_mark_doors(p, doors, reached)
				var pts: Array[Vector2] = [p]
				for lf in _lifts:
					for e2 in [[lf[0], lf[1]], [lf[1], lf[0]]]:
						var from: Vector2 = e2[0]
						if absf(p.x - from.x) <= float(lf[2]) and absf(p.y - from.y) < 8.0:
							pts.append(e2[1])
				for q in pts:
					var k := _node_key(q)
					if not seen.has(k):
						seen[k] = true
						next.append(q)
		frontier = next
	if OS.get_cmdline_user_args().has("verbose=1"):
		var ks: Array = seen.keys()
		ks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		print("  места: ", ks)
	return seen


func _mark_doors(p: Vector2, doors: Dictionary, reached: Dictionary) -> void:
	for dk in doors:
		var dp: Vector2 = doors[dk]
		if absf(dp.x - p.x) < 2.0 * T and absf(dp.y - p.y) < 1.0 * T:
			reached[dk] = true


## Приём: {"dir": -1|1|0, "steps": [[кадр_с, кадр_по, действие], ...], "len": кадров ввода}
func _maneuvers() -> Array:
	var r: Array = []
	for d in [-1, 1]:
		var mv := "move_right" if d > 0 else "move_left"
		r.append({"dir": d, "len": 10, "steps": [[0, 10, mv]]})
		r.append({"dir": d, "len": 40, "steps": [[0, 40, mv]]})
		r.append({"dir": d, "len": 50, "steps": [[0, 30, "jump"], [0, 50, mv]]})
		r.append({"dir": d, "len": 50, "steps": [[0, 30, "jump"], [14, 50, mv]]})
		r.append({"dir": d, "len": 50, "steps": [[0, 30, "jump"], [22, 50, mv]]})
		r.append({"dir": d, "len": 30, "steps": [[0, 5, "jump"], [0, 30, mv]]})
		r.append({"dir": d, "len": 40, "steps": [[0, 30, "jump"], [0, 10, mv]]})
		if Game.has_ability(&"dash"):
			r.append({"dir": d, "len": 25, "steps": [[0, 2, "dash"], [0, 25, mv]]})
			r.append({"dir": d, "len": 50, "steps": [[0, 30, "jump"], [16, 18, "dash"], [0, 50, mv]]})
			r.append({"dir": d, "len": 50, "steps": [[0, 30, "jump"], [24, 26, "dash"], [12, 50, mv]]})
		if Game.has_ability(&"thread"):
			r.append({"dir": d, "len": 60, "steps": [[0, 2, "thread"], [0, 60, mv]]})
			r.append({"dir": d, "len": 60, "steps": [[0, 30, "jump"], [14, 16, "thread"], [0, 60, mv]]})
	r.append({"dir": 0, "len": 12, "steps": [[0, 12, "move_down"], [2, 6, "jump"]]})
	return r


## Ставит по клону в каждую точку, исполняет приём, ждёт, пока все встанут.
## Возвращает для каждого клона точку стояния или строку "exit:<сторона>".
func _run(starts: Array[Vector2], m: Dictionary) -> Array:
	_spawn_clones(starts.size())
	for i in starts.size():
		var c := _clones[i]
		c.reset_state(starts[i])
		c.facing = int(m["dir"]) if int(m["dir"]) != 0 else 1
		c.process_mode = Node.PROCESS_MODE_INHERIT
	_bad.clear()
	_exit_hit.clear()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var n: int = m["len"]
	var settled := {}
	var rect := room.get_rect_px()
	for f in 220:
		Game.set_health(Game.max_health)
		if Game.is_input_locked():
			Game.unlock_input(&"dialogue")
		for st in m["steps"]:
			var a: String = st[2]
			if f == int(st[0]):
				Input.action_press(a)
			elif f == int(st[1]):
				Input.action_release(a)
		await get_tree().physics_frame
		var all_done := f > n
		for i in starts.size():
			var c := _clones[i]
			if c.process_mode == Node.PROCESS_MODE_DISABLED:
				continue
			var side := _out_side(c.position, rect)
			if side != "":
				if room.exits.has(side):
					_exit_hit[c] = "exit:" + side
				else:
					_bad[c] = true
				c.process_mode = Node.PROCESS_MODE_DISABLED
				continue
			if f > n and c.is_on_floor() and absf(c.velocity.x) < 1.0:
				settled[c] = int(settled.get(c, 0)) + 1
			else:
				settled[c] = 0
			if int(settled[c]) < 3:
				all_done = false
		if all_done:
			break
	for st in m["steps"]:
		Input.action_release(String(st[2]))
	var out: Array = []
	for i in starts.size():
		var c := _clones[i]
		if _exit_hit.has(c):
			out.append(_exit_hit[c])
		elif not _bad.has(c) and c.is_on_floor() and int(settled.get(c, 0)) >= 3:
			out.append(c.position)
		c.process_mode = Node.PROCESS_MODE_DISABLED
	return out


func _out_side(p: Vector2, rect: Rect2) -> String:
	if p.x < rect.position.x:
		return "left"
	if p.x > rect.end.x:
		return "right"
	if p.y > rect.end.y + T:
		return "down"
	if p.y < rect.position.y - 50.0:
		return "up"
	return ""


func _spawn_clones(n: int) -> void:
	while _clones.size() < n:
		var c := Player.new()
		c.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(c)
		var me := c
		c.damaged.connect(func() -> void: _bad[me] = true)
		c.hazard_respawned.connect(func() -> void: _bad[me] = true)
		_clones.append(c)
	for c in _clones:
		c.room = room
		c.process_mode = Node.PROCESS_MODE_DISABLED
