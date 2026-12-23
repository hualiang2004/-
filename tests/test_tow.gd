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
	await _test_unhitch()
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


## 停车守夜：营地把车厢也围进去，丧尸打得到车厢，不会穿过去。
func _test_night() -> void:
	var state := main.state
	await _park_in_town()
	state.build.levels["fence"] = 1
	main.car.camp.deploy()
	for block: Array in main.car.tow.blocks():
		_check(main.car.camp.covers((block[0] as Transform3D).origin), "护栏把车厢围在里面")
	main.car.camp.stow()
	state.build.levels["fence"] = 0
	state.car_health = 5000.0
	state.clock.hour = DayClock.DUSK + 0.1
	state.threat = 2
	main.battle.start_night()
	var bitten := 0
	var inside := 0
	for frame in 30 * 60:
		await _frame()
		for foe in main.battle.foes:
			if foe.struck == "car" and foe.struck_left > 0.0:
				bitten += 1
			for block: Array in main.car.tow.blocks():
				inside += int(foe.alive and Car._is_in(block, foe.position, -0.3))
	_check(bitten > 0, "尸潮打得到挂着车厢的车")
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
