extends "res://tests/test_jobs.gd"
## 路上的突发事件：什么时候来、存档、翻倒的货车撬几个箱子、被围的人救不救、尸群过路时停着不动和开灯冲。
## 环境变量 EVENT=truck、siege 或 herd 只跑那一件，FIGHTS 是每件打几遍，平时一遍；CRATES 是撬几个箱子；GUN=1 带枪。


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	var only := OS.get_environment("EVENT")
	if only == "":
		_test_due()
		_test_sites()
	await _start_game()
	if only == "":
		await _test_ahead()
	var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	var first := int(OS.get_environment("FIRST"))
	for id: String in Roadside.ALL:
		if not only in ["", id]:
			continue
		for i in range(first, first + rounds):
			seed(700 + i)
			where = "%s第 %d 遍：" % [Roadside.ALL[id]["name"], i + 1]
			var result: String = await {"truck": _loot, "siege": _save_them, "herd": _hide}[id].call(i)
			_hold_attack(false)
			_push_stick(Vector3.ZERO)
			print("%s%s，生命 %d/%d，急救包剩 %d，车体 %d/%d" % [where, result, main.state.health, main.state.max_health(), main.state.supplies["medkit"], main.state.car_health, main.state.build.durability()])
	if only == "":
		await _test_too_late()
		await _test_pass_by()
		await _test_caught()
	_stop_game()


# ---- 规则 ----

func _ready_state() -> GameState:
	var state := GameState.new()
	state.build.car_level = Roadside.CAR_LEVEL
	state.threat = Roadside.NIGHTS
	state.clock.day = 6
	state.clock.hour = 9.0
	state.roadside.meters = Roadside.GAP_METERS
	return state


func _test_due() -> void:
	where = "什么时候来："
	var state := _ready_state()
	var road := state.roadside
	_check(road.due(state) == "truck", "先来货车")
	state.build.car_level -= 1
	_check(road.due(state) == "", "车不够 3 级不来")
	state.build.car_level += 1
	state.threat = 1
	_check(road.due(state) == "", "没守过两夜不来")
	state.threat = 2
	state.siege = true
	_check(road.due(state) == "", "合成机那一夜不来")
	state.siege = false
	state.jobs.now = "boy"
	_check(road.due(state) == "", "有活在做时不来")
	state.jobs.now = ""
	state.clock.hour = 21.0
	_check(road.due(state) == "", "夜里不来")
	state.clock.hour = 9.0
	road.meters = 0.0
	for i in 30:
		road.drove(Vector3(0, 0, 0), 6)
	_check(road.meters == Roadside.STRETCH and road.due(state) == "", "原地绕圈不算路程")
	for i in 14:
		road.drove(Vector3(0, 0, i * 30.0), 6)
	_check(road.due(state) == "truck", "开满四百米")
	road.drove(Vector3.ZERO, 7)
	_check(road.meters == 14 * Roadside.STRETCH + Roadside.STRETCH, "第二天同一段又算")
	# 没碰到就走开的不算。
	road.start("truck", 3)
	road.clear()
	_check(road.due(state) == "truck", "没碰到的不算来过")
	var order: Array[String] = []
	for i in 6:
		var id := road.due(state)
		order.append(id)
		road.start(id, i)
		road.meet(state)
		road.clear()
		_check(road.due(state) == "", "刚过去不接着来")
		state.clock.day += 3
		road.meters = 900.0
		_check(road.due(state) == "", "只睡觉不算时间")
		road.tick(Roadside.GAP_SECONDS)
		state.clock.hour = 16.8 if i % 3 == 1 else 9.0
	_check("、".join(order) == "truck、siege、herd、truck、siege、herd", "先后是定好的：%s" % [order])
	# 只在白天开车的人不会一直等尸群。
	state = _ready_state()
	road = state.roadside
	for id: String in ["truck", "siege"]:
		road.start(id, 1)
		road.meet(state)
		road.clear()
	road.meters = 900.0
	road.tick(Roadside.GAP_SECONDS)
	state.clock.day += 2
	_check(road.due(state) == "", "轮到尸群，白天先等等")
	state.clock.day += 1
	_check(road.due(state) == "truck", "多等一天就先来别的")
	# 给的东西：第一次全份，以后减半。
	road.start("truck", 2)
	road.times["truck"] = 1
	var parts: int = state.build.materials["parts"]
	var ammo: int = state.supplies["ammo"]
	road.open(state, 3)
	road.open(state, 4)
	_check(state.build.materials["parts"] == parts + 8 and state.supplies["ammo"] == ammo + 16, "弹药 16，零件 8")
	road.times["truck"] = 2
	_check(road.share({"parts": 8, "food": 1}) == {"parts": 4, "food": 1}, "再来就减半")
	var back := _again(state)
	_check(back.roadside.now == "truck" and back.roadside.site == 2 and back.roadside.done.size() == 2 and back.roadside.times == road.times, "撬到一半存得下来")
	road.start("herd", 2)
	_check(_again(state).roadside.now == "", "尸群不接着走")
	var old := state.to_dict()
	old.erase("roadside")
	_check(GameState.from_dict(JSON.parse_string(JSON.stringify(old))).roadside.now == "", "旧存档读得进来")
	road.clear()
	_check(not road.is_clear(state, 0, [RoadSites.road(0) + Vector3(100, 0, 0)] as Array[Vector3]), "要去的地方附近不放")


## 每一段：路边那块地是平的、空的，车和人都到得了，尸群过得去。
func _test_sites() -> void:
	for i in RoadSites.count():
		where = "第 %d 段 %s：" % [i, RoadSites.road(i)]
		var here := RoadSites.pose(i)
		var area := RoadSites.area(i)
		var plan := ZonePlan.new(WorldMap.index_at(here.origin))
		_check(WorldMap.index_at(here.origin) == WorldMap.index_at(RoadSites.road(i)) and WorldMap.road_distance(RoadSites.road(i)) < 0.1, "在马路上")
		_check(absf(WorldMap.road_distance(here.origin) - RoadSites.ASIDE) < 0.1, "空地在路边")
		_check(not plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return spot.area().intersects(area)), "空地上没有东西")
		_check(not plan.walls.any(func(wall: ZonePlan.Block) -> bool: return area.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z))), "空地上没有墙")
		var low := INF
		var high := -INF
		for x in 6:
			for z in 6:
				var at := area.position + area.size * Vector2(x, z) / 5.0
				low = minf(low, plan.height(Vector3(at.x, 0, at.y)))
				high = maxf(high, plan.height(Vector3(at.x, 0, at.y)))
		_check(high - low < 0.5, "空地是平的：%.2f" % (high - low))
		for id: String in WorldMap.LAIRS:
			_check(WorldMap.LAIRS[id].distance_to(here.origin) > 75.0, "离%s够远" % id)
		if RoadSites.crossing(i) != null:
			_check(WorldMap.road_distance(RoadSites.crossing(i)) < 0.1, "尸群从马路上过")


# ---- 场上 ----

## 车停在马路上，离那一段 away 米，事情已经轮到了。
func _event(id: String, index: int, away: float, hour := 9.0) -> Vector3:
	await _arrive(Vector3(350, 0.05, 20))
	var state := main.state
	state.roadside = Roadside.new()
	state.jobs = Jobs.new()
	state.clock.day = 9
	state.clock.hour = hour
	state.car_health = state.build.durability()
	if OS.get_environment("GUN") == "1":
		state.gain_weapon(Gear.sample("rifle"))
		state.supplies["ammo"] = 90
	main._use_state(state)
	await _until_ready()
	var at := RoadSites.road(index)
	var along := RoadSites.pose(index).basis.x
	if absf(WorldMap.road_distance(at + along * away)) > 1.0:
		along = -along
	await _park_at(at + along * away, atan2(along.x, along.z))
	state.roadside.start(id, index)
	_calm_zombies()
	return along


func _get_out() -> void:
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()


func _test_ahead() -> void:
	where = "出现："
	var along := await _event("truck", 3, 185.0)
	var state := main.state
	state.roadside = Roadside.new()
	state.build.car_level = Roadside.CAR_LEVEL
	state.threat = 2
	state.roadside.meters = 500.0
	state.felled["alpha"] = true
	state.flags["timber_clear"] = true
	main._start_driving()
	await _until_ready()
	main.driver.speed = 0.0
	var start := clock
	var seen := INF
	while clock - start < 40.0 and state.roadside.now == "":
		main.car.position -= along * 0.25
		await _frame()
	seen = main.car.position.distance_to(RoadSites.road(state.roadside.site)) if state.roadside.site >= 0 else -1.0
	_check(state.roadside.now == "truck" and seen >= Roadside.AHEAD.x - 1.0 and seen <= Roadside.AHEAD.y, "在前方 %.0f 米出现" % seen)
	await _seconds(0.3)
	_check(main.wayside._shown and not state.roadside.met, "摆出来了，还没算碰到")
	await _park_at(RoadSites.road(3) + along * 400.0)
	main._start_driving()
	await _until_ready()
	await _seconds(1.0)
	_check(state.roadside.now == "" and state.roadside.times.is_empty() and main.wayside._boxes.is_empty(), "没碰到就走远，收走了不算")


func _loot(_round: int) -> String:
	var want := int(OS.get_environment("CRATES")) if OS.has_environment("CRATES") else 3
	await _event("truck", 3, 30.0)
	await _get_out()
	var state := main.state
	var wayside := main.wayside
	var start := clock
	var opened := clock
	var most := 0
	var rush := OS.get_environment("RUSH") == "1"
	var away := main.player.position
	while clock - start < 260.0:
		await _frame()
		if state.health <= 0.0 or not main.player.is_outside():
			return "撬了 %d 个，倒下了，倒的时候 %d 只追着，%.0f 秒" % [state.roadside.done.size(), main.battle.hunting_count(), clock - start]
		if main.hud.is_dialog_open():
			await _close_dialogs()
		_heal()
		most = maxi(most, main.battle.hunting_count())
		if OS.get_environment("TRACE") == "1" and int(clock * 30.0) % 300 == 0:
			print("    人在 %s，撬 %d，跟前 %s，%s" % [wayside._here.affine_inverse() * main.player.position, wayside.prying, _near_foe(12.0), main.battle.foes.map(func(each: Zombie) -> String: return "%s%s%s" % [each.kind, each.hunting, wayside._here.affine_inverse() * each.position])])
		var foe := _near_foe(9.0)
		if rush and state.roadside.done.size() >= want:
			# 撬够了就往车那边跑。
			_hold_attack(false)
			_walk(away, 1.5)
			if main.player.position.distance_to(away) < 2.0:
				break
			continue
		if rush and wayside.prying < 0 and foe != null and foe.position.distance_to(main.player.position) < 3.0 or not rush and (foe != null and foe.hunting) or not rush and wayside.prying < 0 and main.battle.hunting_count() > 0 and clock - opened < 45.0:
			if foe == null:
				_hold_attack(false)
				_push_stick(Vector3.ZERO)
			else:
				_fight(foe)
			continue
		_hold_attack(false)
		if state.roadside.done.size() >= want:
			break
		if wayside.prying >= 0:
			_push_stick(Vector3.ZERO)
			opened = clock
			continue
		var next := state.roadside.done.size()
		var goal: Vector3 = wayside._here * Vector3(Wayside._CRATES[next][0].x + (0.0 if next < 4 else 0.8), 0, 0.45)
		if main.player.position.distance_to(goal) < 0.7:
			_push_stick(Vector3.ZERO)
			await _frame()
			if main._context_text() == "撬箱子":
				main._on_context()
				continue
		if main.player.position.distance_to(wayside._here * Vector3(3.4, 0, 0.45)) > 1.0 and (wayside._here.affine_inverse() * main.player.position).x > 3.2 or (wayside._here.affine_inverse() * main.player.position).x < -1.4 or absf((wayside._here.affine_inverse() * main.player.position).z) > 1.1:
			_walk(wayside._here * Vector3(3.8, 0, 0.45), 0.4)
			if main.player.position.distance_to(wayside._here * Vector3(3.8, 0, 0.45)) < 0.6:
				_push_stick((goal - main.player.position) * Vector3(1, 0, 1))
			continue
		_push_stick((goal - main.player.position) * Vector3(1, 0, 1))
	_check(state.roadside.done.size() >= want, "撬得到箱子：%d 个" % state.roadside.done.size())
	return "撬了 %d 个，最多 %d 只追着，%.0f 秒" % [state.roadside.done.size(), most, clock - start]


func _save_them(_round: int) -> String:
	await _event("siege", 3, 70.0)
	var state := main.state
	await _get_out()
	await _seconds(1.0)
	_check(state.roadside.heard >= 0.0 and main.wayside._folk.size() == 2 and main.wayside._foes.size() == Roadside.SIEGE_FOES, "听得见，车顶两个人，底下 %d 只" % main.wayside._foes.size())
	var food: int = state.supplies["food"] + state.supplies["medkit"]
	var start := clock
	while clock - start < 170.0 and not state.roadside.over:
		await _frame()
		if state.health <= 0.0 or not main.player.is_outside():
			return "倒下了，还剩 %d 只" % (Roadside.SIEGE_FOES - state.roadside.done.size())
		if main.hud.is_dialog_open():
			await _close_dialogs()
		if state.supplies["medkit"] > 0 and state.health < state.max_health() * 0.4:
			food -= 1
			_heal()
		var foe := _near_foe(12.0)
		if foe != null:
			_fight(foe)
			continue
		_hold_attack(false)
		_walk(main.wayside._here.origin, 3.0)
	_check(state.roadside.over and state.roadside.guests == "lin", "救下来了，去林婶那儿")
	_check(state.supplies["food"] + state.supplies["medkit"] > food, "给了谢礼")
	var took := clock - start
	await _seconds(12.0)
	_check(main.wayside._folk.size() == 2 and main.wayside._folk[0].position.distance_to(main.wayside._here.origin) > 20.0, "自己走了：%.0f 米" % main.wayside._folk[0].position.distance_to(main.wayside._here.origin))
	await _park_at(Vector3(0, 0, -330))
	await _seconds(1.5)
	_check(main.wayside._guests.size() == 2, "在绿谷农场看得见他们")
	return "%.0f 秒救下来" % took


func _hide(round: int) -> String:
	var spots: Array[int] = [3, 4, 6, 8, 0, 12, 11, 1]
	await _event("herd", spots[round % spots.size()], 135.0, 16.8)
	var state := main.state
	var from: Vector3 = RoadSites.crossing(state.roadside.site)
	main._start_driving()
	await _until_ready()
	while not main.wayside._shown and (main.car.position - from).length() > 100.0:
		main.car.position -= (main.car.position - from).normalized() * 0.3
		await _frame()
	await _seconds(0.5)
	_check(main.wayside._herd.size() == Roadside.HERD.size(), "来了 %d 只" % main.wayside._herd.size())
	var along := (main.car.position - from).normalized()
	while (main.car.position - from).dot(along) > 62.0:
		main.car.position -= along * 0.4
		await _frame()
	main.driver.speed = 0.0
	var start := clock
	var hour := state.clock.hour
	var closest := INF
	var health := state.car_health
	var whole := health
	while clock - start < 200.0 and not state.roadside.over:
		await _frame()
		if state.car_health < health and OS.get_environment("TRACE") == "1":
			print("    车掉到 %.0f，%.0f 秒，跟前 %s" % [state.car_health, clock - start, main.battle.foes.filter(func(foe: Zombie) -> bool: return main.car.distance_to(foe.position) < 8.0).map(func(foe: Zombie) -> String: return "%s %s %s" % [foe.kind, foe.hunting, foe.is_marching()])])
			health = state.car_health
		for foe in main.wayside._herd:
			if is_instance_valid(foe) and foe in main.battle.foes:
				closest = minf(closest, main.car.distance_to(foe.position))
		if main.wayside._caught:
			break
		if OS.get_environment("TRACE") == "1" and int(clock * 30.0) % 300 == 0:
			print("    ", main.wayside._herd.map(func(foe: Variant) -> String: return "%d,%d" % [(foe.position - from).dot(main.wayside._way), (foe.position - from).dot(along)] if is_instance_valid(foe) else "-"), " 靠近 ", main.wayside._shift)
	_check(not main.wayside._caught and state.car_health >= whole - 1.0, "熄灯不动没被发现，车掉 %.0f" % (whole - state.car_health))
	_check(state.roadside.over and clock - start < 95.0, "走光了：%.0f 秒" % (clock - start))
	_check(absf(state.clock.hour - hour) < 0.05, "等它们走的时候钟停着：%.2f 到 %.2f 点" % [hour, state.clock.hour])
	_check(closest > 6.0 and closest < 16.0, "最近离车 %.1f 米" % closest)
	_check(main.wayside.gems().size() == 4, "路上掉下 %d 颗晶体" % main.wayside.gems().size())
	var took := clock - start
	if round == 0 and not main.wayside.gems().is_empty():
		await _seconds(2.0)
		_check(not main.wayside.is_dark() and state.clock.hour > hour + 0.02, "走光了灯又亮了，钟又走了")
		var white: int = state.hero.crystals["white"]
		main._on_action("exit")
		await _until_ready()
		for at in main.wayside.gems():
			main.player.teleport(at, 0.0, 0.0)
			await _seconds(0.2)
		_check(main.wayside.gems().is_empty() and state.hero.crystals["white"] >= white + 3, "捡得起来，还剩 %d，白的 %d 到 %d，人在 %s" % [main.wayside.gems().size(), white, state.hero.crystals["white"], main.player.position])
	return "%.0f 秒过完，最近 %.1f 米" % [took, closest]


func _test_too_late() -> void:
	where = "没救成："
	var along := await _event("siege", 3, 70.0)
	var state := main.state
	await _seconds(1.0)
	state.roadside.heard = Roadside.HOLD_OUT - 0.5
	await _seconds(4.0)
	_check(state.roadside.fallen and main.wayside._folk.is_empty() and main.wayside._foes.size() == Roadside.SIEGE_FOES + Roadside.FALLEN, "等久了，底下多两只：%d" % main.wayside._foes.size())
	await _park_at(RoadSites.road(3) + along * 330.0)
	await _seconds(1.0)
	_check(state.roadside.now == "siege" and not main.wayside._shown, "走远了先收起来")
	await _park_at(RoadSites.road(3) + along * 70.0)
	await _seconds(1.0)
	_check(main.wayside._shown and main.wayside._folk.is_empty() and main.wayside._foes.size() == 10, "下次路过车顶是空的，底下 %d 只" % main.wayside._foes.size())


func _test_pass_by() -> void:
	where = "开过去不管："
	var along := await _event("siege", 3, 70.0)
	await _seconds(1.0)
	await _park_at(RoadSites.road(3) + along * 330.0)
	await _seconds(1.0)
	_check(main.state.roadside.fallen and main.state.roadside.times["siege"] == 1, "听见了没管，人就没了")
	along = await _event("truck", 3, 60.0)
	await _seconds(1.0)
	var health := main.state.car_health
	await _park_at(RoadSites.road(3) + along * 330.0)
	await _seconds(1.0)
	_check(main.state.roadside.now == "" and main.state.roadside.times["truck"] == 1 and main.state.car_health == health and main.wayside._boxes.is_empty(), "货车不管就没了，不罚")


func _test_caught() -> void:
	where = "开灯冲过去："
	await _event("herd", 3, 135.0, 16.8)
	main._start_driving()
	await _until_ready()
	var from: Vector3 = RoadSites.crossing(3)
	var along := (main.car.position - from).normalized()
	main.driver.set_route(from - along * 150.0)
	var start := clock
	var most := 0
	while clock - start < 40.0 and (main.car.position - from).dot(along) > -120.0:
		await _frame()
		most = maxi(most, main.battle.hunting_count())
	_check(main.wayside._caught and most >= 6, "被发现，追上来 %d 只" % most)
	_check(not main.wayside.holds_clock(), "被发现了钟照走")
	print("  开灯冲过去：车掉 %.0f" % (main.state.build.durability() - main.state.car_health))
