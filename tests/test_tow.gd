extends "res://tests/game_test.gd"
## 车后面挂着车厢：拐弯、倒车、自动巡航、卸下再挂、守夜都不能卡住，也不能穿墙。

## 车厢边角最多蹭进墙里多少米，看不出来就算没穿。
const _SCRAPE := 0.35

var _deepest := 0.0


func run() -> void:
	await _start_game()
	await _settle()
	await _test_lap("taxi", 1)
	await _test_lap("fire", 3)
	await _test_reverse()
	await _test_road()
	await _test_barrier()
	await _test_unhitch()
	await _test_live_in_wagon()
	await _test_big_parts()
	await _test_night()
	_stop_game()


func _give(body: String, trailer: int) -> void:
	var state := main.state
	state.build.body = body
	state.build.levels["trailer"] = trailer
	state.build.hitched = true
	state.build._update_shell()
	state.car_health = state.build.durability()
	state.fuel = state.build.tank()
	main.car.rebuild(state.build)
	main.car.camp.refresh()


## 早上停在镇中间，前面几段试开到了夜里也不碍事。
func _park_in_town() -> void:
	main.state.clock.hour = 9.0
	main.state.car_health = main.state.build.durability()
	await _close_dialogs()
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))


## 在镇子里乱开一圈，什么方向都打，撞了墙就自己倒出来。
func _test_lap(body: String, trailer: int) -> void:
	_give(body, trailer)
	await _park_in_town()
	await _menu("drive")
	var name := "%s挂 %d 节" % [Catalog.BODIES[body]["name"], main.car.tow.bodies.size()]
	_check(main.flow.state == GameFlow.State.DRIVING, name + "，能开走")
	_deepest = 0.0
	var worst_gap := 0.0
	var still := 0.0
	var longest := 0.0
	_press(0, STICK)
	for i in 40:
		var side := [1.0, 0.6, -1.0, 0.0, -0.5, 1.0, -1.0][i % 7] as float
		_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS * side, 0), Vector2.ZERO)
		# 顶住不动了就倒两秒，和真人一样。
		var back := still > 0.7
		_hold_pedal("gas", not back)
		_hold_pedal("brake", back)
		var before := main.driver.travelled
		for frame in 30 if not back else 60:
			await _frame()
			_measure()
			worst_gap = maxf(worst_gap, _hook_gap())
		still = still + 1.0 if main.driver.travelled - before < 0.6 else 0.0
		longest = maxf(longest, still)
	_lift(0)
	_hold_pedal("gas", false)
	_hold_pedal("brake", false)
	_check(longest < 3.0, "%s在镇子里开得动，最久顶住 %d 秒，一共 %.0f 米" % [name, longest, main.driver.travelled])
	_check(_deepest < _SCRAPE, "%s不穿墙，最深蹭进 %.2f 米" % [name, _deepest])
	_check(worst_gap < 0.05, "%s，车厢一直连着车钩：%.2f" % [name, worst_gap])
	await _tap(main.hud.button("park"))


## 倒回原路：退 25 米以后车厢还在走过的地方，中途不卡。
func _test_reverse() -> void:
	await _park_in_town()
	await _menu("drive")
	_press(0, STICK)
	_hold_pedal("gas", true)
	var seen: Array[Vector3] = []
	for i in 6:
		_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS * (0.8 if i % 2 == 0 else -0.8), 0), Vector2.ZERO)
		for frame in 24:
			await _frame()
			seen.append(main.car.position)
	_hold_pedal("gas", false)
	while main.driver.speed > 0.0:
		await _frame()
		seen.append(main.car.position)
	var far := main.car.position
	_deepest = 0.0
	_hold_pedal("brake", true)
	_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS, 0), Vector2.ZERO)
	var off := 0.0
	var before := main.driver.travelled
	for frame in 150:
		await _frame()
		_measure()
		off = maxf(off, seen.map(func(at: Vector3) -> float: return at.distance_to(main.car.position)).min())
	_hold_pedal("brake", false)
	_lift(0)
	_check(main.driver.travelled - before > 15.0, "倒车倒得动：%.1f 米，离刚才 %.1f 米" % [main.driver.travelled - before, far.distance_to(main.car.position)])
	_check(off < 0.6, "倒车顺着原路退，最多偏 %.2f 米" % off)
	_check(_deepest < _SCRAPE, "倒车不穿墙：%.2f" % _deepest)
	await _tap(main.hud.button("park"))


## 自动巡航：带着两节车厢从镇子开到农场再开回来。
func _test_road() -> void:
	main.state.flags["tunnel"] = true
	for zone: int in [1, 0]:
		main.state.fuel = main.state.build.tank()
		var goal := WorldMap.origin(WorldMap.zone_index(zone))
		main._on_go_pressed(goal)
		_check(main.driver.is_auto(), "能自动开去%s" % WorldMap.title(WorldMap.zone_index(zone)))
		_deepest = 0.0
		var began := clock
		while main.flow.state == GameFlow.State.CRUISING and clock - began < 240.0:
			await _frame()
			_measure()
			if main.battle.foes.size() > 30:
				main.battle.clear()
		await _until_ready()
		_check(main.car.position.distance_to(goal) < 25.0, "挂着车厢 %d 秒开到%s，停在 %s" % [clock - began, WorldMap.title(WorldMap.zone_index(zone)), main.car.position])
		_check(_deepest < _SCRAPE, "路上不穿墙：%.2f" % _deepest)


## 主街西头横着路障和大巴，最大的车自动开过来会顶住，得绕到前面去，不能来回倒个没完。
func _test_barrier() -> void:
	_give("fire", 3)
	await _park_in_town()
	await _park_at(Vector3(-60, 0, 150))
	main._on_go_pressed(WorldMap.LANDMARKS["lin"])
	var passed := false
	for i in 60:
		await _seconds(1.0)
		passed = main.car.position.x > -10.0
		if passed or not main.driver.is_auto():
			break
	_check(passed, "自动开遇到堵死的路障能绕过去，停在 %s" % main.car.position)
	if main.driver.is_auto():
		await _menu("park")


## 卸在路边，开走再回来挂上；存档读档以后车厢还在原来的地方。
func _test_unhitch() -> void:
	await _park_in_town()
	var state := main.state
	var full := state.build.top_speed()
	await _menu("exit")
	main.player.teleport(main.car.tow.hook_point() + main.car.basis.x * 1.9, 0.0, 0.0)
	await _frame()
	await _menu("context")
	_check(not state.build.hitched and state.build.top_speed() > full, "车钩边上能卸下车厢，车变快")
	var left := main.car.tow.bodies[0].position
	await _menu("drive")
	_hold_pedal("gas", true)
	await _seconds(2.0)
	_hold_pedal("gas", false)
	_check(main.car.tow.bodies[0].position == left and main.car.position.distance_to(left) > 8.0, "卸下的车厢留在原地：挪了 %.2f，车离它 %.1f" % [main.car.tow.bodies[0].position.distance_to(left), main.car.position.distance_to(left)])
	await _seconds(1.5)
	await _tap(main.hud.button("park"))
	main._save()
	var again := GameState.from_dict(SaveFile.new(TEST_SAVE).read())
	_check(not again.build.hitched and again.wagons_at.size() == 2 and again.wagons_at[0].origin.distance_to(left) < 0.1, "读档以后还在路边")
	main._use_state(again)
	await _until_ready()
	await _menu("exit")
	main.player.teleport(main.car.tow.hook_point() + Vector3(1.9, 0, 0), 0.0, 0.0)
	await _frame()
	await _menu("context")
	_check(not again.build.hitched, "离车太远挂不上")
	main.car.transform = Transform3D(Basis.IDENTITY, WorldMap.origin(WorldMap.zone_index(0)) + Vector3(0, 0, -1.5))
	main._park()
	await _frame()
	await _menu("context")
	_check(again.build.hitched and _hook_gap() < 0.05, "车尾倒到跟前就能挂上：%s 离 %s，提示 %s" % [again.build.hitched, main.car.tow.hook_point(), main._hitch_text()])
	var trail := again.trail.to_array().size()
	main._save()
	var third := GameState.from_dict(SaveFile.new(TEST_SAVE).read())
	_check(third.build.hitched and third.trail.to_array().size() == trail, "走过的路也存着")


## 从车尾的门走进第二节车厢，在里面走动、摆床、存档，再开车。
func _test_live_in_wagon() -> void:
	var state := main.state
	await _park_in_town()
	for i in 2:
		state.gift()
	await _menu("exit")
	for i in 2:
		main.player.teleport(main.car.tow.door(i), 0.0, 0.0)
		await _seconds(0.2)
		_check(main._context_text() == "进车厢", "第 %d 节车厢门口能进去" % (i + 1))
	await _tap(main.hud.button("context"))
	_check(main.flow.state == GameFlow.State.IN_CAR and main.car.storey() == CarBuild.WAGON + 1, "走进第二节车厢")
	var space := state.build.room(main.car.storey())
	for direction: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]:
		_push_stick(main.car.frame().basis * direction)
		await _seconds(1.5)
		var at := main.car.to_room(main.player.position)
		_check(absf(at.x) < space.end.x and absf(at.y) < 0.15 and at.z > -0.1 and at.z < space.end.z + 0.1, "在车厢里不会穿墙 %s" % at)
	_push_stick(Vector3.ZERO)
	await _menu("build")
	_check(await _build_facility("bed") and state.build.placed[-1].storey == CarBuild.WAGON + 1, "车厢里能摆床")
	await _tap(main.hud.build_panel.button("done"))
	_check(main.car.in_wagon(), "装修完还在车厢里")
	main._save()
	var again := GameState.from_dict(SaveFile.new(TEST_SAVE).read())
	_check(again.build.placed.any(func(item: Placement) -> bool: return item.id == "bed" and item.storey == CarBuild.WAGON + 1), "读档以后床还在车厢里")
	await _menu("exit")
	_check(main.player.is_outside() and main.player.position.distance_to(main.car.tow.door(1)) < 0.6, "从同一扇门出来")
	await _tap(main.hud.button("context"))
	await _menu("drive")
	_check(main.flow.state == GameFlow.State.DRIVING and not main.car.in_wagon(), "点开车就回到驾驶座")
	await _tap(main.hud.button("park"))


## 农场和工地的大件：等级不够搬不动，装上车会引来一群丧尸，拉到研究所接上。
func _test_big_parts() -> void:
	var state := main.state
	state.flags.merge({"sample": true, "herb": true, "tunnel": true, "vaccine": false}, true)
	for id: String in ["vaccine", "synth", "big_parts", "roof_kit", "plan_fire", "wreck_fire", "blast_plate"]:
		state.flags.erase(id)
	state.build.levels["trailer"] = 0
	state.build.body = "van"
	state.step = Quests.index_of("lab")
	state.build._update_shell()
	main.car.rebuild(state.build)
	await _use_big("cooler", false, "合成机还没跳闸，农场的大件不能碰")
	await _use_big("synth", true, "合成机启动后跳闸", Quests.BIG_PARTS)
	_check(Quests.step(state)["id"] == "roof_kit", "下一步回农场拆屋架")
	await _use_big("old_trailer", false, "4 级车拉不动旧拖车")
	await _use_big("roof_kit", true, "拆得下屋架")
	state.grow_car(5)
	main.car.rebuild(state.build)
	await _use_big("cooler", false, "没有车厢装不下冷却机")
	await _use_big("old_trailer", true, "修好旧拖车")
	_check(main.car.tow.bodies.size() == 1 and state.build.hitched and state.build.rooms().has(CarBuild.WAGON), "旧拖车挂上了，能住人")
	await _use_big("big_gen", false, "5 级车拉不动大发电机")
	main.battle.clear()
	await _use_big("cooler", true, "装上冷却机")
	_check(Quests.hauling(state) == "cooler" and main.battle.hunting_count() >= 5, "装车的动静引来 %d 只丧尸" % main.battle.hunting_count())
	await _use_big("gen_pad", false, "冷却机接不到发电机的位置上")
	await _use_big("cooler_pad", true, "冷却机接到合成机上")
	for id: String in ["plan_fire", "wreck_fire"]:
		await _use_big(id, true, "拿得到%s" % Catalog.FINDS[id]["name"])
	state.grow_car(6)
	main.car.rebuild(state.build)
	await _use_big("big_gen", true, "装上大发电机")
	await _use_big("synth", false, "没电之前合成机开不了")
	await _use_big("gen_pad", true, "接上大发电机")
	await _use_big("blast_plate", true, "防爆门开了")
	state.grow_car(7)
	await _frame()
	var spare: String = Bosses.missing(state)[-1]
	for id in Bosses.missing(state).slice(0, -1):
		Bosses.fell(state, id)
	main.world.light_tubes()
	await _use_big("synth", false, "差一份血样，合成机开不了")
	var dim := _tube_faces()
	main._on_boss_fell(spare, Bosses.fell(state, spare))
	_check(_tube_faces() > dim, "交上最后一份，架子上多亮一支试管")
	await _use_big("synth", true, "两样都接上，血样齐了，合成机转起来了")
	state.flags.erase("synth")
	state.flags.erase(Quests.BIG_PARTS)
	state.siege = false


## 试管架画了多少个三角面，亮一支就多一截。
func _tube_faces() -> int:
	for cell: World.Cell in main.world._cells.values():
		if cell.landmarks.has("synth"):
			return (cell.landmarks["synth"].get_meta("rack") as MeshInstance3D).mesh.get_faces().size()
	return 0


## 把车停到旁边，人走过去按一下。works 是应不应该成功，flag 是成功后记下的东西。
func _use_big(id: String, works: bool, what: String, flag := id) -> void:
	main.battle.clear()
	main.state.clock.hour = 9.0
	var at: Vector3 = WorldMap.LANDMARKS[id]
	await _park_at(WorldMap.route(at, at)[0])
	await _seconds(0.5)
	await _menu("exit")
	main.battle.clear()
	for side: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		main.player.teleport(at + side * 1.2 + Vector3.UP * 0.05, 0.0, 0.0)
		await _seconds(0.2)
		if main.world.nearest_landmark(main.player.position) == id:
			break
	if main.world.nearest_landmark(main.player.position) == id:
		await _tap(main.hud.button("context"))
	elif works:
		_check(false, "%s：走近了没有按钮，车离它 %.0f 米" % [what, main.car.distance_to(at)])
	await _close_dialogs()
	await _frame()
	_check(main.state.flags.has(flag) == works, what)


## 停车守夜：营地把车厢也围进去，丧尸打得到车厢，不会穿过去。
func _test_night() -> void:
	var state := main.state
	await _park_in_town()
	state.build.levels["fence"] = 1
	state.build.camp.put_usual("fence")
	main.car.camp.deploy()
	for block: Array in main.car.tow.blocks():
		_check(main.car.camp.covers((block[0] as Transform3D).origin), "护栏把车厢围在里面")
	main.car.camp.stow()
	state.build.levels["fence"] = 0
	state.build.take_camp("fence")
	state.car_health = 5000.0
	state.clock.hour = DayClock.DUSK + 0.1
	state.threat = 2
	main.battle.start_night()
	var bitten: Array[Vector3] = []
	main.battle.car_struck.connect(func(at: Vector3, _strength: float) -> void: bitten.append(at))
	var inside := 0
	for frame in 30 * 60:
		await _frame()
		for foe in main.battle.foes:
			for block: Array in main.car.tow.blocks():
				inside += int(foe.alive and Car._is_in(block, foe.position, -0.3))
	_check(not bitten.is_empty(), "尸潮打得到挂着车厢的车")
	_check(inside < 30, "丧尸不会站进车厢里：%d" % inside)


# ---- 量一量 ----

## 车厢离车钩差多远。
func _hook_gap() -> float:
	var tow := main.car.tow
	var wagon := tow.bodies[0].transform * Vector3(0, 0, -Catalog.WAGONS[tow._ids[0]]["hook"])
	return Vector2(wagon.x - tow.hook_point().x, wagon.z - tow.hook_point().z).length()


## 车厢四边的点扎进墙里最深多少。
func _measure() -> void:
	for block: Array in main.car.tow.blocks(true):
		var pose: Transform3D = block[0]
		var box: AABB = block[1]
		var cell := main.world.cell_at(pose.origin)
		if cell == null:
			continue
		for wall in cell.plan.walls:
			var solid: AABB = wall.box
			if solid.position.y > 1.5 or solid.end.y < 0.5 or not solid.grow(4.0).has_point(Vector3(pose.origin.x, solid.get_center().y, pose.origin.z)):
				continue
			for i in 13:
				for side: float in [-1.0, 1.0]:
					var at := pose * Vector3(box.end.x * side, 0, lerpf(box.position.z, box.end.z, i / 12.0))
					var depth := minf(minf(at.x - solid.position.x, solid.end.x - at.x), minf(at.z - solid.position.z, solid.end.z - at.z))
					if depth > _deepest:
						_deepest = depth
