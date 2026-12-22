extends "res://tests/game_test.gd"
## 用手指把每个界面点一遍，再检查守夜失败、昏倒、变丧尸和重开游戏。


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	await _test_first_steps()
	await _test_two_fingers()
	await _test_change_body()
	await _test_place_furniture()
	await _test_live_inside()
	await _test_factory()
	await _test_driving()
	await _test_walk_inside_van()
	await _test_forge()
	await _test_welding()
	await _test_map_limits()
	await _test_lost_night()
	await _test_won_night()
	await _test_cruise()
	await _test_infection()
	await _test_faint()
	await _test_dead_foe_while_paused()
	await _test_reopen_game()
	_stop_game()


func _test_first_steps() -> void:
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "开局在出租车里")
	var seat := main.player.position
	_push_stick(Vector3.BACK)
	await _seconds(1.5)
	_push_stick(Vector3.ZERO)
	_check(main.player.position.z > seat.z + 1.2, "开局的车里就能走来走去")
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

	# 按住攻击键就能拆；拆到一半走开，回来接着拆。
	await _stand_by(spot)
	var parts := main.state.parts.size()
	_hold_attack(true)
	await _seconds(0.4)
	_check(main._salvaging == spot and main.hud._progress.visible, "按住攻击键就开始拆")
	_hold_attack(false)
	await _seconds(0.2)
	var cracked: float = main._cracks[spot]
	_check(main._salvaging < 0 and cracked > 0.2 and not main.state.taken[0].has(spot), "松手就停")
	_push_stick(Vector3.FORWARD)
	await _seconds(0.5)
	_push_stick(Vector3.ZERO)
	await _stand_by(spot)
	_check(is_equal_approx(main._cracks[spot], cracked), "走开再回来，进度还在")
	# 有丧尸扑过来时，攻击键先打丧尸。
	var foe := main.battle._spawn("walker", main.player.position + Vector3(0, 0, 1.0))
	foe.provoke()
	_hold_attack(true)
	await _seconds(0.3)
	_check(main._salvaging < 0 and main.battle._attack_left > 0.0, "丧尸在跟前就先打丧尸")
	main.battle.clear()
	await _seconds(4.0)
	_hold_attack(false)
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
			_check(tab == BuildMode.Tab.ROOM or panel._offer != null and panel._offer.title != "", "%s 有说明" % tile.key)
	_check(main.state.build.flooring == Catalog.FLOORINGS.size() - 1 and main.state.build.wallpaper == Catalog.WALLPAPERS.size() - 1, "墙纸和地板点一下就换")
	await _tap(panel._done)
	_check(main.flow.state == GameFlow.State.IN_CAR, "改造完回到车里")


## 拖着家具走，放不下的地方不让放。
func _test_place_furniture() -> void:
	main.state.gift()
	await _menu("build")
	var panel := main.hud.build_panel
	var mode := main.build_mode
	var build := main.state.build
	await _tap(panel.tab_button(BuildMode.Tab.FACILITIES))
	# 从左边的格子直接拖进车里。
	await _swipe(_middle(panel.grid.button("facility:bed")), _screen_of(Vector3(0.4, 0, 2.8)))
	_check(build.placed.size() == 2 and not mode._placing, "从格子直接拖进车里就放好")
	var bed := build.placed[1]
	_check(bed.at.is_equal_approx(Vector3(0.52, 0, 2.8)) and bed.turn == 180.0, "床自动贴着右墙：%s %s" % [bed.at, bed.turn])
	await _tap(panel.tab_button(BuildMode.Tab.FACILITIES))
	await _swipe(_middle(panel.grid.button("facility:sofa")), _screen_of(Vector3(0.5, 0, 2.6)))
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
	await _swipe(_middle(panel.grid.button("facility:clock")), _screen_of(Vector3(-1.0, 1.4, 1.0)))
	_check(build.placed[-1].id == "clock" and build.wall_of(build.placed[-1]) == "left" and absf(build.placed[-1].at.y - 1.4) < 0.1, "钟拖到墙上就挂住")
	await _swipe(_middle(panel.grid.button("facility:pendant")), _screen_of(Vector3(0.0, 2.0, 2.0)))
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
	await _tap(panel._done)
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside(), "装修完回到车里")


## 坐下、躺下、开关灯、放音乐。
func _test_live_inside() -> void:
	for id: String in ["bed", "chair", "sofa"]:
		await _reach(id)
		main.state.health = 50.0
		await _tap(main.hud._menu["use"])
		_check(main.player.is_resting() and main.player.position.y > main.car.floor_y() + 0.6, "能坐能躺：" + id)
		await _seconds(1.0)
		_check(main.state.health > 50.5, "休息会回血")
		_push_stick(Vector3.BACK)
		await _seconds(0.3)
		_push_stick(Vector3.ZERO)
		await _seconds(0.3)
		_check(not main.player.is_resting() and absf(main.player.position.y - main.car.floor_y()) < 0.1, "推摇杆起身")
	for id: String in ["stove", "radio"]:
		await _reach(id)
		var item := _placed(id)
		var before := item.off
		await _tap(main.hud._menu["use"])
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
	_check(factory.ground > ground and panel._stocks["plastic"]["rate"].text != "", "开着界面也在分解，看得到每分钟产量")
	state.gift()
	factory.gain_experience(30)
	await _frame()
	await _tap(panel.machine_button("lathe"))
	_check(state.build.has("lathe") and main.car._moving.has("lathe"), "能造车床，车里看得见")
	_fill_stock(state)
	await _tap(panel.machine_button("grinder"))
	_check(factory.levels["grinder"] == 2, "能升级分解机")
	await _tap(panel.pause_button("lathe"))
	_check(factory.paused.has("lathe"), "能停机")
	await _tap(panel.pause_button("lathe"))
	_check(not factory.paused.has("lathe"), "能开机")
	var experience := factory.experience
	await _tap(panel.order_button(0))
	_check(factory.delivered == 1 and factory.experience > experience, "能交订单")
	await _tap(panel._close)
	_check(not panel.visible and main.flow.state == GameFlow.State.IN_CAR, "关掉工坊")


func _fill_stock(state: GameState) -> void:
	for material in Catalog.MATERIALS:
		state.build.materials[material] = state.build.storage()


## 自己开车：能走能停，撞得开杂物，撞不穿墙，停在哪里就在哪里下车。
func _test_driving() -> void:
	await _menu("drive")
	_check(main.flow.state == GameFlow.State.DRIVING and main.hud._driving.visible, "坐上驾驶座")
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
		for wall in main.world.plan.walls:
			inside_wall += int(wall.box.grow(-0.05).has_point(Vector3(middle.x, wall.box.get_center().y, middle.z)))
		if main.hud._map.visible:
			main.hud.hide_map()
	_check(inside_wall == 0 and absf(main.car.position.x) < ZonePlan.HALF_X and absf(main.car.position.z) < ZonePlan.HALF_Z, "不会开进墙里或开出区域 %s" % main.car.position)
	_check(main.state.salvaged > smashed, "撞开了 %d 件杂物" % (main.state.salvaged - smashed))
	_lift(0)
	_hold_pedal("gas", false)
	_hold_pedal("brake", false)
	var foe := main.battle._spawn("walker", main.car.to_global(Vector3(0, 0, main.car.outer_front() - 1.0)))
	main.driver.speed = 10.0
	await _seconds(0.3)
	_check(not foe.alive or foe.health < Foes.ALL["walker"]["health"], "开车能撞丧尸")
	await _tap(main.hud._drive_menu["exit"])
	_check(main.flow.state == GameFlow.State.EXPLORING and main.car.distance_to(main.player.position) < 2.5, "在车旁边下车")
	var parked := main.car.position
	_check(not main.world.grid.is_free(parked), "丧尸会绕着车走")
	await _frame()
	await _tap(main.hud._drive)
	_check(main.flow.state == GameFlow.State.DRIVING, "站在车边能直接开走")
	await _tap(main.hud._drive_menu["park"])
	_check(main.flow.state == GameFlow.State.IN_CAR and not main.player.is_outside() \
		and main.player.position.distance_to(main.car.driver_spot()) < 0.3, "停好车，人在车里")
	await _menu("build")
	_check(main.build_mode._camera.global_position.distance_to(main.car.position) < 25.0, "车停在哪里都能改造")
	await _tap(main.hud.build_panel._done)
	# 换回原点，后面的检查按那里算。
	main.world.lift_car()
	main.car.transform = Transform3D.IDENTITY
	main.state.car_pose = Transform3D.IDENTITY
	main.world.park_car(main.car.transform, main.car.outline_box())
	main.player.enter_car(main.car)
	main.state.car_health = main.state.build.durability()


func _hold_pedal(id: String, on: bool) -> void:
	var finger := 6 if id == "gas" else 7
	if on and not main.hud.is_held(id):
		_press(finger, main.hud._hold_panels[id].get_global_rect().get_center())
	elif not on:
		_lift(finger)


## 车厢里的一点在屏幕上的位置。
func _screen_of(point: Vector3) -> Vector2:
	return main.build_mode._camera.unproject_position(main.car.from_room(point))


func _test_walk_inside_van() -> void:
	var farthest := 0.0
	for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		_push_stick(direction)
		await _seconds(2.0)
		var at := main.player.position
		farthest = maxf(farthest, at.z)
		_check(absf(at.x) < main.car.half_width() and at.y > 0.3 and at.y < 0.8 \
			and at.z < main.car.inner_back() + 0.1 and at.z > main.car.outer_front(), "在车里走不会穿出去 %s" % at)
	_push_stick(Vector3.ZERO)
	_check(farthest > 0.5, "能走到车厢后面：%s" % farthest)


## 合成武器：点一件放一件，随时换样子、取出、撤销。
func _test_forge() -> void:
	await _menu("weapon")
	var panel := main.hud.forge_panel
	var state := main.state
	await _tap(panel.button("new"))
	var weapon := main.forge.weapon()
	_check(weapon.is_empty(), "新武器是空的")
	await _put("receiver")
	await _put("exhaust")
	_check(weapon.is_gun() and panel._title.text == "霰弹枪", "机匣加排气管是枪：" + weapon.title())
	# 按着不松手，先看会变成什么；拖到中间松手一样能放进去。
	_press(3, _middle(panel.grid.button("part:pipe")))
	await _frame()
	_check("双管霰弹枪" in panel._hint.text and weapon.ids.size() == 2, "按着时说明会变成什么：" + panel._hint.text)
	_drag(3, Vector2(1000, 400), Vector2(300, 0))
	await _frame()
	_check(panel._carry.visible, "图标跟着手指走")
	_lift(3)
	await _frame()
	_check(weapon.ids.size() == 3 and not panel._carry.visible, "松手就放进去")
	await _tap(panel._slots[0])
	_check(weapon.ids.size() == 2 and not weapon.is_gun() and state.parts.has("receiver"), "点下面的格子能取出来")
	await _tap(panel.button("undo"))
	_check(weapon.is_gun() and weapon.ids.size() == 3, "撤销后又装回去")
	var yaw := main.forge._yaw
	await _swipe(Vector2(760, 240), Vector2(900, 240))
	_check(absf(main.forge._yaw - yaw) > 10.0, "拖空白处转视角")
	await _tap(panel.button("random"))
	_check(weapon.ids.size() == 6, "随便放三件")
	state.gain_part("duck", 5)
	main.forge._refresh()
	await _put("duck")
	await _put("duck")
	await _tap(panel.grid.button("part:duck"))
	_check(weapon.ids.size() == Weapon.LIMIT, "放满以后不能再放")
	await _tap(panel.button("equip"))
	_check(state.weapon() == weapon, "拿在手上")
	await _tap(panel.button("turret"))
	_check(state.turret_gun() == weapon and main.car.turret("roof1").has_node("Gun"), "装到炮塔")
	var count := state.weapons.size()
	await _tap(panel.button("scrap"))
	_check(state.weapons.size() == count - 1 and state.turret_gun() == null, "拆散后炮塔恢复原样")
	await _tap(panel.button("new"))
	for id: String in ["pipe", "saw_blade", "engine"]:
		await _put(id)
	var before := panel._title.text
	await _tap(panel.button("style"))
	_check(before == "链锯" and panel._title.text != before, "能换个样子：%s → %s" % [before, panel._title.text])
	await _tap(panel.button("equip"))
	await _tap(panel._done)
	_check(not state.weapon().is_empty(), "手上还有武器")


func _test_welding() -> void:
	await _menu("build")
	await _tap(main.hud.build_panel._weld)
	_check(main.workshop.is_open(), "打开焊接")
	var before := main.state.build.durability()
	await _attach("car_door")
	await _tap_at(Vector2(700, 200), 3)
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
		and main.state.build.welded.pieces.size() == 6 and not main.battle.is_night(), "什么都没丢")


## 换个地方停车再守夜，丧尸围着车来。
func _test_won_night() -> void:
	main.world.lift_car()
	main.car.transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0, -45))
	main.state.car_pose = main.car.transform
	main.world.park_car(main.car.transform, main.car.outline_box())
	main.player.enter_car(main.car)
	await _menu("night")
	await _dialog()
	await _seconds(6.0)
	_check(main.player.position.distance_to(main.car.position) < 5.0 and main.battle.foes.size() > 0 \
		and main.battle.foes.all(func(foe: Zombie) -> bool: return foe.position.distance_to(main.car.position) < 45.0), "丧尸从车的四周来")
	# 炮塔没了弹药，丧尸才走得到跟前。
	var ammo: int = main.state.supplies["ammo"]
	main.state.supplies["ammo"] = 0
	var nearest := INF
	for i in 25:
		await _seconds(1.0)
		main.state.health = 100.0
		main.state.car_health = main.state.build.durability()
		for foe in main.battle.foes:
			nearest = minf(nearest, main.car.distance_to(foe.position))
		if nearest < 3.0:
			break
	_check(nearest < 3.0, "丧尸走得到车边：%.1f 米" % nearest)
	main.state.supplies["ammo"] = ammo
	main.state.health = 100.0
	main.state.car_health = main.state.build.durability()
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
	# 先自己开一段，再换成自动巡航。
	_check(main._manual and main.driver.mode == Driver.Mode.ROAD, "上路先由自己开")
	_hold_pedal("gas", true)
	await _seconds(3.0)
	_press(0, STICK)
	_drag(0, STICK + Vector2(TouchControls.STICK_RADIUS, 0), Vector2.ZERO)
	await _seconds(14.0)
	_check(main.car.position.x > 2.0 and main.flow.travelled > 180.0, "能在公路上打方向和加速")
	var taken := main.roadside.things.filter(func(thing: Roadside.Thing) -> bool: return thing.taken).size()
	_check(taken > 0, "撞到了 %d 样东西" % taken)
	_lift(0)
	_hold_pedal("gas", false)
	await _tap(main.hud._drive_menu["auto"])
	_check(not main._manual and not main.player.is_outside() and main.car.position == Vector3.ZERO, "换成自动巡航，人坐回车里")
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
	_check(clock - began > 30.0 and clock - began < 95.0, "一路开了 %d 秒" % (clock - began))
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


## 丧尸刚倒下就弹出对话框，模型释放以后再继续，不能崩溃。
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
	await _start_game(true)
	_check(main.hud._dialog_buttons[0].text == "继续", "再打开能继续")
	await _dialog()
	_check(main.state.zone == 1 and main.state.build.body == "van" and main.state.build.placed.size() == before["car"]["placed"].size() \
		and main.state.salvaged == int(before["salvaged"]), "进度都在")
	# 退到重新开始，要多确认一次。
	await _start_game(true)
	await _dialog(1)
	await _dialog(0)
	_check(main.state.zone == 1 and main.hud.is_dialog_open(), "反悔不会丢进度")
	await _dialog(1)
	await _dialog(1)
	_check(main.state.zone == 0 and main.state.build.body == "taxi", "重新开始")
