extends "res://tests/game_test.gd"
## 开车上坡：缓坡顺着开上去，太陡的慢慢停下，大山上不去，都不算撞、不掉血。坡上停车、下车、存档、守夜、挂车厢。


## 一条直着开上坡的路线。
class Way:
	var hill: Hill
	var from: Vector3 ## 坡外起步的地方
	var toward: Vector3
	var steepest := 0.0 ## 按车长量，路上最陡多少度

	func at(out: float) -> Vector3:
		return Vector3(hill.middle.x, 0, hill.middle.y) - toward * out


func run() -> void:
	await _start_game()
	await _settle()
	var ways := _find_ways()
	var easy: Array[Way] = ways.filter(func(way: Way) -> bool: return way.steepest < Driver.TOO_STEEP - 5.0 and way.hill.tall > 2.5)
	var steep: Array[Way] = ways.filter(func(way: Way) -> bool: return way.steepest > Driver.TOO_STEEP + 6.0)
	_check(easy.size() >= 3 and steep.size() >= 3, "找得到缓坡 %d 条、陡坡 %d 条" % [easy.size(), steep.size()])
	for way: Way in easy.slice(0, 3):
		await _test_climb(way)
	for way: Way in steep.slice(0, 3):
		await _test_steep(way)
	await _test_mountain()
	await _test_parked(easy[0])
	await _test_night(easy[0])
	await _test_towing(easy[0])
	await _test_squeezed()
	await _test_station(steep[0])
	_stop_game()


## 从四周往坡顶直着量，路上没有东西挡着的才要。
func _find_ways() -> Array[Way]:
	var result: Array[Way] = []
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var inner := WorldMap.area(index).grow(-6.0)
		for hill in plan.hills:
			if hill.kind != Hill.Kind.ROUND or hill is Peak:
				continue
			for turn in 8:
				var way := Way.new()
				way.hill = hill
				way.toward = Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 8.0)
				way.from = way.at(hill.reach() + 9.0)
				if not inner.has_point(Vector2(way.from.x, way.from.z)) or plan.mound(Vector2(way.from.x, way.from.z)) > 0.0 or not _is_clear(plan, way):
					continue
				var out := hill.reach() + 4.0
				while out > 0.0:
					var rise := plan.height(way.at(out - 1.7)) - plan.height(way.at(out + 1.7))
					way.steepest = maxf(way.steepest, rad_to_deg(atan2(rise, 3.4)))
					out -= 0.5
				result.append(way)
				break
	return result


func _is_clear(plan: ZonePlan, way: Way) -> bool:
	var end := way.at(0.0)
	var is_near := func(at: Vector3, room: float) -> bool:
		var flat := at * Vector3(1, 0, 1)
		return Geometry3D.get_closest_point_to_segment(flat, way.from - way.toward * 4.0, end).distance_to(flat) < room
	for spot in plan.spots:
		if is_near.call(spot.position, 3.0):
			return false
	for wall in plan.walls:
		if is_near.call(wall.box.get_center(), 2.0 + maxf(wall.box.size.x, wall.box.size.z)):
			return false
	for bank in plan.banks() + Water.banks(plan.index):
		if is_near.call(bank.get_center(), 2.0 + maxf(bank.size.x, bank.size.z)):
			return false
	return true


## 车停在起步的地方，人坐在驾驶座上。
func _line_up(from: Vector3, toward: Vector3) -> void:
	main.state.clock.hour = 9.0
	main.state.car_health = main.state.build.durability()
	main.state.fuel = main.state.build.tank()
	await _close_dialogs()
	main.world.watch = from
	main.world.finish_loading()
	await _park_at(main.car.settled(Transform3D(Basis.IDENTITY, from)).origin, atan2(-toward.x, -toward.z))
	main.state.trail.reset(Footing.flat(main.car.transform))
	main.car.tow.arrange()
	main.battle.clear()
	await _menu("drive")


## 踩着油门开到 done 为止。返回一帧里最多慢下来多少。
func _drive(done: Callable, seconds := 12.0) -> float:
	var end := clock + seconds
	var drop := 0.0
	_hold_pedal("gas", true)
	while clock < end and not done.call():
		var speed := main.driver.speed
		await _frame()
		drop = maxf(drop, speed - main.driver.speed)
		main.battle.clear()
	_hold_pedal("gas", false)
	return drop


## 四个轮子离地最远多少。
func _gap(pose: Transform3D, box: AABB) -> float:
	var worst := 0.0
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.32, 0.32]:
			var foot := pose * Vector3(box.size.x * x, 0, box.get_center().z + box.size.z * z)
			worst = maxf(worst, absf(foot.y - main.world.height(foot)))
	return worst


func _test_climb(way: Way) -> void:
	await _line_up(way.from, way.toward)
	var name := "%s 的缓坡（最陡 %.0f 度）" % [WorldMap.cell(WorldMap.index_at(way.from)), way.steepest]
	var health := main.state.car_health
	var most := [0.0, 0.0]
	var top := way.at(0.0)
	await _drive(func() -> bool:
		most[0] = maxf(most[0], _gap(main.car.transform, main.car.outline_box()))
		most[1] = maxf(most[1], Footing.tilt(main.car.transform))
		return _flat(main.car.position, top) < 2.5)
	_check(_flat(main.car.position, top) < 2.5, "%s：开得到坡顶，还差 %.1f 米" % [name, _flat(main.car.position, top)])
	_check(main.car.position.y > way.hill.tall * 0.7, "%s：车跟着地面抬高 %.1f 米" % [name, main.car.position.y])
	_check(main.state.car_health == health, "%s：不掉血" % name)
	_check(most[1] > 6.0 and most[1] <= Driver.TOO_STEEP + 0.1, "%s：车身跟着坡歪，最多 %.0f 度" % [name, most[1]])
	_check(most[0] < 0.8, "%s：轮子贴着地，最多差 %.2f 米" % [name, most[0]])


func _test_steep(way: Way) -> void:
	await _line_up(way.from, way.toward)
	var name := "%s 的陡坡（最陡 %.0f 度）" % [WorldMap.cell(WorldMap.index_at(way.from)), way.steepest]
	var health := main.state.car_health
	main.driver._told_left = 0.0
	var drop := await _drive(func() -> bool: return false, 8.0)
	_check(main.state.car_health == health and main.driver._bump_left <= 0.0, "%s：不算撞，不掉血" % name)
	_check(main.driver.speed < 0.6, "%s：停住了，车速 %.1f" % [name, main.driver.speed])
	_check(drop < 2.5, "%s：是慢慢停下的，一帧最多慢 %.1f" % [name, drop])
	_check(Footing.tilt(main.car.transform) <= Driver.TOO_STEEP + 0.1, "%s：没有硬蹭上去，歪 %.0f 度" % [name, Footing.tilt(main.car.transform)])
	_check(main.driver._told_left > 0.0, "%s：说了一声上不去" % name)
	var stopped := main.car.position
	_hold_pedal("brake", true)
	await _seconds(2.5)
	_hold_pedal("brake", false)
	_check(_flat(stopped, main.car.position) > 3.0, "%s：退得下来，退了 %.1f 米" % [name, _flat(stopped, main.car.position)])
	_check(main.state.car_health == health, "%s：退下来也不掉血" % name)


## 九座大山：对着小路口、对着山坡开，都上不去，也不掉血。
func _test_mountain() -> void:
	for cell: Vector2i in Summits.WHERE:
		var plan := ZonePlan.new(WorldMap.index_of(cell))
		var peak: Peak = plan.hills.filter(func(hill: Hill) -> bool: return hill is Peak)[0]
		await _line_up(peak.trail[0] * Vector3(1, 0, 1), peak.trail[4] - peak.trail[0])
		var name := "%s 的大山" % cell
		var health := main.state.car_health
		var highest := [0.0]
		# 沿着小路打方向，和存心要开上去的人一样。
		var next := [1]
		main.driver.route = PackedVector3Array()
		_press(0, STICK)
		await _drive(func() -> bool:
			highest[0] = maxf(highest[0], main.car.position.y)
			while next[0] < peak.trail.size() - 1 and _flat(peak.trail[next[0]], main.car.position) < 5.0:
				next[0] += 1
			var local := Footing.flat(main.car.transform).affine_inverse() * (peak.trail[next[0]] * Vector3(1, 0, 1))
			_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS * clampf(atan2(local.x, -local.z) * 2.0, -1.0, 1.0), 0), Vector2.ZERO)
			return false, 7.0)
		_lift(0)
		_check(highest[0] < 2.0, "%s：车上不去，最高 %.1f 米" % [name, highest[0]])
		_check(main.state.car_health == health, "%s：不掉血，%.0f 变 %.0f" % [name, health, main.state.car_health])


## 开到半坡停下。
func _stop_on(way: Way) -> void:
	await _line_up(way.from, way.toward)
	await _drive(func() -> bool: return Footing.tilt(main.car.transform) > 8.0 and main.car.position.y > 0.8)
	_hold_pedal("brake", true)
	var end := clock + 3.0
	while clock < end and main.driver.speed > 0.2:
		await _frame()
	_hold_pedal("brake", false)


func _test_parked(way: Way) -> void:
	await _stop_on(way)
	var tilt := Footing.tilt(main.car.transform)
	var stopped := main.car.position
	await _seconds(2.0)
	_check(tilt > 5.0 and main.car.position.distance_to(stopped) < 0.3, "停在坡上（歪 %.0f 度）不会溜车" % tilt)
	await _tap(main.hud.button("park"))
	await _seconds(1.0)
	_check(main.flow.state == GameFlow.State.IN_CAR and absf(main.car.to_room(main.player.position).y) < 0.25, "坡上回到车里，脚踩着地板（差 %.2f 米）" % main.car.to_room(main.player.position).y)
	_push_stick(main.car.basis.z)
	await _seconds(1.0)
	_push_stick(Vector3.ZERO)
	_check(absf(main.car.to_room(main.player.position).y) < 0.3 and main.state.build.room(0).grow(0.1).has_point(main.car.to_room(main.player.position) + Vector3.UP * 0.5), "歪着的车厢里走得动，掉不出去")
	main.state.build.levels["fence"] = 1
	main.state.build.camp.put_usual("fence")
	main.car.rebuild(main.state.build)
	main._toggle_camp()
	_check(not main.car.camp.is_out(), "坡上展不开营地")
	var before := main.car.transform
	main._save()
	main._use_state(GameState.from_dict(SaveFile.new(TEST_SAVE).read()))
	await _until_ready()
	await _seconds(1.0)
	_check(main.car.transform.origin.distance_to(before.origin) < 0.1 and main.car.basis.z.dot(before.basis.z) > 0.999, "存档读回来，车还歪在坡上")
	_check(absf(main.car.to_room(main.player.position).y) < 0.25, "读档以后人还踩着地板")
	await _tap(main.hud.button("exit"))
	await _seconds(0.5)
	_check(main.player.is_outside() and absf(main.player.position.y - main.world.height(main.player.position)) < 0.3, "坡上下车，脚踩着坡面")
	_check(main._near_car(), "站在坡上还能上车")
	await _tap(main.hud.button("context"))
	_check(main.flow.state == GameFlow.State.IN_CAR, "从坡上回到车里")
	# 开回平地，照样能展开营地。
	await _line_up(way.from - way.toward * 3.0, way.toward)
	await _tap(main.hud.button("park"))
	main._toggle_camp()
	_check(main.car.camp.is_out() == main.car.camp.is_level(), "平地上展得开营地")
	main.car.camp.stow()


## 坡上过夜：丧尸走得到车边，咬得着车。
func _test_night(way: Way) -> void:
	await _stop_on(way)
	await _tap(main.hud.button("park"))
	main.state.clock.hour = 22.0
	await _seconds(0.5)
	main.battle.clear()
	var health := main.state.car_health
	var foe := main.battle._spawn("runner", way.at(way.hill.reach() + 14.0))
	foe.raider = true
	foe.health = 9999.0
	foe.alert()
	var end := clock + 40.0
	while clock < end and main.state.car_health >= health:
		await _frame()
	_check(main.state.car_health < health, "坡上守夜，丧尸咬得着车（离车 %.1f 米）" % main.car.distance_to(foe.position))
	main.battle.clear()
	main.state.clock.hour = 9.0
	await _seconds(0.5)


## 挂着车厢上坡：每一节都贴着地，倒得回去。
func _test_towing(way: Way) -> void:
	var state := main.state
	state.build.levels["trailer"] = 1
	state.build.hitched = true
	state.build._update_shell()
	main.car.rebuild(state.build)
	await _line_up(way.from, way.toward)
	var tow := main.car.tow
	var health := main.state.car_health
	var worst := [0.0, 0.0]
	await _drive(func() -> bool:
		for block: Array in tow.blocks(true):
			worst[0] = maxf(worst[0], _gap(block[0], block[1]))
			worst[1] = maxf(worst[1], (block[0] as Transform3D).origin.y)
		return _flat(main.car.position, way.at(0.0)) < 2.5)
	_check(tow.is_hitched() and worst[1] > 0.5, "车厢跟着上坡，抬高 %.1f 米" % worst[1])
	_check(worst[0] < 0.8, "车厢的轮子贴着地，最多差 %.2f 米" % worst[0])
	var top := main.car.position
	_hold_pedal("brake", true)
	await _seconds(3.0)
	_hold_pedal("brake", false)
	_check(_flat(top, main.car.position) > 5.0 and main.state.car_health == health, "挂着车厢倒得下坡，退了 %.1f 米" % _flat(top, main.car.position))


## 人被挤进车身里，自己会出来，不会卡住。
func _test_squeezed() -> void:
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))
	await _tap(main.hud.button("exit"))
	for local: Vector3 in [Vector3(0.3, 1.3, 0.4), Vector3(-0.3, 1.3, 1.3)]:
		main.player.teleport(main.car.to_global(local), 0.0, -14.0)
		await _seconds(1.0)
		_check(not main.car.covers(main.player.position, 0.0) and main._near_car() and not main.player.is_high(), "挤进车身 %s，会挪到车边" % local)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 缓坡的野地上能摆设施：跟着地面高低走，走远了再回来还在地面上；土坡的陡处摆不了。
func _test_station(steep: Way) -> void:
	var home := main.state.build.homestead
	var world := main.world
	main.state.clock.hour = 9.0
	for id in home.placed.keys():
		if id != "straw":
			home.take(id)
	main.shop.refresh()
	var spot := _find_swell()
	_check(spot != Vector3.ZERO, "找得到缓坡的野地")
	main._stand_at(spot, 0.0)
	await _seconds(1.5)
	main._stand_at(spot, 0.0)
	await _seconds(0.3)
	main.battle.clear()
	_check(await _put_out("bench"), "缓坡上摆得下工作台：%s" % main.placer.why_not())
	if not home.placed.has("bench"):
		return
	var at := home.placed["bench"].origin
	var station := main.shop._stations["bench"]
	_check(station.position.y > 0.3 and absf(station.position.y - world.height(at)) < 0.1, "工作台踩着地面：%.2f 米，地面 %.2f 米" % [station.position.y, world.height(at)])
	_check(main.shop.nearest(at) == "bench", "站在旁边能用")
	_check(not world.grid.is_free(at), "工作台挡路")
	main._save()
	main._use_state(GameState.from_dict(SaveFile.new(TEST_SAVE).read()))
	await _until_ready()
	await _seconds(0.5)
	_check(_flat(main.player.position, spot) < 3.0 and absf(main.player.position.y - world.height(main.player.position)) < 0.3, "站在缓坡上存档，读回来脚踩着地面：%s，地面 %.2f 米" % [main.player.position, world.height(main.player.position)])
	# 走到两格外再回来，中间换一份存档。
	main._stand_at(Shop.at("piles") + Vector3(3, 0, 0), 0.0)
	await _seconds(1.0)
	main._save()
	main._use_state(GameState.from_dict(SaveFile.new(TEST_SAVE).read()))
	await _until_ready()
	main._stand_at(spot, 0.0)
	await _seconds(1.0)
	station = main.shop._stations["bench"]
	_check(absf(station.position.y - world.height(at)) < 0.1, "读档、走远再回来，工作台还在地面上：%.2f 米，地面 %.2f 米" % [station.position.y, world.height(at)])
	main._stand_at(steep.at(steep.hill.reach() * 0.5), 0.0)
	await _seconds(0.5)
	var worst := ""
	for i in 12:
		var why := main.placer.problem("furnace", steep.at(steep.hill.reach() * i / 12.0), 0.0)
		if why.contains("不平"):
			worst = why
	_check(worst != "", "土坡的陡处摆不了")


## 离家远、地面抬高半米以上、又没到摆不稳的一处空地。
func _find_swell() -> Vector3:
	for index in WorldMap.count():
		var middle := WorldMap.area(index).get_center()
		var plan := ZonePlan.new(index)
		for x in range(-30, 31, 6):
			for z in range(-30, 31, 6):
				var at := Vector3(middle.x + x, 0, middle.y + z)
				var high := plan.height(at)
				if high < 0.6 or plan.mound(Vector2(at.x, at.z)) > 0.0 or WorldMap.road_distance(at) < 16.0 or _flat(at, Shop.at("piles")) < 300.0:
					continue
				var drops: Array[float] = []
				for turn in 8:
					drops.append(absf(plan.height(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 8.0) * 3.0) - high))
				if drops.max() < 0.35 and drops.max() > 0.15 and plan.spots.all(func(other: ZonePlan.Spot) -> bool: return _flat(other.position, at) > 5.0) \
						and plan.walls.all(func(wall) -> bool: return not wall.box.grow(5.0).has_point(at)):
					return at
	return Vector3.ZERO
