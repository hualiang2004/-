extends SceneTree
## 自动测试。运行：godot --headless --path . --script res://tests/run_tests.gd
## 先测纯逻辑，再加载真正的主场景，用模拟手指走完整流程。

const FRAME := 1.0 / 30.0
const TEST_SAVE := "user://test_save.json"

var _failures := 0
var _checks := 0
var _main: Main


func _initialize() -> void:
	# 加 -- rules 只测规则，加 -- scene 只测主场景。
	var only := OS.get_cmdline_user_args()
	if not "scene" in only:
		_test_rules()
	if not "rules" in only:
		await _test_scene()
	SaveFile.new(TEST_SAVE).erase()
	print("%d 项检查，%d 项失败" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_rules() -> void:
	_test_flow_rejects_illegal_switches()
	_test_cruise_distance_is_frame_rate_independent()
	_test_road_has_no_gaps()
	_test_zone_layouts()
	_test_catalog_is_complete()
	_test_materials()
	_test_upgrades()
	_test_placement_rules()
	_test_random_building_never_breaks()
	_test_everything_can_be_built()
	_test_save_round_trip()
	_test_damaged_saves()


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
	flow.try_start_building()
	_check(not flow.try_depart(1) and not flow.try_exit_car(), "改造时不能开走或下车")
	flow.try_finish_building()
	flow.try_depart(1)
	_check(not flow.try_exit_car(), "巡航中不能下车")
	_check(not flow.try_start_building(), "巡航中不能改造")
	_check(not flow.try_arrive(), "没到不能停")
	flow.tick_cruise(1.0)
	flow.skip_to_arrival()
	_check(not flow.has_arrived(), "快进后仍要经过减速")
	flow.tick_cruise(GameFlow.RAMP_SECONDS)
	_check(flow.try_arrive() and flow.zone_index == 1, "到达后换到新区域")


func _test_cruise_distance_is_frame_rate_independent() -> void:
	const SECONDS := 60.0
	var expected := GameFlow.CRUISE_SPEED * (SECONDS - GameFlow.RAMP_SECONDS)
	for delta: float in [1.0 / 60.0, FRAME, 0.25]:
		var flow := GameFlow.new(2)
		flow.try_depart(1, SECONDS)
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
	var sizes: Array[Vector3] = []
	for i in Zone.CRATES:
		sizes.append(Loot.CONTAINERS[Zone.container_of(i % 2, i)]["size"])
	for map_seed in range(1, 101):
		var layout := ZoneLayout.new(map_seed, 30, 45, sizes)
		if layout.crates.size() != Zone.CRATES:
			missing += 1
		var areas: Array[Rect2] = [ZoneLayout.PARKING]
		for block: ZoneLayout.Block in layout.buildings + layout.rocks + layout.crates:
			if not bounds.encloses(block.footprint):
				outside += 1
			for other in areas:
				if block.footprint.grow(ZoneLayout.WALK_GAP - 0.01).intersects(other):
					overlaps += 1
			areas.append(block.footprint)
	_check(missing == 0, "每张图的搜刮点数量都对")
	_check(outside == 0, "所有东西都在区域内")
	_check(overlaps == 0, "东西之间留得下人，也不占停车位")
	_check(Zone.layout_of(0).crates[5].footprint == Zone.layout_of(0).crates[5].footprint, "同一种子得到同一张图")


## 清单里每样东西都有外形、造价合理、材料认得出来。
func _test_catalog_is_complete() -> void:
	var problems: Array[String] = []
	var costs: Array[Dictionary] = []
	for track in Catalog.TRACKS:
		for level: Dictionary in Catalog.TRACKS[track]["levels"]:
			costs.append(level["cost"])
	for id in Catalog.MOUNTS:
		costs.append(Catalog.MOUNTS[id]["cost"])
		if not PartModels.MOUNTS.has(id):
			problems.append("挂件没有外形 " + id)
	for id in Catalog.FACILITIES:
		if not PartModels.FACILITIES.has(id):
			problems.append("设施没有外形 " + id)
		if not Catalog.is_found_item(id):
			costs.append(Catalog.FACILITIES[id]["cost"])
	for cost in costs:
		for material: String in cost:
			if not Catalog.MATERIALS.has(material) or cost[material] > Catalog.BASE_STORAGE:
				problems.append("造价有误 %s" % cost)
	for container in Loot.CONTAINERS:
		if not PartModels.CONTAINERS.has(container):
			problems.append("搜刮点没有外形 " + container)
		for item: String in Loot.CONTAINERS[container]["items"]:
			if not Loot.ITEMS.has(item):
				problems.append("收集物没有定义 " + item)
	for item in Loot.ITEMS:
		for material: String in Loot.ITEMS[item]:
			if not Catalog.MATERIALS.has(material):
				problems.append("收集物材料有误 " + item)
	_check(problems.is_empty(), "清单完整：%s" % [problems])

	var hidden := {}
	for index in Zone.ZONES.size():
		for crate in Zone.CRATES:
			var id := Zone.found_in(index, crate)
			if id != "":
				hidden[id] = true
	var decorations := Catalog.FACILITIES.keys().filter(Catalog.is_found_item)
	_check(hidden.size() == decorations.size(), "每件装饰都藏在某个搜刮点里")


func _test_materials() -> void:
	var build := CarBuild.new()
	var lost := build.gain({"wood": 25})
	_check(lost.is_empty() and build.materials["wood"] == 25, "材料正常入库")
	lost = build.gain({"wood": 10, "cloth": 3})
	_check(lost == {"wood": 5} and build.materials["wood"] == 30 and build.materials["cloth"] == 3,
		"超过上限的部分带不走，别的材料不受影响")
	_check(Loot.search("crate", 7, 0) == Loot.search("crate", 7, 0), "同一个搜刮点的结果固定")
	_check(Loot.search("crate", 7, 1).size() == Loot.ROLLS + 1, "工作台让每次多拆 1 件")


func _test_upgrades() -> void:
	var build := CarBuild.new()
	_check(not build.upgrade("walls") and build.levels["walls"] == 0, "没材料不能升级")
	_fill(build)
	_check(build.upgrade("walls") and build.materials["wood"] == 30 - Catalog.TRACKS["walls"]["levels"][0]["cost"]["wood"], "升级扣材料")
	_check(build.upgrade_problem("length").begins_with("先升到"), "家的等级不够不能加长车厢")

	_check(build.mount("turret") and build.mounted["roof1"] == "turret", "挂件装到第一个空位")
	_fill(build)
	build.mount("roof_box")
	build.mount("roof_box")
	build.mount("roof_box")
	_check(build.storage() == Catalog.BASE_STORAGE + 30, "三个储物箱上限加 30")
	_check(build.unmount("roof2") and build.storage() == Catalog.BASE_STORAGE + 20, "拆下后上限恢复")

	# 供电：基础 4，小风车 +2，用掉 6 以后不能拆小风车，也不能再加用电的东西。
	build = CarBuild.new()
	_fill(build)
	build.mount("wind")
	for i in 6:
		_fill(build)
		build.place("lamp", Vector2i(0, i), 0)
	_check(build.comfort() == 3, "同样的东西只算一次温馨度")
	_check(build.power_used() == 6 and build.power_supply() == 6, "用电合计正确")
	_fill(build)
	_check(build.craft_problem("lamp") == "供电不够", "超载时不让造")
	_check(not build.unmount("roof1"), "会导致断电时不让拆")
	build.remove(0)
	build.remove(0)
	_check(build.unmount("roof1"), "拆掉用电的东西后就能拆")


func _test_placement_rules() -> void:
	var build := CarBuild.new()
	_fill(build)
	_check(build.place("bed", Vector2i(0, 2), 0), "床能放在车尾")
	_check(build.place_problem("table", Vector2i(1, 3), 0).begins_with("和床重叠"), "不能重叠")
	_check(build.place_problem("table", Vector2i(3, 0), 0) != "", "不能超出车厢")
	_check(build.place_problem("bed", Vector2i(0, 0), 1) != "", "床横过来放不下")
	_check(build.place("table", Vector2i(2, 5), 0), "过道尽头能放东西")
	_check(build.place_problem("table", Vector2i(2, 2), 0).begins_with("会堵住过道"), "堵住过道不让放")
	var wood := build.materials["wood"]
	_check(build.remove(1) and build.materials["wood"] == wood + Catalog.FACILITIES["table"]["cost"]["wood"], "拆除全额返还")
	_check(build.move(0, Vector2i(1, 2), 2), "搬动时不和自己冲突")
	_check(build.suggest_cell("sofa", 0) == Vector2i(0, 4), "自动推荐放得下的位置")
	_check(not build.place("bear", Vector2i(0, 0), 0), "没捡到的装饰不能放")
	build.gain_found("bear")
	_check(build.place("bear", Vector2i(0, 0), 0) and not build.found.has("bear"), "捡到后能放")


## 随机乱点一万次，规则始终成立，读档后完全一致。
func _test_random_building_never_breaks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var broken := 0
	for game in 10:
		var build := CarBuild.new()
		for step in 1000:
			_random_action(build, random)
			broken += int(not _is_sound(build))
		broken += int(CarBuild.from_dict(_through_json(build.to_dict())).to_dict() != build.to_dict())
	_check(broken == 0, "随机改造一万步，没有出现重叠、超载或负数（异常 %d 次）" % broken)


func _random_action(build: CarBuild, random: RandomNumberGenerator) -> void:
	var facility: String = Catalog.FACILITIES.keys()[random.randi() % Catalog.FACILITIES.size()]
	var cell := Vector2i(random.randi_range(-1, 3), random.randi_range(-1, build.rows()))
	var turns := random.randi() % 4
	match random.randi() % 8:
		0:
			build.gain(Loot.dismantle(Loot.roadside(random.randi(), 6)))
		1:
			build.upgrade(Catalog.TRACKS.keys()[random.randi() % Catalog.TRACKS.size()])
		2:
			build.mount(Catalog.MOUNTS.keys()[random.randi() % Catalog.MOUNTS.size()])
		3:
			if not build.mounted.is_empty():
				build.unmount(build.mounted.keys()[random.randi() % build.mounted.size()])
		4:
			if Catalog.is_found_item(facility):
				build.gain_found(facility)
		5, 6:
			build.place(facility, cell, turns)
		7:
			if not build.placed.is_empty():
				var index := random.randi() % build.placed.size()
				if random.randf() < 0.3:
					build.remove(index)
				else:
					build.move(index, cell, turns)


func _is_sound(build: CarBuild) -> bool:
	for material in build.materials:
		if build.materials[material] < 0:
			return false
	if build.power_used() > build.power_supply():
		return false
	var cells := {}
	for i in build.placed.size():
		var item := build.placed[i]
		if build.place_problem(item.id, item.cell, item.turns, i) != "":
			return false
		for x in item.area().size.x:
			for y in item.area().size.y:
				var cell := item.cell + Vector2i(x, y)
				if cells.has(cell):
					return false
				cells[cell] = true
	return true


## 按正常玩法反复出车，能把车体全部升满，并达到最高的家的等级，没有死路。
func _test_everything_can_be_built() -> void:
	var build := CarBuild.new()
	var trips := 0
	var progress: Array[int] = []
	var reached: Array[int] = [0]
	for trip in range(1, 41):
		trips = trip
		var zone := (trip - 1) % 2
		for crate in Zone.CRATES if trip <= 2 else 0:
			build.gain(Loot.dismantle(Loot.search(
				Zone.container_of(zone, crate), Zone.loot_seed_of(zone, crate), build.extra_salvage())))
			if Zone.found_in(zone, crate) != "":
				build.gain_found(Zone.found_in(zone, crate))
			_build_what_we_can(build)
		for spot in build.roadside_count():
			build.gain(Loot.dismantle(Loot.roadside(hash([trip, spot]), build.extra_salvage())))
			_build_what_we_can(build)
		progress.append(build.comfort())
		while reached.size() <= build.home_level():
			reached.append(trip)
		if reached.size() == Catalog.HOME_LEVELS.size() \
				and Catalog.TRACKS.keys().all(func(track: String) -> bool: return build.next_level(track).is_empty()):
			break
	print("自动跑局：第 %s 趟升到各级的家，第 %d 趟全部升满；每趟后的温馨度 %s" % [reached.slice(1), trips, progress])
	_check(reached.size() == Catalog.HOME_LEVELS.size() and reached[1] == 1, "第一趟就能升一级，最后能到顶级")
	_check(trips < 40 and build.next_level("armor").is_empty(), "车体能全部升满（用了 %d 趟）" % trips)


func _build_what_we_can(build: CarBuild) -> void:
	for track: String in ["length", "walls", "floor", "battery", "engine", "suspension", "armor"]:
		build.upgrade(track)
	for id: String in ["awning", "antenna", "barrel", "solar", "lights"]:
		if build.slots_with(id).is_empty():
			build.mount(id)
	# 床占 8 格，最后再看放不放得下。
	var wanted: Array = Catalog.FACILITIES.keys().filter(func(id: String) -> bool:
		return Catalog.FACILITIES[id].has("comfort") and id != "bed")
	for id: String in wanted + ["bed"]:
		var owned := build.placed.any(func(item: CarBuild.Placement) -> bool: return item.id == id)
		if not owned and build.craft_problem(id) == "":
			build.place(id, build.suggest_cell(id, 0), 0)


func _test_save_round_trip() -> void:
	var build := CarBuild.new()
	_fill(build)
	build.place("bed", Vector2i(1, 2), 2)
	build.gain_found("neon")
	build.gain_found("bear")
	build.place("neon", Vector2i(0, 5), 3)
	_fill(build)
	build.mount("awning")
	build.upgrade("armor")
	build.next_paint()
	var file := SaveFile.new(TEST_SAVE)
	file.erase()
	_check(file.read().is_empty(), "没有存档时从头开始")
	_check(file.write({"car": build.to_dict()}), "能写存档")
	_check(CarBuild.from_dict(file.read()["car"]).to_dict() == build.to_dict(), "读档后车完全一致")


func _test_damaged_saves() -> void:
	var file := SaveFile.new(TEST_SAVE)
	file.erase()
	file.write({"mark": 1})
	file.write({"mark": 2})
	var broken := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	broken.store_string('{"mark": 2, "ver')
	broken.close()
	_check(file.read().get("mark") == 1.0, "存档写坏时用上一份")
	file.erase()

	var build := CarBuild.from_dict({
		"materials": "坏数据", "levels": {"armor": 99, "不存在": 3}, "paint": -1,
		"mounted": {"nose": "solar", "roof1": "不存在", "roof4": "solar", "roof2": "turret"},
		"placed": [{"id": "不存在"}, 5, {"id": "table", "x": 0, "y": 0}, {"id": "sofa", "x": 0, "y": 0}],
	})
	_check(build.levels["armor"] == 3 and build.mounted == {"roof2": "turret"}, "认不出的内容跳过，不影响其他部分")
	_check(build.placed.size() == 1 and build.materials["cloth"] == Catalog.FACILITIES["sofa"]["cost"]["cloth"], "放不下的设施退回材料")


## 每种材料装满。
func _fill(build: CarBuild) -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = Catalog.BASE_STORAGE


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _test_scene() -> void:
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_fps = 0
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()

	await _test_walk_inside_car("停车时")
	await _test_repeated_switches()
	await _test_loot_with_two_fingers()
	await _test_build_by_touch()
	await _test_walk_past_furniture()
	await _test_trip()
	await _test_reopen_game()


func _start_game() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.save_path = TEST_SAVE
	root.add_child(_main)
	await _frames(5)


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
		_check(absf(at.x) < Car.INNER_HALF_WIDTH and at.z > Car.INNER_FRONT and at.z < _main.car.inner_back()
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
	_main.player.position = _main.zone.crate(0).position() + Vector3(1.8, 0.05, 0)
	_touch(0, Vector2(400, 700), true)
	await _frames(3)
	_touch(1, _primary_center(), true)
	_touch(1, _primary_center(), false)
	await _frames(3)
	_check(_main.zone.crates_left() == before - 1, "边按摇杆边搜箱子")
	_check(_main.controls.is_stick_active(), "搜箱子时摇杆没有松开")
	_check(_main.build.materials["cloth"] + _main.build.materials["wood"] + _main.build.materials["glass"] > 0,
		"搜到的东西拆成了材料")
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
			await _test_pick_roadside()
			await _test_walk_inside_car("巡航时")
		await _press_button(1)
		while _main.flow.state == GameFlow.State.CRUISING:
			await process_frame
		await _until_ready()
		_check(_main.flow.zone_index == target and not _main.road.visible, "到达区域 %d" % target)
	_check(_main.zone.crates_left() == left, "回到旧区域，搜过的箱子保持搜过")
	_check(_main.car.global_transform == Transform3D.IDENTITY, "车始终没有离开原点")


## 开到第一处路边物资旁边，按“捡物资”。
func _test_pick_roadside() -> void:
	while _main.roadside.reachable() < 0 and _main.flow.state == GameFlow.State.CRUISING:
		await process_frame
	for material in Catalog.MATERIALS:
		_main.build.materials[material] = 5
	var before: int = _main.build.materials.values().reduce(func(a: int, b: int) -> int: return a + b)
	await _press_primary()
	var after: int = _main.build.materials.values().reduce(func(a: int, b: int) -> int: return a + b)
	_check(after > before and _main.roadside.taken[0], "巡航途中能捡路边物资")


## 用手指走完：打开改造、升级、装挂件、做一张桌子、拖动、放下、搬走、拆除。
func _test_build_by_touch() -> void:
	await _press_button(2)
	var panel := _main.hud.build_panel
	_check(_main.flow.state == GameFlow.State.BUILDING and panel.visible, "能打开改造界面")
	panel.gift_pressed.emit()
	await _tap(_row_button(0))
	_check(_main.build.levels["walls"] == 1, "点一下就能升级内饰")

	await _tap(panel._tabs[1])
	await _tap(_row_button(0))
	_check(_main.build.mounted.values().has("roof_box"), "点一下就能装储物箱")
	await _tap(panel._rows[0]["undo"])
	_check(_main.build.mounted.is_empty(), "点一下就能拆下")

	await _tap(panel._tabs[2])
	await _tap(_row_button(2))
	var target := _screen_of(Vector2i(0, 1))
	_touch(3, _screen_of(Vector2i(2, 3)), true)
	_drag(3, target, target - _screen_of(Vector2i(2, 3)))
	_touch(3, target, false)
	await _frames(2)
	await _tap(panel._place_buttons["confirm"])
	_check(_main.build.placed.size() == 1 and _main.build.placed[0].cell == Vector2i(0, 1), "拖到哪格就放在哪格")

	await _tap(panel._arrange)
	_touch(3, _screen_of(Vector2i(0, 1)), true)
	_touch(3, _screen_of(Vector2i(0, 1)), false)
	await _frames(2)
	_touch(3, _screen_of(Vector2i(2, 0)), true)
	_touch(3, _screen_of(Vector2i(2, 0)), false)
	await _tap(panel._place_buttons["rotate"])
	await _tap(panel._place_buttons["confirm"])
	_check(_main.build.placed[0].cell == Vector2i(2, 0) and _main.build.placed[0].turns == 1, "能搬动和旋转")
	_touch(3, _screen_of(Vector2i(2, 0)), true)
	_touch(3, _screen_of(Vector2i(2, 0)), false)
	await _tap(panel._place_buttons["remove"])
	_check(_main.build.placed.is_empty(), "能拆除")
	await _tap(panel._place_buttons["cancel"])
	panel.closed.emit()
	await _until_ready()
	_check(_main.flow.state == GameFlow.State.IN_CAR and not panel.visible, "改造完回到车里")


## 车里摆满家具后，仍能从驾驶座走到车尾，不会被卡住或挤出车外。
func _test_walk_past_furniture() -> void:
	var build := _main.build
	_fill(build)
	build.place("bed", Vector2i(1, 2), 0)
	_fill(build)
	build.place("table", Vector2i(2, 0), 0)
	build.place("stove", Vector2i(2, 1), 0)
	_main.car.rebuild(build)
	_main.player.enter_car()
	# 往左靠墙，再一路往后走。
	for direction: Vector2 in [Vector2.LEFT, Vector2.DOWN]:
		_touch(0, Vector2(400, 700), true)
		_drag(0, Vector2(400, 700) + direction * 300.0, direction * 300.0)
		await _seconds(1.0 if direction == Vector2.LEFT else 4.0)
		_touch(0, Vector2(400, 700), false)
	var at := _main.player.position
	_check(at.z > _main.car.inner_back() - 0.6 and absf(at.y - Car.FLOOR_Y) < 0.1, "摆了家具仍能走到车尾：%s" % at)
	_main._save()


## 关掉游戏再打开，车和区域完全一致。
func _test_reopen_game() -> void:
	var car := _main.build.to_dict()
	var left := _main.zone.crates_left()
	_main.free()
	await _start_game()
	_check(_main.build.to_dict() == car, "重开游戏后车完全一致")
	_check(_main.zone.crates_left() == left, "重开游戏后搜过的地方保持搜过")


func _press_primary() -> void:
	await _press_button(0)


## 右下角从下往上第几个按钮。
func _press_button(index: int) -> void:
	var at := _primary_center() - Vector2(0, 160 * index)
	_touch(5, at, true)
	_touch(5, at, false)
	await _until_ready()


func _primary_center() -> Vector2:
	var view := root.get_visible_rect().size
	return view - Vector2(110 + 165, 90 + 65)


func _tap(label: Label) -> void:
	var at: Vector2 = label.get_parent().get_global_rect().get_center()
	_touch(6, at, true)
	_touch(6, at, false)
	await _frames(2)


func _row_button(index: int) -> Label:
	return _main.hud.build_panel._rows[index]["action"]


## 俯视图里某一格在屏幕上的位置。
func _screen_of(cell: Vector2i) -> Vector2:
	return _main.build_mode._camera.unproject_position(Car.area_center(Rect2i(cell, Vector2i.ONE)))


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
