extends "res://tests/test_case.gd"
## 只测规则，不加载画面。


func run() -> void:
	_test_flow_rejects_illegal_switches()
	_test_night_flow()
	_test_cruise_distance_is_frame_rate_independent()
	_test_road_has_no_gaps()
	_test_zones_are_playable()
	_test_catalog_is_complete()
	_test_materials()
	_test_factory()
	_test_orders()
	_test_driving_road()
	_test_upgrades()
	_test_placement_rules()
	_test_bodies()
	_test_assembly()
	_test_weapons()
	_test_random_building_never_breaks()
	_test_everything_can_be_built()
	_test_infection()
	_test_story_order()
	_test_save_round_trip()
	_test_whole_game_save()
	_test_damaged_saves()


func _test_night_flow() -> void:
	var flow := GameFlow.new(4)
	_check(flow.try_start_night() and flow.is_on_foot(), "在车里能开始守夜")
	_check(not flow.try_enter_car() and not flow.try_depart(1), "守夜时不能上车开走")
	flow.end_night()
	_check(flow.state == GameFlow.State.IN_CAR, "天亮后回到车里")
	flow.try_exit_car()
	flow.end_night()
	_check(flow.state == GameFlow.State.EXPLORING, "不在守夜时结束守夜没有影响")


## 每个区域：东西不重叠、不占车位，任务地点和绝大多数东西都走得到。
func _test_zones_are_playable() -> void:
	for zone in ZonePlan.ZONES.size():
		var plan := ZonePlan.new(zone)
		var name: String = ZonePlan.ZONES[zone]["name"]
		var overlaps := 0
		var stuck: Array[String] = []
		var grid := WalkGrid.new()
		for wall in plan.walls:
			grid.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
		for i in plan.spots.size():
			var spot := plan.spots[i]
			if not Props.ALL[spot.prop].get("walk", false):
				grid.block(spot.area(), 1)
			for j in range(i + 1, plan.spots.size()):
				overlaps += int(plan.spots[j].area().grow(-0.05).intersects(spot.area()) and spot.prop != "tree" and plan.spots[j].prop != "tree")
			overlaps += int(spot.area().intersects(ZonePlan.PARKING))
		for spot in plan.spots:
			var path := grid.path(Vector3(3, 0, 0), spot.position)
			var edge := Vector2(spot.position.x, spot.position.z).clamp(spot.area().position, spot.area().end)
			if path.is_empty() or path[-1].distance_to(path[-1].clamp(spot.area().position, spot.area().end)) > World.REACH:
				stuck.append("%s %s" % [spot.prop, edge])
		_check(overlaps == 0, "%s的东西不重叠，也不占车位（%d 处）" % [name, overlaps])
		_check(stuck.is_empty(), "%s的东西都走得到：%s" % [name, stuck])
		_check(plan.spots.size() > 150 and plan.foes.size() > 8, "%s够热闹" % name)
		for landmark in plan.landmarks:
			var path := grid.path(Vector3(3, 0, 0), plan.landmarks[landmark])
			var at := Vector2(plan.landmarks[landmark].x, plan.landmarks[landmark].z)
			_check(path.size() > 0 and path[-1].distance_to(at) < 1.6, "%s的任务地点走得到：%s" % [name, landmark])
	var again := ZonePlan.new(0)
	_check(again.spots[50].position == ZonePlan.new(0).spots[50].position, "同一个区域每次都一样")


## 清单里每样东西都有外形、造价合理、编号认得出来。
func _test_catalog_is_complete() -> void:
	var problems: Array[String] = []
	var costs: Array[Dictionary] = []
	for track in Catalog.TRACKS:
		for level: Dictionary in Catalog.TRACKS[track]["levels"]:
			costs.append(level["cost"])
	for id in Catalog.BODIES:
		costs.append(Catalog.BODIES[id]["cost"])
	for id in GameState.RECIPES:
		costs.append(GameState.RECIPES[id]["cost"])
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
	for id in Props.ALL:
		var info := Props.ALL[id]
		for material: String in info["cost"]:
			if not Catalog.MATERIALS.has(material):
				problems.append("物件材料有误 " + id)
		for part: String in info["comps"]:
			if not Components.ALL.has(part):
				problems.append("物件部件有误 " + id)
		for kind: String in info.get("holds", []):
			if not Props.SUPPLIES.has(kind):
				problems.append("物件补给有误 " + id)
	var hidden := {}
	for zone in ZonePlan.ZONES.size():
		for spot in ZonePlan.new(zone).spots:
			if not Props.ALL.has(spot.prop):
				problems.append("区域里有没定义的物件 " + spot.prop)
			if spot.hidden != "":
				hidden[spot.hidden] = true
	_check(problems.is_empty(), "清单完整：%s" % [problems])
	_check(hidden.size() == Catalog.FACILITIES.keys().filter(Catalog.is_found_item).size(), "每件装饰都藏在某个物件里")
	var sheet: Texture2D = load(Icons.SHEET)
	_check(sheet.get_height() == Icons.rows() * Icons.SIZE and Icons.order().size() == 159,
		"图标集和清单对得上（加了东西要重新运行 tools/render_icons.gd）")


func _test_bodies() -> void:
	var state := GameState.new()
	_fill(state.build)
	_check(state.build.craft_problem("fridge").begins_with("太高"), "出租车放不下高的东西")
	_check(state.build.place("sofa", Vector2i(0, 0), 0), "出租车能放矮的东西")
	state.build.mount("turret")
	state.build.welded.add("car_door", -1, Transform3D.IDENTITY)
	var before := state.build.materials.duplicate()
	_check(state.build.body_problem("fire") != "", "消防车要先把家升级")
	state.change_body("van")
	_check(state.build.body == "van" and state.build.placed.size() == 1 and state.build.has("grinder") and state.build.mounted.is_empty(), "换车后只留分解机")
	_check(state.parts.get("car_door", 0) == 1, "焊的部件退回包里")
	var scrap: int = before["scrap"] + Catalog.MOUNTS["turret"]["cost"]["scrap"] - Catalog.BODIES["van"]["cost"]["scrap"]
	_check(state.build.materials["scrap"] == scrap, "设施和挂件的材料全额退回")


func _test_assembly() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var floating := 0
	for game in 60:
		var weapon := Weapon.new()
		weapon.add(Components.ALL.keys()[random.randi() % Components.ALL.size()], -1, Transform3D.IDENTITY)
		for i in 9:
			_weld_somewhere(weapon, Components.ALL.keys()[random.randi() % Components.ALL.size()], random)
		for i in range(1, weapon.pieces.size()):
			# 每一件都贴着它所在的那一件。
			var piece := weapon.pieces[i]
			var parent := weapon.pieces[piece.parent]
			var box := parent.pose * Components.bounds(parent.id)
			floating += int(not box.grow(0.03).intersects(piece.pose * Components.bounds(piece.id)))
		# 随便挪动几件，仍然贴着，而且顺序没乱。
		for i in 5:
			var index := random.randi_range(1, weapon.pieces.size() - 1)
			var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
			var hit := weapon.snap(weapon.bounds().get_center() - direction * 6.0 + Vector3(random.randf_range(-2, 2), 0, 0), direction, weapon.family(index))
			if hit == null:
				floating += 1
				continue
			var moving := weapon.pieces[index]
			var placed := weapon.move(index, hit, random.randi_range(0, 7) * 45.0, 0.0)
			floating += int(weapon.pieces[placed] != moving)
			for j in range(1, weapon.pieces.size()):
				floating += int(weapon.pieces[j].parent >= j or weapon.pieces[j].parent < 0)
			var parent := weapon.pieces[moving.parent]
			floating += int(not (parent.pose * Components.bounds(parent.id)).grow(0.03).intersects(moving.pose * Components.bounds(moving.id)))
	_check(floating == 0, "随便怎么拼，部件都贴在一起（悬空 %d 件）" % floating)

	var weapon := Weapon.new()
	weapon.add("pipe", -1, Transform3D.IDENTITY)
	weapon.add("saw_blade", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.8)))
	weapon.add("duck", 1, Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.1)))
	weapon.add("knife", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.4)))
	_check(weapon.remove(1) == (["saw_blade", "duck"] as Array[String]) and weapon.pieces.size() == 2 and weapon.pieces[1].parent == 0,
		"拆下一件，贴在上面的一起掉，其他的不动")
	while weapon.add("duck", 0, Transform3D.IDENTITY):
		pass
	_check(weapon.pieces.size() == weapon.limit, "装满以后不能再装")


func _test_weapons() -> void:
	var plain := Weapon.new()
	plain.add("pipe", -1, Transform3D.IDENTITY)
	var heavy := Weapon.new()
	heavy.add("pipe", -1, Transform3D.IDENTITY)
	heavy.add("engine", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.9)))
	_check(heavy.melee_damage() > plain.melee_damage() * 2.0 and heavy.swing_seconds() > plain.swing_seconds(), "装上发动机更狠也更慢")
	var near := Weapon.new()
	near.add("pipe", -1, Transform3D.IDENTITY)
	near.add("engine", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.3)))
	_check(heavy.melee_damage() > near.melee_damage(), "同样的部件，离手越远砸得越狠")
	_check(not plain.is_gun(), "光有管子不是枪")
	var gun := Weapon.new()
	gun.add("receiver", -1, Transform3D.IDENTITY)
	_check(not gun.is_gun(), "光有机匣不是枪")
	gun.add("pipe", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.3)))
	var single := gun.gun_dps()
	gun.add("exhaust", 0, Transform3D(Basis.IDENTITY, Vector3(0.1, 0, 0.3)))
	_check(gun.is_gun() and gun.gun_dps() > single * 1.5 and gun.title() == "双管霰弹枪", "多接一根管子多打一倍：%s" % gun.title())


func _weld_somewhere(assembly: Assembly, id: String, random: RandomNumberGenerator) -> void:
	var box := assembly.base[random.randi() % assembly.base.size()] if not assembly.base.is_empty() else assembly.bounds()
	var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
	var hit := assembly.raycast(box.get_center() + direction * 9.0, -direction)
	if hit != null:
		assembly.add(id, hit.piece, Assembly.pose_on(id, hit, random.randi_range(0, 7) * 45.0, random.randi_range(0, 2) * 45.0))


func _test_infection() -> void:
	var state := GameState.new()
	for i in 20:
		state.hurt(1.0, 9.0)
	_check(state.must_choose(), "被咬多了必须做选择")
	state.turn_into_zombie()
	_check(state.is_zombie and not state.must_choose() and state.max_health() > 100.0, "变成丧尸能继续玩")
	_check(state.weapon().is_empty() and state.salvage_speed() > 1.5, "丧尸不能用武器，但拆东西更快")
	_check(not state.use_serum(), "没有血清变不回来")
	state.supplies["serum"] = 1
	_check(state.use_serum() and not state.is_zombie and state.infection == 0.0 and state.health <= state.max_health(), "血清能变回人")
	state.food = 0.0
	_check(state.max_health() == 50.0, "饿着肚子生命上限减半")
	state.fuel = 5.0
	var car := state.car_health
	state.start_trip()
	_check(state.car_health == car - 20.0 and state.fuel == 0.0, "没油也能开，但会伤车")


## 按顺序做完每一步，任务一步步推进，最后到自由模式。
func _test_story_order() -> void:
	var state := GameState.new()
	_check(Quests.zone_problem(state, 1) != "" and Quests.zone_problem(state, 3) != "", "一开始只能待在小镇")
	var actions: Dictionary[String, Callable] = {
		"salvage": func() -> void: state.salvaged = 6,
		"grind": func() -> void: state.factory.ground = 4,
		"order": func() -> void: state.factory.delivered = 1,
		"lathe": func() -> void: state.build.placed.append(CarBuild.Placement.new("lathe", Vector2i(1, 0), 0)),
		"craft": func() -> void: state.weapons[0].add("duck", 0, Transform3D.IDENTITY),
		"sample": func() -> void: state.flags["sample"] = true,
		"van": func() -> void: state.build.body = "van",
		"night": func() -> void: state.finish_night(),
		"farm": func() -> void: state.flags["met_lin"] = true,
		"filter": func() -> void: state.flags["filter"] = true,
		"deliver": func() -> void: state.flags["herb"] = true,
		"lab": func() -> void: state.flags["synth"] = true,
		"final": func() -> void: state.flags["vaccine"] = true,
	}
	var order_ok := true
	for step in Quests.STEPS.slice(0, -1):
		order_ok = order_ok and Quests.step(state)["id"] == step["id"] and Quests.advance(state) == 0
		if step.has("target"):
			order_ok = order_ok and ZonePlan.new(step["zone"]).landmarks.has(step["target"]) and Quests.zone_problem(state, step["zone"]) == ""
		actions[step["id"]].call()
		order_ok = order_ok and Quests.advance(state) == 1
	_check(order_ok and Quests.step(state)["id"] == "free", "主线能从头走到尾，每一步要去的地方都开放")
	_check(state.night_waves().size() == 3, "通关后守夜恢复正常")


func _test_whole_game_save() -> void:
	var state := GameState.new()
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for spot in ZonePlan.new(0).spots.slice(0, 60):
		state.salvage(spot.prop, spot.loot_seed, spot.hidden)
		state.taken[0][spot.id] = true
	state.unload()
	state.factory.tick(20.0, state)
	_check(state.factory.jobs.has("grinder") and not state.factory.trunk.is_empty(), "分解到一半")
	state.car_pose = Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 0, -20))
	state.change_body("van")
	for i in 8:
		_weld_somewhere(state.weapons[0], "duck", random)
		_weld_somewhere(state.build.welded, "stop_sign", random)
	state.flags["met_lin"] = true
	state.nights = 2
	state.infection = 40.0
	var file := SaveFile.new(TEST_SAVE)
	file.write(state.to_dict())
	var again := GameState.from_dict(file.read())
	for key in state.to_dict():
		if key != "saved_at":
			_check(_same(_through_json(state.to_dict())[key], _through_json(again.to_dict())[key]), "整局进度读档后一致：" + key)
	_check(again.car_pose.is_equal_approx(state.car_pose), "车停在哪里记得住")
	_check(again.weapons[0].pieces.size() == 9 and again.build.welded.pieces.size() == 8 and again.taken[0].size() == 60, "武器、焊接和拆过的东西都还在")
	file.erase()
	var broken := GameState.from_dict({"weapons": [5, [{"id": "没有"}]], "taken": "坏", "health": -5, "flags": 3, "supplies": [], "zone": 99})
	_check(broken.health >= 1.0 and broken.zone == 3 and broken.weapon().is_empty(), "坏掉的存档不会崩溃")


## 比较两份存档，小数允许有极小误差。
static func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(key: Variant) -> bool: return b.has(key) and _same(a[key], b[key]))
	if a is Array and b is Array:
		if a.size() == 4 and a.all(func(value: Variant) -> bool: return value is float):
			# 四元数整体取反还是同一个朝向。
			return absf(absf(Quaternion(a[0], a[1], a[2], a[3]).dot(Quaternion(b[0], b[1], b[2], b[3]))) - 1.0) < 0.0001
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _same(a[i], b[i]))
	if a is float and b is float:
		return absf(a - b) < 0.0001
	return a == b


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
	for i in 200:
		flow.tick_cruise(FRAME)
	_check(flow.try_arrive() and flow.zone_index == 1, "到达后换到新区域")


func _test_cruise_distance_is_frame_rate_independent() -> void:
	const SECONDS := 60.0
	for delta: float in [1.0 / 60.0, FRAME, 0.25]:
		var flow := GameFlow.new(2)
		flow.try_depart(1, SECONDS)
		var total := 0.0
		var spent := 0.0
		while not flow.has_arrived() and spent < 200.0:
			total += flow.tick_cruise(delta)
			spent += delta
		_check(absf(total - GameFlow.ROUTE) < 0.1 and absf(spent - SECONDS) < 2.0, "巡航的路程和时间与帧率无关（%s 秒一帧，用了 %.1f 秒）" % [delta, spent])


## 连续开 10 分钟，道路块之间始终没有缝，车前车后始终够长。
func _test_road_has_no_gaps() -> void:
	var road := RoadLoop.new()
	var gaps := 0
	var short := 0
	for frame in 30 * 60 * 10:
		road.advance(15.0 * FRAME)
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


func _test_materials() -> void:
	var build := CarBuild.new()
	var lost := build.gain({"scrap": 1000, "wood": 5})
	_check(build.materials["scrap"] == build.storage() and lost == {"scrap": 1000 - build.storage()}, "超过上限的部分带不走")
	var state := GameState.new()
	var first := state.salvage("sedan", 42)
	var second := GameState.new().salvage("sedan", 42)
	_check(first["comps"] == second["comps"] and first["supplies"] == second["supplies"], "同一件东西每次拆出的一样，读档刷不出更好的")
	_check(first["comps"].size() == 3 and state.bag == (["sedan"] as Array[String]) and state.build.materials["scrap"] == 0, "拆汽车得到三件部件，剩下的壳背在身上")


## 垃圾、材料和成品的账要对得上。
func _test_factory() -> void:
	var state := GameState.new()
	var factory := state.factory
	_check(state.build.has("grinder"), "车上自带分解机")
	for prop: String in ["toilet", "fridge", "cones"]:
		state.salvage(prop, 1)
	_check(state.bag.size() == 3 and state.build.materials["plastic"] == 0, "拆下来先背着，不会凭空变成材料")
	_check(state.unload().size() == 3 and state.bag.is_empty() and factory.trunk_count() == 3, "倒进后备箱")
	var events: Array[Dictionary] = []
	for i in 40 * 30:
		events.append_array(factory.tick(FRAME, state))
	_check(events.size() == 3, "三件都分解完")
	_check(state.build.materials["scrap"] == 4 and state.build.materials["plastic"] == 6 and state.build.materials["cloth"] == 1, "分解出的材料和清单一致：%s" % state.build.materials)
	_check(factory.per_minute("plastic") == 6 and factory.totals["plastic"] == 6, "产量记得对")
	_check(factory.stall("grinder", state).begins_with("后备箱空"), "没有垃圾会说明原因")

	for i in GameState.BAG_SIZE:
		_check(state.bag_problem("chair") == "", "背包还装得下")
		state.salvage("chair", 1)
	_check(state.bag_problem("chair") != "" and state.bag_problem("bricks") == "", "背包满了会提醒，没有垃圾的东西照样能拆")
	for i in 100:
		factory.store("chair")
	_check(factory.trunk_count() == state.build.trunk() and state.unload().is_empty(), "后备箱有上限，装不下的留在背包里")

	_check(state.build.craft_problem("lathe").begins_with("工坊"), "车床要先升级工坊")
	factory.gain_experience(5000)
	_check(factory.level() == Factory.MAX_LEVEL and factory.experience_left() == 0, "工坊能升到满级")
	state.change_body("van")
	state.build.body = "van"
	_fill(state.build)
	_check(state.build.place("lathe", state.build.suggest_cell("lathe", 0), 0), "能造车床")
	_fill(state.build)
	state.build.materials["scrap"] = 150
	state.build.materials["plastic"] = 150
	_check(state.build.craft_problem("lathe").begins_with("已经有"), "每种机器只要一台")
	factory.trunk.clear()
	factory.jobs.clear()
	var scrap := state.build.materials["scrap"]
	var plastic := state.build.materials["plastic"]
	var parts := state.build.materials["parts"]
	factory.tick(100.5, state)
	_check(state.build.materials["parts"] == parts + 20 and state.build.materials["scrap"] == scrap - 33 and state.build.materials["plastic"] == plastic - 11,
		"车床一百秒做十份，手上还有一份在做：%s" % [[state.build.materials, scrap, plastic, parts]])
	factory.paused["lathe"] = true
	parts = state.build.materials["parts"]
	factory.tick(100.0, state)
	_check(state.build.materials["parts"] == parts, "停机后不再用材料")
	factory.paused.clear()
	factory.tick(3600.0, state)
	_check(state.build.materials["scrap"] >= Factory.RESERVE and state.build.materials["plastic"] >= Factory.RESERVE, "加工不会把原材料吃光")
	factory.paused.clear()
	_fill(state.build)
	_check(factory.upgrade("lathe") and is_equal_approx(factory.speed("lathe"), Factory.SPEED_STEP), "机器升级后更快")
	for id in Factory.MACHINES:
		factory.levels[id] = Factory.MAX_LEVEL - 1
		for material: String in factory.upgrade_cost(id):
			_check(factory.upgrade_cost(id)[material] <= state.build.storage(), "满级造价存得下 " + id)
	_check(state.build.remove_problem(0) != "" and state.build.placed[0].id == "grinder", "分解机不能拆")

	# 无人机按距离捡，不碰藏着装饰的。
	state.build.placed.append(CarBuild.Placement.new("drone", Vector2i(2, 0), 0))
	factory.paused = {"grinder": true}
	factory.trunk.clear()
	factory.levels["drone"] = 1
	_check(factory.stall("drone", state) == "停车后才能飞", "开在路上无人机不飞")
	state.plan = ZonePlan.new(0)
	var found := factory.tick(27.0, state).filter(func(event: Dictionary) -> bool: return event["machine"] == "drone")
	_check(found.size() == 1 and state.taken[0].has(found[0]["spot"]) and factory.trunk_count() == 1, "无人机捡回一件")
	factory.catch_up(3600.0, state)
	var hidden := state.plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return spot.hidden != "" and state.taken[0].has(spot.id))
	_check(factory.trunk_count() == state.build.trunk() and hidden.is_empty(), "离开一小时，无人机把后备箱装满就停")
	var taken := state.taken[0].size()
	state.finish_night()
	_check(state.taken[0].size() < taken, "过一夜有些东西会重新出现")


func _test_orders() -> void:
	var state := GameState.new()
	var factory := state.factory
	_check(factory.order_problem(0, state) != "" and not factory.deliver(0, state), "东西不够不能交")
	var ammo := state.supplies["ammo"]
	state.build.materials["scrap"] = 10
	_check(factory.deliver(0, state) and state.build.materials["scrap"] == 2 and state.supplies["ammo"] == ammo + 20 and factory.experience == 20, "交货得到报酬和经验")
	_check(factory.order_problem(0, state).begins_with("下一张"), "交完等下一张")
	factory.tick(30.0, state)
	_check(factory.orders[0].has("wants"), "新订单来了")
	# 每个等级要的东西都存得下，也造得出来。
	var broken: Array[String] = []
	for workshop in range(1, Factory.MAX_LEVEL + 1):
		state.build.workshop = workshop
		for i in 200:
			var order := factory._new_order()
			for id: String in order["wants"]:
				if order["wants"][id] <= 0 or Catalog.MATERIALS.has(id) and order["wants"][id] > state.build.storage() \
						or id == "fuel" and order["wants"][id] > state.build.tank():
					broken.append("%d 级 %s %d" % [workshop, id, order["wants"][id]])
	_check(broken.is_empty(), "订单要的都存得下：%s" % [broken.slice(0, 5)])
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(_same(_through_json(again.factory.to_dict()), _through_json(factory.to_dict())), "订单读档后一致")
	var damaged := GameState.from_dict({"factory": {"orders": [3, {"wants": {"没有": 1}}], "trunk": {"没有": 2}, "jobs": {"grinder": {"need": 1, "item": "没有"}}, "levels": 3}, "step": 4.0})
	damaged.factory.tick(1.0, damaged)
	_check(damaged.factory.orders[1].has("wants") and damaged.factory.trunk.is_empty() and damaged.factory.jobs.is_empty(), "坏订单换成新的")
	_check(Quests.step(damaged)["id"] == "night", "0.3.0 的存档接着原来的任务")


## 中间车道永远开得过去，两边才有东西。
func _test_driving_road() -> void:
	var widest: float = Catalog.BODIES["fire"]["half"]
	var blocked := 0
	for trip in 50:
		var road := Roadside.new(3, trip)
		for i in road.things.size():
			road.travelled = road.things[i].at
			blocked += road.touching(0.0, widest, -4.0, 4.0).size()
			if road.things[i].kind != Roadside.Kind.SIDE:
				blocked += int(not i in road.touching(road.things[i].x, widest, -4.0, 4.0))
	_check(blocked == 0, "自动巡航走中间不会撞车，开过去就能碰到")
	var flow := GameFlow.new(2)
	flow.try_depart(1, 75.0)
	var spent := 0.0
	while not flow.has_arrived() and spent < 200.0:
		flow.tick_cruise(FRAME, GameFlow.MANUAL_BOOST)
		spent += FRAME
	_check(spent < 52.0, "自己踩油门到得更快：%.0f 秒" % spent)


func _test_upgrades() -> void:
	var build := CarBuild.new()
	build.materials["wood"] = 0
	build.materials["scrap"] = 0
	_check(not build.upgrade("walls") and build.levels["walls"] == 0, "没材料不能升级")
	_fill(build)
	_check(build.upgrade("walls") and build.materials["wood"] == build.storage() - Catalog.TRACKS["walls"]["levels"][0]["cost"]["wood"], "升级扣材料")
	build = _van()
	_fill(build)
	_check(build.upgrade_problem("length").begins_with("先升到"), "家的等级不够不能加长车厢")

	_check(build.mount("turret") and build.mounted["roof1"] == "turret", "挂件装到第一个空位")
	_fill(build)
	build.mount("roof_box")
	build.mount("roof_box")
	build.mount("roof_box")
	_check(build.storage() == Catalog.BASE_STORAGE + 30, "三个储物箱上限加 30")
	_check(build.unmount("roof2") and build.storage() == Catalog.BASE_STORAGE + 20, "拆下后上限恢复")

	# 七种机器都装上以后还放得下一张床。
	build = _van()
	build.workshop = Factory.MAX_LEVEL
	build.ensure_grinder()
	for id: String in Factory.MACHINES:
		if not build.has(id):
			_fill(build)
			build.placed.append(CarBuild.Placement.new(id, build.suggest_cell(id, 0), 0))
	_check(build.place_problem("bed", build.suggest_cell("bed", 0), 0) == "", "机器装满还能放床")

	# 供电：基础 5，小风车 +2，用掉 7 以后不能拆小风车，也不能再加用电的东西。
	build = _van()
	_fill(build)
	build.mount("wind")
	for i in 7:
		_fill(build)
		build.place("lamp", Vector2i(i / 6 * 2, i % 6), 0)
	_check(build.comfort() == 3, "同样的东西只算一次温馨度")
	_check(build.power_used() == 7 and build.power_supply() == 7, "用电合计正确")
	_fill(build)
	_check(build.craft_problem("lamp").begins_with("供电不够"), "超载时不让造")
	_check(not build.unmount("roof1"), "会导致断电时不让拆")
	build.remove(0)
	build.remove(0)
	_check(build.unmount("roof1"), "拆掉用电的东西后就能拆")


func _test_placement_rules() -> void:
	var build := _van()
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
		broken += int(not _same(_through_json(CarBuild.from_dict(_through_json(build.to_dict())).to_dict()), _through_json(build.to_dict())))
	_check(broken == 0, "随机改造一万步，没有出现重叠、超载或负数（异常 %d 次）" % broken)


func _random_action(build: CarBuild, random: RandomNumberGenerator) -> void:
	var facility: String = Catalog.FACILITIES.keys()[random.randi() % Catalog.FACILITIES.size()]
	var cell := Vector2i(random.randi_range(-1, 3), random.randi_range(-1, build.rows()))
	var turns := random.randi() % 4
	match random.randi() % 10:
		0:
			build.gain(Props.ALL.values()[random.randi() % Props.ALL.size()]["cost"])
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
		8:
			if random.randf() < 0.1:
				build.change_body(Catalog.BODIES.keys()[random.randi() % Catalog.BODIES.size()])
		9:
			_weld_somewhere(build.welded, Components.ALL.keys()[random.randi() % Components.ALL.size()], random)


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


## 挨个区域拆过去，能换到最好的车、把车体全部升满、达到最高的家的等级，没有死路。
func _test_everything_can_be_built() -> void:
	var state := GameState.new()
	var build := state.build
	var reached: Array[String] = ["铁皮壳子 0"]
	var salvaged := 0
	for zone in ZonePlan.ZONES.size():
		for spot in ZonePlan.new(zone).spots:
			state.salvage(spot.prop, spot.loot_seed, spot.hidden)
			salvaged += 1
			# 拆一件大约十秒，机器同时在干活。
			state.unload()
			state.factory.tick(10.0, state)
			_run_workshop(state)
			for id: String in ["van", "fire"]:
				if build.body != "fire" and build.body_problem(id) == "":
					state.change_body(id)
					reached.append("%s %d" % [Catalog.BODIES[id]["name"], salvaged])
			_build_what_we_can(build)
			while reached.filter(func(text: String) -> bool: return not "车" in text).size() <= build.home_level():
				reached.append("%s %d" % [Catalog.HOME_LEVELS[build.home_level()]["name"], salvaged])
	print("自动拆完四个区域，拆到第几件时达到：%s；共 %d 件，部件 %d 种" % [reached, salvaged, state.parts.size()])
	_check(build.body == "fire" and build.home_level() == Catalog.HOME_LEVELS.size() - 1, "能换到消防车，家能到顶级")
	_check(Catalog.TRACKS.keys().all(func(track: String) -> bool: return build.next_level(track).is_empty()), "车体能全部升满")
	_check(state.parts.size() == Components.ALL.size(), "每种部件都能拆到，缺 %s" % [
		Components.ALL.keys().filter(func(id: String) -> bool: return not state.parts.has(id))])


## 能造的机器都造上，订单能交就交。
func _run_workshop(state: GameState) -> void:
	for id in Factory.MACHINES:
		# 先攒车，再把多的投进机器。
		if state.build.body == "taxi" and id != "lathe":
			continue
		if state.build.body != "fire" and id in ["press", "refinery", "lab", "drone"]:
			continue
		if not state.build.has(id):
			state.build.place(id, state.build.suggest_cell(id, 0), 0)
		elif state.factory.levels[id] < (5 if state.build.body == "fire" else 3 if id == "grinder" else 2):
			state.factory.upgrade(id)
	for i in Factory.ORDER_SLOTS:
		if state.build.body == "fire" or state.factory.level() < 3:
			state.factory.deliver(i, state)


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
	var build := _van(true)
	_fill(build)
	build.move(0, Vector2i(0, 4), 0)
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

	var build := CarBuild.from_dict({"body": "van",
		"materials": "坏数据", "levels": {"armor": 99, "不存在": 3}, "paint": -1,
		"mounted": {"nose": "solar", "roof1": "不存在", "roof4": "solar", "roof2": "turret"},
		"placed": [{"id": "不存在"}, 5, {"id": "table", "x": 0, "y": 0}, {"id": "sofa", "x": 0, "y": 0}],
	})
	_check(build.levels["armor"] == 3 and build.mounted == {"roof2": "turret"}, "认不出的内容跳过，不影响其他部分")
	_check(build.placed.size() == 2 and build.has("grinder") and build.materials["cloth"] == Catalog.FACILITIES["sofa"]["cost"]["cloth"], "放不下的设施退回材料")


func _van(with_grinder := false) -> CarBuild:
	var build := CarBuild.new()
	_fill(build)
	build.change_body("van")
	# 大多数测试只看摆放和用电，先把自带的分解机拿走。
	if not with_grinder:
		build.placed.clear()
	return build


## 每种材料装满。
func _fill(build: CarBuild) -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = Catalog.BASE_STORAGE


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))
