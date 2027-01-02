extends Node
## Игровые проверки «руками» без рук: грузит комнату, ставит путника, жмёт кнопки,
## проверяет результат. Запуск:
##   godot --headless --path . res://scenes/debug/playtest.tscn -- <сценарий> [<сценарий> ...]
## Без аргументов — все сценарии. Печатает "PLAY ok/FAIL ..." и "PLAY DONE ok=N fail=M".
## С окном (без --headless) и аргументом shots=<папка> сохраняет снимки экрана.

const FOE := preload("res://scripts/world/entities/enemy_foe.gd")
const BW := preload("res://scripts/world/entities/bell_warden.gd")

var world: World
var ok := 0
var fail := 0
var shots_dir := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var names: Array[String] = []
	for a in args:
		if a.begins_with("shots="):
			shots_dir = a.substr(6)
		else:
			names.append(a)
	Game.new_game()
	world = load("res://scenes/rooms/test_room.tscn").instantiate()
	add_child(world)
	await _frames(3)
	var all := _scenarios()
	if names.is_empty():
		names.assign(all)
	for n in names:
		print("PLAY --- ", n)
		Game.new_game()   # каждый сценарий с чистого листа
		_release_all()
		await call("sc_" + n)
	print("PLAY DONE ok=%d fail=%d" % [ok, fail])
	get_tree().quit()


func _scenarios() -> Array[String]:
	var r: Array[String] = []
	for m in get_method_list():
		var n := String(m["name"])
		if n.begins_with("sc_"):
			r.append(n.substr(3))
	return r


func _check(cond: bool, what: String) -> void:
	if cond:
		ok += 1
		print("PLAY ok   ", what)
	else:
		fail += 1
		print("PLAY FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _press(action: String, frames: int = 1) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


func _hold(action: String) -> void:
	Input.action_press(action)


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "jump", "attack", "interact"]:
		Input.action_release(a)


func _go(room_id: String, spawn: String) -> void:
	_release_all()
	world._load_room(room_id, spawn)
	await _frames(20)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / WorldConst.TILE), floori(p.y / WorldConst.TILE))


func _shot(name: String) -> void:
	if shots_dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots_dir)
	img.save_png(shots_dir.path_join(name + ".png"))


func _enemies() -> Array:
	var r: Array = []
	for n in world.room.get_children():
		if n.has_method("take_hit") and not n.has_method("is_passage"):
			r.append(n)
	return r


# ------------------------------------------------------------------ сценарии

## Скриншот пользователя: верхний ярус колокольни, деревянный мост между каменными полами.
## Спуск вниз должен работать (вниз+прыжок, и просто «вниз» стоя на мосту).
func sc_bell_tower_drop() -> void:
	await _go("bell_tower", "from_top")
	var p := world.player
	p.position = Vector2(23.5 * WorldConst.TILE, 14 * WorldConst.TILE)
	await _frames(20)
	var y0 := p.position.y
	print("  start cell ", _cell(p.position), " on_floor=", p.is_on_floor())
	await _shot("bell_drop_before")
	_hold("move_down")
	await _press("jump", 2)
	await _frames(40)
	_release_all()
	print("  after down+jump cell ", _cell(p.position))
	_check(p.position.y > y0 + 3 * WorldConst.TILE, "колокольня: вниз+прыжок спускает с моста")
	await _shot("bell_drop_after")
	# Просто зажать «вниз» на мосту.
	p.reset_state(Vector2(23.5 * WorldConst.TILE, 14 * WorldConst.TILE))
	await _frames(20)
	_hold("move_down")
	await _frames(40)
	_release_all()
	print("  after hold down cell ", _cell(p.position))
	_check(p.position.y > y0 + 3 * WorldConst.TILE, "колокольня: удержание «вниз» спускает с моста")


## Летающие враги после смерти должны исчезать (раньше огонёк зависал серым навсегда).
func sc_flyer_death() -> void:
	for pair in [["bell_tower", "from_galleries", "candle_wisp"], ["archive_halls", "", "enemy_floater"]]:
		var sp: String = pair[1]
		if sp == "":
			var d: Dictionary = Room.load_data(String(pair[0]))
			for e in d.get("entities", []):
				if str(e.get("type")) == "spawn":
					sp = str(e.get("id"))
					break
		await _go(String(pair[0]), sp)
		var victims: Array = []
		for n in world.room.get_children():
			if n is RoomEntity and str((n as RoomEntity).data.get("type")) == pair[2]:
				victims.append(n)
		_check(not victims.is_empty(), "%s: есть %s" % [pair[0], pair[2]])
		if victims.is_empty():
			continue
		var v: Node2D = victims[0]
		var wr: WeakRef = weakref(v)
		for i in 5:
			if wr.get_ref():
				v.take_hit(1, v.global_position + Vector2(-20, 0))
			await _frames(2)
		await _frames(20)
		await _shot("flyer_death_mid_" + pair[2])
		await _frames(100)
		_check(wr.get_ref() == null, "%s: после смерти исчезает за 2 с" % pair[2])


## Бой с Хранителем колокольни: путник неуязвим, снимки каждые 0.5 с, журнал атак.
var _late_shot := -1


func sc_bell_boss_watch() -> void:
	Game.set_flag(&"met_bell_warden")
	await _go("bell_top", "from_tower")
	var boss: Node2D = world.room.get_node_or_null("warden")
	world.player.position = Vector2(16 * WorldConst.TILE, 19 * WorldConst.TILE)
	var last := -1
	var hits := 0
	var frames := 60 * 40
	for i in frames:
		Game.set_health(Game.max_health)
		await _frames(1)
		var s: int = boss.state
		if s != last:
			print("  t=%.2f state=%s hp=%d phase=%d" % [i / 60.0, boss.S.keys()[s], boss.hp, boss.phase])
			last = s
			_late_shot = i + 18
		if i == _late_shot:
			await _shot("boss_%04d_%s" % [i, boss.S.keys()[s]])
		# Бьём по ~1 удару в 0.7 с, как живой игрок в окна.
		if i > 60 and i % 42 == 0:
			boss.take_hit(1, boss.global_position + Vector2(-20, 0))
			hits += 1
		if boss.state == boss.S.DEAD:
			break
	print("  ударов: ", hits)
	_check(true, "бой просмотрен")


## Хлыст цепью и дрожь пола в «Часе»: высокий хлыст не задевает стоящего
## на полу, низкий — стоящего на уступе; дрожь пола не задевает уступ.
func sc_warden_lash() -> void:
	Game.set_flag(&"met_bell_warden")
	await _go("bell_top", "from_tower")
	var boss: Node2D = world.room.get_node_or_null("warden")
	var p := world.player
	var T := WorldConst.TILE
	p.position = Vector2(16 * T, 19 * T)
	await _frames(30)
	boss._change_phase(2)
	await _frames(90)
	var floor_pos := Vector2(20 * T, 19 * T)
	var ledge_pos := Vector2(15 * T, 15 * T)
	for case in [[84.0, floor_pos, false, "высокий хлыст: на полу цел"], [84.0, ledge_pos, true, "высокий хлыст: на уступе задет"],
			[14.0, ledge_pos, false, "низкий хлыст: на уступе цел"], [14.0, floor_pos, true, "низкий хлыст: на полу задет"]]:
		Game.set_health(Game.max_health)
		p.reset_state(case[1])
		p.set("_invuln", 0.0)
		await _frames(20)
		boss._lash_queue.clear()
		boss._lash_queue.append(case[0])
		boss._lash_begin()
		for i in 70:
			await _frames(1)
			if i == 40:
				await _shot("lash_%d_%s" % [int(case[0]), "ledge" if case[1] == ledge_pos else "floor"])
		var hurt: bool = Game.health < Game.max_health
		_check(hurt == case[2], case[3])
		boss._go(boss.S.IDLE, 5.0)
		await _frames(70)
	# Дрожь пола.
	for case in [[ledge_pos, false, "дрожь пола: уступ спасает"], [floor_pos, true, "дрожь пола: на полу задет"]]:
		Game.set_health(Game.max_health)
		p.reset_state(case[0])
		p.set("_invuln", 0.0)
		await _frames(20)
		boss._go(boss.S.IDLE, 5.0)
		boss._begin_quake()
		for i in 90:
			await _frames(1)
			if i == 50:
				await _shot("quake_%s" % ("ledge" if case[0] == ledge_pos else "floor"))
		_check((Game.health < Game.max_health) == case[1], case[2])
		await _frames(70)


func sc_gate_look() -> void:
	Game.set_flag(&"met_bell_warden")
	Game.set_flag(&"bell_warden_fight", true)
	await _go("bell_top", "from_tower")
	var g: Node2D = world.room.get_node_or_null("arena_gate")
	var boss: Node = world.room.get_node_or_null("warden")
	boss._start_fight()
	await _frames(10)
	_check(not g._open, "решётка арены закрыта в бою")
	_check(g._tex != null, "текстура решётки удерживается (не белый прямоугольник)")
	await _shot("gate_closed")


## Бот-игрок против Хранителя: перепрыгивает волны, уходит от тени и камней,
## бьёт в окна. Проверяет, что бой проходим без «нечестного» урона и что
## все три фазы и «Час» случаются. Урон по путнику считается, путник не умирает.
var jump_hold := 0


func _bot_jump() -> void:
	if jump_hold == 0 and not Input.is_action_pressed("jump") and world.player.is_on_floor():
		Input.action_press("jump")
		jump_hold = 18


func sc_bell_boss_bot() -> void:
	Game.set_flag(&"met_bell_warden")
	Game.set_max_health(5)
	await _go("bell_top", "from_tower")
	var boss: Node2D = world.room.get_node_or_null("warden")
	var p := world.player
	p.position = Vector2(16 * WorldConst.TILE, 19 * WorldConst.TILE)
	var taken := 0
	var seen := {}
	var phases := {}
	p.damaged.connect(func() -> void: taken += 1)
	var t := 0.0
	var last_hp := Game.health
	var hits_by: Dictionary = {}
	jump_hold = 0
	while t < 150.0:
		if Game.health < 2:
			Game.set_health(Game.max_health)
		await _frames(1)
		t += 1.0 / 60.0
		var st: String = boss.S.keys()[boss.state]
		seen[st] = true
		phases[boss.phase] = true
		if Game.health < last_hp:
			var cause := "?"
			for a in p._hurtbox.get_overlapping_areas():
				var nm: String = a.get_script().get_global_name() if a.get_script() else a.name
				if a is BW.Wave:
					nm = "Wave"
				elif a is BW.Rubble:
					nm = "Rubble"
				elif a.get_parent() and a.get_parent().get_parent() == boss:
					nm = "boss:" + str(a.get_index())
				cause = nm
			hits_by[st + "/" + cause] = int(hits_by.get(st + "/" + cause, 0)) + 1
			if cause == "Wave" and int(hits_by.get("_dbg", 0)) < 6:
				hits_by["_dbg"] = int(hits_by.get("_dbg", 0)) + 1
				var ws := []
				for n in world.room.get_children():
					if n is BW.Wave:
						ws.append(Vector2((n as Node2D).position.x, (n as BW.Wave).dir))
				print("    hit: me=", p.position, " v=", p.velocity, " floor=", p.is_on_floor(), " waves=", ws, " boss=", boss.body_pos())
		last_hp = Game.health
		if boss.state == boss.S.DEAD:
			break
		for a in ["move_left", "move_right", "attack"]:
			Input.action_release(a)
		# Прыжок держим ~0.3 с (полный прыжок), между прыжками кнопку отпускаем.
		if jump_hold > 0:
			jump_hold -= 1
			if jump_hold == 0:
				Input.action_release("jump")
		var me := p.position
		var bx: float = boss.body_pos().x
		var danger := false
		# Волны рядом и летят к нам — прыжок.
		for n in world.room.get_children():
			if n is BW.Wave:
				var w: Node2D = n
				var dxw: float = me.x - w.position.x
				if signf(dxw) == float(w.dir) and absf(dxw) < 60.0 and p.is_on_floor():
					_bot_jump()
					danger = true
			elif n is BW.Rubble:
				var r: Node2D = n
				if absf(r.position.x - me.x) < 22.0:
					Input.action_press("move_right" if me.x < r.position.x else "move_left")
					Input.action_release("move_left" if me.x < r.position.x else "move_right")
					danger = true
		# Звон: прыгаем в момент удара, если стоим рядом (как учит телеграф цепей).
		if boss.state == boss.S.TOLL_WINDUP and boss._t < 0.06 and absf(boss.body_pos().x - me.x) < 90.0 and p.is_on_floor():
			_bot_jump()
			danger = true
		if danger:
			continue
		if boss.state in [boss.S.LEAP_AIM, boss.S.LEAP_LOCK, boss.S.LEAP_FALL]:
			var sx: float = boss._shadow_x
			if boss.state != boss.S.LEAP_AIM and absf(sx - me.x) < 70.0:
				Input.action_press("move_right" if me.x > sx else "move_left")
			continue
		var punish: bool = boss.state in [boss.S.KNEEL, boss.S.LEAP_LAND, boss.S.TRANSITION] \
			or (boss.state == boss.S.IDLE and boss._t > 0.35)
		var d := bx - me.x
		var want := 46.0
		if boss.state in [boss.S.SLAM_WINDUP, boss.S.SLAM, boss.S.WALK]:
			want = 120.0   # отойти от молота
		if punish:
			want = 40.0
		if absf(d) > want + 8.0:
			Input.action_press("move_right" if d > 0 else "move_left")
		elif absf(d) < want - 8.0 and not punish:
			Input.action_press("move_left" if d > 0 else "move_right")
		elif punish or boss.state in [boss.S.TOLL_WINDUP]:
			p.facing = 1 if d > 0 else -1
			if int(t * 60.0) % 2 == 0:
				Input.action_press("attack")
	_release_all()
	print("  время %.0f с, получено урона: %d, фазы: %s" % [t, taken, phases.keys()])
	print("  урон по состояниям: ", hits_by)
	print("  состояния: ", seen.keys())
	_check(boss.state == boss.S.DEAD, "бот победил Хранителя")
	_check(phases.has(3) and seen.has("HOUR") and seen.has("LEAP_LAND") and seen.has("KNEEL"), "были все фазы, прыжок и «Час»")


## Волну Хранителя можно перепрыгнуть обычным прыжком (проверка хитбоксов и высоты).
func sc_wave_jump() -> void:
	for trigger in [70.0, 55.0, 40.0, 30.0]:
		await _go("bell_top", "from_tower")
		var p := world.player
		p.position = Vector2(20 * WorldConst.TILE, 19 * WorldConst.TILE)
		await _frames(10)
		var hp0 := Game.health
		var w := BW.Wave.new()
		w.position = p.position + Vector2(160, 0)
		w.dir = -1
		w.speed = 6.5 * WorldConst.MOVE_UNIT
		w.life = 3.0
		world.room.add_child(w)
		var jumped := false
		for i in 120:
			await _frames(1)
			if not is_instance_valid(w):
				break
			var dx: float = w.position.x - p.position.x
			if not jumped and dx < trigger:
				jumped = true
				_bot_jump()
			if jumped and p.velocity.y >= 0.0 and not p.is_on_floor():
				Input.action_release("jump")
		_release_all()
		print("  прыжок за %d px: урон %d" % [trigger, hp0 - Game.health])
		Game.set_health(Game.max_health)
		if is_instance_valid(w):
			w.queue_free()
	_check(true, "волны")


## Удар: попадание быстро после нажатия, стоп-кадр, искры; подсказки обучения появляются.
func sc_attack_feel() -> void:
	await _go("bell_tower", "from_galleries")
	var foe: Node2D = null
	for n in world.room.get_children():
		if n is RoomEntity and str((n as RoomEntity).data.get("type")) == "acolyte":
			foe = n
			break
	var p := world.player
	var b: Node2D = foe.get("body")
	p.reset_state(b.global_position + Vector2(-40, 0))
	p.facing = 1
	await _frames(3)
	var hp0: int = foe.hp
	Input.action_press("attack")
	var frames := 0
	var stopped := false
	for i in 40:
		await get_tree().physics_frame
		frames += 1
		if Engine.time_scale < 0.5:
			stopped = true
		if foe.hp < hp0:
			break
	Input.action_release("attack")
	print("  кадров до попадания: ", frames)
	_check(foe.hp < hp0, "удар попал")
	_check(frames <= 7, "попадание не позже ~0.12 с после нажатия (физ. кадры)")
	await _frames(2)
	if not stopped:
		stopped = Engine.time_scale < 0.5
	print("  стоп-кадр замечен: ", stopped)
	var sparks := 0
	for n in world.get_children():
		if n is CPUParticles2D:
			sparks += 1
	_check(sparks > 0, "искры попадания")
	await _shot("hit_sparks")
	await _frames(30)
	_check(is_equal_approx(Engine.time_scale, 1.0), "время вернулось к норме")
	# Подсказка про спуск: встать на мост (без паузы между подсказками).
	world._hint_cool = 0.0
	p.reset_state(Vector2(23.5 * WorldConst.TILE, 14 * WorldConst.TILE))
	await _frames(30)
	_check(Game.has_flag(&"hint_drop"), "подсказка «спрыгнуть» показана")


## Переписчик: держит дистанцию, бросает кляксу, клякса растекается лужей; вихрь страниц со спрайтом.
func sc_scribe() -> void:
	await _go("archive_stairs", "from_halls")
	_check(world.room.get_node_or_null("scribe_1") != null, "переписчик на лестнице")
	world.player.reset_state(Vector2(34 * 16, 27 * 16))
	await _frames(40)
	await _shot("stairs_landing")
	world.player.reset_state(Vector2(22 * 16, 9 * 16))
	await _frames(40)
	await _shot("stairs_top")
	await _go("archive_halls", "from_heart")
	var sc: Node2D = world.room.get_node_or_null("scribe_2")
	var p := world.player
	var b: Node2D = sc.get("body")
	p.reset_state(b.global_position + Vector2(130, 0))
	var threw := false
	var puddle := false
	var min_d := 9999.0
	for i in 360:
		Game.set_health(Game.max_health)
		await _frames(1)
		min_d = minf(min_d, absf((sc.get("body") as Node2D).global_position.x - p.global_position.x))
		for n in world.room.get_children():
			if n is FOE.Ink:
				threw = true
				if n.get("_puddle") >= 0.0:
					puddle = true
		if i == 90:
			await _shot("scribe_throw")
	_check(threw, "бросил кляксу")
	_check(puddle, "клякса растеклась лужей")
	print("  ближе всего подошёл: ", min_d)
	_check(min_d > 3.0 * WorldConst.MOVE_UNIT - 8.0, "держит дистанцию")
	var fl: Node = world.room.get_node_or_null("pages_1")
	_check(fl != null and fl.get("_sprite") != null, "у вихря страниц есть спрайт")


## Боссы частей II–III: проход по всем фазам, все атаки случаются, снимки.
func _boss_watch(room_id: String, spawn: String, boss_id: String, need: Array) -> void:
	await _go(room_id, spawn)
	var boss: Node2D = world.room.get_node_or_null(boss_id)
	_check(boss != null, "%s на месте" % boss_id)
	if boss == null:
		return
	Game.set_flag(StringName(String(boss.data["flag"]) + "_met"))
	world.player.position = Vector2((float(boss.data["start_x"]) + 2.0) * WorldConst.TILE, world.player.position.y)
	var seen := {}
	var phases := {}
	var last := -1
	var hits := 0
	var hurt := 0
	var pending_hit := false
	var hp_was := Game.max_health
	for i in 60 * 120:
		await _frames(1)
		if Game.health < hp_was:
			hurt += hp_was - Game.health
		Game.set_health(Game.max_health)
		hp_was = Game.max_health
		if boss.stage != BossBase.Stage.FIGHT:
			if boss.stage == BossBase.Stage.DEAD or boss.stage == BossBase.Stage.GONE:
				break
			continue
		var a: int = boss.act
		var an: String = boss.A.keys()[a]
		seen[an] = true
		phases[boss.phase] = true
		if a != last:
			last = a
			if not seen.has(an + "_shot"):
				seen[an + "_shot"] = true
				_late_shot = i + 30
				print("  t=%.1f act=%s hp=%d phase=%d" % [i / 60.0, an, boss.hp, boss.phase])
		if i == _late_shot:
			await _shot("%s_%s_p%d" % [boss_id, an, boss.phase])
		if i % 100 == 0:
			pending_hit = true
		# Певчего бьют только на вдохе (в голосе удары отскакивают).
		if pending_hit and not (boss.has_method("in_voice") and boss.in_voice()):
			pending_hit = false
			boss.take_hit(1, boss.global_position + Vector2(-20, 0))
			hits += 1
	print("  ударов: %d, урона по путнику: %d" % [hits, hurt])
	for k in 600:
		if Dialogue.is_active():
			Dialogue.advance(0)
		await _frames(4)
		if k > 60 and not Dialogue.is_active():
			break
	_check(boss.stage == BossBase.Stage.DEAD or boss.stage == BossBase.Stage.GONE, "%s побеждён" % boss_id)
	_check(phases.has(1) and phases.has(2) and phases.has(3), "%s: три фазы" % boss_id)
	for n in need:
		_check(seen.has(n), "%s: атака %s была" % [boss_id, n])
	await _frames(90)


func sc_archivist_watch() -> void:
	await _boss_watch("archive_heart", "from_halls", "archivist", ["WINDUP", "VOLLEY", "ERASE", "WALL", "ECHO", "ROLL", "SUMMON", "TRANSITION", "FADE_OUT"])


## Своя страница: золотой лист в залпе отбивается ударом посоха, летит
## обратно к архивариусу, тот теряет 2 и замирает (STAGGER).
func sc_archivist_page() -> void:
	await _go("archive_heart", "from_halls")
	var boss: Node2D = world.room.get_node_or_null("archivist")
	var p := world.player
	Game.set_flag(StringName(String(boss.data["flag"]) + "_met"))
	p.position = Vector2((float(boss.data["start_x"]) + 2.0) * WorldConst.TILE, p.position.y)
	var page: Node2D = null
	var swung := false
	var staggered := false
	var found := false
	var hp0 := -1
	for i in 60 * 40:
		await _frames(1)
		Game.set_health(Game.max_health)
		if boss.stage != BossBase.Stage.FIGHT:
			continue
		if page == null:
			for c in world.room.get_children():
				if c.get("golden") == true and c.get("returned") == false:
					page = c
					found = true
					hp0 = boss.hp
					print("  золотая страница t=%.1f" % (i / 60.0))
		elif is_instance_valid(page) and not swung:
			var chest: Vector2 = p.global_position + Vector2(0, -28)
			p.facing = 1 if page.global_position.x > p.global_position.x else -1
			if page.global_position.distance_to(chest) < 52.0:
				swung = true
				_press("attack", 2)
				await _frames(12)
				print("  отбита: ", page.get("returned") if is_instance_valid(page) else "исчезла")
				await _shot("archivist_page_return")
		if swung and boss.act == boss.A.STAGGER:
			staggered = true
			await _frames(20)
			await _shot("archivist_page_stagger")
			break
	_check(found, "в залпе есть золотая страница")
	_check(swung, "путник встретил её ударом")
	_check(staggered, "страница вернулась, архивариус замер")
	_check(hp0 - boss.hp >= 2, "своя страница отняла 2")
	await _frames(60)


func sc_hookman_watch() -> void:
	Game.grant_ability(&"dash")
	await _boss_watch("drains_3", "from_drains2", "hookman", ["WALK", "WINDUP", "THROW", "STUCK", "RETRACT", "SWEEP", "SINK", "RIPPLE", "RISE", "TRANSITION"])


func sc_ringers_watch() -> void:
	Game.grant_ability(&"dash")
	await _boss_watch("counterweights_2", "from_shaft", "ringers", ["WALK", "WINDUP", "STUN", "CHARGE_WIND", "CHARGE"])


func sc_binder_watch() -> void:
	await _boss_watch("bindery_3", "from_loft", "binder", ["WALK", "WINDUP", "THROW", "SEAM", "CROUCH", "AIR", "LAND", "STUCK", "CLOSE", "TRANSITION"])


func sc_pendulum_watch() -> void:
	await _boss_watch("chapel_2", "from_chapel", "pendulum", ["SWING", "FREEZE", "TRANSITION"])


func sc_threshold_watch() -> void:
	await _boss_watch("exit_steps_2", "from_steps", "threshold", ["IDLE", "DASH_WIND", "DASH", "LEAP", "CALL_WIND", "THREAD", "DROP", "REST", "TRANSITION"])


func sc_singer_watch() -> void:
	await _boss_watch("singer_loft", "from_nave", "singer", ["NOTES", "BAND", "CANON", "CHORALE", "TRANSITION"])


## Честность новых атак: высокая стена страниц проходит над стоящим, низкую
## можно перепрыгнуть, столб хорала уходит от шага в сторону.
func sc_boss_dodge() -> void:
	const AR := preload("res://scripts/world/entities/boss_archivist.gd")
	const SG := preload("res://scripts/world/entities/boss_singer.gd")
	await _go("archive_heart", "from_halls")
	var p := world.player
	await _frames(30)
	var feet: Vector2 = p.global_position
	for mode in [[true, false], [false, true], [false, false]]:
		var high: bool = mode[0]
		var jump: bool = mode[1]
		Game.set_health(Game.max_health)
		var w: Node2D = AR.PageWall.new()
		w.set("high", high)
		w.set("dir", 1.0)
		w.set("speed", 6.0 * WorldConst.MOVE_UNIT)
		w.set("x_end", feet.x + 200.0)
		w.position = Vector2(feet.x - 150.0, feet.y)
		world.room.add_child(w)
		for i in 150:
			await _frames(1)
			if not is_instance_valid(w):
				break
			var dx: float = p.global_position.x - w.position.x
			if jump and dx > 0.0 and dx < 46.0 and p.is_on_floor():
				_press("jump", 18)
		await _frames(30)
		if high or jump:
			_check(Game.health == Game.max_health, "стена страниц (%s) уклоняема" % ("высокая" if high else "низкая"))
		else:
			_check(Game.health < Game.max_health, "низкая стена ранит, если не прыгать")
		p.reset_state(feet)
		await _frames(20)
	Game.set_health(Game.max_health)
	var c: Node2D = SG.Column.new()
	c.set("h", 200.0)
	c.set("follow", true)
	c.position = Vector2(feet.x, feet.y - 200.0)
	world.room.add_child(c)
	await _frames(10)
	_hold("move_right")
	await _frames(14)
	_release_all()
	await _frames(60)
	_check(Game.health == Game.max_health, "столб хорала: шаг в сторону спасает")


## Воск: удары копят, удержание лечит, отпускание и урон прерывают.
func sc_wax_heal() -> void:
	await _go("lower_galleries", "from_village")
	var p := world.player
	var foe: Node = world.room.get_node_or_null("acolyte_1")
	var b: Node2D = foe.get("body")
	p.reset_state(b.global_position + Vector2(-40, 0))
	p.facing = 1
	await _frames(5)
	for i in 3:
		Game.set_health(Game.max_health)
		_press("attack", 2)
		await _frames(30)
	_check(Game.wax >= 3, "три удара — три капли воска (%d)" % Game.wax)
	Game.set_wax(3)
	Game.set_health(2)
	p.reset_state(Vector2(13 * WorldConst.TILE, 24 * WorldConst.TILE))
	await _frames(10)
	_hold("heal")
	await _frames(20)
	_release_all()
	await _frames(5)
	_check(Game.health == 2 and Game.wax == 3, "отпустил рано — не лечит")
	_hold("heal")
	await _frames(60)
	_release_all()
	_check(Game.health == 3 and Game.wax == 0, "держал ~1 с — свеча зажглась, воск потрачен")
	_hold("heal")
	await _frames(70)
	_release_all()
	_check(Game.health == 3, "без воска лечения нет")


## Рывок: без способности не работает; со способностью — ~3.5 U; пропасть к
## оплывшей свече без рывка не перепрыгнуть, с рывком — да.
func sc_dash() -> void:
	await _go("lower_galleries", "from_village")
	var p := world.player
	var T := WorldConst.TILE
	p.reset_state(Vector2(8 * T, 24 * T))
	await _frames(10)
	var x0: float = p.position.x
	p.facing = 1
	_press("dash", 2)
	await _frames(20)
	_check(absf(p.position.x - x0) < 4.0, "без «Лёгкого шага» рывка нет")
	# Подбираем: путь наверх по уступам к полке.
	p.reset_state(Vector2(6 * T, 14 * T))
	await _frames(20)
	_check(Game.has_ability(&"dash"), "«Лёгкий шаг» на полке подобран")
	await _shot("dash_shelf")
	p.reset_state(Vector2(4 * T, 14 * T))
	await _frames(10)
	x0 = p.position.x
	_press("dash", 2)
	await _frames(20)
	var dist: float = p.position.x - x0
	print("  рывок: ", dist)
	_check(dist > 3.0 * WorldConst.MOVE_UNIT and dist < 4.2 * WorldConst.MOVE_UNIT, "рывок ~3.5 U")
	var w: Node = world.room.get_node_or_null("wisp_1")
	if w:
		w.queue_free()   # здесь проверяем только расстояние, не бой
	for use_dash in [false, true]:
		Game.set_health(Game.max_health)
		p.reset_state(Vector2(45 * T, 14 * T))
		await _frames(10)
		_hold("move_right")
		var hurt := false
		var reached := false
		for i in 120:
			await _frames(1)
			if p.position.x > 49.6 * T and p.position.x < 50.5 * T:
				if use_dash:
					_press("dash", 2)
				else:
					_press("jump", 3)
			if Game.health < Game.max_health:
				hurt = true
				break
			if p.position.x > 58 * T:
				reached = true
				break
		_release_all()
		if use_dash:
			_check(reached and not hurt, "лаз с шипами: рывком проходится")
		else:
			_check(hurt and not reached, "лаз с шипами: прыжком не перепрыгнуть")
	await _frames(30)
	_check(Game.wax_max == 12, "оплывшая свеча: запас воска 12")
	await _shot("dash_ledge")


## Колокольный зов: без способности/воска нет; будит немой колокольчик (меч —
## нет), открывает келью; ранит и оглушает врага; рушит треснувшую стену.
func sc_bell_call() -> void:
	var T := WorldConst.TILE
	await _go("galleries_deep", "from_galleries")
	var p := world.player
	var chime: Node2D = world.room.get_node_or_null("chime_deep")
	_check(chime != null, "немой колокольчик в глубине галерей")
	for e in _enemies():
		if "hp" in e:
			e.queue_free()   # проверяем колокольчик, не бой
	p.reset_state(chime.global_position + Vector2(-40, 0))
	p.facing = 1
	await _frames(10)
	print("  после установки: ", p.global_position, " floor ", p.is_on_floor())
	_press("attack", 2)
	await _frames(25)
	_check(not Game.has_flag(&"chime_deep"), "меч колокольчик не будит")
	Game.set_wax(3)
	_press("call", 2)
	await _frames(30)
	_check(not Game.has_flag(&"chime_deep") and Game.wax == 3, "без Колокольного зова ничего")
	Game.grant_ability(&"bell_call")
	await _frames(400)   # объявление способности
	print("  ввод заблокирован: ", Game.is_input_locked(), " игрок ", p.global_position, " колокольчик ", chime.global_position, " wax ", Game.wax)
	Game.set_wax(2)
	_press("call", 2)
	await _frames(30)
	_check(not Game.has_flag(&"chime_deep"), "без воска зов не звучит")
	Game.set_wax(3)
	_press("call", 2)
	await _frames(40)
	print("  wax после зова: ", Game.wax, " flag ", Game.has_flag(&"chime_deep"))
	_check(Game.has_flag(&"chime_deep") and Game.wax == 0, "зов будит колокольчик, тратит 3 воска")
	var g: Node = world.room.get_node_or_null("vault_gate")
	await _frames(30)
	_check(g != null and g.get("_open") == true, "решётка кельи открылась")
	await _shot("bell_call_vault")
	# Враг.
	await _go("lower_galleries", "from_village")
	var foe: Node = world.room.get_node_or_null("acolyte_1")
	var b: Node2D = foe.get("body")
	p.reset_state(b.global_position + Vector2(-50, 0))
	await _frames(3)
	var hp0: int = foe.get("hp")
	Game.set_wax(3)
	_press("call", 2)
	await _frames(16)
	_check(int(foe.get("hp")) == hp0 - 2, "зов ранит врага на 2")
	_check(float(foe.get("_knock")) > 0.8, "и оглушает")
	await _shot("bell_call_foe")
	# Треснувшая стена (клетки 'B' x=10, y=36..41).
	p.reset_state(Vector2(13 * T, 42 * T))
	await _frames(10)
	Game.set_wax(3)
	_press("call", 2)
	await _frames(30)
	var broken := false
	for k in Game.flags:
		if String(k).begins_with("broken_lower_galleries"):
			broken = true
	_check(broken, "зов рушит треснувшую стену")
	Game.new_game()
	Game.break_seal(&"order")
	_check(Game.has_ability(&"bell_call"), "печать Порядка даёт Колокольный зов")


## Нить: без способности не тянет; по закладкам зала — к верхнему карнизу.
func sc_thread() -> void:
	var T := WorldConst.TILE
	await _go("archive_halls", "from_stairs")
	var p := world.player
	for e in _enemies():
		if "hp" in e:
			e.queue_free()
	p.reset_state(Vector2(56 * T, 18 * T))
	p.facing = 1
	await _frames(10)
	var y0: float = p.position.y
	_press("thread", 2)
	await _frames(20)
	_check(absf(p.position.y - y0) < 2.0, "без Нити не тянет")
	Game.grant_ability(&"thread")
	await _frames(5)
	_check(p.thread_target() != Vector2.INF, "закладка в пределах нити")
	var got := false
	for i in 600:
		await _frames(1)
		if Game.wax_max > 9:
			got = true
			break
		if i == 0:
			_hold("move_right")
		var tg: Vector2 = p.thread_target()
		if i % 6 == 0 and float(p.get("_thread_t")) <= 0.0 and tg != Vector2.INF and tg.x > p.position.x + 8.0:
			_press("thread", 2)
		if i == 70:
			await _shot("thread_pull")
	_release_all()
	_check(got, "по закладкам до верхнего карниза (запас воска)")
	print("  путник: ", p.position / T)
	# Стена между путником и закладкой — нить не цепляется.
	p.reset_state(Vector2(40 * T, 14 * T))
	await _frames(10)
	var a: Vector2 = p.thread_target()
	_check(a == Vector2.INF or a.y < 14 * T, "сквозь пол галереи нить не идёт")


## Способности в бою: рывок проходит сквозь врага без урона; Нить цепляется
## за летучего врага, путник отталкивается от него вверх, а врага отбрасывает.
func sc_ability_combat() -> void:
	await _go("lower_galleries", "from_village")
	var p := world.player
	Game.grant_ability(&"dash")
	await _frames(400)
	var foe: Node = world.room.get_node_or_null("acolyte_1")
	var b: Node2D = foe.get("body")
	for e in _enemies():
		if e != foe and "hp" in e:
			e.queue_free()
	Game.set_health(Game.max_health)
	# На ровный пол у верхнего карниза (без стен между путником и врагом).
	var T := WorldConst.TILE
	p.reset_state(Vector2(41 * T, 14 * T))
	p.facing = 1
	b.global_position = Vector2(41 * T + 56, 14 * T - 2)
	await _frames(3)
	_press("dash", 2)
	await _frames(16)
	print("  путник ", p.global_position.x, " враг ", b.global_position.x, " здоровье ", Game.health)
	_check(p.global_position.x > b.global_position.x + 8.0, "рывок проносит сквозь врага")
	_check(Game.health == Game.max_health, "в рывке касание врага не ранит")
	await _frames(40)
	# Нить за летучего врага (вихрь страниц в архиве).
	await _go("archive_halls", "from_stairs")
	p = world.player
	Game.grant_ability(&"thread")
	await _frames(400)
	var fl: Node = null
	for e in _enemies():
		if e.has_method("thread_struck") and fl == null and e.get_script().resource_path.ends_with("enemy_floater.gd"):
			fl = e
		elif "hp" in e:
			e.queue_free()
	_check(fl != null and fl.is_in_group("thread_anchor"), "вихрь страниц — цель для Нити")
	var fb: Node2D = fl.get("body")
	Game.set_health(Game.max_health)
	var placed := false
	for off in [Vector2(-90, 50), Vector2(90, 50), Vector2(-60, 80), Vector2(60, 80), Vector2(0, 90)]:
		p.reset_state(fb.global_position + off)
		p.facing = 1 if off.x < 0 else -1
		await _frames(1)
		if p.thread_target() != Vector2.INF and p.get("_thread_pick") == fl:
			placed = true
			break
	_check(placed, "прицел Нити на враге")
	_press("thread", 2)
	var bounced := false
	for i in 50:
		await _frames(1)
		if float(p.get("_thread_t")) <= 0.0 and p.velocity.y < -8.0 * WorldConst.MOVE_UNIT:
			bounced = true
			break
	print("  скорость ", p.velocity / WorldConst.MOVE_UNIT, " отброс врага ", fl.get("_knock"), " здоровье ", Game.health)
	_check(bounced, "от врага путник отталкивается вверх")
	_check((fl.get("_knock") as Vector2).y > 0.0, "врага отбрасывает вниз")
	await _shot("thread_foe")
	await _frames(20)
	_check(Game.health == Game.max_health, "касание на нити не ранит")


## Певчий: в голосе удары отскакивают, на вдохе проходят; над хорами
## закладки для Нити.
func sc_singer_breath() -> void:
	await _go("singer_loft", "from_nave")
	var boss: Node2D = world.room.get_node_or_null("singer")
	var p := world.player
	Game.set_flag(StringName(String(boss.data["flag"]) + "_met"))
	p.position = Vector2((float(boss.data["start_x"]) + 2.0) * WorldConst.TILE, p.position.y)
	var voice_ok := false
	var breath_ok := false
	for i in 60 * 30:
		await _frames(1)
		Game.set_health(Game.max_health)
		if boss.stage != BossBase.Stage.FIGHT or boss.invulnerable:
			continue
		var hp0: int = boss.hp
		if boss.in_voice() and not voice_ok:
			boss.take_hit(1, boss.global_position)
			voice_ok = boss.hp == hp0
			print("  в голосе: hp ", hp0, " -> ", boss.hp)
			await _frames(10)
			await _shot("singer_voice_hint")
		elif not boss.in_voice() and voice_ok and not breath_ok:
			await _frames(10)
			await _shot("singer_breath")
			hp0 = boss.hp
			boss.take_hit(1, boss.global_position)
			breath_ok = boss.hp == hp0 - 1
			print("  на вдохе: hp ", hp0, " -> ", boss.hp)
		if voice_ok and breath_ok:
			break
	_check(voice_ok, "певчий в голосе неуязвим")
	_check(breath_ok, "на вдохе удар проходит")
	var n := 0
	for c in world.room.get_children():
		if c.is_in_group("thread_anchor") and c.get_script().resource_path.ends_with("anchor.gd"):
			n += 1
	_check(n == 3, "над хорами три закладки")
	Game.grant_ability(&"thread")
	p.reset_state(Vector2(20 * WorldConst.TILE, 18 * WorldConst.TILE))
	await _frames(5)
	_check(p.thread_target() != Vector2.INF, "с пола арены закладка в пределах нити")


## Воздух комнат: пылинки/споры/пепел есть, в деревне нет.
func sc_ambient() -> void:
	for pair in [["archive_halls", "from_stairs", true], ["lower_galleries", "from_village", true],
			["hourless_gallery", "from_gardens", true], ["lantern_village", "from_court", false], ["church_court", "from_village", true]]:
		var spawn: String = pair[1]
		if spawn == "":
			await _go(pair[0], "default")
		else:
			await _go(pair[0], spawn)
		await _frames(30)
		var amb: Node = world.room.get_node_or_null("Ambient")
		_check((amb != null) == pair[2], "%s: воздух %s" % [pair[0], "есть" if pair[2] else "нет"])
		await _shot("ambient_" + String(pair[0]))


## Полая стена в колокольне: меч не берёт (глухой стук), Колокольный зов
## рушит; за ней ниша с запасом воска.
func sc_hollow_wall() -> void:
	var T := WorldConst.TILE
	await _go("bell_tower", "from_galleries")
	var p := world.player
	for e in _enemies():
		if "hp" in e:
			e.queue_free()
	var wall: Node = null
	for c in world.room.get_children():
		if c.get_script() == Room.BREAKABLE_SCRIPT and c.get("_hollow") == true:
			wall = c
	_check(wall != null, "полая стена в колокольне")
	p.reset_state(Vector2(39.5 * T, 44 * T))
	p.facing = 1
	await _frames(10)
	for k in 4:
		_press("attack", 2)
		await _frames(24)
	_check(is_instance_valid(wall), "меч полую стену не берёт")
	Game.grant_ability(&"bell_call")
	await _frames(400)
	p.reset_state(Vector2(39.5 * T, 44 * T))
	await _frames(200)
	await _shot("hollow_hum")
	Game.set_wax(3)
	var wm: int = Game.wax_max
	_press("call", 2)
	await _frames(20)
	_check(not is_instance_valid(wall), "Колокольный зов рушит полую стену")
	await _shot("hollow_open")
	_hold("move_right")
	await _frames(60)
	_release_all()
	_check(Game.wax_max == wm + 3, "в нише запас воска (+3)")
	print("  путник ", p.position / T)


## Отзвук: без способности моста нет; со способностью — мост держит 7 с и тает.
func sc_echo() -> void:
	var T := WorldConst.TILE
	await _go("hourless_gallery", "from_gardens")
	var p := world.player
	for e in _enemies():
		if "hp" in e:
			e.queue_free()
	var br: Node = world.room.get_node_or_null("echo_l1")
	_check(br != null, "обрушенный мост в Галерее без часов")
	p.reset_state(Vector2(28.5 * T, 30 * T))
	p.facing = -1
	await _frames(10)
	_press("interact", 2)
	await _frames(5)
	_check(not br.is_active(), "без Отзвука мост не возвращается")
	Game.break_seal(&"time")
	_check(Game.has_ability(&"echo"), "печать Времени даёт Отзвук")
	await _frames(10)
	_check(p.get_current_interactable() == br, "у моста он — ближайшее действие")
	_press("interact", 2)
	await _frames(5)
	_check(br.is_active(), "мост вспомнился")
	await _shot("echo_bridge")
	_hold("move_left")
	var got := false
	for i in 300:
		await _frames(1)
		if Game.max_health > 5:
			got = true
			break
	_release_all()
	_check(got, "по мосту до ниши (сосуд)")
	await _frames(60 * 8)
	_check(not br.is_active(), "мост снова растаял")


## Хранитель: таран перепрыгивается; гудящий Колокол от удара снизу
## оглушает Хранителя у стены (окно ответа), молчащий — нет.
func sc_bell_charge_resound() -> void:
	Game.set_flag(&"met_bell_warden")
	await _go("bell_top", "from_tower")
	var T := WorldConst.TILE
	var boss: Node2D = world.room.get_node_or_null("warden")
	var p := world.player
	p.reset_state(Vector2(20 * T, 19 * T))
	await _frames(20)
	boss._start_fight()
	await _frames(5)
	# Таран: Хранитель справа, путник слева, прыжок, когда до него ~70 px.
	boss.set("_charge_dir", -1)
	boss.set("facing", -1)
	boss.call("_go", boss.S.CHARGE_WINDUP, 0.6)
	Game.set_health(Game.max_health)
	var jumped := false
	for i in 120:
		await _frames(1)
		var bx: float = boss.body_pos().x
		if not jumped and boss.state == boss.S.CHARGE and bx - p.position.x < 120.0:
			jumped = true
			_press("jump", 20)
		if boss.state == boss.S.WALL_STUN:
			break
	_check(Game.health == Game.max_health, "таран перепрыгивается")
	_check(boss.state == boss.S.WALL_STUN, "таран — удар о стену, Хранитель оглушён")
	await _shot("bw_wall_stun")
	# Молчащий Колокол: удар снизу ничего не даёт.
	boss.set("_hum", 0.0)
	var hp0: int = boss.hp
	p.reset_state(Vector2(22.5 * T, 19 * T))
	await _frames(5)
	_hold("move_up")
	await _press("jump", 12)
	await _press("attack", 2)
	await _frames(20)
	_release_all()
	_check(boss.hp == hp0 and boss.state != boss.S.RESOUND, "молчащий Колокол не отвечает")
	# Гудящий: таран снова, после удара о стену бьём Колокол.
	await _frames(60)
	boss.set("_hum", 2.5)
	boss.call("_go", boss.S.WALL_STUN, 1.0)
	p.reset_state(Vector2(22.5 * T, 19 * T))
	await _frames(5)
	_hold("move_up")
	await _press("jump", 12)
	await _press("attack", 2)
	await _frames(10)
	_release_all()
	_check(boss.state == boss.S.RESOUND, "гудящий Колокол отвечает — Хранитель оглушён звоном")
	_check(boss.hp <= hp0 - 2, "звон ранит Хранителя")
	await _frames(20)
	await _shot("bw_resound")
	# С уступа Колокол тоже достаётся.
	await _frames(200)
	boss.call("_go", boss.S.WALL_STUN, 3.0)
	boss.set("_hum", 2.5)
	Game.set_health(Game.max_health)
	p.reset_state(Vector2(16 * T, 15 * T))
	await _frames(5)
	p.facing = 1
	_hold("move_right")
	await _press("jump", 10)
	_release_all()
	_hold("move_up")
	print("  с уступа: игрок ", p.position, " гул ", boss.get("_hum"), " state ", boss.S.keys()[boss.state])
	await _press("attack", 2)
	await _frames(15)
	_release_all()
	_check(float(boss.get("_hum")) == 0.0, "с уступа до Колокола дотянуться можно")


func sc_nameless_watch() -> void:
	await _boss_watch("city_3", "from_square", "nameless", ["WALK", "WINDUP", "SWING", "VANISH", "DOOR", "APPEAR", "CALL", "RECOVER", "TRANSITION"])


## Засада на площади Затворённого города: решётки закрываются, три волны,
## после последней — флаг town_square_defeated и решётки открыты.
func sc_ambush_square() -> void:
	await _go("city_2", "from_city3")
	var amb: Node2D = world.room.get_node_or_null("town_square")
	_check(amb != null, "засада на месте")
	if amb == null:
		return
	world.player.position = Vector2(50 * WorldConst.TILE, world.player.position.y)
	var waves_seen := {}
	for i in 60 * 60:
		await _frames(1)
		Game.set_health(Game.max_health)
		if Game.has_flag(&"town_square_defeated"):
			break
		if Game.has_flag(&"town_square_fight") and not waves_seen.has("closed"):
			waves_seen["closed"] = true
			await _shot("ambush_closed")
		var w: int = amb._wave
		if w >= 0 and not waves_seen.has(w):
			waves_seen[w] = true
			print("  волна %d: врагов %d" % [w, amb._alive.size()])
			await _frames(40)
			await _shot("ambush_wave%d" % w)
		if i % 20 == 0:
			for e in amb._alive:
				if is_instance_valid(e) and e.has_method("take_hit") and int(e.get("hp")) > 0:
					e.take_hit(1, e.global_position + Vector2(-20, 0))
	_check(waves_seen.has("closed"), "решётки закрывались")
	_check(waves_seen.has(0) and waves_seen.has(1) and waves_seen.has(2), "три волны")
	_check(Game.has_flag(&"town_square_defeated"), "засада пройдена")
	_check(not Game.has_flag(&"town_square_fight"), "решётки снова открыты")
	await _frames(30)
	await _shot("ambush_done")


## Неподвижные зоны урона (полоса, столб, чернила, стена страниц) должны
## задевать путника, который стоит на месте и не двигается.
func sc_static_hazards() -> void:
	const SGc := preload("res://scripts/world/entities/boss_singer.gd")
	const ARc := preload("res://scripts/world/entities/boss_archivist.gd")
	await _go("the_exit", "trial")
	var p := world.player
	var T := WorldConst.TILE
	await _frames(30)
	var feet := p.global_position
	var parent: Node = world.room
	for kind in ["band", "column", "ink"]:
		Game.set_health(Game.max_health)
		p.reset_state(feet)
		p.set("_invuln", 0.0)
		await _frames(20)
		var local: Vector2 = feet - (parent as Node2D).global_position
		var n: Node2D
		match kind:
			"band":
				var b := SGc.Band.new()
				b.x0 = local.x - 200.0
				b.x1 = local.x + 200.0
				b.y_top = local.y - 3.0 * T
				b.y_bot = local.y
				n = b
			"column":
				var c := SGc.Column.new()
				c.position = Vector2(local.x, local.y - 200.0)
				c.h = 200.0
				n = c
			"ink":
				var e := ARc.Ink.new()
				e.position = local
				n = e
		parent.add_child(n)
		for i in 180:
			_release_all()
			await _frames(1)
			if Game.health < Game.max_health:
				break
		_check(Game.health < Game.max_health, "стоящего задевает: " + kind)
		if is_instance_valid(n):
			n.queue_free()
		await _frames(60)


## «Выход»: смерть во время испытания не должна оставлять пустую комнату.
func sc_exit_trial_death() -> void:
	await _go("the_exit", "from_nave")
	Dialogue.event_fired.emit({"type": "scene", "id": "final_trial_start"})
	Game.set_flag(&"ending_exit_chosen")
	await _frames(30)
	_check(Game.has_flag(&"final_trial_active"), "испытание идёт")
	Game.respawn_room = "the_exit"
	Game.respawn_spawn = &"from_nave"
	Game.set_health(1)
	world.player.set("_invuln", 0.0)
	var old_room: Node = world.room
	world.player.take_damage(1, world.player.global_position + Vector2(20, 0))
	var reloaded := false
	for i in 600:
		await _frames(1)
		if not reloaded and world.room != old_room and not Game.is_input_locked():
			reloaded = true
		if reloaded and Game.has_flag(&"final_trial_active"):
			break
	_check(reloaded, "после смерти комната загружена заново")
	_check(not Game.has_flag(&"final_trial_done"), "испытание не засчитано смертью")
	_check(Game.has_flag(&"final_trial_active"), "после смерти испытание началось заново")
	var trial: Node = world.room.get_node_or_null("trial")
	_check(trial != null and int(trial.get("st")) == 1, "испытание в ходу")


## Кольцо голоса: в разрыве цел, вне разрыва задет.
func sc_singer_ring() -> void:
	const SGc := preload("res://scripts/world/entities/boss_singer.gd")
	await _go("singer_loft", "from_nave")
	var boss: Node2D = world.room.get_node_or_null("singer")
	var p := world.player
	var T := WorldConst.TILE
	Game.set_flag(&"singer_met")
	p.reset_state(Vector2(15 * T, 19 * T))
	await _frames(30)
	boss.stage = BossBase.Stage.FIGHT
	boss.set("_t", 999.0)
	var mouth: Vector2 = boss.global_position + Vector2(0, -48)
	for case in [[true, "кольцо: в разрыве цел"], [false, "кольцо: вне разрыва задет"]]:
		Game.set_health(Game.max_health)
		p.reset_state(Vector2(15 * T, 19 * T))
		p.set("_invuln", 0.0)
		await _frames(10)
		var r := SGc.Ring.new()
		r.position = mouth - world.room.global_position
		var ang := (p.global_position + Vector2(0, -28) - mouth).angle()
		r.gap = ang if case[0] else ang + PI
		r.gap_half = 0.3
		r.warn = 0.6
		r.speed = 200.0
		r.max_r = 480.0
		world.room.add_child(r)
		for i in 240:
			_release_all()
			await _frames(1)
			if i == 70:
				await _shot("ring_%s" % ("gap" if case[0] else "hit"))
			if not is_instance_valid(r):
				break
		_check((Game.health < Game.max_health) != case[0], case[1])
		await _frames(30)


## «Допой»: песня-испытание, потом печать Времени.
func sc_singer_vigil() -> void:
	Game.set_flag(&"singer_met")
	Game.set_flag(&"singer_let_finish")
	await _go("singer_loft", "from_nave")
	var boss: Node2D = world.room.get_node_or_null("singer")
	boss.data["vigil_seconds"] = 9.0
	boss.set("_vigil_total", 9.0)
	var p := world.player
	p.reset_state(Vector2((float(boss.data["start_x"]) + 3.0) * WorldConst.TILE, p.position.y))
	var started := false
	var hurt := false
	var shot := 0
	for i in 60 * 14:
		await _frames(1)
		if boss.get("_vigil"):
			started = true
			if Game.health < Game.max_health:
				hurt = true
			var hp0: int = boss.hp
			boss.take_hit(1, boss.global_position)
			if i % 120 == 0:
				_check(boss.hp == hp0, "песня: удары его не трогают")
			Game.set_health(Game.max_health)
			if i % 150 == 0 and shot < 4:
				shot += 1
				await _shot("vigil_%d" % shot)
		if Dialogue.is_active():
			break
	_check(started, "песня началась")
	_check(boss.get("_vigil") == false, "песня кончилась")
	_check(not Game.has_flag(&"singer_fight"), "решётка открыта после песни")
	for i in 60 * 10:
		if not Dialogue.is_active():
			break
		Dialogue.advance()
		await _frames(10)
	await _frames(60)
	_check(Game.is_seal_broken(&"time"), "печать Времени сломана после песни")
	print("  задет песней: ", hurt)


## «Допой»: погиб во время песни — при возвращении песня начинается заново.
func sc_singer_vigil_death() -> void:
	Game.set_flag(&"singer_met")
	Game.set_flag(&"singer_let_finish")
	await _go("singer_loft", "from_nave")
	var boss: Node2D = world.room.get_node_or_null("singer")
	var p := world.player
	var sx := (float(boss.data["start_x"]) + 3.0) * WorldConst.TILE
	p.reset_state(Vector2(sx, p.position.y))
	for i in 120:
		await _frames(1)
		if boss.get("_vigil"):
			break
	_check(bool(boss.get("_vigil")), "песня началась")
	Game.respawn_room = "singer_loft"
	Game.respawn_spawn = &"from_nave"
	var old_room: Node = world.room
	Game.set_health(1)
	p.set("_invuln", 0.0)
	p.take_damage(1, p.global_position + Vector2(20, 0))
	for i in 600:
		await _frames(1)
		if world.room != old_room and not Game.is_input_locked():
			break
	await _frames(10)
	var boss2: Node2D = world.room.get_node_or_null("singer")
	_check(boss2 != null and boss2 != boss, "комната загружена заново")
	_check(not Game.has_flag(&"singer_fight"), "после смерти решётка открыта")
	world.player.reset_state(Vector2(sx, world.player.position.y))
	for i in 180:
		await _frames(1)
		if boss2.get("_vigil"):
			break
	_check(bool(boss2.get("_vigil")), "песня началась заново")
	_check(not Game.is_seal_broken(&"time"), "печать ещё цела")


## Двери посреди комнат стоят в стене до потолка (храм) или в домике (посёлок).
func sc_door_tour() -> void:
	for rid in ["church_court", "copyists_quarter", "lantern_village", "reading_rooms", "cistern_halls", "chapel_1", "eternal_nave", "the_exit", "church_evening"]:
		await _go(rid, "default")
		var n := 0
		for e in world.room.get_children():
			if not ("data" in e) or typeof(e.data) != TYPE_DICTIONARY:
				continue
			var prop := String(e.data.get("prop", ""))
			if not (prop.ends_with("door_closed.png") or prop.ends_with("door_open.png") or prop.ends_with("gate.png")):
				continue
			world.player.position = e.position + Vector2(-40, 0)
			await _frames(25)
			await _shot("door_%s_%d" % [rid, n])
			n += 1
		_check(true, "%s: дверей %d" % [rid, n])


## Снимки пролога: пустошь по дороге и церковь снаружи, комната внутри.
func sc_prologue_look() -> void:
	await _go("wasteland", "default")
	for x in [6, 30, 60, 92, 100]:
		world.player.position = Vector2(x * WorldConst.TILE, 20 * WorldConst.TILE)
		await _frames(40)
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n.layer >= 5:
				n.visible = false
		await _shot("prologue_wasteland_%d" % x)
	await _go("church_evening", "default")
	await _frames(30)
	await _shot("prologue_church_evening")
	_check(true, "пролог снят")


## Снимки ближних планов локаций и героя в движении (ходьба, бег).
func sc_area_look() -> void:
	var ids: Array = ["archive_halls", "church_court", "cistern_halls", "copyists_quarter", "lantern_village", "wasteland"]
	if OS.get_cmdline_user_args().has("area3"):
		ids = ["bell_tower", "the_exit"]
	elif OS.get_cmdline_user_args().has("area2"):
		ids = ["still_gardens", "eternal_nave", "the_exit", "reading_rooms", "drains_1", "galleries_deep"]
	for rid in ids:
		await _go(rid, "default")
		await _frames(30)
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n.layer >= 5:
				n.visible = false
		await _shot("area_%s" % rid)
		Input.action_press("move_right")
		for i in 4:
			await _frames(3)
			await _shot("area_%s_walk%d" % [rid, i])
		_release_all()
	_check(true, "локации сняты")


## Сцена входа в храм: кадры по ходу (герой на полу, дверь, вспышка, отъезд камеры).
func sc_reveal_look() -> void:
	var inst: Node = load("res://scenes/cutscenes/sacred_space_reveal.tscn").instantiate()
	inst.set("_done", true)            # не уходить в Flow.next по окончании диалога
	world.visible = false
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.layer >= 5 and not inst.is_ancestor_of(n):
			n.visible = false
	add_child(inst)
	inst.set("_done", true)
	if not Dialogue.is_active():
		inst.call("_reveal_pan")
	for i in 14:
		await get_tree().create_timer(1.5).timeout
		if Dialogue.is_active():
			Dialogue.advance()
		await _shot("reveal_%02d" % i)
	var hero: AnimatedSprite2D = inst.get("hero")
	_check(hero != null and is_equal_approx(hero.position.y, 150.0), "герой стоит на полу")
	inst.queue_free()
	world.visible = true
	Game.unlock_input(&"cutscene")
	await _frames(5)
	world.player.get_node_or_null("Camera2D")
	for c in get_tree().root.find_children("*", "Camera2D", true, false):
		if world.is_ancestor_of(c):
			c.make_current()


## Снимки жителей (NPC) в их комнатах: герой встаёт рядом с каждым.
func sc_npc_look() -> void:
	var k := 0
	for rid in ["lantern_village", "church_court", "copyists_quarter", "still_gardens", "cistern_halls", "galleries_deep", "the_exit"]:
		await _go(rid, "default")
		await _frames(20)
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n.layer >= 5:
				n.visible = false
		var npcs: Array = []
		for n in get_tree().root.find_children("*", "", true, false):
			var sc = n.get_script()
			if sc and String(sc.resource_path).ends_with("entities/npc.gd"):
				npcs.append(n)
		for n in npcs:
			if is_instance_valid(n):
				world.player.position = n.global_position + Vector2(-56, -8)
				await _frames(40)
				await _shot("npc_%s_%d" % [rid, k])
				k += 1
	_check(k > 0, "жители сняты: %d" % k)


## Часовой ход: бот ставит три стопора, в окне заклинивания бьёт ядро.
func sc_clockwork_watch() -> void:
	await _go("chapel_2", "from_chapel")
	var boss: Node2D = world.room.get_node_or_null("pendulum")
	_check(boss != null, "Часовой ход на месте")
	if boss == null:
		return
	Game.set_flag(&"pendulum_met")
	world.player.position = Vector2(10 * WorldConst.TILE, world.player.position.y)
	var seen := {}
	var phases := {}
	var jams := 0
	var hurt := 0
	var last := ""
	for i in 60 * 300:
		await _frames(1)
		if Game.health < Game.max_health:
			hurt += Game.max_health - Game.health
			Game.set_health(Game.max_health)
		if boss.stage == BossBase.Stage.DEAD or boss.stage == BossBase.Stage.GONE:
			break
		if boss.stage != BossBase.Stage.FIGHT:
			continue
		var an: String = boss.A.keys()[boss.act]
		phases[boss.phase] = true
		var key := "%s_p%d" % [an, boss.phase]
		if key != last:
			last = key
			if an == "JAM":
				jams += 1
			if not seen.has(key):
				seen[key] = true
				print("  t=%.1f %s hp=%d" % [i / 60.0, key, boss.hp])
				await _frames(20)
				await _shot("clockwork_" + key)
		if an == "RUN" and i % 200 == 100:
			for p in boss._pins:
				p.take_hit(1, boss.global_position)
				await _frames(30)
		if an == "JAM" and i % 15 == 0:
			boss.take_hit(1, boss.global_position)
	print("  заклиниваний: %d, урона по путнику: %d" % [jams, hurt])
	for k in 300:
		if Dialogue.is_active():
			Dialogue.advance(0)
		await _frames(4)
		if k > 60 and not Dialogue.is_active():
			break
	_check(boss.stage == BossBase.Stage.DEAD or boss.stage == BossBase.Stage.GONE, "Часовой ход остановлен")
	_check(phases.has(3), "три фазы")
	_check(jams >= 3, "нужно несколько заклиниваний (%d)" % jams)
	await _frames(60)
	await _shot("clockwork_stopped")


## Механики головоломок в тестовой комнате: ящик на плиту, зеркало, циферблат,
## мелодия, призрак Отзвука на плите, вода по вентилю.
func sc_puzzles() -> void:
	await _go("test_puzzles", "default")
	var p := world.player
	var crate: Node2D = world.room.get_node("crate_a")
	_hold("move_right")
	for i in 600:
		await _frames(1)
		if Game.has_flag(&"t_plate"):
			break
	_release_all()
	_check(Game.has_flag(&"t_plate"), "ящик дотолкан до плиты (x=%.0f)" % crate.position.x)
	await _shot("pz_crate")
	await _frames(10)
	_check(not Game.has_flag(&"t_lit"), "луч сначала мимо")
	world.room.get_node("mir").turn()
	await _frames(5)
	_check(Game.has_flag(&"t_lit"), "зеркало повернули — приёмник горит")
	await _shot("pz_beam")
	var dial: Node = world.room.get_node("dial")
	for i in 3:
		dial.advance()
	_check(Game.has_flag(&"t_dial"), "циферблат на трёх")
	for n in [1, 2, 0, 1]:
		world.room.get_node("tb%d" % n).ring()
	_check(Game.has_flag(&"t_melody"), "мелодия сыграна")
	var stone: Node = world.room.get_node("stone")
	p.position = Vector2(54 * 16 + 8, p.position.y)
	await _frames(5)
	stone.interact(p)
	await _frames(20)
	p.position = Vector2(57 * 16, p.position.y)
	await _frames(60 * 6)
	_check(stone.state == 2, "призрак пошёл")
	p.position = Vector2(40 * 16, p.position.y)
	await _frames(60)
	_check(Game.has_flag(&"t_plate_b"), "призрак держит плиту без путника")
	await _shot("pz_ghost")
	Game.set_flag(&"t_valve")
	await _frames(240)
	var water: Node = world.room.get_node("pool")
	_check(absf(water.level - 17 * 16) < 2.0, "вода поднялась (%.0f)" % water.level)
	await _shot("pz_water")


# ------------------------------------------------------------------ реликвии, часть I

func _ft(x: int, y: int) -> Vector2:
	return WorldConst.tile_feet(x, y)


## Встать вплотную к ящику с нужной стороны и толкать, пока until() не станет true.
func _push(crate: Node2D, dir: int, until: Callable, max_frames: int = 900, step_up: float = 0.0) -> void:
	var p := world.player
	var r: Rect2 = crate.rect()
	var half: float = p.body_size.x * 0.5
	var x := r.position.x - half - 1.0 if dir > 0 else r.end.x + half + 1.0
	p.reset_state(Vector2(x, r.end.y - 1.0 - step_up))
	await _frames(10)
	_hold("move_right" if dir > 0 else "move_left")
	for i in max_frames:
		await _frames(1)
		if until.call():
			break
	_release_all()
	await _frames(20)


## Прыжок с разбега: держать направление, прыжок держать hold кадров, ждать приземления.
func _leap(dir: int, hold: int = 18, run: int = 0, steer: int = -1) -> void:
	var p := world.player
	var a := "move_right" if dir > 0 else ("move_left" if dir < 0 else "")
	if a != "":
		_hold(a)
	await _frames(run)
	Input.action_press("jump")
	for i in hold:
		await _frames(1)
		if steer >= 0 and i == steer and a != "":
			Input.action_release(a)
	Input.action_release("jump")
	for i in 120:
		await _frames(1)
		if steer >= 0 and i + hold == steer and a != "":
			Input.action_release(a)
		if p.is_on_floor():
			break
	_release_all()
	await _frames(5)


func sc_relics1() -> void:
	var p := world.player if world.player else null
	# --- Дом фонарщиков, сени.
	await _go("lamp_1", "from_village")
	p = world.player
	var crate: Node2D = world.room.get_node("crate")
	await _push(crate, 1, func(): return crate.position.y > 19.5 * 16)
	_check(crate.position.y > 19.5 * 16, "lamp_1: ящик упал в яму (y=%.0f)" % crate.position.y)
	for m in ["m_top", "m_low"]:
		world.room.get_node(m).turn()
	await _frames(10)
	_check(Game.has_flag(&"lamp1_lit") and Game.has_flag(&"lamp1_solved"), "lamp_1: луч дошёл до глаза, дверь открыта")
	await _shot("relic_lamp1")
	# Площадки к верхнему зеркалу берутся прыжками.
	p.reset_state(_ft(14, 18))
	await _frames(10)
	await _leap(0, 20)
	_check(_cell(p.position).y <= 13, "lamp_1: с пола на ступень (%s)" % _cell(p.position))
	p.reset_state(_ft(16, 12))
	await _frames(10)
	await _leap(0, 20)
	_check(_cell(p.position).y <= 9, "lamp_1: со ступени к верхнему зеркалу (%s)" % _cell(p.position))

	# --- Стекольная.
	await _go("lamp_2", "from_lamp1")
	p = world.player
	crate = world.room.get_node("crate")
	await _push(crate, 1, func(): return Game.has_flag(&"lamp2_plate"))
	_check(Game.has_flag(&"lamp2_plate"), "lamp_2: ящик на плите противовеса")
	p.reset_state(_ft(32, 25))
	await _frames(240)
	_check(_cell(p.position).y <= 17, "lamp_2: подъёмник с противовесом поднял (%s)" % _cell(p.position))
	await _leap(-1, 18, 4)
	_check(_cell(p.position).y == 13, "lamp_2: с подъёмника на полку зеркала (%s)" % _cell(p.position))
	var mm: Node = world.room.get_node("m_main")
	mm.turn()
	await _frames(10)
	_check(Game.has_flag(&"lamp2_shutter"), "lamp_2: верхний глаз открыл заслонку")
	mm.turn()
	await _frames(10)
	_check(not Game.has_flag(&"lamp2_lit"), "lamp_2: пока ящик в луче — дальний глаз тёмный")
	world.room.get_node("m_floor").turn()
	await _frames(5)
	await _push(crate, -1, func(): return crate.position.x < 19.0 * 16)
	await _frames(10)
	_check(Game.has_flag(&"lamp2_lit") and Game.has_flag(&"lamp2_solved"), "lamp_2: ящик убран, луч прошёл заслонку")
	await _shot("relic_lamp2")

	# --- Башенка.
	await _go("lamp_3", "from_lamp2")
	p = world.player
	var sol := {"m1": "\\", "m2": "\\", "m3": "\\", "m4": "/", "m5": "/", "m6": "/", "m7": "\\", "m8": "\\"}
	for m in sol:
		var n: Node = world.room.get_node(m)
		if n.slant() != sol[m]:
			n.turn()
	await _frames(10)
	_check(Game.has_flag(&"lamp3_a") and Game.has_flag(&"lamp3_b") and not Game.has_flag(&"lamp3_red"), "lamp_3: оба глаза горят, красный тёмен")
	_check(Game.has_flag(&"lamp3_solved"), "lamp_3: дверь к языку открыта")
	await _shot("relic_lamp3")
	p.reset_state(_ft(12, 10))
	await _frames(10)
	await _leap(-1, 20, 2)
	_hold("move_left")
	await _frames(30)
	_release_all()
	_check(Game.has_flag(&"tongue_lamp"), "lamp_3: прыжок в нишу, язык взят (%s)" % _cell(p.position))

	# --- Шлюз.
	await _go("drains_sluice", "from_drains3")
	p = world.player
	var water: Node = world.room.get_node("pool")
	world.room.get_node("valve_top").interact(p)
	await _frames(60 * 6)
	_check(absf(water.level - 26 * 16) < 2.0, "шлюз: верхний затвор — вода до середины (%.0f)" % (water.level / 16))
	world.room.get_node("valve_top").interact(p)
	await _frames(60 * 7)
	world.room.get_node("valve_low").interact(p)
	await _frames(60 * 3)
	_check(absf(water.level - 34 * 16) < 2.0, "шлюз: сток заперт — вода низко (%.0f)" % (water.level / 16))
	world.room.get_node("valve_top").interact(p)
	await _frames(60 * 6)
	_check(absf(water.level - 14 * 16) < 2.0, "шлюз: оба — вода полная (%.0f)" % (water.level / 16))
	var plank: Node2D = world.room.get_node("plank")
	p.reset_state(Vector2(plank.position.x + 5.0 * 16, water.level - 4.0))
	await _frames(20)
	_check(p.is_on_floor(), "шлюз: путник стоит на доске")
	# Доска везёт путника, пока вода поднимается и опускается.
	world.room.get_node("valve_low").interact(p)
	await _frames(60 * 5)
	_check(absf(p.position.y - plank.position.y) < 4.0 and Game.health == Game.max_health, "шлюз: вода опустилась, путник на доске (%.1f / %.1f)" % [p.position.y / 16, plank.position.y / 16])
	world.room.get_node("valve_low").interact(p)
	await _frames(60 * 5)
	_check(absf(p.position.y - plank.position.y) < 4.0 and Game.health == Game.max_health, "шлюз: вода поднялась, путник на доске (%.1f / %.1f)" % [p.position.y / 16, plank.position.y / 16])
	await _leap(1, 20, 0)
	_check(Game.has_flag(&"tongue_drains"), "шлюз: с доски на карниз, язык взят (%s)" % _cell(p.position))
	await _shot("relic_sluice")

	# --- Весовая.
	await _go("cw_scales", "from_cw2")
	p = world.player
	var cf: Node2D = world.room.get_node("crate_floor")
	await _push(cf, 1, func(): return cf.position.x > 56.5 * 16)
	_check(cf.position.x > 56.0 * 16, "весовая: ящик под краем галереи (x=%.1f)" % (cf.position.x / 16))
	p.reset_state(_ft(55, 25))
	await _frames(10)
	await _leap(1, 18, 0)
	_check(_cell(p.position).y <= 24, "весовая: на ящике (%s)" % _cell(p.position))
	await _leap(-1, 20, 0)
	_check(_cell(p.position).y == 17, "весовая: с ящика на галерею (%s)" % _cell(p.position))
	var cw: Node2D = world.room.get_node("crate_w")
	await _push(cw, -1, func(): return Game.has_flag(&"cw_w_a"))
	_check(Game.has_flag(&"cw_w_a"), "весовая: первый ящик в люк на плиту")
	var ce: Node2D = world.room.get_node("crate_e")
	await _push(ce, -1, func(): return Game.has_flag(&"cw_w_b"))
	_check(Game.has_flag(&"cw_w_b"), "весовая: второй ящик в люк на плиту")
	await _push(cf, -1, func(): return Game.has_flag(&"cw_w_c"), 900, 16.0)
	print("  cf=", cf.position / 16, " p=", p.position / 16)
	_check(Game.has_flag(&"cw_w_c"), "весовая: ступенька-ящик на третьей плите")
	p.reset_state(_ft(7, 25))
	await _frames(60 * 6)
	_check(_cell(p.position).y <= 6, "весовая: подъёмник довёз наверх (%s)" % _cell(p.position))
	await _leap(-1, 10, 0)
	_check(Game.has_flag(&"tongue_weights"), "весовая: язык взят")
	await _shot("relic_scales")

	# --- Люк.
	await _go("bell_tower", "from_top")
	p = world.player
	var hatch: Node = world.room.get_node("hatch")
	_check(hatch.have() == 3, "колокольня: все три языка (%d)" % hatch.have())
	await _frames(120)
	_check(hatch._opened, "колокольня: люк открылся")
	await _shot("relic_hatch")


func sc_hatch_shot() -> void:
	Game.set_flag(&"tongue_lamp")
	await _go("bell_tower", "from_top")
	world.player.reset_state(_ft(34, 13))
	await _frames(60)
	await _shot("hatch_closed")
	world.room.get_node("hatch").interact(world.player)
	await _frames(10)
	await _shot("hatch_hint")


# ------------------------------------------------------------------ реликвии, часть II

func _call_at(x: int, y: int) -> void:
	var p := world.player
	p.reset_state(_ft(x, y))
	await _frames(8)
	await _press("call", 2)
	await _frames(30)


func sc_relics2() -> void:
	Game.grant_ability(&"dash")
	Game.grant_ability(&"bell_call")
	# --- Подшивочная: циферблаты по обрывкам.
	await _go("bindery_pages", "from_bindery")
	var p := world.player
	var want := {"d_fish": 1, "d_candle": 2, "d_key": 3, "d_bell": 4}
	for d in want:
		var n: Node = world.room.get_node(d)
		var guard := 0
		while n.hour() != want[d] and guard < 13:
			n.advance()
			guard += 1
	await _frames(10)
	_check(Game.has_flag(&"pages_solved"), "подшивка: страницы по порядку — решётка открыта")
	# Полая кладка с третьим обрывком рушится Зовом с карниза.
	world.room.get_node("candles").interact(p)
	_check(Game.wax == Game.wax_max, "подшивка: свечник дал воск (%d)" % Game.wax)
	await _call_at(42, 11)
	_check(world.room.get_node_or_null("page_c") != null and not _wall_at(44, 9), "подшивка: кладка рухнула от Зова")
	# Подъём к верхней полке прыжками.
	p.reset_state(_ft(10, 25))
	await _frames(10)
	await _leap(0, 20)
	var c1 := _cell(p.position)
	p.reset_state(_ft(13, 19))
	await _frames(10)
	await _leap(1, 20, 0)
	var c2 := _cell(p.position)
	p.reset_state(_ft(22, 13))
	await _frames(10)
	await _leap(1, 20, 2)
	_check(c1.y <= 20 and c2.y <= 14 and _cell(p.position).y <= 8, "подшивка: полки берутся прыжками (%s %s %s)" % [c1, c2, _cell(p.position)])
	await _shot("relic_pages")

	# --- Певческая: мелодия.
	await _go("copyists_choir", "from_quarter")
	p = world.player
	world.room.get_node("box").interact(p)
	await _frames(60 * 4)
	# Колокольчик берётся мечом.
	p.reset_state(_ft(10, 19))
	p.facing = 1
	await _frames(10)
	await _press("attack", 2)
	await _frames(30)
	var heard: Array = world.room.get_node("hymn")._heard
	_check(heard.size() == 1 and int(heard[0]) == 0, "певческая: удар мечом звонит колокольчик (%s)" % [heard])
	for n in [2, 4, 1, 3, 2]:
		world.room.get_node("b%d" % n).ring()
	_check(not Game.has_flag(&"choir_hymn"), "певческая: чужая мелодия не открывает")
	for n in [4, 1, 3, 0, 2]:
		world.room.get_node("b%d" % n).ring()
	await _frames(10)
	_check(Game.has_flag(&"choir_solved"), "певческая: мелодия шкатулки открыла шкаф")
	await _shot("relic_choir")

	# --- Забытые комнаты, 1: три колокольчика разом.
	await _go("forgotten_1", "from_halls")
	p = world.player
	world.room.get_node("candles").interact(p)
	await _call_at(36, 12)
	await _call_at(23, 12)
	_check(Game.has_flag(&"fg_bad"), "немая: красный разбужен — дверь заперта")
	world.room.get_node("reset").interact(p)
	world.room.get_node("candles").interact(p)
	await _call_at(12, 10)
	await _call_at(26, 18)
	await _call_at(42, 12)
	await _frames(5)
	_check(Game.has_flag(&"forgotten1_solved"), "немая: три медных звенят разом, красные молчат")
	# Колокольчики снова немеют.
	await _frames(60 * 11)
	_check(not Game.has_flag(&"fg_a"), "немая: колокольчик онемел через 10 с")
	await _shot("relic_mute")

	# --- 2: ящики и яма.
	await _go("forgotten_2", "from_forgotten1")
	p = world.player
	world.room.get_node("candles").interact(p)
	await _call_at(17, 13)
	_check(not _wall_at(15, 8), "перестановка: кладка у полки рухнула")
	var ca: Node2D = world.room.get_node("crate_a")
	var cb: Node2D = world.room.get_node("crate_b")
	var cc: Node2D = world.room.get_node("crate_c")
	await _push(cb, 1, func(): return cb.position.y > 19.5 * 16)
	_check(cb.position.y > 19.5 * 16, "перестановка: первый ящик ушёл в яму")
	await _push(ca, 1, func(): return Game.has_flag(&"fg2_b"), 1500)
	print("  ca=", ca.position / 16, " cb=", cb.position / 16, " p=", p.position / 16)
	_check(Game.has_flag(&"fg2_b"), "перестановка: второй ящик прошёл по яме на дальнюю плиту")
	# Третий ящик: перепрыгнуть его в нише и столкнуть с полки.
	p.reset_state(_ft(20, 13))
	await _frames(10)
	await _leap(-1, 20, 2)
	_check(_cell(p.position).y <= 11, "перестановка: на полке (%s)" % _cell(p.position))
	await _push(cc, 1, func(): return cc.position.y > 17.5 * 16, 900)
	_check(cc.position.y > 17.5 * 16, "перестановка: ящик с полки упал вниз (%.1f)" % (cc.position.y / 16))
	await _push(cc, 1, func(): return Game.has_flag(&"fg2_a"), 1500)
	_check(Game.has_flag(&"forgotten2_solved"), "перестановка: обе плиты — дверь открыта")
	await _shot("relic_shift")

	# --- 3: часы.
	await _go("forgotten_3", "from_forgotten2")
	p = world.player
	var times := {"d_moon": 4, "d_eye": 9, "d_key": 7}
	for d in times:
		var n: Node = world.room.get_node(d)
		while n.hour() != times[d]:
			n.advance()
	await _frames(10)
	_check(Game.has_flag(&"forgotten3_solved"), "указатель: часы выставлены — шкаф открыт")
	for f in ["index_pages", "index_choir", "index_forgotten"]:
		Game.set_flag(StringName(f))
	Game.set_flag(&"binder_defeated")
	await _go("bindery_3", "from_loft")
	await _frames(120)
	_check(world.room.get_node("heart_door")._opened, "переплётная: дверь Сердца открылась тремя индексами")


func _wall_at(x: int, y: int) -> bool:
	return world.room.is_solid_at(Vector2((x + 0.5) * 16, (y + 0.5) * 16))


# ------------------------------------------------------------------ реликвии, часть III

func _set_hour(dial_id: String, h: int) -> void:
	var n: Node = world.room.get_node(dial_id)
	var guard := 0
	while n.hour() != h and guard < 13:
		n.advance()
		guard += 1
	await _frames(4)


func sc_relics3() -> void:
	for a in [&"dash", &"bell_call", &"thread"]:
		Game.grant_ability(a)
	# --- Водовод: часы правят закладками.
	await _go("aq_anchors", "from_aq1")
	var p := world.player
	await _set_hour("d_moon", 3)
	var short: Node = world.room.get_node("a_moon3")
	var high: Node = world.room.get_node("a_moon9")
	var last: Node = world.room.get_node("a_last")
	_check(short.pull_point() != Vector2.INF and high.pull_point() == Vector2.INF, "водовод: луна на трёх — короткая закладка держит, верхняя нет")
	await _set_hour("d_moon", 9)
	await _set_hour("d_eye", 3)
	_check(short.pull_point() == Vector2.INF and high.pull_point() != Vector2.INF and last.pull_point() != Vector2.INF, "водовод: луна 9 и глаз 3 — дорога к гире")
	for st in [[6, 41, 1, 29, 1], [33, 29, 1, 17, -1], [24, 17, -1, 5, -1]]:
		p.reset_state(_ft(st[0], st[1]))
		p.facing = st[2]
		await _frames(10)
		_hold("move_right" if st[4] > 0 else "move_left")
		await _press("thread", 2)
		await _frames(70)
		_release_all()
		await _frames(20)
		_check(_cell(p.position).y <= st[3] + 1 and p.is_on_floor(), "водовод: Нитью с (%d,%d) на ярус %d (%s)" % [st[0], st[1], st[3], _cell(p.position)])
	_hold("move_left")
	await _frames(60)
	_release_all()
	_check(Game.has_flag(&"weight_aqueduct"), "водовод: гиря взята")
	await _shot("relic_aq")

	# --- Часовня трёх часов: подъём прыжками.
	await _go("chapel_phases", "from_chapel")
	p = world.player
	await _set_hour("d_floor", 4)
	var steps := [[11, 41, 1, 36], [17, 36, 1, 31], [22, 31, 1, 27]]
	for st in steps:
		p.reset_state(_ft(st[0], st[1]))
		await _frames(8)
		await _leap(st[2], 20, 3, 14)
		_check(_cell(p.position).y <= st[3], "часовня (4 часа): прыжок с (%d,%d) до ряда %d (%s)" % [st[0], st[1], st[3], _cell(p.position)])
	await _set_hour("d_mid", 8)
	_check(world.room.get_node("d_floor").hour() == 8 and world.room.get_node("d_right").hour() == 8, "часовня: циферблаты связаны")
	for st in [[31, 27, 1, 22], [35, 22, 1, 18], [38, 18, 1, 15]]:
		p.reset_state(_ft(st[0], st[1]))
		await _frames(8)
		await _leap(st[2], 20, 3, 14)
		_check(_cell(p.position).y <= st[3], "часовня (8 часов): прыжок с (%d,%d) до ряда %d (%s)" % [st[0], st[1], st[3], _cell(p.position)])
	await _set_hour("d_right", 0)
	for st in [[41, 15, -1, 11], [32, 11, -1, 9], [24, 9, -1, 8], [15, 8, -1, 7]]:
		p.reset_state(_ft(st[0], st[1]))
		await _frames(8)
		await _leap(st[2], 20, 3)
		_check(_cell(p.position).y <= st[3], "часовня (12 часов): прыжок с (%d,%d) до ряда %d (%s)" % [st[0], st[1], st[3], _cell(p.position)])
	_hold("move_left")
	await _frames(40)
	_release_all()
	_check(Game.has_flag(&"weight_chapel"), "часовня: гиря взята")
	await _shot("relic_phases")

	# --- Оранжерея: камень Отзвука.
	await _go("orangery_1", "from_gardens")
	p = world.player
	var stone: Node = world.room.get_node("stone")
	stone.interact(p)
	await _frames(10)
	p.reset_state(_ft(12, 18))
	await _frames(60 * 6)
	p.reset_state(_ft(46, 18))
	await _frames(60)
	_check(Game.has_flag(&"or1_plate") and Game.has_flag(&"orangery1_solved"), "теплица: призрак держит плиту, решётка открыта")
	await _shot("relic_greenhouse")

	await _go("orangery_2", "from_orangery1")
	p = world.player
	stone = world.room.get_node("stone")
	stone.interact(p)
	await _frames(10)
	p.reset_state(_ft(15, 25))
	await _frames(60 * 6 + 20)
	_check(Game.has_flag(&"or2_lift"), "оранжерея: призрак на плите подъёмника")
	p.reset_state(_ft(21, 25))
	await _frames(60 * 4)
	_check(_cell(p.position).y <= 13, "оранжерея: подъёмник поднял (%s)" % _cell(p.position))
	await _leap(1, 20, 4)
	_check(_cell(p.position).y <= 13 and p.position.x > 27 * 16, "оранжерея: на балконе (%s)" % _cell(p.position))
	var cr: Node2D = world.room.get_node("crate")
	await _push(cr, -1, func(): return cr.position.y > 24.5 * 16, 1500)
	await _frames(30)
	_check(Game.has_flag(&"or2_heavy"), "оранжерея: ящик упал на тяжёлую плиту")
	p.reset_state(_ft(8, 25))
	await _frames(70)
	stone.interact(p)
	await _frames(10)
	p.reset_state(_ft(34, 25))
	await _frames(60 * 6 + 20)
	p.reset_state(_ft(44, 25))
	await _frames(30)
	_check(Game.has_flag(&"orangery2_solved"), "оранжерея: призрак на второй плите — решётка к гире открыта")
	await _shot("relic_orangery")
	for f in ["weight_aqueduct", "weight_chapel", "weight_orangery", "pendulum_defeated"]:
		Game.set_flag(StringName(f))
	await _go("chapel_2", "from_chapel")
	await _frames(120)
	_check(world.room.get_node("loft_door")._opened, "часовня: дверь на хоры открылась тремя гирями")



# ---------------------------------------------------------------- поручения жителей

## Встать, Нить в сторону dir с удержанием хода, проверить, что встал на ряд ног feet.
func _thread_hop(x: int, y: int, dir: int, feet: int, what: String) -> void:
	var p := world.player
	p.reset_state(_ft(x, y))
	p.facing = dir
	await _frames(10)
	_hold("move_right" if dir > 0 else "move_left")
	await _press("thread", 2)
	await _frames(70)
	_release_all()
	await _frames(30)
	_check(_cell(p.position).y <= feet + 1 and p.is_on_floor(), "%s (%s)" % [what, _cell(p.position)])

var _talk_pick := ""


func _on_talk_line(_line: Dictionary, choices: Array) -> void:
	var pick := 0
	for i in choices.size():
		if _talk_pick != "" and String(choices[i].get("text", "")).contains(_talk_pick):
			pick = i
	await get_tree().process_frame
	if Dialogue.is_active():
		Dialogue.advance(pick)


## Разговор целиком: на выборе берёт вариант, где есть текст pick (иначе первый).
func _talk(id: String, pick: String = "") -> void:
	_talk_pick = pick
	Dialogue.line_shown.connect(_on_talk_line)
	Dialogue.start(id)
	var guard := 0
	while Dialogue.is_active() and guard < 60 * 30:
		await _frames(1)
		guard += 1
	Dialogue.line_shown.disconnect(_on_talk_line)
	await _frames(2)


## Взять предмет поручения: встать на его место.
func _grab(room_id: String, spawn: String, pid: String) -> void:
	await _go(room_id, spawn)
	var n: Node = world.room.get_node_or_null(pid)
	if n == null or not n.visible:
		_check(false, "%s: предмет %s на месте" % [room_id, pid])
		return
	world.player.reset_state((n as Node2D).position + Vector2(-3 * 16, 0))
	await _frames(20)
	await _shot("quest_" + pid)
	world.player.reset_state((n as Node2D).position)
	await _frames(20)
	_check(world.room.get_node_or_null(pid) == null, "%s: %s подобран" % [room_id, pid])


func sc_quests() -> void:
	for a in [&"dash", &"bell_call", &"thread"]:
		Game.grant_ability(a)
	await _go("lantern_village", "from_galleries")
	# --- Ребёнок: пять бубенцов.
	await _talk("q_child_bells")
	_check(Game.has_flag(&"q_bub_started"), "ребёнок: поручение взято")
	await _grab("lower_galleries", "from_village", "bub_galleries")
	await _go("lamp_1", "from_village")
	await _thread_hop(30, 17, 1, 7, "фонарщики: Нитью с пола на высокий уступ")
	_hold("move_right")
	await _frames(40)
	_release_all()
	_check(world.room.get_node_or_null("bub_lamp1") == null, "фонарщики: бубенец на уступе подобран")
	await _grab("lamp_2", "from_lamp1", "bub_lamp2")
	await _go("lamp_3", "from_lamp2")
	var cup: Node = world.room.get_node("cupboard")
	Game.set_flag(&"lamp3_red", false)
	await _frames(30)
	_check(not bool(cup.get("_open")), "фонарная: шкафчик закрыт, пока красный глаз тёмен")
	Game.set_flag(&"lamp3_red")
	await _frames(2)
	_check(bool(cup.get("_open")), "фонарная: красный глаз открывает шкафчик")
	await _grab("lamp_3", "from_lamp2", "bub_lamp3")
	await _go("drains_sluice", "from_drains3")
	Game.set_flag(&"sluice_top")
	Game.set_flag(&"sluice_shut")
	await _frames(30)
	await _thread_hop(36, 7, 1, 7, "шлюз: Нитью с карниза языка на дальний карниз")
	_hold("move_right")
	await _frames(60)
	_release_all()
	_check(world.room.get_node_or_null("bub_sluice") == null, "шлюз: бубенец на дальнем карнизе подобран")
	_check(Game.item_count(&"bubenets") == 5, "бубенцов пять (%d)" % Game.item_count(&"bubenets"))
	await _go("lantern_village", "from_galleries")
	await _talk("q_child_bells")
	_check(Game.has_flag(&"perk_listen") and Game.item_count(&"bubenets") == 0, "ребёнок: бубенцы отданы, «Ухо» получено")

	# --- Гаш: три бочонка (после печати Порядка).
	Game.break_seal(&"order")
	Game.set_flag(&"seal_order_broken")
	await _talk("part1_10_gash_after", "найду")
	_check(Game.has_flag(&"q_gash_started"), "Гаш: поручение взято")
	await _grab("drains_1", "from_galleries", "barrel_drains1")
	await _grab("drains_2", "from_drains1", "barrel_drains2")
	await _grab("drains_3", "from_drains2", "barrel_drains3")
	await _go("lantern_village", "from_galleries")
	await _talk("part1_10_gash_after")
	_check(Game.has_flag(&"perk_wick") and world.player.call("_heal_time") < 0.6, "Гаш: фитиль, лечение быстрее")

	# --- Старик и Ноэма: брат Мирон.
	await _talk("q_old_brother")
	_check(Game.has_flag(&"q_miron_asked"), "старик: рассказал о брате")
	await _talk("part2_02_noema", "Мирон")
	_check(Game.has_flag(&"q_miron_noema"), "Ноэма: рассказала, где перо и книга")
	await _grab("copyists_choir", "from_quarter", "miron_pen")
	await _grab("stacks_2", "from_stacks1", "miron_book")
	await _talk("q_old_brother")
	_check(Game.has_flag(&"perk_beads") and not Game.has_item(&"miron_book"), "старик: чётки получены")

	# --- Ивель: семена (после печати Времени).
	Game.break_seal(&"time")
	Game.set_flag(&"seal_time_broken")
	await _talk("part3_05_ivel_autumn")
	_check(Game.has_flag(&"q_seed_started"), "Ивель: просит семена")
	await _grab("orangery_1", "from_gardens", "seed_orangery1")
	await _grab("orangery_2", "from_orangery1", "seed_orangery2")
	await _grab("aq_anchors", "from_aq1", "seed_aq")
	var hp := Game.max_health
	await _talk("part3_05_ivel_autumn")
	_check(Game.max_health == hp + 1 and Game.has_flag(&"q_seed_done"), "Ивель: яблоко, +1 к здоровью")
	await _talk("part3_05_ivel_autumn")
	_check(Game.max_health == hp + 1, "Ивель: повторный разговор награду не даёт")

