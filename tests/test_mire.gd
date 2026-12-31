extends "res://tests/game_test.gd"
## 毒雾沼泽：三棵大树挡路，没戴面罩撑多久，不下车开过去沾多少，戴着面罩去货轮拆滤网来回，罐子还剩几成。

const _HERBALIST := Vector3(-405.5, 0, 123.9)
## 车停在哪儿下来走：路上离栈道最近的地方。
const _STOP := Vector3(-566, 0, 151)


## 走这一趟罐子最空的时候。
var _least := 1.0


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	await _settle()
	if OS.get_environment("MIRE") != "":
		await call("_test_" + OS.get_environment("MIRE"))
		_stop_game()
		return
	await _test_road()
	await _test_drive()
	await _test_choke()
	await _test_herbalist()
	await _test_trip()
	await _test_doctor()
	await _test_gather()
	await _test_hidden()
	await _test_lurkers()
	_stop_game()


func _land(at: Vector3) -> void:
	await _park_at(Vector3(WorldMap.nearest_on_road(at, WorldMap.index_at(at))))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(Vector3(at.x, main.world.height(at) + 0.05, at.z), 0.0, -10.0)
	main.state.infection = 0.0
	main.state.canister = 1.0
	main.state.health = main.state.max_health()
	main.state.clock.hour = 9.0
	await _seconds(0.5)
	main.battle.clear()


func _test_road() -> void:
	where = "进沼泽的路："
	var state := main.state
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))
	_check(main.driver.route_problem(_STOP).contains("三棵大树"), "没锯开不能自动开过去：%s" % main.driver.route_problem(_STOP))
	var gate := WorldMap.origin(WorldMap.index_of(LateRoad.GATE))
	await _land(gate + Vector3(12, 0, 0))
	var logs: Array[int] = []
	for spot in main.world._cells[WorldMap.index_of(LateRoad.GATE)].plan.spots:
		if spot.prop == "fallen_trunk":
			logs.append(spot.id)
	_check(logs.size() == 3, "三棵树都在")
	for id in logs:
		main.world.remove_spot(id)
	_check(state.flags.has("mire_road") and not main.driver.route_problem(_STOP).contains("大树"), "锯开就能开过去")


## 沿马路从入口开到货轮那头，一直坐在车里，没装过滤器。
func _test_drive() -> void:
	where = "开车穿过去："
	var state := main.state
	state.infection = 0.0
	var way := WorldMap.route(WorldMap.origin(WorldMap.index_of(LateRoad.GATE)), Vector3(-560, 0, -420))
	var pace := state.build.top_speed() * 0.62
	var spent := 0.0
	for i in way.size() - 1:
		var long := way[i].distance_to(way[i + 1])
		for step in ceili(long):
			var at := way[i].lerp(way[i + 1], step / maxf(1.0, long))
			Miasma.breathe(state, Mire.poison(Vector2(at.x, at.z)), true, 1.0 / pace)
			spent += 1.0 / pace
	var most := 0.0
	for index in WorldMap.count():
		if WorldMap.land(index) == Water.BOG and WorldMap.arms(index) != 0:
			for i in 400:
				var at := WorldMap.nearest_on_road(WorldMap.origin(index) + Vector3(i % 20 * 4 - 40, 0, i / 20 * 4 - 40), index)
				most = maxf(most, Mire.poison(Vector2(at.x, at.z)))
	print("  从大树开到巢穴路口 %.0f 秒，路上最浓 %.2f，感染 %.1f" % [spent, most, state.infection])
	_check(state.infection < 15.0, "没装过滤器，开车路过沾得不多：%.1f" % state.infection)


func _test_choke() -> void:
	where = "没戴面罩："
	var state := main.state
	var thickest := Vector3(Mire.MIASMA[3].x, 0, Mire.MIASMA[3].y)
	state.worn.erase("head")
	await _land(thickest)
	state.supplies["serum"] = 1
	var start := clock
	while clock - start < 130.0 and state.infection < 99.9:
		await _frame()
		state.health = state.max_health()
		main.battle.clear()
	print("  最浓处 %.0f 秒感染涨满，这儿的浓度 %.2f" % [clock - start, Mire.poison(Vector2(main.player.position.x, main.player.position.z))])
	_check(clock - start > 88.0 and clock - start < 112.0, "一分半到两分钟：%.0f" % (clock - start))
	_check(main.mask._glass.visible, "眼前起了雾")
	state.supplies["serum"] = 0
	state.infection = 0.0
	await _close_dialogs()


func _test_herbalist() -> void:
	where = "采药人："
	var state := main.state
	await _land(_HERBALIST + Vector3(0, 0, 1.4))
	_check(Mire.poison(Vector2(_HERBALIST.x, _HERBALIST.z)) < Miasma.FAINT, "船屋周围没有雾")
	_check(main.world.nearest_landmark(main.player.position) == "herbalist", "走到跟前有按钮")
	main._use_landmark("herbalist")
	await _seconds(0.3)
	await _dialog()
	_check(Miasma.has_mask_on(state), "送的面罩直接戴上")
	main._use_landmark("herbalist")
	await _seconds(0.3)
	await _dialog()


## 走到那儿，走的是玩家的速度，蹚水也慢。返回走了几秒。
func _walk(to: Vector3, near: float, limit: float) -> float:
	var start := clock
	var way := PackedVector2Array()
	var again := 0.0
	while clock - start < limit:
		await _frame()
		main.battle.clear()
		main.state.health = main.state.max_health()
		_least = minf(_least, main.state.canister)
		var me := main.player.position
		if Vector2(me.x - to.x, me.z - to.z).length() < near:
			break
		again -= 1.0 / 30.0
		if again <= 0.0:
			again = 1.0
			way = main.world.grid.path(me, to)
		while way.size() > 1 and Vector2(me.x, me.z).distance_to(way[0]) < 0.7:
			way.remove_at(0)
		if way.is_empty():
			_push_stick((to - me) * Vector3(1, 0, 1))
		else:
			_push_stick(Vector3(way[0].x - me.x, 0, way[0].y - me.z))
	_push_stick(Vector3.ZERO)
	return clock - start


func _test_trip() -> void:
	where = "去货轮："
	var state := main.state
	var goal := WorldMap.LANDMARKS["ship_filter"]
	state.armor[Miasma.MASK] = 0
	Gear.wear(state, Miasma.MASK)
	await _land(_STOP)
	await _seconds(1.0)
	var there := await _walk(goal, 1.6, 150.0)
	_check(main.world.nearest_landmark(main.player.position) == "ship_filter", "走得到滤网跟前，停在 %s" % main.player.position)
	var half := state.canister
	main._use_landmark("ship_filter")
	await _seconds(0.3)
	await _close_dialogs()
	_check(state.flags.has("ship_filter"), "滤网拿到了")
	# 船舱里的东西搜空要这么久。
	for i in 45:
		await _seconds(1.0)
		main.battle.clear()
	var back := await _walk(_STOP, 3.0, 150.0)
	print("  去 %.0f 秒，罐子剩 %d%%；搜 45 秒再回来 %.0f 秒，走出雾时剩 %d%%，感染 %.0f" % [there, half * 100, back, _least * 100, state.infection])
	_check(_least > 0.3 and _least < 0.75 and state.infection < 1.0, "来回够用，又不宽裕：%.2f" % _least)
	for id: String in ["steel", "plastic"]:
		state.build.materials[id] = 40
	state.build.mounted["roof1"] = "solar"
	state.build.car_level = 5
	_check(state.build.craft_problem(Miasma.FILTER) == "", "回来就能做过滤器：%s" % state.build.craft_problem(Miasma.FILTER))


## 从诊所拿回药箱，有空床她才上车；白天在桌边捣药，夜里睡床。
func _test_doctor() -> void:
	where = "白芷："
	var state := main.state
	state.armor[Miasma.MASK] = 0
	Gear.wear(state, Miasma.MASK)
	var box := WorldMap.LANDMARKS["doctor_box"]
	await _land(Vector3(-392, 0, 170))
	await _seconds(1.0)
	_least = 1.0
	var there := await _walk(box, 1.4, 150.0)
	_check(main.world.nearest_landmark(main.player.position) == "doctor_box", "走得到药箱跟前，停在 %s" % main.player.position)
	main._use_landmark("doctor_box")
	await _seconds(0.3)
	_check(state.flags.has("doctor_box") and main.world.nearest_landmark(main.player.position) != "doctor_box", "药箱拿走了")
	print("  从路边到药箱 %.0f 秒，罐子剩 %d%%" % [there, _least * 100])
	await _land(_HERBALIST + Vector3(0, 0, 1.4))
	state.build.car_level = 5
	state.build.placed = state.build.placed.filter(func(item: Placement) -> bool: return item.id != "bed")
	main._use_landmark("herbalist")
	await _seconds(0.3)
	await _dialog()
	_check(not state.crew.has("baizhi"), "没有空床不上车")
	for id: String in ["bed", "bed", "table"]:
		var spot := state.build.suggest_anywhere(id)
		state.build.found[id] = 1
		state.build.place(id, spot.at, spot.turn, spot.storey)
	main.car.rebuild(state.build)
	main._use_landmark("herbalist")
	await _seconds(0.3)
	await _dialog()
	_check(state.crew.has("baizhi") and main.world.nearest_landmark(main.player.position) != "herbalist", "白芷上车，船屋里没人了")
	await _seconds(0.3)
	var it := main.mates.one("baizhi")
	_check(it != null and main.mates._place_for(it)[3] == ActorModel.Pose.GRIND, "白天在桌边捣药")
	state.clock.hour = 23.0
	_check(main.mates._place_for(it)[3] == ActorModel.Pose.LIE, "夜里睡床")
	state.clock.hour = 9.0


func _test_gather() -> void:
	where = "采药："
	var state := main.state
	for prop: String in ["herb", "glow_cap"]:
		var spot: ZonePlan.Spot = null
		for index in WorldMap.count():
			if WorldMap.land(index) != Water.BOG or spot != null:
				continue
			for each in ZonePlan.new(index).spots:
				if each.prop == prop and spot == null:
					spot = each
		_check(spot != null, "%s长在沼泽里" % Props.ALL[prop]["name"])
		if spot == null:
			continue
		await _land(spot.position + Vector3(1.0, 0, 0))
		state.empty_bag()
		_check(state.piece_count(prop, 1) == (1 if prop == "herb" else 3), "几下采完")
		var got := main.world.has_spot(spot.id)
		_check(got, "%s 摆出来了" % prop)
		state.salvage(prop, spot.loot_seed)
		main.world.remove_spot(spot.id)
		_check(state.chips.get(prop, 0) == (1 if prop == "herb" else 3) and state.taken[spot.id] == state.nights + GameState.REGROW_NIGHTS, "采到自己这种料，三夜后长回来")


func _test_hidden() -> void:
	where = "雾里看不远："
	await _land(Vector3(Mire.MIASMA[3].x, 0, Mire.MIASMA[3].y))
	await _seconds(0.2)
	_check(main.battle.sight_share == Miasma.HIDDEN_SIGHT, "浓雾里别人只看得见一半远")
	var deep := Vector3.INF
	for i in 400:
		var at := Vector2(Mire.MIASMA[3].x, Mire.MIASMA[3].y) + Vector2.from_angle(i * 2.4) * sqrt(i) * 2.0
		if Water.depth(at) > 1.0 and not Water.blocks(at) and Mire.deck(at, WorldMap.index_at(Vector3(at.x, 0, at.y))) <= 0.0:
			deep = Vector3(at.x, 0, at.y)
			break
	await _land(deep)
	await _seconds(0.2)
	_check(main.player.wade == Miasma.WADE, "水里走得慢")
	var foe := main.battle.post("walker", deep + Vector3(10, 0, 0))
	foe.hunting = false
	main.battle.splash(main.player.position)
	_check(foe.hunting, "蹚水声听得见")
	await _land(Vector3(-566, 0, 160))
	_check(main.player.wade == 1.0, "岸上照常走")


## 雾里躲着的都在，走得到，走近了才看得见人。
func _test_lurkers() -> void:
	where = "雾里的丧尸："
	for c: int in [0, 1, 2, 3]:
		var cloud := Mire.MIASMA[c]
		var middle := Vector3(cloud.x, 0, cloud.y)
		var mine := Mire.LURKERS.filter(func(each: Array) -> bool: return Vector2(each[1], each[2]).distance_to(Vector2(cloud.x, cloud.y)) < cloud.z)
		_check(mine.size() == [5, 6, 7, 5][c], "第 %d 片雾里 %d 只" % [c, mine.size()])
		await _land(middle)
		await _seconds(0.5)
		var grid := main.world.grid
		for each: Array in mine:
			var at := Vector3(each[1], 0, each[2])
			var way := grid.path(at, main.player.position)
			_check(grid.is_free(at) and not way.is_empty() and way[-1].distance_to(Vector2(main.player.position.x, main.player.position.z)) < 1.0 and Mire.poison(Vector2(at.x, at.z)) > 0.5, "%s %s 走得到人跟前" % [each[0], at])
		# 从马路那头走过来：一路摆出来，站在雾边上谁也没发现人。
		var from: Vector3 = [Vector3(-560, 0, -136), Vector3(-478, 0, -322), Vector3(-392, 0, 170), _STOP][c]
		await _land(from)
		await _walk_quiet(middle, cloud.z * 0.9)
		var there := main.battle.foes.filter(func(foe: Zombie) -> bool: return mine.any(func(each: Array) -> bool: return foe.home.distance_to(Vector3(each[1], foe.home.y, each[2])) < 1.0))
		print("  第 %d 片：雾边上看，摆出来 %d 只，场上一共 %d，追人的 %d" % [c, there.size(), main.battle.foes.size(), there.filter(func(foe: Zombie) -> bool: return foe.hunting).size()])
		_check(there.size() >= mine.size() - 2, "走到雾边上都摆出来了：%d" % there.size())
	main.battle.clear()


## 照常走过去，不清丧尸。
func _walk_quiet(to: Vector3, near: float) -> void:
	var start := clock
	while clock - start < 90.0:
		await _frame()
		main.state.health = main.state.max_health()
		var me := main.player.position
		if Vector2(me.x - to.x, me.z - to.z).length() < near:
			break
		var way := main.world.grid.path(me, to)
		while way.size() > 1 and Vector2(me.x, me.z).distance_to(way[0]) < 0.7:
			way.remove_at(0)
		_push_stick(Vector3(way[0].x - me.x, 0, way[0].y - me.z) if not way.is_empty() else (to - me) * Vector3(1, 0, 1))
	_push_stick(Vector3.ZERO)
