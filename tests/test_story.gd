extends "res://tests/game_test.gd"
## 机器人只靠模拟手指，从标题画面一直玩到疫苗做好，中途不改任何数值。
## 跑完会打印每一步用了多少游戏时间、受了多少伤，用来调难度。

const _LIMIT := 7200.0 ## 游戏里两小时还没通关就算失败
## 换车和加盖要用的部件，不丢进炉子。
const _KEEP: Array[String] = ["tire", "engine", "plank", "sheet"]

var _losses := 0
var _faints := 0
## 正在守着车过夜。
var _on_watch := false
## 夜里怎么守：gun 上炮台，melee 站在车边抡武器。
var _style := "gun"


func run() -> void:
	var number := int(OS.get_environment("STORY_SEED")) if OS.has_environment("STORY_SEED") else 1
	seed(number)
	SaveFile.new(TEST_SAVE).erase()
	await _start_game(true)
	_check(main.hud.is_dialog_open(), "打开游戏先看到标题")
	await _dialog()
	main.state._random.seed = number
	main.battle._random.seed = number
	main.battle.player_down.connect(func() -> void: _faints += 1)
	main.battle.car_destroyed.connect(func() -> void: _losses += 1)

	while main.state.step < Quests.index_of("free") and clock < _LIMIT and failures < 12:
		var id: String = Quests.step(main.state)["id"]
		var began := clock
		await _do_step(id)
		_note(id, clock - began)
	_check(main.state.flags.has("vaccine"), "机器人能通关")
	print("工坊 %d 级，机器 %s，分解 %d 件，交单 %d 张" % [main.state.factory.level(), main.state.factory.levels, main.state.factory.ground, main.state.factory.delivered])
	print("人物 %s，晶体 %s" % [main.state.hero.levels, main.state.hero.crystals])
	_check(_losses <= 3, "车被拆烂 %d 次" % _losses)
	await _close_dialogs()
	_stop_game()


func _note(id: String, spent: float) -> void:
	var state := main.state
	print("%-8s %5.0f 秒（累计 %4.1f 分）拆 %d 生命 %d 饱食 %d 感染 %d 弹药 %d 车体 %d/%d 杀 %d 昏倒 %d 车烂 %d 第 %d 天 %02d 点 %s" % [
		id, spent, clock / 60.0, state.salvaged, state.health, state.food, state.infection, state.supplies["ammo"],
		state.car_health, state.build.durability(), state.kills, _faints, _losses, state.clock.day, int(state.clock.hour), state.weapon().full_title()])


func _do_step(id: String) -> void:
	match id:
		"salvage":
			await _salvage_until(func() -> bool: return main.state.salvaged >= 6)
		"grind":
			await _go_inside()
			await _menu("factory")
			await _wait_until(func() -> bool: return main.state.factory.ground >= 4, 60.0)
			await _tap(main.hud.factory_panel._close)
		"order":
			await _salvage_until(func() -> bool: return main.state.factory.delivered > 0 or range(3).any(func(i: int) -> bool:
				return main.state.factory.order_problem(i, main.state) == ""))
			await _use_factory()
		"lathe":
			await _salvage_until(func() -> bool: return main.state.build.has("lathe") or main.state.build.craft_problem("lathe") == "")
			await _use_factory()
			_check(main.state.build.has("lathe"), "能造车床")
		"gun":
			var build := main.state.build
			await _salvage_until(func() -> bool: return build.gun_problem("gun1") == "")
			await _go_inside()
			await _menu("build")
			_check(await _build_item(BuildMode.Tab.GUNS, "slot:gun1"), "能升级炮台")
			await _tap(main.hud.build_panel._done)
		"camp":
			var build := main.state.build
			await _salvage_until(func() -> bool: return build.levels["fence"] > 0 or build.upgrade_problem("fence") == "")
			await _go_inside()
			await _menu("build")
			await _build_item(BuildMode.Tab.CAMP, "track:fence")
			await _tap(main.hud.build_panel._done)
			await _set_camp(true)
			_check(main.car.camp.is_fenced(), "能展开护栏")
		"craft":
			await _salvage_until(func() -> bool: return _spare_parts().size() >= 3)
			await _craft_weapon()
		"stat":
			await _hunt_until(func() -> bool: return main.state.hero.can_upgrade_any())
			await _spend_crystals()
		"van":
			await _change_car("van")
		"night":
			await _prepare(1)
			await _wait_for_night()
			await _spend_night()
		"sample", "farm", "filter", "deliver", "lab":
			var step := Quests.step(main.state)
			await _travel(step["zone"])
			if id == "lab":
				await _prepare(2)
			await _visit(step["target"])
			if id == "filter":
				await _recruit_can()
		"final":
			# 车没修好、弹药不够就先去别处攒，不硬上。
			for i in 4:
				var state := main.state
				await _prepare(2)
				if state.supplies["ammo"] >= 90 and state.car_health > state.build.durability() * 0.8:
					break
				await _go_elsewhere()
				var goal := state.salvaged + 25
				await _salvage_until(func() -> bool: return state.salvaged >= goal)
			await _travel(Quests.LAB_ZONE)
			await _prepare(2)
			await _wait_for_night()
			await _spend_night()


# ---- 走路和打架 ----

## 走到目标附近，路上有丧尸就打。
func _walk_to(target: Vector3, close_enough: Callable, limit := 90.0) -> bool:
	var end := clock + limit
	var path := PackedVector2Array()
	var next := 0.0
	while clock < end:
		if not await _stay_alive():
			return false
		if _fight_nearby():
			await _frame()
			continue
		if close_enough.call():
			_push_stick(Vector3.ZERO)
			return true
		next -= FRAME
		if next <= 0.0 or path.is_empty():
			next = 1.0
			path = main.world.grid.path(main.player.position, target)
			if path.size() > 1:
				path.remove_at(0)
		if path.is_empty():
			break
		var here := Vector2(main.player.position.x, main.player.position.z)
		while path.size() > 1 and path[0].distance_to(here) < 0.4:
			path.remove_at(0)
		_push_stick(Vector3(path[0].x - here.x, 0, path[0].y - here.y))
		await _frame()
	_push_stick(Vector3.ZERO)
	return false


## 够得着就站住打。返回正在打。
func _fight_nearby() -> bool:
	var player := main.player.position
	var foe := main.battle.nearest(player, main.state.weapon().reach() + 0.8, false)
	if foe == null or main.state.is_zombie or not foe.hunting \
			or not main.battle.can_see(player + Vector3.UP * 1.1, foe.chest()):
		_hold_attack(false)
		return false
	_push_stick(Vector3.ZERO)
	_hold_attack(true)
	return true


## 处理昏倒、吃药、吃饭和感染。人被送回车里时返回 false。
func _stay_alive() -> bool:
	if main.switching or not main.flow.is_on_foot():
		_push_stick(Vector3.ZERO)
		_hold_attack(false)
		await _until_ready()
		await _close_dialogs()
		return false
	if main.hud.is_dialog_open():
		_push_stick(Vector3.ZERO)
		_hold_attack(false)
		await _dialog()
	var state := main.state
	if state.clock.is_night() and not _on_watch:
		_push_stick(Vector3.ZERO)
		_hold_attack(false)
		await _spend_night()
		return false
	if state.health < state.max_health() - 55.0 and state.supplies["medkit"] > 0 and not state.is_zombie:
		await _tap(main.hud._quick["medkit"])
	if state.food < 40.0 and state.supplies["food"] > 0:
		await _tap(main.hud._quick["food"])
	return true


## 在车里把营地展开或者收起。
func _set_camp(out: bool) -> void:
	if not main.state.build.has_camp() or main.car.camp.is_out() == out:
		return
	await _frame()
	await _tap(main.hud._camp)
	_check(main.car.camp.is_out() == out, "营地能展开和收起")


func _go_outside() -> void:
	await _close_dialogs()
	if main.flow.state == GameFlow.State.IN_CAR and not main.state.clock.is_night():
		await _set_camp(false)
	elif main.car.camp.is_out() and not main.state.clock.is_night() and main.hud._camp.is_visible_in_tree():
		await _set_camp(false)
	if main.flow.state == GameFlow.State.IN_CAR:
		await _menu("exit")
	_check(main.flow.state == GameFlow.State.EXPLORING, "能下车")


func _go_inside() -> void:
	await _close_dialogs()
	if main.flow.state != GameFlow.State.EXPLORING:
		return
	for attempt in 8:
		var reached := await _walk_to(main.car.exit_spots()[0], func() -> bool:
			return main._near_car() and main._context_text() == "上车")
		if reached and main.flow.state == GameFlow.State.EXPLORING:
			await _frame()
			await _tap(main.hud._context)
		await _close_dialogs()
		if main.flow.state == GameFlow.State.IN_CAR:
			return
	_check(false, "能回到车上")


# ---- 各种事 ----

func _salvage_until(done: Callable) -> void:
	var skipped := {}
	while not done.call() and clock < _LIMIT and failures < 12:
		if main.state.clock.is_night():
			await _spend_night()
		if main.state.bag.size() >= GameState.BAG_SIZE:
			await _go_inside()
			await _use_factory()
		await _go_outside()
		var best := -1
		var best_distance := INF
		for id in main.world._models:
			if skipped.has(id):
				continue
			var distance := main.world.plan.spots[id].position.distance_to(main.player.position)
			if distance < best_distance:
				best = id
				best_distance = distance
		if best < 0:
			await _go_elsewhere()
			skipped.clear()
			continue
		var reached := await _walk_to(main.world.plan.spots[best].position, func() -> bool:
			return main._target_spot() == best, 40.0)
		if not reached:
			if main.flow.state == GameFlow.State.EXPLORING:
				skipped[best] = true
			continue
		var before := main.state.salvaged
		await _frame()
		main.player.face(main.world.plan.spots[best].position)
		_hold_attack(true)
		var end := clock + 8.0
		while main._target_spot() == best and clock < end:
			if _fight_nearby():
				break
			_hold_attack(true)
			await _frame()
		_hold_attack(false)
		if main.state.salvaged == before and clock >= end:
			skipped[best] = true
	if not skipped.is_empty():
		print("够不着的东西：", skipped.keys().map(func(id: int) -> String: return main.world.plan.spots[id].prop))


## 这里拆光了，换个能去的地方；哪儿都去不了就等过夜，东西会重新出现。
func _go_elsewhere() -> void:
	for step in range(1, ZonePlan.ZONES.size()):
		var zone := (main.flow.zone_index + step) % ZonePlan.ZONES.size()
		if Quests.zone_problem(main.state, zone) == "" and main.state.taken[zone].size() < 100:
			print("  拆光了，去", ZonePlan.ZONES[zone]["name"])
			await _travel(zone)
			return
	await _wait_for_night()
	await _spend_night()


## 主动找丧尸打。
func _hunt_until(done: Callable) -> void:
	while not done.call() and clock < _LIMIT and failures < 12:
		if main.state.clock.is_night():
			await _spend_night()
		await _go_outside()
		var foe := main.battle.nearest(main.player.position, 200.0, false)
		if foe == null:
			await _go_elsewhere()
			continue
		foe.alert()
		await _walk_to(foe.position, func() -> bool: return not is_instance_valid(foe) or not foe.alive or foe.position.distance_to(main.player.position) < 1.5, 20.0)
	_push_stick(Vector3.ZERO)
	_hold_attack(false)


## 像人一样打开背包，把晶体花在力量、体质和枪法上。
func _spend_crystals() -> void:
	var hero := main.state.hero
	if not hero.can_upgrade_any():
		return
	await _go_inside()
	await _frame()
	await _tap(main.hud._quick["bag"])
	var panel := main.hud.bag_panel
	await _tap(panel.tab_button(BagPanel.Tab.HERO))
	while true:
		var best := ""
		for stat: String in ["power", "body", "will", "speed", "luck", "aim"]:
			if hero.upgrade_problem(stat) == "" and (best == "" or hero.levels[stat] < hero.levels[best]):
				best = stat
		if best == "":
			break
		await _tap(panel.grid().button("stat:" + best))
		await _tap(panel.action_button(0))
	await _tap(panel.close_button())


## 一趟趟拆东西往大工程里投，投满了换车。
func _change_car(body: String) -> void:
	var build := main.state.build
	while build.body != body and clock < _LIMIT and failures < 12:
		await _go_inside()
		await _use_factory()
		await _menu("build")
		await _tap(main.hud.build_panel._cards[body])
		if main.hud.build_panel._offer.can_act:
			await _tap(main.hud.build_panel.button("action"))
		if build.body != body and build.body_problem(body) == "":
			await _tap(main.hud.build_panel.button("action"))
		await _tap(main.hud.build_panel._done)
		if build.body == body:
			return
		var goal := main.state.salvaged + 14
		await _salvage_until(func() -> bool: return main.state.salvaged >= goal)


func _spare_parts() -> Array[String]:
	var result: Array[String] = []
	for id: String in main.state.parts:
		for i in main.state.parts[id] - (6 if id in _KEEP else 0):
			result.append(id)
	return result


## 把用不上的部件丢进炉子，出来的挑最好的拿着，最好的枪装到炮台上。
func _craft_weapon() -> void:
	var state := main.state
	if _spare_parts().size() < 3:
		return
	await _go_inside()
	await _menu("weapon")
	var panel := main.hud.forge_panel
	for round in 3:
		var spare := _spare_parts()
		if spare.size() < 3:
			break
		if state.weapons.size() >= GameState.MAX_WEAPONS:
			await _tap(panel.weapon_button(_best_weapon(func(weapon: Weapon) -> float: return -_worth(weapon))))
			await _tap(panel.button("scrap"))
		spare.sort_custom(func(a: String, b: String) -> bool: return _part_worth(a) > _part_worth(b))
		for id in spare.slice(0, 6):
			await _put(id)
		var made := await _forge()
		print("  合成了：%s｜%s" % [made.full_title(), made.summary()])
	await _tap(panel.weapon_button(_best_weapon(_worth)))
	await _tap(panel.button("equip"))
	while state.strengthen_problem(state.equipped) == "" and state.hero.levels["power"] >= 2:
		await _tap(panel.button("strengthen"))
	var gun := _best_weapon(func(weapon: Weapon) -> float: return weapon.gun_dps())
	if state.weapons[gun].is_gun() and state.build.custom_slot() != "" and state.turret_weapon != gun and state.weapons[gun].gun_dps() > 34.0:
		await _tap(panel.weapon_button(gun))
		await _tap(panel.button("turret"))
		_check(state.turret_gun() == state.weapons[gun], "能把合成的枪装到炮台上")
	await _tap(panel._done)


static func _part_worth(id: String) -> float:
	var info := Components.ALL[id]
	return info["damage"] + info.get("sharp", 0) + (25.0 if info.has("core") or info.get("tube", false) else 0.0)


static func _worth(weapon: Weapon) -> float:
	return weapon.melee_damage() / weapon.swing_seconds() * (1.0 + weapon.reach() * 0.2)


func _best_weapon(value: Callable) -> int:
	var best := 0
	for i in main.state.weapons.size():
		if value.call(main.state.weapons[i]) > value.call(main.state.weapons[best]):
			best = i
	return best


## 像人一样打开工坊：能交的订单交掉，买得起的机器造好、升级。
func _use_factory() -> void:
	await _go_inside()
	await _menu("factory")
	var factory := main.state.factory
	var panel := main.hud.factory_panel
	for id: String in Factory.MACHINES:
		if not main.state.build.has(id):
			if main.state.build.craft_problem(id) == "":
				await _tap(panel.machine_button(id))
		elif main.state.build.body != "taxi" and factory.levels[id] < 3 and factory.upgrade_problem(id) == "":
			await _tap(panel.machine_button(id))
	for i in 3:
		# 留够自己用的才交货，第一张除外。
		if factory.order_problem(i, main.state) == "" and (factory.delivered == 0 or factory.orders[i]["wants"].keys().all(
				func(id: String) -> bool: return factory.stock(id, main.state) >= factory.orders[i]["wants"][id] * 2 + 10)):
			await _tap(panel.order_button(i))
			await _close_dialogs()
	await _tap(panel._close)


func _wait_until(done: Callable, limit: float) -> void:
	var end := clock + limit
	while not done.call() and clock < end:
		await _frame()


## 守夜前把车收拾好。level 越高准备得越多。
func _prepare(level: int) -> void:
	var build := main.state.build
	await _craft_weapon()
	await _spend_crystals()
	await _go_inside()
	await _menu("build")
	if build.power_used() >= build.power_supply():
		await _build_item(BuildMode.Tab.BODY, "track:battery")
	await _arm()
	if level > 1:
		for id: String in ["ram", "wind"]:
			await _build_item(BuildMode.Tab.MOUNTS, "mount:" + id)
		for track: String in ["armor", "walls"]:
			await _build_item(BuildMode.Tab.BODY, "track:" + track)
	for i in 8:
		if not main.state.recipe_problem("repair") == "" or build.durability() - main.state.car_health < 20.0:
			break
		await _build_item(BuildMode.Tab.SUPPLIES, "supply:repair")
	for id: String in ["medkit", "ammo", "ammo", "ammo", "ammo", "ammo", "ammo"]:
		if main.state.supplies[id] < (2 if id == "medkit" else 120) and main.state.recipe_problem(id) == "":
			await _build_item(BuildMode.Tab.SUPPLIES, "supply:" + id)
	await _tap(main.hud.build_panel._done)
	await _use_factory()


## 在改造界面里：先把炮位装满，再挑级别最低的升，剩下的材料修营地。
func _arm() -> void:
	var build := main.state.build
	for id: String in ["scatter", "flamer", "tesla", "mortar"]:
		if build.slots_with(id).is_empty() and build.mount_problem(id) == "":
			await _build_item(BuildMode.Tab.GUNS, "mount:" + id)
	for i in 4:
		var able := build.armed_slots().filter(func(slot: String) -> bool: return build.gun_problem(slot) == "")
		if able.is_empty():
			break
		able.sort_custom(func(a: String, b: String) -> bool: return build.gun_levels[a] < build.gun_levels[b])
		await _build_item(BuildMode.Tab.GUNS, "slot:" + able[0])
	for track: String in ["fence", "spikes", "campfire", "lift"]:
		if build.upgrade_problem(track) == "":
			await _build_item(BuildMode.Tab.CAMP, "track:" + track)


## 白天剩下的时间接着拆东西。
func _wait_for_night() -> void:
	while not main.state.clock.is_night() and clock < _LIMIT and failures < 12:
		var goal := main.state.salvaged + 4
		if main.state.clock.seconds_left() > 60.0 and main.world._models.size() > 20:
			await _salvage_until(func() -> bool: return main.state.salvaged >= goal or main.state.clock.is_night())
			continue
		await _go_inside()
		await _seconds(minf(2.0, main.state.clock.seconds_left() + 0.1))


## 回车上展开营地，守在炮台后面打一夜。没子弹了或者 _style 是 melee 就下车抡武器，伤重了回车里躲着。
func _spend_night() -> void:
	if _on_watch or not main.state.clock.is_night():
		return
	_on_watch = true
	var state := main.state
	var nights := state.nights
	var began := clock
	var kills := state.kills
	var before := state.car_health
	var lowest := state.health
	var losses := _losses
	while state.clock.is_night() and clock - began < 400.0:
		await _close_dialogs()
		var tired := state.health < state.max_health() * 0.35 and state.supplies["medkit"] == 0
		if main.flow.state == GameFlow.State.IN_CAR:
			if _style != "melee" and state.car_health > 0.0:
				await _set_camp(true)
			if state.car_health < state.build.durability() * 0.5 and state.recipe_problem("repair") == "" and state.car_health > 0.0:
				await _repair(3)
			elif _style == "gun" and state.car_health > 0.0 and state.supplies["ammo"] > 5 and not main.switching:
				await _menu("gun")
				await _man_gun()
			elif state.health > state.max_health() * 0.6 and state.car_health > 0.0 and not main.switching:
				await _menu("exit")
			else:
				await _seconds(0.5)
			continue
		if not await _stay_alive():
			continue
		if tired or _style == "gun" and state.supplies["ammo"] > 25 and main._near_car():
			_hold_attack(false)
			await _go_inside()
			continue
		lowest = minf(lowest, state.health)
		var player := main.player.position
		var foe := main.battle.nearest(player, 30.0, false)
		var ready := foe != null and foe.position.distance_to(player) < state.weapon().reach() + foe.radius + 0.2
		_hold_attack(foe != null and (ready or state.weapon().is_gun() and main.battle.locked_target() != null))
		var goal := foe.position if foe != null and foe.position.distance_to(main.car.position) < 14.0 and not main.car.camp.separates(player, foe.position) else main.car.to_global(Vector3(3.5, 0, 0))
		if ready or goal.distance_to(player) < 1.5:
			_push_stick(Vector3.ZERO)
		else:
			var path := main.world.grid.path(player, goal)
			var at := path[mini(1, path.size() - 1)] if not path.is_empty() else Vector2(goal.x, goal.z)
			_push_stick(Vector3(at.x - player.x, 0, at.y - player.z))
		await _frame()
	_push_stick(Vector3.ZERO)
	_hold_attack(false)
	await _until_ready()
	await _close_dialogs()
	print("  第 %d 夜%s：%d 秒，杀 %d，车体 %d → %d，生命最低 %d" % [nights + 1, "守住" if _losses == losses else "没守住",
		clock - began, state.kills - kills, before, state.car_health, lowest])
	_on_watch = false
	await _repair(8)


## 守在炮台后面，挑最近的打，直到天亮、没子弹或者车快不行了。
func _man_gun() -> void:
	var state := main.state
	while main.flow.state == GameFlow.State.GUNNING and state.clock.is_night():
		if main.hud.is_dialog_open():
			await _close_dialogs()
		if state.supplies["ammo"] <= 0 or state.car_health < state.build.durability() * 0.5 and state.recipe_problem("repair") == "":
			break
		var foe := main.battle.nearest(main.car.position, 34.0, false)
		if foe != null:
			main.gunner.look_at_point(foe.chest())
		_hold_attack(foe != null)
		await _frame()
	_hold_attack(false)
	await _until_ready()
	await _close_dialogs()
	if main.flow.state == GameFlow.State.GUNNING:
		await _frame()
		await _tap(main.hud._context)


func _repair(times: int) -> void:
	if main.state.recipe_problem("repair") != "":
		return
	await _go_inside()
	if main.flow.state != GameFlow.State.IN_CAR:
		return
	await _menu("build")
	for i in times:
		if main.state.recipe_problem("repair") != "" or main.state.build.durability() - main.state.car_health < 20.0:
			break
		await _build_item(BuildMode.Tab.SUPPLIES, "supply:repair")
	await _tap(main.hud.build_panel._done)


func _travel(zone: int) -> void:
	if main.flow.zone_index == zone:
		return
	await _spend_night()
	await _go_inside()
	await _menu("map")
	await _tap(main.hud._zone_buttons[zone])
	_check(main.flow.state == GameFlow.State.CRUISING, "能开去%s" % ZonePlan.ZONES[zone]["name"])
	if main._manual:
		await _tap(main.hud._drive_menu["auto"])
	var end := clock + 120.0
	while main.flow.state == GameFlow.State.CRUISING and clock < end:
		await _frame()
		if main.hud._menu["pick"].is_visible_in_tree():
			await _tap(main.hud._menu["pick"])
	await _until_ready()
	_check(main.flow.zone_index == zone, "能开到%s" % ZonePlan.ZONES[zone]["name"])


## 走到任务地点并按下按钮。
func _visit(target: String) -> void:
	if main.state.is_zombie and World.LANDMARKS[target].has("look"):
		await _cure()
	for attempt in 12:
		await _go_outside()
		var reached := await _walk_to(main.world.plan.landmarks[target], func() -> bool:
			return main.world.nearest_landmark(main.player.position) == target)
		if reached:
			await _frame()
			await _tap(main.hud._context)
			await _close_dialogs()
			await _frame()
			return
	_check(false, "走得到%s" % target)


func _recruit_can() -> void:
	await _visit("can")
	# 回车的路上可能天黑，材料被抢走，那就再攒一次。
	for attempt in 4:
		if main.state.build.has("bed"):
			break
		await _salvage_until(func() -> bool: return main.state.build.craft_problem("bed") == "")
		await _go_inside()
		await _menu("build")
		await _build_facility("bed")
		await _tap(main.hud.build_panel._done)
	_check(main.state.build.has("bed"), "能放一张床")
	await _salvage_until(func() -> bool: return main.state.build.cost_problem(Quests.CAN_COST) == "")
	await _visit("can")
	_check(main.state.flags.has("can_joined"), "阿灿能上车")


func _cure() -> void:
	await _salvage_until(func() -> bool: return main.state.supplies["serum"] > 0 or main.state.recipe_problem("serum") == "")
	if main.state.supplies["serum"] == 0:
		await _go_inside()
		await _menu("build")
		await _build_item(BuildMode.Tab.SUPPLIES, "supply:serum")
		await _tap(main.hud.build_panel._done)
	await _go_outside()
	await _tap(main.hud._quick["serum"])
	_check(not main.state.is_zombie, "血清能变回人")
