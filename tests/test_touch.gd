extends "res://tests/game_test.gd"
## 用手指把每个界面点一遍，再检查昼夜、车被拆烂、昏倒、变丧尸和重开游戏。


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	# 前半段从两手空空开始，后半段直接跳到住进小屋以后。
	for test: Callable in [_test_bare_hands, _test_tree, _test_place_home, _test_shop_night, _test_map, _test_first_car, _test_frame_drive,
			_settle, _test_first_steps, _test_window_foes, _test_two_fingers, _test_gains, _test_quick_bar, _test_jump, _test_change_body, _test_pick_slot, _test_gunner, _test_arrange_camp, _test_camp, _test_place_furniture, _test_live_inside, _test_factory,
			_test_driving, _test_walk_inside_van, _test_arms, _test_bag, _test_gear, _test_treasure, _test_boss_bar, _test_welding, _test_storeys, _test_zones,
			_test_wrecked, _test_night, _test_dread, _test_night_kinds, _test_reload_in_wave, _test_sleep, _test_cruise, _test_infection, _test_ceiling, _test_faint, _test_faint_at_last_dawn, _test_foe_skills, _test_dead_foe_while_paused,
			_test_reopen_game]:
		# 每一项都从早上开始，免得查到一半天黑。
		main.state.clock.hour = 8.0
		where = "%s：" % test.get_method()
		await test.call()
	_stop_game()


## 开局站在马路上，手里什么都没有：捡树枝，带回铺子。
func _test_bare_hands() -> void:
	var state := main.state
	_check(main.flow.is_on_foot() and main.player.is_outside() and state.weapons.is_empty() and state.build.stage == CarBuild.Stage.PARTS, "开局两手空空站在外面")
	_check(main.hud.button("drive") == null and main.hud.button("camp") == null, "没有车就没有开车的按钮")
	for i in 3:
		await _take(_nearest("branches"))
	_check(state.chips["wood"] == 3 * Props.ALL["branches"]["cost"]["wood"] and state.bag_used() > 0 and state.build.materials["wood"] == 0, "捡起来先背着：%s" % state.chips)
	# 树还砍不动，会说清楚要什么。
	var tree := _nearest("tree")
	await _stand_by(tree)
	_hold_attack(true)
	await _seconds(0.5)
	_hold_attack(false)
	_check(main._salvaging < 0 and main.hud._toast_left > 0.0 and main.world.has_spot(tree), "空手砍不了树")
	main.player.teleport(Shop.at("piles") + Vector3(0, 0.05, 1.5), 0.0, 0.0)
	await _seconds(0.3)
	_check(not state.is_loaded() and state.build.materials["wood"] > 0, "走近铺子就倒进料堆")


## 站到旁边按住，直到拿下来。
func _take(id: int) -> void:
	_take_tool(main.world.spot(id).prop)
	await _stand_by(id)
	_hold_attack(true)
	var end := clock + 20.0
	while main.world.has_spot(id) and clock < end:
		await _frame()
	_hold_attack(false)
	_check(not main.world.has_spot(id), "能拿下来")
	await _frame()


## 解锁树：点一格看说明，投料，点亮，世界里跟着变。
func _test_tree() -> void:
	var state := main.state
	state.build.materials["wood"] = 5
	await _menu("tree")
	var panel := main.hud.tech_panel
	_check(panel.visible and main.hud.is_blocking(), "打开成长")
	await _tap(panel.tile("bench"))
	await _tap(panel.action_button())
	_check(state.build.materials["wood"] == 0 and not state.lit.has("bench"), "有多少先投多少")
	_fill_stock(state)
	await _frame()
	await _tap(panel.tile("bench"))
	await _tap(panel.action_button())
	_check(state.lit.has("bench"), "投满就点亮")
	_check(not TechPanel._fits("forge", TechPanel._ALL), "收起来的合成炉不在树上")
	for id: String in Tech.NODES.keys().filter(Tech.is_open_now):
		await _tap(panel.tile(id))
		_check(panel.chosen() == id, "点得到 " + id)
	for id: String in ["stone", "pick", "spear", "board", "fire_pit", "straw", "crowbar"]:
		_fill_stock(state)
		await _tap(panel.tile(id))
		await _tap(panel.action_button())
		_check(state.lit.has(id), "点亮 " + id)
	await _tap(panel.view_button(TechPanel.View.CAR))
	await _tap(panel.tile("car:5"))
	_check(panel.chosen() == "car:5" and not panel.action_button().visible, "没到的车只能看")
	await _tap(panel.tile(Garage.WAGON))
	_check(panel.chosen() == Garage.WAGON, "点得到下一节车厢")
	await _tap(panel.close_button())
	_check(not panel.visible and not state.own_weapon().is_empty() and state.tool == "crowbar", "关掉以后有一根木矛，手上是刚做好的撬棍")
	# 边砍边得：树还没倒，木头已经进了包，放倒时给剩下的，一共正好一棵。
	var tree := _nearest("tree")
	await _stand_by(tree)
	for wrong: Callable in [func() -> void: pass, _take_weapon, main._on_action.bind("tool:pick")]:
		wrong.call()
		_hold_attack(true)
		await _seconds(0.5)
		_hold_attack(false)
		await _frame()
		_check(main._salvaging < 0 and state.chips.is_empty() and state.hand_problem("tree") == "要拿铁斧才砍得动", "拿着%s砍不了树" % (state.tool if state.tool != "" else "武器"))
	main._on_action("tool:axe")
	_check(state.tool == "axe" and state.hand_problem("tree") == "" and state.hand_problem("ore") != "", "斧头砍树，敲不了矿")
	_hold_attack(true)
	var end := clock + 20.0
	while state.chips.is_empty() and clock < end:
		await _frame()
	_hold_attack(false)
	await _frame()
	await _frame()
	_check(state.tool == "axe", "砍完斧头还在手上")
	var early: int = state.chips.get("wood", 0)
	_check(main.world.has_spot(tree) and early > 0 and state.cut[tree] < 1.0, "树没倒就先拿到木头：%d" % early)
	await _take(tree)
	_check(state.chips["wood"] == Props.ALL["tree"]["cost"]["wood"] and early < state.chips["wood"] and not state.cut.has(tree), "放倒时给剩下的，一共 %d" % state.chips["wood"])
	state.unload()


## 做好的设施先在背包里，自己走着挑地方摆：能转、能取消、能挪、能收回来。
func _test_place_home() -> void:
	var state := main.state
	var home := state.build.homestead
	var placer := main.placer
	var panel := main.hud.build_panel
	_check(home.packed(state.lit) == (["bench", "fire"] as Array[String]) and home.placed.has("straw"), "做好的不会自己放好，修好的床还在原处：%s" % [home.packed(state.lit)])
	_check(state.build.packed().get("home:bench", 0) == 1, "工作台在背包里")
	# 从背包里拿出来。
	main.battle.clear()
	main.player.teleport(Shop.at("piles") + Vector3(3, 0.05, 0), 0.0, 0.0)
	await _seconds(0.2)
	await _menu("bag")
	await _tap(main.hud.bag_panel.grid().button("kit:home:bench"))
	await _tap(main.hud.bag_panel.action_button(0))
	_check(not main.hud.bag_panel.visible and placer.is_active() and panel.visible, "点了摆放，影子跟在手上")
	_check(not main.hud.button("attack").is_visible_in_tree(), "手上拿着东西就没有攻击键")
	# 影子跟着人走、跟着视线转。
	var at := placer._ghost.position
	main.player._yaw += 90.0
	await _frame()
	_check(placer._ghost.position.distance_to(at) > 1.0, "转头，影子跟着换地方")
	var turn := placer._turn
	await _tap(panel.button("rotate"))
	_check(is_equal_approx(placer._turn, fposmod(turn + 90.0, 360.0)), "能转方向")
	await _tap(panel.button("cancel"))
	_check(not placer.is_active() and not home.placed.has("bench") and state.build.packed().has("home:bench"), "取消了还在背包里")
	# 放不下的地方说得出为什么。
	var road := main.player.position
	_check(placer.problem("bench", Vector3(0, 0, road.z), 0.0).contains("马路"), "马路上不能摆")
	_check(placer.problem("bench", Shop.at("door"), 0.0).contains("门"), "不能堵门")
	_check(placer.problem("bench", Shop.at("bay"), 0.0).contains("停车"), "车棚里要停车")
	_check(placer.problem("straw", Shop.at("piles") + Vector3(3, 0, 0), 0.0).contains("屋里"), "床要在屋里")
	_check(placer.problem("fire", Shop.at("straw") + Vector3(-1.4, 0, 0), 0.0).contains("屋外"), "火要在屋外")
	for id: String in Homestead.ITEMS:
		home.take(id)
	main.shop.refresh()
	await _seconds(0.1)
	for id: String in Homestead.ITEMS:
		_check(placer.problem(id, Shop.at(id), Homestead.ITEMS[id]["turn"]) == "", "原来的位置放得下%s：%s" % [Homestead.title(id), placer.problem(id, Shop.at(id), Homestead.ITEMS[id]["turn"])])
	home.put_back("straw")
	main.shop.refresh()
	# 在屋外对着墙，不能隔着墙摆进屋里。
	main.player.teleport(Vector3(Shop._INSIDE.position.x - 1.2, 0.05, Shop._INSIDE.get_center().y), -90.0, 0.0)
	await _seconds(0.3)
	main.place_kit("home:bench")
	main.player._pitch = 0.0
	await _frame()
	_check(placer.why_not() != "" or not Shop.is_inside(placer._at), "不能隔着墙摆进屋里：%s %s" % [placer._at, placer.why_not()])
	placer.cancel()
	# 树旁边也能摆，自己会让开。
	var trunk := _nearest("tree")
	await _stand_by(trunk)
	_check(await _put_out("bench"), "在屋外也能摆工作台")
	var first := home.placed["bench"].origin
	_check(main.shop._stations.has("bench") and main.shop.nearest(first) == "bench", "摆下就能用")
	await _seconds(0.2)
	_check(not placer.problem("fire", first, 0.0) == "", "占着的地方不能再摆")
	# 搬到屋里去。
	main.player.teleport(Shop.at("straw") + Vector3(-2.2, 0.05, 0), 0.0, 0.0)
	await _seconds(0.3)
	_check(await _put_out("bench") and home.placed["bench"].origin.distance_to(first) > 2.0, "摆好了还能挪")
	var second := home.placed["bench"]
	await _menu("tree")
	await _tap(main.hud.tech_panel.tile("bench"))
	await _tap(main.hud.tech_panel.action_button())
	_check(placer.is_active() and not main.shop._stations.has("bench"), "搬的时候原地空出来")
	await _tap(panel.button("cancel"))
	_check(home.placed.get("bench") == second, "取消就放回原处")
	await _menu("bag")
	await _tap(main.hud.bag_panel.kind_button("kit"))
	await _tap(main.hud.bag_panel.grid().button("station:bench"))
	await _tap(main.hud.bag_panel.action_button(1))
	_check(not home.placed.has("bench") and state.build.packed().has("home:bench"), "能收回背包")
	await _tap(main.hud.bag_panel.close_button())
	_check(await _put_out("bench"), "收回来还能再摆")
	# 丧尸追来就先放下。
	main.player.teleport(Shop.at("piles") + Vector3(3, 0.05, 0), 0.0, 0.0)
	await _seconds(0.2)
	main.place_kit("home:fire")
	var foe := main.battle._spawn("walker", main.player.position + Vector3(5, 0, 0))
	foe.alert()
	await _frame()
	await _frame()
	_check(not placer.is_active() and not home.placed.has("fire"), "丧尸追来就先不摆")
	main.battle.clear()
	state.health = state.max_health()
	_check(await _put_out("fire"), "篝火摆在屋外")
	var again := GameState.from_dict(SaveFile.new(TEST_SAVE).read())
	_check(again.build.homestead.placed.size() == home.placed.size() and again.build.homestead.placed["bench"].origin.distance_to(home.placed["bench"].origin) < 0.01, "摆在哪儿存得住")


## 封上门睡到天亮；门被砸会惊醒，砸开了丧尸能进来。
func _test_shop_night() -> void:
	var state := main.state
	main.battle.clear()
	main.player.teleport(Shop.at("straw") + Vector3(-1.2, 0.05, 0), 90.0, 0.0)
	await _seconds(0.3)
	_check(main.shop.has_door() and Shop.is_inside(main.player.position), "站在封了门的铺子里")
	await _tap(main.hud.button("context"))
	_check(main.player.is_resting(), "在床上躺下")
	var hour := state.clock.hour
	await _seconds(5.0)
	_check(state.clock.hour - hour > 0.8, "睡着时间过得快：%.1f 小时" % (state.clock.hour - hour))
	state.clock.hour = DayClock.DUSK + 0.5
	main.battle.start_night()
	_check(state.night_waves().is_empty() and main.battle._waves.is_empty(), "头一夜没有尸潮")
	main.shop.hit_door(5.0)
	await _seconds(0.3)
	_check(not main.player.is_resting(), "门被砸就惊醒")
	var foe := main.battle._spawn("walker", Shop.doorstep() + Vector3(-1.0, 0, 0))
	foe.alert()
	var kept_out := true
	for i in 6:
		await _seconds(0.5)
		kept_out = kept_out and not Shop.is_inside(foe.position)
	_check(kept_out and state.door < GameState.DOOR_HEALTH - 5.0 and state.health == state.max_health(), "丧尸在外面砸门：门 %d，生命 %d" % [state.door, state.health])
	main.shop.hit_door(9999.0)
	for i in 20:
		await _seconds(0.5)
		if Shop.is_inside(foe.position) or state.health < state.max_health():
			break
	_check(not main.shop.has_door() and (Shop.is_inside(foe.position) or state.health < state.max_health()), "门砸开了，丧尸进得来")
	main.battle.clear()
	state.health = state.max_health()
	state.infection = 0.0
	state.clock.hour = DayClock.DAWN - 0.02
	await _seconds(2.0)
	_check(state.nights == 1 and main.shop.has_door() and not main.battle.is_night(), "天亮了，门又修好")
	await _close_dialogs()


## 大地图：没去过的地方看不见，能标记，走远了周围跟着换。
func _test_map() -> void:
	var state := main.state
	var seen := state.seen.size()
	await _menu("map")
	var panel := main.hud.map_panel
	_check(panel.visible and main.hud.is_blocking(), "打开地图")
	_check(panel.places().size() >= 1 and panel.places().all(func(index: int) -> bool: return state.seen.has(index)), "图上只写去过的地方：%d 处" % panel.places().size())
	await _tap_at(panel.screen_point(MapPanel._spot_of(panel.places()[0])))
	_check(WorldMap.index_at(panel._chosen) == panel.places()[0] and panel.title() == WorldMap.title(panel.places()[0]), "点一下图标就选中那里")
	_try_camps(panel, state)
	var goal := WorldMap.origin(WorldMap.zone_index(0)) + Vector3(0, 0, -20)
	var before := panel.screen_point(goal)
	await _swipe(before + Vector2(0, 200), before + Vector2(150, 200))
	await _frame()
	_check(panel.to_map(goal).x > panel.size.x * 0.5 + 80.0 and panel.title() == "", "拖着走，地图跟着手指，不会误点")
	var wide := panel._zoom
	_press(3, before + Vector2(-100, 0))
	_press(4, before + Vector2(100, 0))
	_drag(4, before + Vector2(200, 0), Vector2(100, 0))
	await _frame()
	_lift(3)
	_lift(4)
	await _frame()
	_check(is_equal_approx(panel._zoom, wide * 1.5) and panel.title() == "", "两根手指张开就放大")
	await _tap_at(panel.screen_point(goal))
	await _tap(panel.pin_button())
	_check(state.pin != Vector3.INF and state.pin.distance_to(goal) < 12.0 and not panel.visible, "在地图上标一个地方")
	main.player.teleport(goal + Vector3(20, 0.05, 0), 0.0, 0.0)
	await _seconds(2.5)
	_check(state.seen.size() > seen and main.world.is_loaded(WorldMap.index_at(goal)) and main.player.position.y > -0.2, "走到镇上，镇子摆出来了")
	_check(main.world.cells().size() < 12, "只摆附近的几格：%d" % main.world.cells().size())
	main.player.teleport(goal + Vector3(3, 0.05, 0), 0.0, 0.0)
	await _seconds(1.0)
	_check(state.pin == Vector3.INF, "走到了标记就消掉")
	main.player.teleport(Shop.at("bay") + Vector3(-4.0, 0.05, 0), -90.0, 0.0)
	await _seconds(1.5)


## 清掉的营地住上人才标在图上，有活时写着，接了活写要去哪。
func _try_camps(panel: MapPanel, state: GameState) -> void:
	var gate := JobSites.gate("toll")
	panel.choose(gate)
	_check(panel._camps().is_empty() and panel.title() != "收费站", "收费站没清掉，图上不提")
	state.flags["toll_home"] = true
	state.jobs._ready_day["toll"] = state.clock.day
	panel.choose(gate)
	_check(panel._camps() == ["toll"] and panel.title() == "收费站" and panel._words.text.contains("找你帮忙"), "有活：" + panel._words.text)
	state.jobs.take(state, "raid")
	panel.choose(gate)
	_check(not panel._words.text.contains("找你帮忙") and panel._words.text.contains("接下的活"), "接了活：" + panel._words.text)
	state.jobs = Jobs.new()
	state.flags.erase("toll_home")
	state.flags.erase(Jobs.flag("raid"))
	panel.choose(Vector3.INF)


## 在车棚里把七样部件一样样装上去。
func _test_first_car() -> void:
	var state := main.state
	main.battle.clear()
	_fill_stock(state)
	state.gain_part("engine")
	state.gain_part("battery")
	state.gain_part("steering")
	state.gain_part("tire", 4)
	main.player.teleport(Shop.at("bay") + Vector3(-3.0, 0.05, 0), -90.0, 0.0)
	await _seconds(0.2)
	_check(main._context_text() == "", "没有车架装不了别的")
	state.flags["kit_frame"] = true
	for i in 7:
		await _seconds(0.1)
		_check(main._context_text().begins_with("装上"), "能装：" + main._context_text())
		await _tap(main.hud.button("context"))
	_check(state.build.stage == CarBuild.Stage.FRAME and state.build.car_level == 1, "装齐了，骨架车能开")
	_check(not main.car.covers(main.player.position, 0.2), "人没有卡在车里")


## 骨架车：坐上去就开，沿路自动开，盖上铁皮变成小屋。
func _test_frame_drive() -> void:
	var state := main.state
	main.player.teleport(main.car.exit_spots()[0], 0.0, 0.0)
	await _seconds(0.3)
	await _tap(main.hud.button("drive"))
	_check(main.flow.state == GameFlow.State.DRIVING and main.driver.active, "坐上骨架车")
	_hold_pedal("gas", true)
	await _seconds(1.2)
	_hold_pedal("gas", false)
	_check(main.driver.travelled > 2.0, "开得动：%.1f 米" % main.driver.travelled)
	await _menu("map")
	await _tap_at(main.hud.map_panel.screen_point(Vector3(0, 0, 90)))
	await _tap(main.hud.map_panel.go_button())
	_check(main.flow.state == GameFlow.State.DRIVING and main.driver.is_auto(), "骨架车也能沿路自己开")
	var end := clock + 60.0
	while main.driver.is_auto() and clock < end:
		await _frame()
	_check(main.car.position.distance_to(Vector3(0, 0, 90)) < 25.0, "开到了标记的地方：%s" % main.car.position)
	await _tap(main.hud.button("exit"))
	_check(main.flow.is_on_foot() and main.car.distance_to(main.player.position) < 3.0, "下车")
	for id: String in ["cart", "wrench", "furnace", Garage.CAR]:
		_fill_stock(state)
		main._on_invest(id)
	_check(state.build.is_home(), "盖上铁皮，变成小屋")
	await _enter_car()
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "能走进小屋")


## 白天坐在车里往外看：丧尸照样慢慢走，不追人、不碰车。
func _test_window_foes() -> void:
	main.battle.clear()
	var car := main.car.position
	var out: Array[Zombie] = []
	var from: Array[Vector3] = []
	for i in 3:
		out.append(main.battle._spawn(["walker", "wolf", "fat"][i], main.world.grid.way_out(car + Vector3(-12 + i * 12, 0, 13))))
		out[i].provoke()
		from.append(out[i].position)
	var health := main.state.car_health
	await _seconds(12.0)
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.state.clock.is_night() and main.battle.is_visible_in_tree(), "白天坐在车里，窗外的丧尸看得见")
	_check(range(3).any(func(i: int) -> bool: return out[i].position.distance_to(from[i]) > 0.5), "它们在慢慢走")
	_check(main.battle.hunting_count() == 0 and main.state.car_health == health and out.all(func(foe: Zombie) -> bool: return main.car.distance_to(foe.position) > 6.0), "不追人，不碰车，也不贴到车门口")
	# 小个子啃得烂外壳，啃不穿骨架；巨尸才拆得掉。
	main.battle.car_bitten(out[0], 99999.0)
	var left := main.state.car_health
	_check(is_equal_approx(left, main.state.build.durability() * Foes.SHELL), "游荡者最多把车啃到三成：%.0f" % left)
	main.battle.car_bitten(out[2], 20.0)
	_check(main.state.car_health < left, "胖子还能接着拆")
	main.state.car_health = health
	main.battle.clear()


func _test_first_steps() -> void:
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "坐在小屋里")
	var seat := main.player.position
	_push_stick(Vector3.BACK)
	await _seconds(1.5)
	_push_stick(Vector3.ZERO)
	_check(main.player.position.z > seat.z + 1.2, "小屋里能走来走去")
	for i in 6:
		await _menu("exit")
		_check(main.player.is_outside() and main.player.position.y > -0.1, "能下车，不会掉到地下")
		await _enter_car()
		_check(main.flow.state == GameFlow.State.IN_CAR, "能上车")


## 走到车边按“上车”。
func _enter_car() -> void:
	main.player.teleport(main.car.exit_spots()[0], 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud.button("context"))


## 左手推摇杆的同时，右手转视角、按按钮。
func _test_two_fingers() -> void:
	await _menu("exit")
	main.battle.clear()
	var spot := _nearest("bench")
	var start := main.player.position
	_push_stick(Vector3.BACK)
	_press(2, Vector2(1300, 500))
	_drag(2, Vector2(1200, 500), Vector2(-100, 0))
	var yaw := main.player._yaw
	await _frame()
	_check(absf(main.player._yaw - yaw - 18.0) < 0.5, "一手走一手转视角")
	await _seconds(0.6)
	_check(main.player.position.distance_to(start) > 1.0, "转视角时还在走")
	_lift(2)
	_hold_attack(true)
	await _seconds(0.2)
	_check(main.battle._attack_left > 0.0 and main.controls.is_stick_active(), "一边走一边打")
	_hold_attack(false)
	_push_stick(Vector3.ZERO)

	# 按住攻击键就能拆；拆到一半走开，回来接着拆。旁边有丧尸追过来会先打丧尸。
	_take_tool("bench")
	await _stand_by(spot)
	main.battle.clear()
	# 用石斧，一下只掉一份，才来得及拆到一半松手。
	var lit := main.state.lit.duplicate()
	for better: String in ["power", "crowbar"]:
		main.state.lit.erase(better)
	var parts := main.state.parts.size()
	_hold_attack(true)
	# 抡到第一下打中才算拆了一点。
	await _seconds(0.8)
	_check(main._salvaging == spot and main.hud.salvage_ratio > 0.0, "按住攻击键就开始拆")
	_hold_attack(false)
	await _seconds(0.2)
	var cracked: float = main.state.cut.get(spot, 0.0)
	_check(main._salvaging < 0 and cracked > 0.02 and not main.state.taken.has(spot), "松手就停")
	_push_stick(Vector3.FORWARD)
	await _seconds(0.5)
	_push_stick(Vector3.ZERO)
	await _stand_by(spot)
	_check(is_equal_approx(main.state.cut.get(spot, 0.0), cracked), "走开再回来，进度还在")
	# 有丧尸扑过来时，攻击键先打丧尸。
	var foe := main.battle._spawn("walker", main.player.position + Vector3(0, 0, 1.0))
	foe.provoke()
	_hold_attack(true)
	await _seconds(0.3)
	_check(main._salvaging < 0 and main.battle._attack_left > 0.0, "丧尸在跟前就先打丧尸")
	main.battle.clear()
	await _stand_by(spot)
	_hold_attack(true)
	await _seconds(8.0)
	_hold_attack(false)
	main.state.lit = lit
	_check(main.state.taken.has(spot) and main.state.parts.size() > parts, "拆完拿到部件")
	_check(main.world.nearest_spot(main.player.position) != spot, "拆掉的东西消失了")
	await _enter_car()


func _nearest(prop: String) -> int:
	var best := -1
	var best_distance := INF
	for spot in main.world.standing_spots():
		if spot.prop == prop and spot.position.distance_to(main.player.position) < best_distance:
			best = spot.id
			best_distance = spot.position.distance_to(main.player.position)
	return best


## 站到一件东西旁边，并且最近的就是它。
func _stand_by(id: int) -> void:
	var at := main.world.spot(id).position
	var half := Props.bounds(main.world.spot(id).prop).size.x * 0.5 if not Props.TRUNKS.has(main.world.spot(id).prop) else 0.0
	for angle in 16:
		for far: float in [0.9, 1.3, 1.8]:
			var place := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * angle / 16.0) * (far + half)
			if main.world.grid.is_free(place) and main.world.nearest_spot(place) == id:
				main.player.teleport(place, 0.0, 0.0)
				await _seconds(0.2)
				return
	_check(false, "站得到 %s 旁边" % main.world.spot(id).prop)


## 在改造界面里一趟趟投料，升到这一级。
func _raise_car(level: int) -> void:
	for i in 6:
		if main.state.build.car_level >= level:
			return
		main.state.gift()
		await _build_item("car:%d" % level)


func _test_change_body() -> void:
	for material: String in main.state.build.materials:
		main.state.build.materials[material] = 0
	await _menu("build")
	var panel := main.hud.build_panel
	await _pick("car:3")
	_check(main.build_mode._preview != null, "选车辆等级时有蓝光预览")
	await _frame()
	var covered := _covered(main.hud.ui)
	_check(covered < 0.30, "改造界面打开详情后遮挡 %.1f%%" % (covered * 100.0))
	_check(not panel._offer.can_act, "手上一样材料都没有就不能升级")
	await _tap(panel.button("action"))
	_check(main.state.build.body == "taxi", "按了灰色按钮没有反应")
	# 升级是大工程，有多少先投多少。
	main.state.build.materials["scrap"] = 30
	await _pick("car:3")
	await _tap(panel.button("action"))
	_check(main.state.build.materials["scrap"] == 0 and panel._offer.progress > 0.0 and main.state.build.car_level == 2, "先投一部分材料：" + panel._offer.cost)
	main.state.flags["plan_van"] = true
	for level: int in [3, 4]:
		await _raise_car(level)
		_check(main.state.build.car_level == level, "投满了升到 %d 级" % level)
	_check(main.state.build.body == "van", "4 级换成面包车")
	_check(await _build_item("mount:scatter") and main.car.turret("gun2") != null, "能装霰弹炮")
	main.state.gift()
	_check(await _build_item("slot:gun1") and main.state.build.gun_levels["gun1"] == 2, "能升级车顶的机枪塔")
	main.state.gift()
	_check(await _build_item("track:armor"), "能升级车体：" + main.state.build.upgrade_problem("armor"))
	var paint := main.state.build.paint
	_check(await _build_item("body:van") and main.state.build.paint != paint, "能换颜色")
	# 每一项都点开看一遍，检查预览和说明不会出错。
	for tab in BuildMode.Tab.size():
		await _tap(panel.tab_button(tab))
		for tile: TileGrid.Tile in panel.tiles().duplicate():
			await _pick(tile.key)
			_check(tab == BuildMode.Tab.ROOM or panel._offer != null and panel._offer.title != "", "%s 有说明" % tile.key)
	_check(main.state.build.flooring == Catalog.FLOORINGS.size() - 1 and main.state.build.wallpaper == Catalog.WALLPAPERS.size() - 1, "墙纸和地板点一下就换")
	await _tap(panel.button("done"))
	_check(main.flow.state == GameFlow.State.IN_CAR, "改造完回到车里")


## 炮台做好先进背包，自己点车上的位置装；拆下来升过的级还在。
func _test_pick_slot() -> void:
	var build := main.state.build
	var mode := main.build_mode
	await _menu("build")
	var panel := main.hud.build_panel
	if build.mounted.has("gun2"):
		build.unmount("gun2")
	build.kits.clear()
	for i in 2:
		main.state.gift()
	await _pick("mount:turret")
	await _tap(panel.button("action"))
	_check(build.kits == ({"turret/1": 1} as Dictionary[String, int]) and build.armed_slots().size() == 1, "做好的炮台在背包里：%s" % [build.kits])
	_check(panel._offer.action == "摆放", "按钮变成摆放")
	await _tap(panel.button("action"))
	var free := build.open_slots("turret")
	_check(mode._siting == "mount:turret/1" and free.size() >= 2, "能装的位置都亮出来：%s" % [free])
	for slot: String in [free[-1], free[0], free[-1]]:
		var at := mode._camera.unproject_position(mode.transform * (main.car.slot_transform(slot, "turret").origin + Vector3.UP * 0.3))
		await _tap_at(at, 3)
		_check(mode._slot == slot, "点哪个位置就选哪个：%s 在 %s，选了 %s" % [slot, at, mode._slot])
	await _tap(panel.button("cancel"))
	_check(mode._siting == "" and build.kits.has("turret/1"), "取消了还在背包里")
	_check(await _build_item("mount:turret") and build.kits.is_empty(), "装上去背包里就没了")
	var slot := build.slots_with("turret")[-1]
	build.gun_levels[slot] = 2
	await _pick("slot:" + slot)
	await _tap(panel.button("undo"))
	_check(not build.mounted.has(slot) and build.kits.has("turret/2"), "拆下来收进背包，级别还在")
	build.kits.clear()
	main.state.gift()
	_check(await _build_item("mount:scatter"), "装回霰弹炮")
	await _tap(panel.button("done"))


## 营地的每样东西自己定地方：拖着走、转方向、拉大护栏、取消、收回背包。
func _test_arrange_camp() -> void:
	var state := main.state
	var build := state.build
	var camp := main.car.camp
	var mode := main.build_mode
	var panel := main.hud.build_panel
	for i in 3:
		state.gift()
	await _menu("build")
	await _pick("track:campfire")
	await _tap(panel.button("action"))
	_check(build.levels["campfire"] == 1 and build.camp.is_empty() and build.packed().has("camp:campfire"), "篝火做好先在背包里")
	await _tap(panel.button("action"))
	_check(mode._siting == "camp:campfire" and build.camp.has("campfire"), "拿出来先停在车旁边")
	var before := camp.spot_pose("campfire").origin
	var goal := before + Vector3(0.6, 0, 1.6)
	await _swipe(_site_on_screen(before), _site_on_screen(goal))
	_check(camp.spot_pose("campfire").origin.distance_to(goal) < 0.3, "按住就能拖：%s 想去 %s" % [camp.spot_pose("campfire").origin, goal])
	await _tap_at(_site_on_screen(before), 3)
	_check(camp.spot_pose("campfire").origin.distance_to(before) < 0.3, "点地面直接过去")
	await _swipe(_site_on_screen(before), _site_on_screen(Vector3.ZERO))
	_check(mode._site_problem().contains("车"), "压着车放不下：" + mode._site_problem())
	await _tap(panel.button("confirm"))
	_check(mode._siting != "", "放不下就按不动")
	await _tap(panel.button("cancel"))
	_check(mode._siting == "" and build.camp.is_empty(), "取消了还在背包里")
	_check(await _build_item("track:campfire") and build.camp.has("campfire"), "放下")
	# 护栏能拉大，门能换边。
	await _pick("track:fence")
	await _tap(panel.button("action"))
	await _tap(panel.button("action"))
	var space := camp.area()
	var edge := Vector3(space.end.x, 0, space.get_center().y + 1.0)
	await _swipe(_site_on_screen(edge), _site_on_screen(edge + Vector3(1.2, 0, 0)))
	_check(camp.area().end.x > space.end.x + 0.8 and is_equal_approx(camp.area().position.x, space.position.x), "右边拉出去：%s 变成 %s" % [space, camp.area()])
	await _tap(panel.button("rotate"))
	_check(build.camp.turned, "门换到前后")
	await _tap(panel.button("rotate"))
	await _tap(panel.button("confirm"))
	_check(build.camp.has("fence") and mode._siting == "", "围好了")
	# 每一样都照推荐的位置放一遍，互相不打架。
	for track: String in ["posts", "lift", "beacon", "spikes", "sawmill", "drill"]:
		for i in 3:
			state.gift()
		_check(await _build_item("track:" + track) and build.camp.has(CampPlan.pieces(track, 1)[0]), "推荐的位置放得下" + Catalog.TRACKS[track]["name"])
	main._save()
	var again := GameState.from_dict(SaveFile.new(TEST_SAVE).read())
	_check(again.build.camp.to_dict()["spots"] == build.camp.to_dict()["spots"] and again.build.camp.area(main.car.camp_box()) == camp.area() and again.build.camp.ring.has_all(build.camp.ring.keys()), "营地怎么摆存得住")
	# 收回一样，别的不动。
	await _pick("track:campfire")
	await _tap(panel.button("undo"))
	await _tap(panel.button("remove"))
	_check(not build.camp.has("campfire") and build.camp.has("fence") and build.levels["campfire"] == 1, "能收回背包")
	await _tap(panel.button("done"))
	await _clear_camp()


## 车旁边地上的一点在屏幕上哪儿。
func _site_on_screen(at: Vector3) -> Vector2:
	return main.build_mode._camera.unproject_position(main.build_mode.transform * at)


func _clear_camp() -> void:
	var build := main.state.build
	for track: String in ["fence", "lift", "posts", "campfire", "beacon", "spikes", "sawmill", "drill"]:
		for id in CampPlan.pieces(track, build.levels[track]):
			build.take_camp(id)
		build.levels[track] = 0
	main.state.fence.clear()
	main.car.rebuild(build)
	await _frame()


## 拖着家具走，放不下的地方不让放。
func _test_place_furniture() -> void:
	main.state.gift()
	await _menu("build")
	var panel := main.hud.build_panel
	var mode := main.build_mode
	var build := main.state.build
	await _tap(panel.tab_button(BuildMode.Tab.SURVIVE))
	# 先做好，再从左边的格子直接拖进车里。
	for id: String in ["bed", "sofa", "clock", "pendant"]:
		_fill_stock(main.state)
		_check(build.craft(id), "做得出 " + id)
	mode._refresh()
	await _swipe(panel.item_at("facility:bed"), _screen_of(Vector3(0.4, 0, 2.8)))
	_check(build.placed.size() == 2 and not mode._placing, "从格子直接拖进车里就放好")
	var bed := build.placed[1]
	_check(bed.at.is_equal_approx(Vector3(0.52, 0, 2.8)) and bed.turn == 180.0, "床自动贴着右墙：%s %s" % [bed.at, bed.turn])
	await _tap(panel.tab_button(BuildMode.Tab.SURVIVE))
	await _swipe(panel.item_at("facility:sofa"), _screen_of(Vector3(0.5, 0, 2.6)))
	_check(build.placed.size() == 2 and mode._placing, "重叠时放不下，留在手上")
	await _swipe(_screen_of(mode._held.at + Vector3(0, 0.3, 0)), _screen_of(Vector3(-0.7, 0.3, 2.4)))
	_check(build.placed.size() == 3 and build.placed[2].turn == 0.0 and build.placed[2].at.x < -0.6, "接着拖到空地方，松手就放下，自动靠左墙")
	# 摆好的直接按住拖走，放不下就退回原处。
	var sofa := build.placed[2].at
	await _swipe(_screen_of(sofa + Vector3(0, 0.4, 0)), _screen_of(Vector3(0.5, 0.4, 2.8)))
	_check(build.placed[2].at == sofa and not mode._placing, "拖到放不下的地方会退回原处")
	await _swipe(_screen_of(sofa + Vector3(0, 0.4, 0)), _screen_of(sofa + Vector3(0.05, 0.4, -0.9)))
	_check(absf(build.placed[2].at.z - sofa.z + 0.9) < 0.12 and not mode._placing, "按住就能搬走：%s" % build.placed[2].at)
	# 点一下拿起来，转个角度。
	await _tap_at(_screen_of(build.placed[2].at + Vector3(0, 0.4, 0)), 3)
	_check(mode._placing and mode._held.id == "sofa", "点一下沙发能拿起来")
	await _tap(panel.button("tilt"))
	await _tap(panel.button("tilt"))
	await _tap(panel.button("confirm"))
	_check(build.placed[2].turn == 30.0 and build.placed[2].at.x > -0.7, "能转任意角度，转完不会戳出墙外")
	_check(build.move(2, Vector3(-0.76, 0, 1.4), 0.0), "摆回墙边，让出过道")
	main.car.rebuild(build)
	var yaw := mode._room_yaw
	await _swipe(Vector2(1000, 180), Vector2(1100, 180))
	_check(absf(mode._room_yaw - yaw) > 10.0 and not mode._placing, "拖空白处转视角")
	mode._room_yaw = yaw
	mode._refresh()
	# 挂墙上、吊车顶、摆桌上。
	_fill_stock(main.state)
	await _tap(panel.tab_button(BuildMode.Tab.DECOR))
	await _swipe(panel.item_at("facility:clock"), _screen_of(Vector3(-1.0, 1.4, 1.0)))
	_check(build.placed[-1].id == "clock" and build.wall_of(build.placed[-1]) == "left" and absf(build.placed[-1].at.y - 1.4) < 0.1, "钟拖到墙上就挂住")
	await _swipe(panel.item_at("facility:pendant"), _screen_of(Vector3(0.0, 2.0, 2.0)))
	_check(build.placed[-1].id == "pendant" and build.placed[-1].at.y == 2.0, "吊灯拖到车顶")
	_check(await _build_facility("table") and await _build_facility("candle"), "桌子和蜡烛")
	_check(is_equal_approx(build.placed[-1].at.y, 0.725), "蜡烛自动摆在桌上")
	var table := build.placed.size() - 2
	var count := build.placed.size()
	mode._take_placed(table)
	mode._refresh()
	await _tap(panel.button("remove"))
	_check(build.placed.size() == count - 2 and not mode._placing, "收起桌子，蜡烛一起收走")
	# 站进去看：眼前就是车里，点地板能走过去。
	await _tap(panel.button("view"))
	_check(mode._standing and mode._camera.global_position.distance_to(main.car.position) < 3.0, "站进车里看")
	var eye := mode._eye_at
	mode._eye_pitch = -40.0
	mode._aim_camera()
	await _tap_at(_screen_of(Vector3(0.0, 0, 1.0)), 3)
	_check(mode._eye_at.distance_to(eye) > 0.4, "点地板走过去")
	mode._eye_pitch = -12.0
	await _tap(panel.button("view"))
	for id: String in ["stove", "bear", "radio", "chair"]:
		_fill_stock(main.state)
		_check(await _build_facility(id), "自动推荐的位置能放下 " + id)
	await _tap(panel.button("done"))
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "装修完回到车里")


## 白天坐到驾驶座上，时间快十倍；天一黑就恢复。
func _test_wait_at_wheel() -> void:
	var clock_now := main.state.clock
	var kept := clock_now.hour
	clock_now.hour = 12.0
	main.player.teleport(main.car.driver_spot(), rad_to_deg(main.car.basis.get_euler().y) + 180.0, 0.0)
	await _seconds(0.2)
	_check(not main._by_wheel(), "背对着车头，不会让人坐驾驶座")
	main.player.teleport(main.car.driver_spot(), rad_to_deg(main.car.basis.get_euler().y), 0.0)
	await _seconds(1.0)
	var slow := clock_now.hour - 12.0
	await _tap(main.hud.button("use"))
	_check(main.player.is_resting() and not main._is_sleeping(), "能坐到驾驶座上")
	var from := clock_now.hour
	await _seconds(1.0)
	_check(clock_now.hour - from > slow * 5.0, "白天坐在车里时间过得快：%.2f 对 %.2f 小时" % [clock_now.hour - from, slow])
	clock_now.hour = 21.0
	await _seconds(1.0)
	_check(clock_now.hour - 21.0 < 0.1, "天黑以后时间照常走：%.2f 小时" % (clock_now.hour - 21.0))
	clock_now.hour = kept
	main.battle.clear()
	_push_stick(Vector3.BACK)
	await _seconds(0.3)
	_push_stick(Vector3.ZERO)
	await _seconds(0.3)
	_check(not main.player.is_resting(), "推摇杆离开驾驶座")


## 坐下、躺下、开关灯、放音乐。
func _test_live_inside() -> void:
	for id: String in ["bed", "chair", "sofa"]:
		await _reach(id)
		main.state.health = 50.0
		await _tap(main.hud.button("use"))
		_check(main.player.is_resting() and main.player.position.y > main.car.floor_y() + 0.6, "能坐能躺：" + id)
		await _seconds(1.0)
		_check(main.state.health > 50.5, "休息会回血")
		_push_stick(Vector3.BACK)
		await _seconds(0.3)
		_push_stick(Vector3.ZERO)
		await _seconds(0.3)
		_check(not main.player.is_resting() and absf(main.player.position.y - main.car.floor_y()) < 0.1, "推摇杆起身")
	await _test_wait_at_wheel()
	for id: String in ["stove", "radio"]:
		await _reach(id)
		var item := _placed(id)
		var before := item.off
		await _tap(main.hud.button("use"))
		_check(item.off != before, "能开关" + id)
	main.state.health = 100.0


func _placed(id: String) -> Placement:
	for item in main.state.build.placed:
		if item.id == id:
			return item
	return null


## 走到一件东西旁边，面朝它，直到按钮上写的就是它。
func _reach(id: String) -> void:
	var item := _placed(id)
	var index := main.state.build.placed.find(item)
	for far: float in [0.5, 0.7, 0.9, 1.1]:
		for i in 12:
			var center := main.car.from_room(item.pose() * Catalog.bounds(id).get_center())
			var spot := main.car.free_spot(center + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * far)
			var way := (center - spot) * Vector3(1, 0, 1)
			main.player.teleport(spot, rad_to_deg(atan2(-way.x, -way.z)), 0.0)
			if main._reachable_item() == index:
				await _seconds(0.2)
				return
	_check(false, "走得到 %s 旁边" % id)


## 工坊：看着垃圾分解，造机器、升级、交订单。
func _test_factory() -> void:
	var state := main.state
	var factory := state.factory
	for i in 12:
		factory.store("fridge")
	await _menu("factory")
	var panel := main.hud.factory_panel
	_check(panel.visible and main.hud.is_blocking(), "打开工坊")
	var ground := factory.ground
	await _seconds(20.0)
	_check(factory.ground > ground and factory.per_minute("plastic") > 0, "开着界面也在分解，看得到每分钟产量")
	state.gift()
	factory.gain_experience(30)
	await _frame()
	await _tap(panel.machine_tile("lathe"))
	await _tap(panel.action_button(0))
	_check(not state.build.has("lathe") and state.build.found.get("lathe", 0) == 1, "车床造好先在背包里")
	await _tap(panel.action_button(0))
	await _until_ready()
	await _tap(main.hud.build_panel.button("confirm"))
	await _tap(main.hud.build_panel.button("done"))
	await _menu("factory")
	_check(state.build.has("lathe") and main.car._moving.has("lathe"), "能造车床，车里看得见")
	_fill_stock(state)
	await _tap(panel.machine_tile("grinder"))
	await _tap(panel.action_button(0))
	_check(factory.levels["grinder"] == 2, "能升级分解机")
	await _tap(panel.machine_tile("lathe"))
	await _tap(panel.action_button(1))
	_check(factory.paused.has("lathe"), "能停机")
	await _tap(panel.action_button(1))
	_check(not factory.paused.has("lathe"), "能开机")
	var experience := factory.experience
	await _tap(panel.order_tile(0))
	await _tap(panel.action_button(0))
	_check(factory.delivered == 1 and factory.experience > experience, "能交订单")
	await _tap(panel._close)
	_check(not panel.visible and main.flow.state == GameFlow.State.IN_CAR, "关掉工坊")


func _fill_stock(state: GameState) -> void:
	for material in Catalog.MATERIALS:
		state.build.materials[material] = state.build.storage()


## 自己开车：能走能停，撞得开杂物，撞不穿墙，停在哪里就在哪里下车。
func _test_driving() -> void:
	await _menu("drive")
	_check(main.flow.state == GameFlow.State.DRIVING and main.hud.ui.state.mode == UIStateManager.Mode.CRUISE, "坐上驾驶座")
	var began := main.car.position
	_hold_pedal("gas", true)
	await _seconds(1.5)
	_check(main.car.position.z < began.z - 4.0 and main.driver.speed > 6.0, "踩油门往前开：%.1f 米" % (began.z - main.car.position.z))
	_press(0, STICK)
	_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS, 0), Vector2.ZERO)
	await _seconds(0.5)
	_check(main.car.rotation.y < -0.15, "往右打方向车头朝右")
	_drag(0, STICK + Vector2(-TouchControls.STICK_RADIUS, 0), Vector2.ZERO)
	# 一直往前乱开，撞墙撞杂物都不会穿过去。
	var smashed := main.state.salvaged
	var inside_wall := 0
	for i in 20:
		_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS * (1 if i % 3 == 0 else -1), 0), Vector2.ZERO)
		_hold_pedal("gas", i % 5 != 4)
		_hold_pedal("brake", i % 5 == 4)
		await _seconds(0.8)
		var middle := main.car.position
		for wall in main.world.cell_at(middle).plan.walls:
			inside_wall += int(wall.box.grow(-0.05).has_point(Vector3(middle.x, wall.box.get_center().y, middle.z)))
	_check(inside_wall == 0, "不会开进墙里")
	_check(main.state.salvaged > smashed, "撞开了 %d 件杂物" % (main.state.salvaged - smashed))
	_lift(0)
	_hold_pedal("gas", false)
	_hold_pedal("brake", false)
	# 上面乱开完可能正顶着墙，挪回马路上再撞。
	main.car.transform = Transform3D(Basis.IDENTITY, began)
	await _seconds(0.2)
	var foe := main.battle._spawn("walker", main.car.to_global(Vector3(0, 0, main.car.outer_front() - 1.0)))
	main.driver.speed = 10.0
	await _seconds(0.3)
	_check(not foe.alive or foe.health < Foes.ALL["walker"]["health"], "开车能撞丧尸")
	await _tap(main.hud.button("exit"))
	_check(main.flow.state == GameFlow.State.EXPLORING and main.car.distance_to(main.player.position) < 2.5, "在车旁边下车")
	var parked := main.car.position
	_check(not main.world.grid.is_free(parked), "丧尸会绕着车走")
	await _frame()
	await _tap(main.hud.button("drive"))
	_check(main.flow.state == GameFlow.State.DRIVING, "站在车边能直接开走")
	await _tap(main.hud.button("park"))
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside() \
		and main.player.position.distance_to(main.car.driver_spot()) < 0.3, "停好车，人在车里")
	await _menu("build")
	_check(main.build_mode._camera.global_position.distance_to(main.car.position) < 25.0, "车停在哪里都能改造")
	await _tap(main.hud.build_panel.button("done"))
	# 开回镇中间，后面的检查按那里算。
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))
	main.state.car_health = main.state.build.durability()


## 车厢里的一点在屏幕上的位置。
func _screen_of(point: Vector3) -> Vector2:
	return main.build_mode._camera.unproject_position(main.car.from_room(point))


func _test_walk_inside_van() -> void:
	var farthest := -INF
	for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		_push_stick(main.car.basis * direction)
		await _seconds(2.0)
		var at := main.car.to_local(main.player.position)
		farthest = maxf(farthest, at.z)
		_check(absf(at.x) < main.car.half_width() and at.y > 0.3 and at.y < 0.8 \
			and at.z < main.car.inner_back() + 0.1 and at.z > main.car.outer_front(), "在车里走不会穿出去 %s" % at)
	_push_stick(Vector3.ZERO)
	_check(farthest > 0.5, "能走到车厢后面：%s %s" % [farthest, main.state.build.placed.map(func(item: Placement) -> String: return "%s%s" % [item.id, item.at])])


## 爬到炮台后面自己打，打得中、换得了、下得来。
func _test_gunner() -> void:
	main.battle.clear()
	await _menu("gun")
	_check(main.flow.state == GameFlow.State.GUNNING and main.gunner.slot == "gun1", "上了车顶的炮台")
	var foe := main.battle._spawn("fat", main.car.to_global(Vector3(2, 0, -14)))
	foe.stunned = 60.0
	var yaw := main.gunner._yaw
	await _swipe(Vector2(1200, 500), Vector2(1300, 500))
	_check(absf(main.gunner._yaw - yaw) > 5.0, "拖动能转炮口")
	main.gunner.look_at_point(foe.chest())
	await _frame()
	_check(main.gunner.aimed_at() == foe, "瞄得准")
	# 贴着车的丧尸：低头镜头探到车顶外沿，看得到也瞄得准。
	for beside: Vector3 in [Vector3(main.car.half_width() + 0.5, 0, 0.5), Vector3(-main.car.half_width() - 0.5, 0, 0.5)]:
		var close := main.battle._spawn("walker", main.car.to_global(beside))
		close.stunned = 60.0
		main.gunner.look_at_point(close.chest())
		await _frame()
		var eye := main.gunner._camera.global_position
		_check(main.gunner.aimed_at() == close and main.gunner._camera.is_position_in_frustum(close.position + Vector3.UP * 0.3) and not main.car.covers(eye, -0.15), "看得到贴着车的丧尸：%s，瞄着 %s，低头 %d 度，镜头 %s" % [beside, main.gunner.aimed_at() == close, main.gunner._pitch, main.car.to_local(eye)])
		main.battle.foes.erase(close)
		close.free()
	main.gunner.look_at_point(foe.chest())
	await _frame()
	var ammo := main.state.supplies["ammo"]
	_hold_attack(true)
	await _seconds(2.0)
	_hold_attack(false)
	_check(foe.health < foe.max_health and main.state.supplies["ammo"] < ammo, "按住攻击键开火：%d / %d" % [foe.health, foe.max_health])
	# 几秒不开火，炮台自己打；按下攻击键又归人管。
	await _seconds(Gunner._IDLE_SECONDS + 0.5)
	_check(main.gunner.is_auto() and main.battle.manned_slot == "", "不开火的时候炮台自己打")
	_hold_attack(true)
	await _seconds(0.2)
	_hold_attack(false)
	_check(not main.gunner.is_auto() and main.battle.manned_slot == "gun1", "按住攻击键就接过来")
	await _tap(main.hud.button("swap"))
	_check(main.gunner.slot == "gun2", "换到下一座")
	await _tap(main.hud.button("context"))
	_check(main.flow.state == GameFlow.State.IN_CAR and main.battle.manned_slot == "", "离开炮台回到车里")
	# 每一种都打一次，不出错。霰弹的方向是随机的，站远了偶尔一发都不中，所以站近些，并把随机数定死。
	var away: Dictionary[String, float] = {"scatter": 6.0, "flamer": 8.0}
	for id: String in ["turret", "scatter", "flamer", "mortar", "tesla"]:
		main.state.build.mounted["gun1"] = id
		main.car.rebuild(main.state.build)
		main.battle.clear()
		foe = main.battle._spawn("fat", main.car.to_global(Vector3(0, 0, -away.get(id, 11.0))))
		foe.stunned = 60.0
		main.battle.visible = true
		seed(0)
		main.battle.fire_gun("gun1", foe, foe.chest(), 1.0)
		await _seconds(1.2)
		_check(foe.health < foe.max_health, "%s打得中" % Catalog.MOUNTS[id]["name"])
	main.state.build.mounted["gun1"] = "turret"
	main.car.rebuild(main.state.build)
	main.battle.clear()


## 锯木架自己放倒一棵真的树：锯片转、树没了、木头进料堆。
func _test_sawmill() -> void:
	var state := main.state
	var trees := main.world.standing_spots().filter(func(spot: ZonePlan.Spot) -> bool: return spot.prop in ["tree", "pine"] and not spot.fixed)
	trees.sort_custom(func(a: ZonePlan.Spot, b: ZonePlan.Spot) -> bool: return a.position.distance_to(main.car.position) < b.position.distance_to(main.car.position))
	var pose := state.car_pose
	state.car_pose.origin = trees[0].position + Vector3(9, 0, 0)
	state.build.materials["wood"] = 0
	state.factory.levels["sawmill"] = 8
	state.factory._resting.clear()
	var blade: Node3D = main.car.camp.rig("sawmill").get_node("Moving")
	var before := blade.basis
	for i in 20:
		await _seconds(0.5)
		if state.build.materials["wood"] > 0:
			break
	_check(state.build.materials["wood"] >= 6 and state.taken.has(trees[0].id) and not main.world.has_spot(trees[0].id), "锯木架放倒一棵树：木头 %d，%s" % [state.build.materials["wood"], state.factory.stall("sawmill", state)])
	_check(not blade.basis.is_equal_approx(before), "锯片在转")
	state.factory.levels["sawmill"] = 1
	state.car_pose = pose


## 一键展开营地：护栏挡得住丧尸，啃得开口子，高台上咬不着，开车自动收。
func _test_camp() -> void:
	var state := main.state
	var camp := main.car.camp
	_check(main.hud.button("camp") == null, "没造营地时没有按钮")
	await _menu("build")
	for track: String in ["fence", "lift", "posts", "campfire", "beacon", "spikes", "sawmill", "drill"]:
		for i in 2:
			state.gift()
		_check(await _build_item("track:" + track), "能造" + Catalog.TRACKS[track]["name"])
	state.gift()
	_check(await _build_item("mount:flamer") and not state.build.mounted.has("post1"), "车上的炮位先用")
	state.build.unmount("gun3")
	await _tap(main.hud.build_panel.button("done"))
	_check(not camp.is_out(), "看完改造界面，营地还是收着的")
	await _menu("exit")
	main.battle.clear()
	await _tap(main.hud.button("camp"))
	_check(camp.is_out() and state.flags.has("camp"), "一键展开")
	await _seconds(1.5)
	# 走路撞上护栏，走门能出去。
	main.player.teleport(main.car.to_global(Vector3(3.2, 0.05, -2.5)), 0.0, -10.0)
	_push_stick(-main.car.global_basis.z)
	await _seconds(2.0)
	_push_stick(Vector3.ZERO)
	_check(camp.covers(main.player.position), "护栏挡人")
	var gate: Camp.Section = camp._panels.filter(func(panel: Camp.Section) -> bool: return panel.gate and panel.at.x > 0.0)[0]
	main.player.teleport(main.car.transform * (gate.at - gate.outward + Vector3.UP * 0.05), 0.0, -10.0)
	_push_stick(main.car.global_basis * gate.outward)
	await _seconds(1.2)
	_push_stick(Vector3.ZERO)
	_check(not camp.covers(main.player.position), "门给自己人开")
	# 丧尸进不来，只能啃护栏。炮台先不开火。
	main.player.teleport(main.car.exit_spots()[0], 0.0, -10.0)
	var guns := state.build.mounted.duplicate()
	state.build.mounted.clear()
	state.build.take_camp("spikes")
	var foe := main.battle._spawn("walker", main.car.to_global(Vector3(3.0, 0, -9)))
	foe.alert()
	var bitten := false
	for i in 14:
		await _seconds(0.5)
		_check(not camp.covers(foe.position, -0.3), "丧尸在护栏外面")
		bitten = bitten or not state.fence.is_empty()
	_check(bitten and state.health == state.max_health(), "丧尸在啃护栏，咬不到人")
	var index := camp.nearest_panel(foe.position)
	camp.hit_panel(index, 99999.0)
	_check(not camp._panels[index].solid, "啃得穿")
	for i in 20:
		await _seconds(0.5)
		if camp.covers(foe.position):
			break
	_check(camp.covers(foe.position), "丧尸从口子钻进来")
	# 站上高台。
	main.player.teleport(camp.lift_foot(), 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud.button("context"))
	await _seconds(0.5)
	_check(main.player.is_high(), "上了高台")
	var health := state.health
	await _seconds(5.0)
	_check(state.health >= health and main.player.is_high(), "在高台上咬不着")
	await _tap(main.hud.button("context"))
	_check(not main.player.is_high(), "能下来")
	main.battle.clear()
	state.health = 50.0
	main.player.teleport(main.car.transform * (camp.spot_pose("campfire").origin + Vector3(0, 0.05, 1.2)), 0.0, 0.0)
	await _seconds(2.0)
	_check(state.health > 52.0, "火堆边慢慢回血")
	# 踩上地刺掉血。
	state.build.camp.put_usual("spikes")
	foe = main.battle._spawn("fat", main.car.to_global(Vector3(0, 0, camp.area().position.y - 0.7)))
	foe.stunned = 9.0
	await _seconds(1.2)
	_check(foe.spiked and foe.health < foe.max_health, "地刺扎得到")
	main.battle.clear()
	state.build.mounted = guns
	await _tap(main.hud.button("camp"))
	_check(not camp.is_out() and main.world.grid.is_free(main.car.to_global(Vector3(0, 0, camp.area().position.y))), "一键收起，路又通了")
	await _tap(main.hud.button("camp"))
	_check(camp.is_out(), "又展开")
	await _test_sawmill()
	main.player.teleport(main.car.exit_spots()[0], 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud.button("drive"))
	_check(main.flow.state == GameFlow.State.DRIVING and not camp.is_out(), "开车时自动收起来")
	await _tap(main.hud.button("park"))
	await _clear_camp()
	state.health = state.max_health()


## 从背包翻到装备页，武器防具都在这里。
func _open_gear() -> BagPanel:
	var panel := main.hud.bag_panel
	if not panel.visible:
		await _menu("bag")
	await _tap(panel.tab_button(BagPanel.Tab.GEAR))
	return panel


## 说明卡上写着这几个字的键，没有是 null。
func _card_button(panel: BagPanel, text: String) -> TouchButton:
	for i in 6:
		if panel.action_button(i).visible and panel.action_button(i).text == text:
			return panel.action_button(i)
	_check(false, "说明卡上有“%s”" % text)
	return null


## 装备页里的武器：照配方做一把枪，强化、拿在手上、装炮台、拆掉，都不用换页。
func _test_arms() -> void:
	var state := main.state
	_check(main.hud.button("weapon") == null, "没有合成的入口了")
	state.gift()
	state.extra_xp = Hero.LEVELS[-1]
	state.lit["bench"] = true
	while state.weapons.size() >= GameState.MAX_WEAPONS:
		state.weapons.pop_back()
	state.weapons.assign(state.weapons.filter(func(weapon: Weapon) -> bool: return weapon.kind() != "shotgun"))
	state.equipped = mini(state.equipped, state.weapons.size() - 1)
	state.gain_part("receiver", 1)
	state.gain_part("pipe", 1)
	state.hero.crystals["white"] = 20
	await _menu("gear")
	var panel := main.hud.bag_panel
	_check(panel.visible and panel._tab == BagPanel.Tab.GEAR and panel.nav_button("weapon") == null, "车里的“装备”直接打开这一页，顶上没有合成")
	for id: String in Gear.ARMOR:
		_check(panel.grid().button("armor:" + id) != null, "防具和武器在同一页：" + Gear.name_of(id))
	await _tap(panel.grid().button("gear:shotgun"))
	await _tap(panel.action_button(0))
	var gun := state.weapons[-1]
	_check(gun.kind() == "shotgun" and panel.card.title() == gun.title(), "做好以后接着就看那一把：" + panel.card.title())
	var damage := gun.gun_dps()
	await _tap(_card_button(panel, "强化"))
	_check(gun.level == 1 and gun.gun_dps() > damage, "用晶体强化")
	if state.own_weapon() != gun:
		await _tap(_card_button(panel, "拿在手上"))
	_check(state.weapon() == gun, "拿在手上")
	await _tap(_card_button(panel, "装到炮台"))
	_check(state.turret_gun() == gun and main.car.turret("gun1").has_node("Gun"), "装到炮台")
	await _tap(_card_button(panel, "从炮台取下"))
	_check(state.turret_gun() == null, "从炮台取下")
	await _tap(_card_button(panel, "装到炮台"))
	var count := state.weapons.size()
	await _tap(_card_button(panel, "拆成部件"))
	_check(state.weapons.size() == count - 1 and state.turret_gun() == null and not main.car.turret("gun1").has_node("Gun"), "拆掉后炮台恢复原样")
	_check(panel.grid().button("gear:shotgun") != null, "拆了又能照配方再做")
	await _tap(panel.nav_button("bag"))
	_check(panel.visible and panel._tab == BagPanel.Tab.BAG and main.flow.state == GameFlow.State.IN_CAR, "从顶上直接翻到背包")
	await _tap(panel.close_button())
	if state.weapons.is_empty():
		state.gain_weapon(Gear.sample("club"))
	_check(not state.weapon().is_empty(), "手上还有武器")


## 砍一下得多少在旁边蹦出来：每下一行，不并在一起，过一会儿自己没了。
func _test_gains() -> void:
	var at := main.player.position + main.player.facing() * 2.0
	main.hud.gain(at, "wood", 2, 12)
	await _seconds(0.3)
	main.hud.gain(at, "wood", 3, 15)
	main.hud.gain(at, "pipe", 1)
	await _frame()
	_check(main.hud.gains.rows() == 3, "每下一行")
	await _seconds(2.0)
	_check(main.hud.gains.rows() == 0, "过一会儿自己没了")


## 工具从格子上点一下就拿起来；走近树却拿着武器，浮动按钮变成“换斧头”，点一下换好。
func _test_tools_in_bar() -> void:
	var state := main.state
	var lit := state.lit.duplicate()
	var quick := state.quick
	state.quick = QuickBar.new()
	for id: String in ["stone", "pick"]:
		state.lit[id] = true
	state.hold(0)
	await _seconds(0.3)
	await _reveal("tool:pick")
	await _tap(main.hud.button("tool:pick"))
	_check(state.tool == "pick" and main.hud.button("tool:pick").active, "点一下镐子就拿在手上")
	await _reveal("weapon:0")
	await _tap(main.hud.button("weapon:0"))
	_check(state.tool == "" and main.hud.button("weapon:0").active, "点一下武器就换回来")
	var here := main.player.position
	await _stand_by(_nearest("tree"))
	await _seconds(0.3)
	var prompt := main.hud.ui.explore.interact_button()
	_check(prompt.visible and prompt.text.begins_with("换"), "没拿斧头时提示换：%s" % prompt.text)
	await _tap(prompt)
	await _seconds(0.3)
	_check(state.tool == "axe" and not prompt.text.begins_with("换"), "点一下就换上斧头：%s" % prompt.text)
	main.battle.clear()
	var foe := main.battle._spawn("walker", main.player.position + main.player.facing() * 6.0)
	foe.hunting = true
	await _seconds(0.1)
	_check(not prompt.text.begins_with("换"), "丧尸还远，不催人换：%s" % prompt.text)
	foe.position = main.player.position + main.player.facing() * 2.0
	await _seconds(0.1)
	_check(prompt.visible and prompt.text == "换武器", "拿着斧头，丧尸贴上来就提示换武器：%s" % prompt.text)
	await _tap(prompt)
	_check(state.tool == "" and not state.weapon().is_empty(), "点一下武器就在手上")
	main.battle.clear()
	state.hold_tool("axe")
	await _seconds(0.2)
	state.hold(1)
	state.lit = lit
	state.quick = quick
	main.player.teleport(here, 0.0, 0.0)
	await _seconds(0.3)


## 快捷栏：点一格就换武器，背包里能拖进来、拖出去，工作台点一下就开始摆。
func _test_quick_bar() -> void:
	var state := main.state
	var panel := main.hud.bag_panel
	if not main.flow.is_on_foot():
		await _menu("exit")
		await _seconds(0.5)
	for i in 3 - state.weapons.size():
		var made := Weapon.new()
		made.ids.assign(["pipe"])
		state.gain_weapon(made)
	main.battle.clear()
	await _seconds(0.3)
	for index in [1, 0, 2]:
		await _reveal("weapon:%d" % index)
		await _tap(main.hud.button("weapon:%d" % index))
		_check(state.equipped == index, "点一下就换成第 %d 把" % (index + 1))
	_check(not main.hud.button("swap").is_visible_in_tree(), "没有轮着换武器的键了")
	# 从格子上起手转视角，不能把药和吃的用掉；原地点一下松手才用。
	state.health = 50.0
	state.food = 40.0
	state.infection = 0.0
	for id: String in ["medkit", "food"]:
		state.supplies[id] = 3
	await _seconds(0.3)
	for id: String in ["medkit", "food"]:
		await _reveal("supply:" + id)
		var at := main.hud.button(id).get_global_rect().get_center()
		var yaw := main.player._yaw
		await _carry(at, at + Vector2(200, -60), 0.0)
		_check(state.supplies[id] == 3 and absf(main.player._yaw - yaw) > 5.0, "从%s格上划过去只转视角：剩 %d，转了 %.0f 度" % [id, state.supplies[id], main.player._yaw - yaw])
		_press(5, at)
		await _frame()
		_check(state.supplies[id] == 3, "按着不算：" + id)
		_drag(5, at + Vector2(6, 0), Vector2(6, 0))
		_lift(5)
		await _until_ready()
		_check(state.supplies[id] == 2, "手抖一点也算点了：%s 剩 %d" % [id, state.supplies[id]])
	# 五把武器，第五把拿在手上也进快捷栏。
	while state.weapons.size() < 5:
		var more := Weapon.new()
		more.ids.assign(["pipe"])
		state.gain_weapon(more)
	await _seconds(0.3)
	var last := state.weapons.size() - 1
	await _open_gear()
	await _tap(panel.grid().button("weapon:%d" % last))
	var owned := state.weapons.size()
	await _tap(panel.action_button(0))
	await _tap(panel.action_button(0))
	_check(state.weapons.size() == owned, "连点两下不会把刚拿起来的武器拆了")
	_check(state.equipped == last and state.quick.find(state, "weapon:%d" % last) >= 0, "拿在手上的一定在快捷栏里")
	await _tap(panel.close_button())
	await _seconds(0.3)
	_check(main.hud.button("weapon:%d" % last).active, "亮框在手上那把上")
	await _test_tools_in_bar()
	# 格子全是亲手放的：一格不动，请玩家自己点一格换。
	state.quick = QuickBar.new()
	for i in 4:
		state.quick.put(state, i, "weapon:%d" % i)
	for i in range(4, QuickBar.SIZE):
		state.quick._slots[i] = "supply:serum"
	state.equipped = 0
	await _open_gear()
	await _tap(panel.grid().button("weapon:%d" % last))
	await _tap(panel.action_button(0))
	_check(state.equipped == last and state.quick.key(state, 1) == "weapon:1" and panel._picking != "", "满了就等玩家挑一格")
	panel.show_bar_row(0)
	await _tap(panel.bar_slot(1))
	_check(state.quick.key(state, 1) == "weapon:%d" % last, "点哪格换哪格")
	state.quick = QuickBar.new()
	await _tap(panel.close_button())
	await _seconds(0.3)
	await _open_gear()
	panel.show_bar_row(0)
	var slots: Array = range(8).map(func(i: int) -> Vector2: return panel.bar_slot(i).get_global_rect().get_center())
	# 按住一会儿拎起来，拖到第八格。
	var from: Vector2 = panel.grid().button("weapon:0").global_position
	await _carry(from, slots[7], 0.4)
	_check(state.quick.key(state, 7) == "weapon:0", "从背包拖进第八格：%s" % state.quick.key(state, 7))
	await _carry(slots[7], slots[2], 0.0)
	_check(state.quick.key(state, 2) == "weapon:0", "格子之间能挪")
	await _carry(slots[2], from, 0.0)
	_check(state.quick.find(state, "weapon:0") == -1, "拖出去就拿掉")
	await _tap(panel.grid().button("weapon:0"))
	panel.show_bar_row(0)
	await _tap_at(slots[2])
	_check(state.quick.key(state, 2) == "weapon:0", "选中以后点空格子也能放")
	# 大件拎不起来。
	state.bag = ["fridge"]
	await _tap(panel.tab_button(BagPanel.Tab.BAG))
	await _carry(panel.cargo_point("junk:fridge"), slots[6], 0.4)
	_check(not state.quick.key(state, 6).begins_with("junk"), "大件放不进去")
	# 八格都满了，按“放进快捷栏”再点一格换掉。
	var spare := state.quick.key(state, 2)
	state.quick.clear(state, 2)
	for i in QuickBar.SIZE:
		if state.quick.key(state, i) == "":
			state.quick._slots[i] = "supply:serum"
	await _open_gear()
	await _tap(panel.grid().button("weapon:0"))
	var buttons := range(6).map(func(i: int) -> TouchButton: return panel.action_button(i)).filter(func(button: TouchButton) -> bool: return button.visible and button.text == "放进快捷栏")
	_check(buttons.size() == 1, "说明卡上有“放进快捷栏”")
	if not buttons.is_empty():
		await _tap(buttons[0])
		panel.show_bar_row(0)
		await _tap_at(slots[1])
		_check(state.quick.key(state, 1) == spare, "满了就点一格换掉")
	state.quick = QuickBar.new()
	await _tap(panel.close_button())
	await _frame()


## 手指按下，等一会儿，拖过去松手。
func _carry(from: Vector2, to: Vector2, wait: float) -> void:
	_press(6, from)
	await _seconds(wait)
	for i in 6:
		_drag(6, from.lerp(to, (i + 1) / 6.0), (to - from) / 6.0)
		await _frame()
	_lift(6)
	await _frame()


## 背包、储物箱和人物三页，点得开、看得见、用得了。
func _test_bag() -> void:
	var state := main.state
	var panel := main.hud.bag_panel
	state.bag = ["fridge", "fridge", "chair"]
	state.food = 40.0
	state.supplies["food"] = 2
	# 前面随便合成时可能把水管抽光了。
	state.parts["pipe"] = 2
	await _frame()
	await _tap(main.hud.button("bag"))
	_check(panel.visible and panel.cargo_point("junk:chair") != Vector2.INF and panel.grid().button("part:pipe") != null, "背包里看得到垃圾和部件")
	var hour := state.clock.hour
	await _seconds(1.0)
	_check(state.clock.hour == hour, "看背包时时间停住")
	await _tap_at(panel.cargo_point("junk:fridge"))
	_check(panel.card.title() == Props.ALL["fridge"]["name"], "点背着的一格能看说明")
	await _tap(panel.action_button(0))
	_check(state.bag.count("fridge") == 1, "能丢掉垃圾")
	await _tap(panel.grid().button("supply:food"))
	await _tap(panel.action_button(0))
	_check(state.food > 60.0 and state.supplies["food"] == 1, "能吃东西")
	await _open_gear()
	await _tap(panel.grid().button("weapon:0"))
	await _tap(panel.action_button(0))
	_check(state.equipped == 0, "能换武器")
	await _tap(panel.tab_button(BagPanel.Tab.BAG))
	var pipes: int = state.parts["pipe"]
	await _tap(panel.grid().button("part:pipe"))
	await _tap(panel.action_button(0))
	_check(state.parts.get("pipe", 0) == pipes - 1, "能把部件敲成材料")
	# 每一样都点开看看说明。分解机先停下，免得正要点的那件被它拿走。
	state.factory.paused["grinder"] = true
	for tab: int in [2, 3, 0, 1]:
		await _tap(panel.tab_button(tab))
		for tile: TileGrid.Tile in panel.grid()._tiles.duplicate():
			# 开着背包分解机也在转，排队的大件可能正好拆完。
			if panel.grid().button(tile.key) == null and tile.key.begins_with("junk:"):
				continue
			await _tap(panel.grid().button(tile.key))
			_check(panel.card.title() != "" and (panel.card.note() != "" or panel.card.title() == "还没找到") and (panel.card.picture() != null or tile.key.begins_with("weapon:")), "%s 有说明和图标" % tile.key)
	state.factory.store("toilet")
	state.factory.paused.erase("grinder")
	await _tap(panel.tab_button(1))
	await _tap(panel.grid().button("junk:toilet"))
	await _tap(panel.action_button(0))
	_check(state.factory.urgent == "toilet", "能让分解机先拆这件")
	await _tap(panel.tab_button(2))
	var level := state.hero.levels["body"]
	state.hero.crystals["white"] = 20
	await _tap(panel.grid().button("stat:body"))
	await _tap(panel.action_button(0))
	_check(state.hero.levels["body"] == level + 1, "用晶体升属性")
	var blue := state.hero.crystals["blue"]
	await _tap(panel.grid().button("crystal:white"))
	await _tap(panel.action_button(0))
	_check(state.hero.crystals["blue"] == blue + 1, "白晶合成蓝晶")
	await _tap(panel.close_button())
	_check(not panel.visible and main.flow.state == GameFlow.State.IN_CAR, "关掉背包")
	await _reach_storage()


## 车里的柜子能打开，直接看储物箱。
func _reach_storage() -> void:
	var build := main.state.build
	if not build.has("locker"):
		_fill_stock(main.state)
		build.craft("locker")
		var spot := build.suggest_anywhere("locker")
		_check(build.place("locker", spot.at, spot.turn, spot.storey), "放得下储物柜")
		main.car.rebuild(build, main.state.turret_gun())
	await _reach("locker")
	await _tap(main.hud.button("use"))
	_check(main.hud.bag_panel.visible and main.hud.bag_panel._tab == BagPanel.Tab.STORAGE, "柜子打开就是储物箱")
	await _tap(main.hud.bag_panel.close_button())


## 在装备页做防具和武器，当场穿上、强化，挨打少掉血。
func _test_gear() -> void:
	var state := main.state
	state.gift()
	state.gift()
	state.extra_xp = Hero.LEVELS[-1]
	state.weapons.assign(state.weapons.filter(func(weapon: Weapon) -> bool: return weapon.kind() != "axe"))
	while state.weapons.size() >= GameState.MAX_WEAPONS:
		state.weapons.pop_back()
	state.equipped = mini(state.equipped, state.weapons.size() - 1)
	var panel := await _open_gear()
	for id: String in ["tire_vest", "pot_helmet"]:
		await _tap(panel.grid().button("armor:" + id))
		await _tap(panel.action_button(0))
		_check(state.armor.has(id) and id in state.worn.values(), "能做，做好直接穿上：" + Gear.name_of(id))
	var before := state.weapons.size()
	await _tap(panel.grid().button("gear:axe"))
	await _tap(panel.action_button(0))
	_check(state.weapons.size() == before + 1 and state.weapons[-1].kind() == "axe", "照配方做得出一把斧子")
	await _tap(panel.grid().button("armor:pot_helmet"))
	await _tap(panel.action_button(0))
	_check(not state.worn.has("head"), "能脱下来")
	await _tap(panel.action_button(0))
	_check(state.worn.get("head") == "pot_helmet", "能再穿上")
	await _tap(panel.action_button(1))
	_check(state.armor["pot_helmet"] == 1, "能强化")
	await _tap(panel.close_button())
	state.health = state.max_health()
	state.hurt(20.0, 10.0)
	_check(state.max_health() - state.health < 17.0, "穿着防具少掉血：%.1f" % (state.max_health() - state.health))
	state.worn.clear()
	state.health = state.max_health()
	state.infection = 0.0


## 首领掉的东西：晶体能镶能取，特殊图纸做得出来，血样和抗体看得到，见过的首领上地图。
func _test_treasure() -> void:
	var state := main.state
	state.gift()
	state.gift()
	state.gems["quick"] = 1
	state.gems["pierce"] = 1
	state.antibody = 1
	state.plans["riot_maul"] = true
	while state.weapons.size() >= GameState.MAX_WEAPONS:
		state.weapons.pop_back()
	if state.weapons.is_empty():
		state.gain_weapon(Gear.sample("club"))
	state.equipped = 0
	state.weapons[0].perks.clear()
	await _menu("bag")
	var panel := main.hud.bag_panel
	await _tap(panel.grid().button("supply:antibody"))
	_check(panel.card.title() == "抗体", "旧存档的抗体在背包里看得到")
	state.felled["alpha"] = true
	panel.open(state, BagPanel.Tab.BAG, false)
	await _frame()
	await _tap(panel.grid().button("blood:alpha"))
	_check(panel.card.title() == "狼血清", "血样在背包里看得到")
	state.felled.clear()
	await _tap(panel.grid().button("gem:quick"))
	await _tap(panel.action_button(0))
	_check(state.weapons[0].gem == "quick" and state.gems["quick"] == 0, "点晶体能直接镶到手上那把")
	await _tap(panel.grid().button("weapon:0"))
	await _tap(_card_button(panel, "换晶体"))
	await _tap(panel.card.choice(panel._gems_for(state.weapons[0]).find("pierce")))
	await _tap(panel.action_button(0))
	_check(state.weapons[0].gem == "pierce" and state.gems["quick"] == 1, "能换一颗，原来那颗退回背包")
	await _tap(_card_button(panel, "换晶体"))
	await _tap(panel.action_button(0))
	_check(state.weapons[0].gem == "" and state.gems["pierce"] == 1, "能取下来")
	await _tap(panel.grid().button("gear:zero_arc"))
	_check(panel.card.title() == "还没找到" and not panel.action_button(0).visible, "没拿到的图纸不说是什么")
	await _tap(panel.grid().button("gear:riot_maul"))
	await _tap(panel.action_button(0))
	_check(state.weapons[-1].plan == "riot_maul", "照特殊图纸做得出来")
	state.met["alpha"] = true
	await _tap(panel.nav_button("map"))
	_check(main.hud.map_panel._bosses() == ["alpha"], "地图上标见过的首领，主线没提到的不标")
	await _tap(main.hud.map_panel.close_button())
	state.met.clear()
	state.gems.clear()
	state.plans.clear()
	state.antibody = 0


## 大血条开打才出现，掉血有拖尾，打完收起来；震屏关得掉。
func _test_boss_bar() -> void:
	await _menu("exit")
	var battle := main.battle
	var bar := main.hud.boss_feel.bar
	battle.clear()
	# 车上的炮台先拆下来，免得它先动手。
	var guns := main.state.build.mounted.duplicate()
	main.state.build.mounted.clear()
	var boss := battle._spawn("foreman", main.player.position + Vector3(0, 0, 6.0)) as Boss
	boss.stunned = 60.0
	await _seconds(0.3)
	_check(not bar.visible, "还没开打没有血条")
	boss.alert()
	battle.damage(boss, 300.0, Vector3.FORWARD)
	await _seconds(0.3)
	# 不是人亲手打的，首领只吃几成。
	var dealt: float = 300.0 * Bosses.ALL["foreman"]["guns"]
	_check(bar.is_open() and bar.visible and absf(bar.lost() - dealt) < 1.0, "打了一下，血条出来，后面留着这一下掉的：%.0f" % bar.lost())
	await _seconds(2.0)
	_check(bar.lost() < 1.0, "拖尾追上了")
	Comfort.shaking = false
	main.player.shake(1.0)
	_check(main.player._shake == 0.0, "震屏能关")
	Comfort.shaking = true
	battle.damage(boss, 9999999.0, Vector3.FORWARD)
	await _seconds(0.3)
	_check(not bar.is_open() and bar.visible, "打倒以后空血条留一会儿")
	await _seconds(2.5)
	_check(not bar.visible, "然后收起来")
	battle.clear()
	main.state.build.mounted.assign(guns)
	await _enter_car()


func _test_welding() -> void:
	await _menu("build")
	await _tap(main.hud.build_panel.button("weld"))
	_check(main.workshop.is_open(), "打开焊接")
	var before := main.state.build.durability()
	await _attach("car_door")
	await _tap_at(Vector2(700, 200), 3)
	for i in 5:
		await _tap(main.hud.workshop_panel.button("random"))
	_check(main.state.build.welded.pieces.size() == 6 and main.state.build.durability() > before, "车门焊到车上，耐久变高")
	await _tap(main.hud.workshop_panel._done)
	_check(main.build_mode.is_open(), "焊完回到改造界面")
	await _tap(main.hud.build_panel.button("done"))


## 加盖第二层：投材料，动工，爬梯子上去，在楼上摆东西。
func _test_storeys() -> void:
	var build := main.state.build
	await _menu("build")
	var panel := main.hud.build_panel
	await _tap(panel.tab_button(BuildMode.Tab.BODY))
	await _pick("car:5")
	_check(main.build_mode._preview != null, "升成双层前有蓝光预览")
	await _raise_car(5)
	_check(build.storeys() == 2 and build.car_level == 5, "分几次投料，升到 5 级，多出第二层")
	await _tap(panel.tab_button(BuildMode.Tab.SURVIVE))
	await _tap(panel.button("storey"))
	_check(main.car.storey() == 1 and "2" in panel.button("storey").text, "改造时能切到楼上")
	_fill_stock(main.state)
	_check(await _build_facility("sofa") and build.placed[-1].storey == 1, "楼上能摆沙发")
	var sofa := build.placed[-1]
	await _swipe(_screen_of(sofa.at + Vector3(0, 0.4, 0)), _screen_of(sofa.at + Vector3(0, 0.4, -0.8)))
	_check(sofa.storey == 1 and build.placed.has(sofa), "楼上的也能拖着搬")
	await _tap(panel.button("done"))
	_check(main.car.storey() == 1 or main.player.position.y < main.car.position.y + 1.0, "装修完人站在原来那层")
	if main.car.storey() == 1:
		main.car.set_storey(0)
	main.player.teleport(main.car.ladder_spot(), 0.0, 0.0)
	await _seconds(0.2)
	await _menu("up")
	_check(main.car.storey() == 1 and main.player.position.y > 2.0, "爬梯子上楼：%s" % main.player.position)
	for direction: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD]:
		_push_stick(direction)
		await _seconds(1.2)
		var at := main.car.to_room(main.player.position)
		_check(absf(at.x) < main.car.half_width() and absf(at.y) < 0.15 and at.z < build.room().end.z + 0.1, "在楼上走不会掉下去也不会穿墙 %s" % at)
	_push_stick(Vector3.ZERO)
	main.player.teleport(main.car.ladder_spot(), 0.0, 0.0)
	await _seconds(0.2)
	await _menu("down")
	_check(main.car.storey() == 0 and main.player.position.y < 1.5, "下楼")


## 六个大地方都去得了：房顶在，走进屋里也不藏。
func _test_zones() -> void:
	for zone in ZonePlan.ZONES.size():
		var middle := WorldMap.origin(WorldMap.zone_index(zone))
		var name: String = ZonePlan.ZONES[zone]["name"]
		await _park_at(middle)
		var cell := main.world.cell_at(middle)
		_check(not cell.roofs.is_empty(), name + "有房顶")
		_check(main.world.grid.is_free(middle + Vector3(3, 0, 3)), name + "的停车处是空的")
		await _menu("exit")
		main.battle.clear()
		for i in cell.roofs.size():
			var box := cell.plan.roofs[i].pose * cell.plan.roofs[i].box
			var under := box.get_center() * Vector3(1, 0, 1)
			if box.position.y > 3.4 or not main.world.grid.is_free(under):
				continue
			main.player.teleport(under, 0.0, 0.0)
			await _frame()
			await _frame()
			_check(cell.roofs[i].visible and main.player.shelter != null, "%s第 %d 个房顶，走进去头上还有顶" % [name, i])
		main.player.teleport(middle + Vector3(3, 0, 3), 0.0, 0.0)
		await _seconds(0.2)
		_check(cell.roofs.any(func(roof: MeshInstance3D) -> bool: return roof.visible), name + "走出来房顶还在")
		await _enter_car()
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))


## 时间拨到快天黑，等它自己黑下来。
func _wait_dusk() -> void:
	main.state.clock.hour = DayClock.DUSK - 0.05
	await _seconds(3.0)
	_check(main.state.clock.is_night(), "天自己黑了")


## 人在车里过夜，车被拆烂：丢一些材料，但不会丢车。
func _test_wrecked() -> void:
	_fill_stock(main.state)
	var scrap := main.state.build.materials["scrap"]
	var parts := main.state.part_count()
	await _wait_dusk()
	main.state.supplies["ammo"] = 0
	# 头一波哪一刻到，每晚差着几秒。
	var end := clock + 75.0
	while clock < end and main.battle.raiders_left() == 0:
		await _seconds(0.5)
	_check(main.battle.raiders_left() > 0, "尸潮冲着车来")
	main.state.car_health = 1.0
	main.battle.car_bitten(main.battle._spawn("brute", main.car.position + Vector3(0, 0, 9)), 5.0)
	await _until_ready()
	_check(main.flow.state == GameFlow.State.IN_CAR and main.hud.is_dialog_open(), "车被拆烂会告诉玩家")
	var why: String = main.hud.ui.event_popup.get_node("%Text").text
	_check(main.state.guard.culprit() != "" and main.state.guard.culprit() in why, "说得出为什么输：" + why)
	await _close_dialogs()
	_check(not main.battle.is_night() and main.state.build.materials["scrap"] < scrap and main.state.part_count() == parts \
		and main.state.build.welded.pieces.size() == 6 and main.state.nights == 0, "丢了一些材料，部件和车都在")
	# 接着又输一夜：东西不再丢，门口多一只箱子，走过去开，开过就没了。
	scrap = main.state.build.materials["scrap"]
	await _wait_dusk()
	main.state.car_health = 1.0
	main.battle.car_bitten(main.battle._spawn("brute", main.car.position + Vector3(0, 0, 9)), 5.0)
	await _until_ready()
	why = main.hud.ui.event_popup.get_node("%Text").text
	_check("东西都还在" in why and not "箱子" in why, "说清楚没再丢东西，也不提箱子：" + why)
	await _close_dialogs()
	_check(main.state.build.materials["scrap"] >= scrap and main.has_node("Relief"), "连输第二夜不丢材料，门口有箱子")
	await _menu("exit")
	main.battle.clear()
	var gap := main._flat_distance(main.player.position, main.state.relief)
	_check(gap < 6.0 and main._context_text() == "上车", "箱子就在门口，不挡着上车：%.1f 米，%s" % [gap, main._context_text()])
	main.player.teleport(main.state.relief + Vector3(0.9, 0, 0), 0.0, 0.0)
	await _seconds(0.2)
	var ammo: int = main.state.supplies["ammo"]
	await _tap(main.hud.button("context"))
	_check(main.state.supplies["ammo"] == ammo + int(main.state.relief_box()["ammo"]) and main.hud.is_dialog_open() and not main.has_node("Relief"), "打开箱子拿到弹药，箱子就没了")
	await _close_dialogs()
	main.state.beaten = 0
	await _enter_car()
	main.state.supplies["ammo"] = 200


## 换个地方停车过夜，丧尸围着车来，天亮就散。
func _test_night() -> void:
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)) + Vector3(0, 0, -45), 0.6)
	main.state.car_health = main.state.build.durability()
	await _menu("exit")
	var by_day := main.battle.foes.size()
	await _wait_dusk()
	# 炮台先卸下来，丧尸才走得到跟前。光清空弹药不够：电弧塔不用弹药，打死的丧尸也会掉弹药。
	var guns := main.state.build.mounted.duplicate()
	main.state.build.mounted.clear()
	var nearest := INF
	var raiders := 0
	# 每帧都量：走到车边的可能不到一秒就被打死了。
	var end := clock + 60.0
	while clock < end and not (nearest < 3.0 and main.state.waves_done > 0):
		await _frame()
		main.state.health = 100.0
		main.state.infection = 0.0
		main.state.car_health = main.state.build.durability()
		raiders = maxi(raiders, main.battle.raiders_left())
		for foe in main.battle.foes:
			nearest = minf(nearest, main.car.distance_to(foe.position))
	_check(raiders >= 2 and main.battle.foes.size() > by_day * 0.5, "尸潮来了 %d 只" % raiders)
	_check(nearest < 3.0, "丧尸走得到车边：%.1f 米" % nearest)
	main.state.build.mounted = guns
	var crystals: int = main.state.hero.crystals.values().reduce(func(a: int, b: int) -> int: return a + b)
	for foe in main.battle.foes.duplicate():
		main.battle.damage(foe, 9999.0, Vector3.ZERO)
	await _seconds(1.0)
	_check(main.state.hero.crystals.values().reduce(func(a: int, b: int) -> int: return a + b) > crystals, "打死会掉晶体")
	main.state.health = 100.0
	main.state.supplies["ammo"] = 200
	main.state.clock.hour = DayClock.DAWN - 0.05
	await _seconds(2.0)
	_check(main.state.nights == 1 and not main.battle.is_night() and main.battle.raiders_left() == 0, "天亮了，撑过一夜")
	await _close_dialogs()
	main.battle.clear()
	await _enter_car()


## 第 5 到 7 夜的来法：两边夹、酸堵炮台、大个子的脚步，都不弹字。
func _test_night_kinds() -> void:
	var state := main.state
	var before := [state.threat, state.build.car_level, state.clock.day, state.car_health]
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))
	state.build.car_level = 5
	var guns := state.build.mounted.duplicate()

	state.build.mounted.clear()
	await _start_kind(2)
	_check(await _wait_for(func() -> bool: return main.dread._eyes.visible, 30.0), "两头夹：眼睛亮了")
	var side := main.battle.wave_side(1)
	var near := func(at: Vector3, way: float) -> bool:
		var gap := at - main.car.position
		return absf(angle_difference(atan2(gap.z, gap.x), way)) < 1.0
	var here := main.dread._pairs.filter(func(pair: Dictionary) -> bool: return near.call(pair["at"], side)).size()
	_check(here * 2 == main.dread._pairs.size() - main.dread._pairs.size() % 2 or here * 2 == main.dread._pairs.size() + 1, "眼睛一半在这边、一半在对面：%d / %d" % [here, main.dread._pairs.size()])
	_check(await _wait_for(func() -> bool: return state.waves_done == 2 and main.battle._to_spawn.is_empty(), 40.0), "两头夹：来了")
	var came := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("wave"))
	var ours := came.filter(func(foe: Zombie) -> bool: return near.call(foe.position, side)).size()
	var theirs := came.filter(func(foe: Zombie) -> bool: return near.call(foe.position, side + PI)).size()
	_check(came.size() >= 4 and ours >= 2 and theirs >= 2, "两边各来一半：%d 和 %d，一共 %d" % [ours, theirs, came.size()])
	state.build.mounted = guns

	await _start_kind(3)
	var slot: String = state.build.armed_slots()[0]
	var head := main.car.turret(slot)
	var spitter := main.battle._spawn("spitter", main.car.position + main.car.basis.x * 8.0)
	spitter.stunned = 60.0
	var edge := main.car.nearest_point(head.global_position + main.car.basis.x * 6.0)
	main.battle.spit(spitter, edge, 1.0)
	await _seconds(1.0)
	_check(not main.battle.is_jammed(slot), "路过的吐酸者堵不住炮台")
	spitter.set_meta("sticky", true)
	main.battle.spit(spitter, edge, 1.0)
	await _seconds(1.2)
	var stuck := state.build.armed_slots().filter(main.battle.is_jammed)
	_check(stuck.size() == 1 and not main.battle.gun_ready(stuck[0]), "酸落在车边，最近的一座炮台哑火：%s" % [stuck])
	if not stuck.is_empty():
		head = main.car.turret(stuck[0])
		_check(head.rotation.x < -0.3 and main.dread._jams.has(stuck[0]), "炮头垂下来冒烟：%.2f %s" % [head.rotation.x, main.dread._jams.keys()])
		main.battle.spit(spitter, edge, 1.0)
		await _seconds(1.0)
		_check(main.battle._jam_left[stuck[0]] < Battle._JAM_SECONDS - 1.0, "堵着的再挨一口不重算")
		await _seconds(5.0)
		_check(not main.battle.is_jammed(stuck[0]) and absf(head.rotation.x) < 0.05 and main.dread._jams.is_empty(), "过几秒通了，炮头弹回来：%.2f" % head.rotation.x)
	main.battle.spit(spitter, edge, 1.0)
	await _seconds(1.0)
	main.battle.end_night()
	_check(state.build.armed_slots().all(func(gun: String) -> bool: return not main.battle.is_jammed(gun)), "天亮了炮台都通")

	state.build.mounted.clear()
	await _start_kind(4)
	_check(await _wait_for(func() -> bool: return main.dread._eyes.visible, 30.0), "大个子：眼睛亮了")
	_check(main.dread._pairs.size() == 1 and main.dread._pairs[0]["at"].y > main.car.position.y + 2.0 and not main.dread._cues.has("howl"), "只有一双又高又大的眼睛，不嚎")
	main.battle._to_spawn.assign(["brute"])
	await _seconds(1.0)
	var giants := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.kind == "brute" and foe.has_meta("wave"))
	_check(giants.size() == 1 and absf(giants[0].max_health - Foes.ALL["brute"]["health"] * Foes.toughness(state.danger()) * 0.5) < 1.0, "这一夜巨尸的血减半：%s" % [giants.map(func(foe: Zombie) -> float: return foe.max_health)])
	for giant: Zombie in giants:
		main.battle._remove(giant)
	var steps := [0]
	var count := func(_strength: float) -> void: steps[0] += 1
	main.battle.stomped.connect(count)
	var brute := main.battle._spawn("brute", main.car.position + main.car.basis.x * 9.0)
	brute.alert()
	await _seconds(3.0)
	main.battle.stomped.disconnect(count)
	_check(steps[0] >= 2, "巨尸走近，一脚一脚地震：%d 下" % steps[0])
	state.build.mounted = guns

	main.battle.clear()
	main.battle.end_night()
	state.threat = before[0]
	state.build.car_level = before[1]
	state.clock.day = before[2]
	state.car_health = before[3]
	state.waves_done = 0
	state.health = 100.0


func _wait_for(done: Callable, seconds: float) -> bool:
	var end := clock + seconds
	while clock < end and not done.call():
		await _frame()
	return done.call()


## 从 threat 那一夜第二波来之前半分钟开始。
func _start_kind(threat: int) -> void:
	main.battle.clear()
	main.battle.end_night()
	main.dread.reset()
	main.state.clock.day = 40 + threat
	main.state.clock.hour = DayClock.DUSK
	main.state.waves_done = 1
	main.state.threat = threat
	main.state.car_health = main.state.build.durability()
	main.battle.start_night()
	main.state.clock.hour = DayClock.DUSK + (main.battle._wave_time(1) - 30.0 / DayClock.NIGHT_SECONDS) * 11.0
	await _frame()


## 躺下睡觉，时间过得快；车挨打会惊醒。
## 尸潮来之前先有动静：虫子不叫了，那边亮起眼睛，来的也是那一边。挨砸时车身歪、灯闪，屏幕上不弹字。
func _test_dread() -> void:
	var state := main.state
	await _park_at(WorldMap.origin(WorldMap.zone_index(0)))
	var leads: Array[float] = []
	for day: int in [31, 32, 33]:
		main.battle.clear()
		main.battle.end_night()
		main.dread.reset()
		state.clock.day = day
		state.clock.hour = DayClock.DUSK
		state.waves_done = 1
		state.threat = maxi(1, state.threat)
		main.battle.start_night()
		state.clock.hour = DayClock.DUSK + (main.battle._wave_time(1) - 30.0 / DayClock.NIGHT_SECONDS) * 11.0
		await _seconds(0.5)
		_check(not main.dread.is_quiet(), "离尸潮还有半分钟，虫子还在叫")
		var lead := 0.0
		var eyes := false
		while state.waves_done == 1:
			await _frame()
			lead += FRAME if main.dread.is_quiet() else 0.0
			eyes = eyes or main.dread._eyes.visible
		leads.append(lead)
		_check(eyes, "黑暗里亮起眼睛")
		await _seconds(5.0)
		var side := main.battle.wave_side(1)
		var raiders := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("wave"))
		var same := raiders.filter(func(foe: Zombie) -> bool:
			var way := foe.position - main.car.position
			return absf(angle_difference(atan2(way.z, way.x), side)) < 1.2).size()
		_check(raiders.size() > 1 and same * 2 >= raiders.size(), "大半从那一边来：%d / %d，第 %d 天，那边 %.1f，来的 %s" % [same, raiders.size(), day, side, raiders.map(func(foe: Zombie) -> Vector3: return (foe.position - main.car.position).round())])
	_check(leads.min() > 5.0 and leads.max() < 28.0 and leads.max() - leads.min() > 1.5, "每晚提前多久不一样：%s" % [leads])
	main.battle.clear()
	var foe := main.battle._spawn("fat", main.car.position + main.car.basis.x * 3.0)
	foe.stunned = 60.0
	main.battle.car_bitten(foe, 8.0)
	await _frame()
	await _frame()
	await _frame()
	_check(main.dread.tilt.y > 0.2, "右边挨砸，车身往左歪：%s" % main.dread.tilt)
	await _seconds(3.0)
	_check(main.dread.tilt == Vector2.ZERO and main.car._exterior.basis.is_equal_approx(Basis.IDENTITY), "晃几下就停稳")
	_check(main.dread.wound() == 0.0 and not main.dread._smoke.emitting, "车好好的不冒烟")
	state.car_health = state.build.durability() * 0.1
	await _frame()
	_check(main.dread.wound() > 0.7 and main.dread._smoke.emitting and main.dread._sparks.emitting, "车快烂时冒烟掉火星")
	main.battle.clear()
	state.clock.day = 1
	state.waves_done = 0
	state.car_health = state.build.durability()


## 守到一半退出去再进来，没打完的那几只还会来。
func _test_reload_in_wave() -> void:
	var state := main.state
	state.clock.hour = DayClock.DUSK + 1.0
	state.waves_done = 1
	main.battle.clear()
	main.battle.start_night()
	main.battle._to_spawn = ["walker", "runner", "fat"]
	await _seconds(1.0)
	main._save()
	var left := main.battle.wave_left().size()
	_check(left == 3, "场上和没到的一共 %d 只" % left)
	main._use_state(GameState.from_dict(SaveFile.new(TEST_SAVE).read()))
	await _until_ready()
	await _seconds(4.0)
	_check(main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("wave")).size() == 3, "读档以后那三只又来了")
	main.battle.clear()
	main.state.waves_done = 0
	main._save()
	_check(GameState.from_dict(SaveFile.new(TEST_SAVE).read()).wave_left.is_empty(), "打完了存档里也没有")


func _test_sleep() -> void:
	await _reach("bed")
	await _tap(main.hud.button("use"))
	var hour := main.state.clock.hour
	await _seconds(6.0)
	var slept := main.state.clock.hour - hour
	_check(slept > 1.0, "睡六秒过了 %.1f 小时" % slept)
	main.state.car_health -= 10.0
	await _seconds(0.2)
	_check(not main.player.is_resting(), "车被砸就惊醒")


## 在地图上点农场，车沿着马路自己开，人在车里随便走；中途能接过方向盘，也能叫停。
func _test_cruise() -> void:
	var state := main.state
	state.fuel = state.build.tank()
	var farm := WorldMap.origin(WorldMap.zone_index(1))
	await _menu("map")
	await _tap_at(main.hud.map_panel.screen_point(farm))
	await _tap(main.hud.map_panel.go_button())
	_check(main.flow.state == GameFlow.State.CRUISING and main.driver.is_auto() and not main.player.is_outside(), "开去农场，人在车里")
	await _seconds(4.0)
	_check(main.driver.speed > 5.0, "车在走：%.1f" % main.driver.speed)
	await _test_walk_inside_van()
	var went := main.driver.travelled
	await _tap(main.hud.button("park"))
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.driver.active, "能叫停")
	await _menu("exit")
	_check(main.flow.is_on_foot(), "停在路上能下车")
	await _enter_car()
	await _menu("drive")
	_check(went > 20.0 and main.flow.state == GameFlow.State.DRIVING and state.pin != Vector3.INF, "接着自己开，标记还在")
	await _menu("auto")
	_check(main.flow.state == GameFlow.State.CRUISING and not main.player.is_outside(), "换成自动巡航，人坐回车里")
	var began := clock
	while main.flow.state == GameFlow.State.CRUISING and clock - began < 200.0:
		await _frame()
		if main.battle.foes.size() > 40:
			main.battle.clear()
	await _until_ready()
	_check(main.flow.state == GameFlow.State.IN_CAR and main.car.position.distance_to(farm) < 25.0, "%d 秒开到农场 %s" % [clock - began, main.car.position])
	_check(state.car_pose.origin.is_equal_approx(main.car.position) and state.seen.has(WorldMap.zone_index(1)), "停在哪里记得住")


## 走进屋里头上有顶，镜头留在顶底下，不穿墙；出来恢复原样。
func _test_ceiling() -> void:
	var player := main.player
	var barn: ZonePlan.Roof = main.world.cell_at(player.position).plan.roofs.filter(func(roof: ZonePlan.Roof) -> bool: return roof.closed)[0]
	var camera := main.get_viewport().get_camera_3d()
	for pitch: float in [-60.0, 0.0, 38.0]:
		for turn in 4:
			player.teleport(barn.pose * Vector3(0, 0.05, barn.box.get_center().z), turn * 90.0 + 20.0, pitch)
			await _seconds(0.9)
			var eye := camera.global_position
			_check(barn.covers(eye) and eye.y > 0.2 and main.world.cell_at(eye).roofs.any(func(roof: MeshInstance3D) -> bool: return roof.visible and roof.transform == barn.pose),
				"镜头跟进屋里，抬头有顶：%s" % eye)
	player.teleport(barn.pose * Vector3(0, 0.05, 9.0), 0.0, 0.0)
	await _seconds(1.0)
	_check(player.shelter == null and camera.global_position.distance_to(player.position) > 3.0, "走出来镜头又拉远")


func _test_infection() -> void:
	await _menu("exit")
	main.state.hurt(1.0, 100.0)
	await _frame()
	await _frame()
	_check(main.hud.is_dialog_open() and main.hud.dialog_text(0) == "用手上的材料赶做一支血清", "感染满了要做选择，有材料还能赶做血清")
	await _dialog(1)
	_check(main.state.is_zombie, "变成丧尸")
	await _frame()
	main.player.teleport(WorldMap.LANDMARKS["lin"] + Vector3(-1.2, 0, 0), 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud.button("context"))
	_check(not main.state.flags.has("met_lin"), "丧尸不能和林婶说话")
	# 站在丧尸旁边也没事，打了它才会还手。
	var foe := main.battle._spawn("walker", main.player.position + Vector3(0, 0, 1.0))
	var health := main.state.health
	await _seconds(4.0)
	_check(is_equal_approx(main.state.health, health), "丧尸不理同类")
	foe.provoke()
	foe.position = main.player.position + Vector3(0, 0, 0.9)
	await _seconds(3.0)
	_check(main.state.health < health, "打了它会还手")
	main.battle.clear()
	main.state.supplies["serum"] = 1
	# 状态栏隔 0.15 秒才刷新一次。
	await _seconds(0.3)
	await _tap(main.hud.button("serum"))
	_check(not main.state.is_zombie and main.state.infection == 0.0, "血清变回人")
	await _tap(main.hud.button("context"))
	_check(main.state.flags.has("met_lin"), "变回人就能和林婶说话")
	await _close_dialogs()


## 跳起来大半秒落地，跳得过地上的酸水；在车里和半空中跳不了。翻得过矮篱笆，翻不过高墙和营地护栏。
func _test_jump() -> void:
	if not main.flow.is_on_foot():
		await _menu("exit")
	var me := main.player
	await _seconds(0.3)
	var ground := me.position.y
	main._on_action("jump")
	_check(me.is_airborne(), "跳得起来")
	var top := 0.0
	var end := clock + 2.0
	while me.is_airborne() and clock < end:
		top = maxf(top, me.model.position.y)
		_check(not me.jump(), "半空中不能再跳")
		_check(absf(me.position.y - ground) < 0.1, "碰撞还贴着地")
		await _frame()
	_check(top > 0.6 and top < 1.0 and not me.is_airborne() and me.model.position.y == 0.0, "跳了 %.2f 米高，落回地面" % top)
	# 在空地上立一道墙，换几种高矮和厚薄，站着跳、跑着跳都试。
	var home := me.position
	var spot := WorldMap.origin(WorldMap.zone_index(0)) + Vector3(0, 0.05, 22)
	var body := StaticBody3D.new()
	main.add_child(body)
	for wall: Array in [[1.0, 0.12, 1, true], [1.1, 0.14, 1, true], [0.8, 1.0, 1, true], [1.5, 0.12, 1, false], [3.0, 0.3, 1, false], [1.8, 0.16, Camp.LAYER, false], [1.0, 6.0, 1, false]]:
		body.collision_layer = wall[2]
		var block := Shapes.add_blocker(body, spot + Vector3(0, wall[0] * 0.5, -2.0 - wall[1] * 0.5), Vector3(8, wall[0], wall[1]))
		for running: bool in [false, true]:
			me.teleport(spot + Vector3(0, 0, -1.6 if not running else 1.0), 0.0, -10.0)
			await _seconds(0.3)
			if running:
				_push_stick(Vector3.FORWARD)
				await _seconds(0.35)
			main._on_action("jump")
			await _seconds(0.15)
			end = clock + 2.0
			while me.is_airborne() and clock < end:
				await _frame()
			_push_stick(Vector3.ZERO)
			await _seconds(0.2)
			var over: bool = me.position.z < spot.z - 2.0 - wall[1]
			_check(over == wall[3], "%s跳 %.1f 米高、%.1f 米厚的%s" % ["跑着" if running else "站着", wall[0], wall[1], "翻得过" if wall[3] else "翻不过"])
			_check(not me._is_blocked(me.position + Vector3.UP * 0.02) and absf(me.position.y - spot.y) < 0.2, "落在空地上，没卡住")
		block.free()
	# 被挤到树干上贴着站了一会儿，照样走得开。
	body.collision_layer = 1
	for deep: float in [0.0, 0.002, 0.01]:
		var post := Shapes.add_blocker(body, spot + Vector3(-0.2514, 1.5, 0.5493 - deep), Vector3(0.5, 3, 0.5))
		for way: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
			me.teleport(spot, 0.0, -10.0)
			await _seconds(0.3)
			var stood := me.position
			_push_stick(way)
			await _seconds(0.5)
			_push_stick(Vector3.ZERO)
			_check(me.position.distance_to(stood) > 1.0, "贴着树干也走得开：%.2f 米" % me.position.distance_to(stood))
		post.free()
	# 坡上的篱笆，上坡下坡都翻得过。
	var slope := _gentle_slope()
	_check(slope != Vector3.INF, "找得到一片缓坡")
	if slope != Vector3.INF:
		var block := Shapes.add_blocker(body, slope + Vector3.UP * 0.2, Vector3(8, 1.6, 0.12))
		for way: float in [-1.0, 1.0]:
			var start := slope + Vector3(0, 0, -way * 0.6)
			start.y = main.world.height(start) + 0.1
			me.teleport(start, 0.0 if way < 0.0 else 180.0, -10.0)
			await _seconds(0.3)
			main._on_action("jump")
			await _seconds(1.2)
			_check((me.position.z - slope.z) * way > 0.2, "%s翻得过篱笆" % ("上坡" if main.world.height(me.position) > main.world.height(start) else "下坡"))
			_check(absf(me.position.y - main.world.height(me.position)) < 0.25, "落在坡面上")
		block.free()
	body.free()
	me.teleport(home, 0.0, -10.0)
	await _seconds(0.3)
	await _enter_car()
	main._on_action("jump")
	_check(not me.is_airborne(), "车里跳不了")


## 附近一片十来度的缓坡，前后都空着，朝南北倾斜。
func _gentle_slope() -> Vector3:
	for cell in main.world.cells():
		var area := WorldMap.area(cell.index)
		for x in range(int(area.position.x) + 6, int(area.end.x) - 6, 3):
			for z in range(int(area.position.y) + 6, int(area.end.y) - 6, 3):
				var at := Vector3(x, 0, z)
				var rise := func(way: Vector3) -> float: return main.world.height(at + way) - main.world.height(at - way)
				var tilt := absf(rise.call(Vector3(0, 0, 2.0)))
				if tilt < 0.6 or tilt > 1.4 or absf(rise.call(Vector3(4.0, 0, 0))) > 0.6:
					continue
				at.y = main.world.height(at)
				var clear := range(-4, 5).all(func(i: int) -> bool:
					var spot := at + Vector3(0, 0, i * 0.5)
					spot.y = main.world.height(spot) + 0.2
					return not main.player._is_blocked(spot))
				if clear and Water.depth(Vector2(x, z)) < -3.0:
					return at
	return Vector3.INF

## 有本事的丧尸：吐酸、尖叫、砸地、扑人、炸开，都真的会用，也不会出错。
func _test_foe_skills() -> void:
	await _menu("exit")
	main.battle.clear()
	# 车上的炮台先歇着，不然丧尸还没走近就没了。
	var guns := main.state.build.mounted.duplicate()
	main.state.build.mounted.clear()
	for kind in Foes.ALL:
		var foe := main.battle._spawn(kind, main.player.position + Vector3(0, 0, 5.0))
		foe.alert()
		var hurt := false
		for i in 60:
			main.state.health = main.state.max_health()
			main.state.infection = 0.0
			await _seconds(0.2)
			if main.state.infection > 0.0:
				hurt = true
			if hurt or main.flow.state != GameFlow.State.EXPLORING:
				break
		if kind != "bomber" and kind != "screamer":
			_check(hurt, "%s伤得到人" % Foes.ALL[kind]["name"])
		main.battle.damage(foe, 99999.0, Vector3.ZERO)
		await _seconds(1.0)
		main.battle.clear()
	main.state.build.mounted = guns
	main.state.health = main.state.max_health()
	main.state.infection = 0.0
	await _close_dialogs()
	await _enter_car()


func _test_faint() -> void:
	if not main.flow.is_on_foot():
		await _menu("exit")
	var fell := main.player.position
	main.state.bag = ["chair", "chair"]
	main._keep_bag = true
	var foe := main.battle._spawn("walker", main.player.position + Vector3(0, 0, 1.0))
	main.state.health = 1.0
	main.battle.player_bitten(foe, 5.0, 0.0)
	await _until_ready()
	_check(main.flow.state == GameFlow.State.IN_CAR and main.state.health > 30.0 and main.state.clock.hour > 9.5 and main.hud.is_dialog_open(), "昏倒后在车里醒来")
	await _close_dialogs()
	_check(main.state.bag.is_empty() and main.has_node("DroppedBag"), "背包掉在倒下的地方")
	await _menu("exit")
	main.battle.clear()
	main.player.teleport(fell, 0.0, 0.0)
	await _seconds(0.2)
	main._keep_bag = true
	await _tap(main.hud.button("context"))
	_check(main.state.dropped.is_empty() and not main.has_node("DroppedBag"), "走回去捡得到")
	main.state.bag.clear()
	await _enter_car()


## 丧尸刚倒下就弹出对话框，模型释放以后再继续，不能崩溃。
## 最后一夜人倒下了，拖到天亮也不算守住；醒着守到天亮才有结局，之后照样能进改造。
func _test_faint_at_last_dawn() -> void:
	var state := main.state
	if main.flow.is_on_foot():
		await _enter_car()
	await _menu("exit")
	await _until_ready()
	state.siege = true
	state.clock.hour = 5.0
	main._on_player_down()
	await _until_ready()
	_check(not state.clock.is_night() and not state.flags.has("vaccine") and not state.siege and state.siege_losses == 1 and main.hud.is_dialog_open(), "昏着的时候天亮，不算守住")
	await _dialog()
	await _frame()
	_check(not main.hud.is_dialog_open(), "没有结局")
	# 离开研究所：先提醒，过一会儿合成机就停。
	await _menu("exit")
	await _until_ready()
	state.clock.hour = 1.0
	state.siege = true
	await _seconds(2.0)
	_check(state.siege, "刚离开研究所还来得及回去")
	await _seconds(main._LEAVE_SECONDS)
	_check(not state.siege and not state.flags.has("vaccine") and state.siege_losses == 1, "一直不回来，合成机就停了，也不算输过")
	main.battle.clear()
	await _enter_car()
	state.siege = true
	state.felled.erase("zero")
	state.gems.erase("zap")
	await _frame()
	var zero := main.battle._spawn("zero", main.car.position + Vector3(20, 0, 0))
	state.clock.hour = DayClock.DAWN - 0.02
	var end := clock + 8.0
	while clock < end and not state.flags.has("vaccine"):
		await _frame()
	_check(state.flags.has("vaccine"), "守到天亮才有疫苗")
	_check(state.felled.has("zero") and state.plans.has("zero_arc") and state.gems.get("zap", 0) == 1 and not main.battle.foes.has(zero) and not zero.alive, "零号没打倒，守赢了也倒下，东西照给")
	await _seconds(main._FALL_SECONDS)
	await _until_ready()
	await _frame()
	_check(main.hud.is_dialog_open(), "接着是结局")
	await _dialog()
	await _frame()
	_check(not main.hud.is_dialog_open() and main.flow.state == GameFlow.State.IN_CAR, "看完结局坐在车里")
	await _menu("build")
	_check(main.flow.state == GameFlow.State.BUILDING, "之后还能进改造")
	await _tap(main.hud.build_panel.button("done"))
	state.flags.erase("vaccine")


func _test_dead_foe_while_paused() -> void:
	await _menu("exit")
	var foe := main.battle._spawn("walker", main.player.position + Vector3(2, 0, 0))
	main.battle.damage(foe, 9999.0, Vector3.ZERO)
	main.hud.show_dialog("停一下", "", [["继续", func() -> void: pass]])
	await _seconds(4.0)
	await _dialog()
	await _seconds(0.5)
	_check(not is_instance_valid(foe) and main.battle.foes.all(is_instance_valid), "倒下的丧尸不留在名单里")
	await _enter_car()


func _test_reopen_game() -> void:
	var before := main.state.to_dict().duplicate(true)
	var place := main.car.position
	await _start_game(true)
	_check(main.hud.dialog_text(0) == "继续", "再打开能继续")
	await _dialog()
	_check(main.state.build.body == "van" and main.car.position.distance_to(place) < 0.1 and main.state.build.placed.size() == before["car"]["placed"].size() \
		and main.state.salvaged == int(before["salvaged"]), "进度都在")
	await _test_reopen_at_shop()
	# 退到重新开始，要多确认一次。
	await _start_game(true)
	await _dialog(1)
	await _dialog(0)
	_check(main.state.build.body == "van" and main.hud.is_dialog_open(), "反悔不会丢进度")
	await _dialog(1)
	await _dialog(1)
	_check(main.flow.is_on_foot() and main.state.build.stage == CarBuild.Stage.PARTS, "重新开始")


## 在铺子旁边存的档：格子比铺子先摆好，工作台也得照样挡路。
func _test_reopen_at_shop() -> void:
	var kept := main.state.to_dict().duplicate(true)
	var state := GameState.from_dict(kept)
	state.build.homestead.place("bench", Shop.at("bench"), 0.0)
	var near := Shop.at("piles")
	var saved := state.to_dict()
	saved["foot"] = [near.x, near.z]
	SaveFile.new(TEST_SAVE).write(saved)
	await _start_game()
	var bench: Vector3 = main.shop._stations["bench"].position
	_check(main.shop._solids.has("bench") and is_instance_valid(main.shop._solids["bench"]) and not main.world.grid.is_free(bench), "在铺子旁边读档，工作台还挡路")
	SaveFile.new(TEST_SAVE).write(kept)
