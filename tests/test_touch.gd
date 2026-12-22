extends "res://tests/game_test.gd"
## 用手指把每个界面点一遍，再检查守夜失败、昏倒、变丧尸和重开游戏。


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	await _test_first_steps()
	await _test_two_fingers()
	await _test_change_body()
	await _test_place_furniture()
	await _test_walk_inside_van()
	await _test_workshop()
	await _test_welding()
	await _test_map_limits()
	await _test_lost_night()
	await _test_won_night()
	await _test_cruise()
	await _test_infection()
	await _test_faint()
	await _test_reopen_game()
	_stop_game()


func _test_first_steps() -> void:
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "开局坐在出租车里")
	var seat := main.player.position
	_push_stick(Vector3.FORWARD)
	await _seconds(1.0)
	_push_stick(Vector3.ZERO)
	_check(main.player.position.distance_to(seat) < 0.05, "出租车里只能坐着")
	for i in 6:
		await _menu("exit")
		_check(main.player.is_outside() and main.player.position.y > -0.1, "能下车，不会掉到地下")
		await _enter_car()
		_check(main.flow.state == GameFlow.State.IN_CAR, "能上车")


## 走到车边按“上车”。
func _enter_car() -> void:
	main.player.teleport(main.car.exit_spots()[0], 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud._context)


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

	# 拆到一半走开会停手，站住才能拆完。
	await _stand_by(spot)
	await _tap(main.hud._context)
	_check(main._salvaging == spot, "按一下就开始拆")
	await _seconds(0.3)
	_push_stick(Vector3.FORWARD)
	await _seconds(0.2)
	_push_stick(Vector3.ZERO)
	_check(main._salvaging < 0 and not main.state.taken[0].has(spot), "走开就停手")
	await _stand_by(spot)
	var parts := main.state.parts.size()
	await _tap(main.hud._context)
	await _seconds(4.0)
	_check(main.state.taken[0].has(spot) and main.state.parts.size() > parts, "拆完拿到部件")
	_check(main.world.nearest_spot(main.player.position) != spot, "拆掉的东西消失了")
	await _enter_car()


func _nearest(prop: String) -> int:
	var best := -1
	var best_distance := INF
	for id in main.world._models:
		var spot := main.world.plan.spots[id]
		if spot.prop == prop and spot.position.length() < best_distance:
			best = id
			best_distance = spot.position.length()
	return best


## 站到一件东西旁边，并且最近的就是它。
func _stand_by(id: int) -> void:
	var at := main.world.plan.spots[id].position
	for angle in 16:
		for far: float in [0.9, 1.3, 1.8]:
			var place := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * angle / 16.0) * far
			if main.world.grid.is_free(place) and main.world.nearest_spot(place) == id:
				main.player.teleport(place, 0.0, 0.0)
				await _seconds(0.2)
				return
	_check(false, "站得到 %s 旁边" % main.world.plan.spots[id].prop)


func _test_change_body() -> void:
	await _menu("build")
	var panel := main.hud.build_panel
	await _tap(panel._cards["van"])
	_check(main.build_mode._preview != null, "选车身时有蓝光预览")
	_check(not panel._offer.can_act, "材料不够不能换车")
	await _tap(panel.button("action"))
	_check(main.state.build.body == "taxi", "按了灰色按钮没有反应")
	main.state.gift()
	await _tap(panel._cards["van"])
	await _tap(panel.button("action"))
	_check(main.state.build.body == "van", "换成面包车")
	_check(await _build_item(BuildMode.Tab.MOUNTS, "mount:turret"), "能装机枪塔")
	main.state.gift()
	_check(await _build_item(BuildMode.Tab.BODY, "track:armor"), "能升级车体：" + main.state.build.upgrade_problem("armor"))
	var paint := main.state.build.paint
	_check(await _build_item(BuildMode.Tab.BODY, "body:van") and main.state.build.paint != paint, "能换颜色")
	# 每一项都点开看一遍，检查预览和说明不会出错。
	for tab in BuildMode.Tab.size():
		await _tap(panel.tab_button(tab))
		for tile: TileGrid.Tile in panel.grid._tiles.duplicate():
			await _tap(panel.grid.button(tile.key))
			_check(panel._offer != null and panel._offer.title != "", "%s 有说明" % tile.key)
	await _tap(panel._done)
	_check(main.flow.state == GameFlow.State.IN_CAR, "改造完回到车里")


## 拖着家具走，放不下的地方不让放。
func _test_place_furniture() -> void:
	main.state.gift()
	await _menu("build")
	var panel := main.hud.build_panel
	await _build_item(BuildMode.Tab.FACILITIES, "facility:bed")
	_press(3, _screen_of(Vector2(1.5, 1.5)))
	_drag(3, _screen_of(Vector2(1.0, 4.0)), Vector2(-50, 0))
	await _frame()
	_lift(3)
	var cell := main.build_mode._held_cell
	_check(cell.y >= 2, "家具跟着手指走：%s" % cell)
	await _tap(panel.button("confirm"))
	_check(main.state.build.placed.size() == 1, "放下床")
	await _build_item(BuildMode.Tab.FACILITIES, "facility:sofa")
	_press(3, _screen_of(Vector2(cell) + Vector2(1.0, 1.0)))
	await _frame()
	_lift(3)
	await _tap(panel.button("confirm"))
	_check(main.state.build.placed.size() == 1 and main.build_mode._placing, "重叠时放不下")
	await _tap(panel.button("cancel"))
	await _tap_at(_screen_of(Vector2(cell) + Vector2(0.5, 0.5)), 3)
	_check(main.build_mode._held == "bed", "点一下床能拿起来")
	await _tap(panel.button("remove"))
	_check(main.state.build.placed.is_empty(), "能拆掉")
	for id: String in ["bed", "stove", "bear"]:
		_check(await _build_facility(id), "自动推荐的位置能放下 " + id)
	await _tap(panel._done)


func _screen_of(grid: Vector2) -> Vector2:
	var car := main.car
	var corner := car.area_center(Rect2i(0, 0, 0, 0))
	return main.build_mode._camera.unproject_position(corner + Vector3(grid.x, 0, grid.y) * Car.CELL)


func _test_walk_inside_van() -> void:
	var farthest := 0.0
	for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:
		_push_stick(direction)
		await _seconds(2.0)
		var at := main.player.position
		farthest = maxf(farthest, at.z)
		_check(absf(at.x) < main.car.half_width() and at.y > 0.3 and at.y < 0.8 \
			and at.z < main.car.inner_back() + 0.1 and at.z > main.car.outer_front(), "在车里走不会穿出去 %s" % at)
	_push_stick(Vector3.ZERO)
	_check(farthest > 0.5, "能走到车厢后面：%s" % farthest)


func _test_workshop() -> void:
	await _menu("weapon")
	var panel := main.hud.workshop_panel
	var state := main.state
	await _tap(panel.button("new"))
	var weapon := state.weapons[main.workshop._index]
	_check(weapon.is_empty(), "新武器是空的")
	await _attach("receiver")
	await _attach("exhaust")
	_check(weapon.is_gun(), "机匣加排气管是枪：" + weapon.title())
	# 拿着部件拖动，位置跟着手指变。
	await _tap(panel.grid.button("part:duck"))
	var before := main.workshop._pose()
	var center := main.workshop._camera.unproject_position(Workshop._STAGE + main.workshop._bench.position + weapon.pieces[0].pose.origin + Vector3(0, 0, 0.1))
	_press(3, center - Workshop._FINGER_OFFSET)
	_drag(3, center - Workshop._FINGER_OFFSET + Vector2(3, 0), Vector2(3, 0))
	await _frame()
	_lift(3)
	_check(not main.workshop._pose().is_equal_approx(before), "拖动能换位置")
	before = main.workshop._pose()
	await _tap(panel.button("spin"))
	await _tap(panel.button("tilt"))
	_check(not main.workshop._pose().is_equal_approx(before), "能旋转和换角度")
	await _tap(panel.button("attach"))
	_check(weapon.pieces.size() == 3 and weapon.pieces[2].id == "duck", "鸭子装上了")
	for i in 5:
		await _tap(panel.button("random"))
	_check(weapon.pieces.size() == 8, "随便拼一件")
	main.workshop._picked = 1
	main.workshop._refresh()
	var parts := state.parts.duplicate()
	await _tap(panel.button("detach"))
	_check(weapon.pieces.size() < 8 and state.parts != parts, "拆下来的部件回到包里")
	await _tap(panel.button("equip"))
	_check(state.weapon() == weapon, "拿在手上")
	await _attach("pipe")
	await _tap(panel.button("turret"))
	_check(state.turret_gun() == weapon and main.car.turret("roof1").has_node("Gun"), "装到炮塔")
	var count := state.weapons.size()
	await _tap(panel.button("scrap"))
	_check(state.weapons.size() == count - 1 and state.turret_gun() == null, "拆散后炮塔恢复原样")
	await _tap(panel._done)
	_check(not state.weapon().is_empty(), "手上还有武器")


func _test_welding() -> void:
	await _menu("build")
	await _tap(main.hud.build_panel._weld)
	_check(main.workshop.is_open() and not main.workshop.is_weapon_mode(), "打开焊接")
	var before := main.state.build.durability()
	await _attach("car_door")
	for i in 5:
		await _tap(main.hud.workshop_panel.button("random"))
	_check(main.state.build.welded.pieces.size() == 6 and main.state.build.durability() > before, "车门焊到车上，耐久变高")
	await _tap(main.hud.workshop_panel._done)
	_check(main.build_mode.is_open(), "焊完回到改造界面")
	await _tap(main.hud.build_panel._done)


func _test_map_limits() -> void:
	await _menu("map")
	await _tap(main.hud._zone_buttons[3])
	_check(main.flow.state == GameFlow.State.IN_CAR and main.hud._toast_left > 0.0, "没拿到草药去不了研究所，会说原因")


func _test_lost_night() -> void:
	var state := main.state.to_dict().duplicate(true)
	await _menu("night")
	await _dialog()
	_check(main.flow.state == GameFlow.State.NIGHT and main.player.is_outside(), "开始守夜")
	await _seconds(6.0)
	_check(main.battle.foes.size() + main.battle._to_spawn.size() > 0, "丧尸来了")
	main.state.car_health = 1.0
	main.state.supplies["ammo"] = 0
	main.battle.car_bitten(main.battle.foes[0], 5.0)
	await _until_ready()
	_check(main.flow.state == GameFlow.State.IN_CAR and main.hud.is_dialog_open(), "车被拆烂就退回天黑前")
	await _close_dialogs()
	var after := main.state.to_dict()
	_check(JSON.stringify(after["parts"]) == JSON.stringify(state["parts"]) and is_equal_approx(after["car_health"], state["car_health"]) \
		and main.state.build.welded.pieces.size() == 6 and main.battle.foes.is_empty(), "什么都没丢")


func _test_won_night() -> void:
	await _menu("night")
	await _dialog()
	var end := clock + 120.0
	while main.flow.state == GameFlow.State.NIGHT and clock < end:
		for foe in main.battle.foes:
			main.battle.damage(foe, 9999.0, Vector3.ZERO)
		await _frame()
	await _until_ready()
	_check(main.state.nights == 1 and main.state.rested, "守住一夜")
	await _close_dialogs()


func _test_cruise() -> void:
	await _menu("map")
	await _tap(main.hud._zone_buttons[1])
	_check(main.flow.state == GameFlow.State.CRUISING, "开去农场")
	var picked := main.state.salvaged
	var began := clock
	var walked := false
	while main.flow.state == GameFlow.State.CRUISING and clock - began < 100.0:
		await _frame()
		if not walked and main.flow.speed_ratio() >= 1.0:
			walked = true
			await _test_walk_inside_van()
		if main.hud._menu["pick"].is_visible_in_tree():
			await _tap(main.hud._menu["pick"])
	_check(clock - began > 40.0 and clock - began < 95.0, "一路开了 %d 秒" % (clock - began))
	_check(main.state.salvaged > picked, "路上捡到东西")
	await _until_ready()
	_check(main.flow.zone_index == 1 and main.state.zone == 1 and not main.state.rested, "到了农场")


func _test_infection() -> void:
	await _menu("exit")
	main.state.hurt(1.0, 100.0)
	await _frame()
	await _frame()
	_check(main.hud.is_dialog_open(), "感染满了要做选择")
	await _dialog()
	_check(main.state.is_zombie, "变成丧尸")
	await _frame()
	main.player.teleport(main.world.plan.landmarks["lin"] + Vector3(-1.2, 0, 0), 0.0, 0.0)
	await _seconds(0.2)
	await _tap(main.hud._context)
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
	await _frame()
	await _tap(main.hud._quick["serum"])
	_check(not main.state.is_zombie and main.state.infection == 0.0, "血清变回人")
	await _tap(main.hud._context)
	_check(main.state.flags.has("met_lin"), "变回人就能和林婶说话")
	await _close_dialogs()


func _test_faint() -> void:
	var foe := main.battle._spawn("walker", main.player.position + Vector3(0, 0, 1.0))
	main.state.health = 1.0
	main.battle.player_bitten(foe, 5.0, 0.0)
	await _until_ready()
	_check(main.flow.state == GameFlow.State.IN_CAR and main.state.health > 30.0 and main.hud.is_dialog_open(), "昏倒后在车里醒来")
	await _close_dialogs()


func _test_reopen_game() -> void:
	var before := main.state.to_dict().duplicate(true)
	await _start_game(true)
	_check(main.hud._dialog_buttons[0].text == "继续", "再打开能继续")
	await _dialog()
	_check(main.state.zone == 1 and main.state.build.body == "van" and main.state.build.placed.size() == 3 \
		and main.state.salvaged == int(before["salvaged"]), "进度都在")
	# 退到重新开始，要多确认一次。
	await _start_game(true)
	await _dialog(1)
	await _dialog(0)
	_check(main.state.zone == 1 and main.hud.is_dialog_open(), "反悔不会丢进度")
	await _dialog(1)
	await _dialog(1)
	_check(main.state.zone == 0 and main.state.build.body == "taxi", "重新开始")
