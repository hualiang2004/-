extends SceneTree
## 自动测试。运行：godot --headless --path . --script res://tests/run_tests.gd
## 先测纯逻辑，再加载真正的主场景，用模拟手指走完整流程。

const FRAME := 1.0 / 30.0

var _failures := 0
var _checks := 0
var _main: Main


func _initialize() -> void:
	_test_flow_rejects_illegal_switches()
	_test_cruise_distance_is_frame_rate_independent()
	_test_road_has_no_gaps()
	_test_zone_layouts()
	await _test_scene()
	print("%d 项检查，%d 项失败" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("失败：", what)


func _test_flow_rejects_illegal_switches() -> void:
	var flow := GameFlow.new(2)
	_check(not flow.try_enter_car(), "已在车内不能再上车")
	_check(not flow.try_depart(0), "目的地不能是当前区域")
	_check(not flow.try_depart(2), "目的地必须存在")
	flow.try_exit_car()
	_check(not flow.try_depart(1), "人不在车上不能开走")
	flow.try_enter_car()
	flow.try_depart(1)
	_check(not flow.try_exit_car(), "巡航中不能下车")
	_check(not flow.try_arrive(), "没到不能停")
	flow.tick_cruise(1.0)
	flow.skip_to_arrival()
	_check(not flow.has_arrived(), "快进后仍要经过减速")
	flow.tick_cruise(GameFlow.RAMP_SECONDS)
	_check(flow.try_arrive() and flow.zone_index == 1, "到达后换到新区域")


func _test_cruise_distance_is_frame_rate_independent() -> void:
	var expected := GameFlow.CRUISE_SPEED * (GameFlow.CRUISE_SECONDS - GameFlow.RAMP_SECONDS)
	for delta: float in [1.0 / 60.0, FRAME, 0.25]:
		var flow := GameFlow.new(2)
		flow.try_depart(1)
		var total := 0.0
		while not flow.has_arrived():
			total += flow.tick_cruise(delta)
		_check(absf(total - expected) < 1.0, "巡航总路程与帧率无关（%s 秒一帧）" % delta)


## 连续开 10 分钟，道路块之间始终没有缝，车前车后始终够长。
func _test_road_has_no_gaps() -> void:
	var road := RoadLoop.new()
	var gaps := 0
	var short := 0
	for frame in 30 * 60 * 10:
		road.advance(GameFlow.CRUISE_SPEED * FRAME)
		var centers: Array[float] = []
		for slot in RoadLoop.COUNT:
			centers.append(road.center_z(slot))
		centers.sort()
		for i in range(1, centers.size()):
			if absf(centers[i] - centers[i - 1] - RoadLoop.CHUNK_LENGTH) > 0.001:
				gaps += 1
		var half := RoadLoop.CHUNK_LENGTH * 0.5
		if centers[0] - half > -160.0 or centers[-1] + half < RoadLoop.CHUNK_LENGTH - 0.001:
			short += 1
	_check(gaps == 0, "道路块之间没有缝")
	_check(short == 0, "车前盖过雾的尽头，车后至少留一整块")


func _test_zone_layouts() -> void:
	var overlaps := 0
	var outside := 0
	var missing := 0
	var bounds := Rect2(Vector2.ONE * -ZoneLayout.SIZE * 0.5, Vector2.ONE * ZoneLayout.SIZE)
	for map_seed in range(1, 101):
		var layout := ZoneLayout.new(map_seed, 30, 45, 12)
		if layout.crates.size() != 12:
			missing += 1
		var areas: Array[Rect2] = [ZoneLayout.PARKING]
		for block: ZoneLayout.Block in layout.buildings + layout.rocks + layout.crates:
			if not bounds.encloses(block.footprint):
				outside += 1
			for other in areas:
				if block.footprint.grow(ZoneLayout.WALK_GAP - 0.01).intersects(other):
					overlaps += 1
			areas.append(block.footprint)
	_check(missing == 0, "每张图都有 12 个箱子")
	_check(outside == 0, "所有东西都在区域内")
	_check(overlaps == 0, "东西之间留得下人，也不占停车位")

	var first := ZoneLayout.new(11, 30, 45, 12)
	var again := ZoneLayout.new(11, 30, 45, 12)
	_check(first.crates[5].footprint == again.crates[5].footprint, "同一种子得到同一张图")


func _test_scene() -> void:
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_fps = 0
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(5)

	await _test_walk_inside_car("停车时")
	await _test_repeated_switches()
	await _test_loot_with_two_fingers()
	await _test_trip()


## 朝四面八方推摇杆，人始终留在车里。
func _test_walk_inside_car(when: String) -> void:
	var start := _main.player.position
	var farthest := 0.0
	for direction: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT, Vector2(1, 1), Vector2(-1, -1)]:
		_touch(0, Vector2(400, 700), true)
		_drag(0, Vector2(400, 700) + direction * 300.0, direction * 300.0)
		await _seconds(2.5)
		_touch(0, Vector2(400, 700), false)
		farthest = maxf(farthest, _main.player.position.distance_to(start))
		var at := _main.player.position
		_check(absf(at.x) < Car.INNER_HALF_WIDTH and at.z > Car.INNER_FRONT and at.z < Car.INNER_BACK
			and absf(at.y - Car.FLOOR_Y) < 0.1, "%s在车内走动不会穿出车壁：%s" % [when, at])
	_check(farthest > 2.0, "%s确实能在车里走动" % when)


## 验收标准：进出车 50 次不卡住。
func _test_repeated_switches() -> void:
	var stuck := 0
	for i in 25:
		await _press_primary()
		if _main.flow.state != GameFlow.State.EXPLORING or absf(_main.player.position.y) > 0.2:
			stuck += 1
		await _press_primary()
		if _main.flow.state != GameFlow.State.IN_CAR or absf(_main.player.position.y - Car.FLOOR_Y) > 0.1:
			stuck += 1
	_check(stuck == 0, "进出车 50 次不卡住（异常 %d 次）" % stuck)
	_check(_main.stats.car_switches == 50, "进出车计数正确")


## 左手按着摇杆，右手按“搜箱子”也要有反应。
func _test_loot_with_two_fingers() -> void:
	await _press_primary()
	var before := _main.zone.crates_left()
	_main.player.position = _main.zone.crate_position(0) + Vector3(1.4, -0.35, 0)
	_touch(0, Vector2(400, 700), true)
	await _frames(3)
	_touch(1, _primary_center(), true)
	_touch(1, _primary_center(), false)
	await _frames(3)
	_check(_main.zone.crates_left() == before - 1, "边按摇杆边搜箱子")
	_check(_main.controls.is_stick_active(), "搜箱子时摇杆没有松开")
	_touch(0, Vector2(400, 700), false)
	_main.player.position = Car.EXIT_SPOTS[0]
	await _frames(3)
	await _press_primary()
	_check(_main.flow.state == GameFlow.State.IN_CAR, "搜完能回到车上")


## 去另一个区域再回来，搜过的箱子保持搜过。
func _test_trip() -> void:
	var left := _main.zone.crates_left()
	for target: int in [1, 0]:
		_main.hud.secondary_pressed.emit()
		await _frames(2)
		_check(_main.hud.is_map_open(), "地图能打开")
		_main.hud.zone_chosen.emit(target)
		await _until_ready()
		_check(_main.road.visible and _main.flow.state == GameFlow.State.CRUISING, "选好区域后开始巡航")
		if target == 1:
			await _test_walk_inside_car("巡航时")
		await _press_primary()
		while _main.flow.state == GameFlow.State.CRUISING:
			await process_frame
		await _until_ready()
		_check(_main.flow.zone_index == target and not _main.road.visible, "到达区域 %d" % target)
	_check(_main.zone.crates_left() == left, "回到旧区域，搜过的箱子保持搜过")
	_check(_main.car.global_transform == Transform3D.IDENTITY, "车始终没有离开原点")


func _press_primary() -> void:
	_touch(5, _primary_center(), true)
	_touch(5, _primary_center(), false)
	await _until_ready()


func _primary_center() -> Vector2:
	var view := root.get_visible_rect().size
	return view - Vector2(110 + 165, 90 + 65)


func _until_ready() -> void:
	await _frames(2)
	while _main.switching:
		await process_frame
	await _frames(4)


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(finger: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	event.relative = relative
	root.push_input(event, true)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _seconds(duration: float) -> void:
	await create_timer(duration).timeout
