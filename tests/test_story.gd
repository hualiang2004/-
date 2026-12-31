extends "res://tests/game_test.gd"
## 机器人只靠模拟手指，从家里醒来玩到开着小屋守住第一波尸潮，中途不改任何数值。
## 后半程在 test_late.gd，从住进小屋以后接着玩到疫苗做好，两半可以同时跑。
## 跑完会打印每一步用了多少游戏时间、受了多少伤，用来调难度。

const _ENOUGH_AMMO := 110 ## 入夜前弹药要备到这么多
const _LIMIT := 25200.0 ## 游戏里七个小时还没做完就算失败，机器人一局要四个半到七个小时

var _losses := 0
## 在车上守了几夜，输的也算。
var _watched := 0
var _faints := 0
## 第几秒开始第一次守车。
var _first_guard := 0.0
## 正在守着车过夜。
var _on_watch := false
var _visited := {}
## 哪一天的守夜已经准备过。
var _ready_for := 0
## 哪一天已经专门备过弹药。
var _stocked := 0
## 哪一天入夜前已经补过弹药。
var _topped := 0
## 夜里怎么守：gun 上炮台，melee 站在车边抡武器。
var _style := "gun"
## 顺路去打过的首领。
var _tried := {}


func run() -> void:
	var number := int(OS.get_environment("STORY_SEED")) if OS.has_environment("STORY_SEED") else 1
	seed(number)
	SaveFile.new(TEST_SAVE).erase()
	await _begin()
	main.state._random.seed = number
	main.battle._random.seed = number
	main.battle.player_down.connect(func() -> void: _faints += 1)
	main.battle.car_destroyed.connect(func() -> void:
		_losses += 1
		var near := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.alive and main.car.distance_to(foe.position) < 4.0)
		print("    车被拆烂：%02d 点，%s，围着 %s" % [int(main.state.clock.hour), GameFlow.State.keys()[main.flow.state],
			near.map(func(foe: Zombie) -> String: return foe.kind + ("潮" if foe.has_meta("wave") else ("夜" if foe.has_meta("night") else "")))]))

	while main.state.step < Quests.index_of(_goal()) and clock < _LIMIT and failures < 12:
		var id: String = Quests.step(main.state)["id"]
		var began := clock
		if main.state.lit.has("bench"):
			await _craft_weapon()
		await _do_step(id)
		await _frame()
		_note(id, clock - began)
	_finish()
	await _close_dialogs()
	_stop_game()


func _begin() -> void:
	await _start_game(true)
	_check(main.hud.is_dialog_open(), "打开游戏先看到标题")
	await _dialog()


## 玩到哪一步为止。
func _goal() -> String:
	return "farm"


func _finish() -> void:
	_check(main.state.step >= Quests.index_of("farm"), "机器人能从家里醒来，开车出城，守住第一波尸潮")
	_check(_faints <= 3, "昏倒 %d 次" % _faints)
	_check(_first_guard > 0.0 and _first_guard < 100.0 * 60.0, "手快的人 100 分钟内开始第一次守车：%.1f 分" % (_first_guard / 60.0))
	_report()


func _report() -> void:
	print("工坊 %d 级，机器 %s，分解 %d 件，交单 %d 张" % [main.state.factory.level(), main.state.factory.levels, main.state.factory.ground, main.state.factory.delivered])
	print("人物 %s，晶体 %s，点亮 %s" % [main.state.hero.levels, main.state.hero.crystals, main.state.lit.keys()])


func _note(id: String, spent: float) -> void:
	var state := main.state
	print("%-8s %5.0f 秒（累计 %4.1f 分）拆 %d 生命 %d 饱食 %d 感染 %d 弹药 %d 车体 %d/%d 杀 %d 昏倒 %d 车烂 %d 第 %d 天 %02d 点 %s" % [
		id, spent, clock / 60.0, state.salvaged, state.health, state.food, state.infection, state.supplies["ammo"],
		state.car_health, state.build.durability(), state.kills, _faints, _losses, state.clock.day, int(state.clock.hour), state.weapon().full_title()])


func _do_step(id: String) -> void:
	var state := main.state
	var rival: String = Bosses.HINTS.get(id, "")
	if rival in Bosses.missing(state) and not _tried.has(rival):
		# 主线提到谁就顺路去会一会，打不过先放着。
		_tried[rival] = true
		await _hunt(rival, 1)
	match id:
		"blood":
			for rest in Bosses.missing(state):
				await _hunt(rest, 6)
			_check(Bosses.missing(state).is_empty(), "五份血样凑得齐，还差%s" % Bosses.names(Bosses.missing(state)))
		"radio":
			await _walk_to(WorldMap.LANDMARKS["radio"], func() -> bool: return main.world.nearest_landmark(main.player.position) == "radio")
			await _frame()
			await _tap(main.hud.button("context"))
			await _close_dialogs()
		"last_night":
			await _wait_for_night()
			await _spend_night()
		"city_exit":
			await _go_inside()
			await _auto_drive(WorldMap.LANDMARKS["city_exit"] + Vector3(0, 0, -30))
		"gather":
			await _salvage_until(func() -> bool: return state.salvaged >= 4)
		"unload":
			await _drop_off()
			await _salvage_until(func() -> bool: return Quests.step(state)["id"] != "unload")
			await _drop_off()
		"bench", "stone", "pick", "board", "crowbar", "wrench", "power":
			await _light(id)
		"turret":
			while state.build.armed_slots().is_empty() and clock < _LIMIT and failures < 12:
				await _gather_for(Catalog.MOUNTS["turret"]["cost"])
				await _go_inside()
				await _menu("build")
				await _build_item("mount:turret")
				await _tap(main.hud.build_panel.button("done"))
		"trees":
			await _salvage_until(func() -> bool: return state.flags.has("trees"), ["tree", "pine"])
		"fire":
			await _light("fire_pit")
			await _light("straw")
		"night":
			await _wait_for_night()
			await _spend_night()
		"cart":
			await _light("spear")
			await _light("cart")
		"chassis":
			await _dismantle("scrap", "scrap_pile")
		"engine":
			await _dismantle("engine", "dead_sedan")
		"battery":
			await _dismantle("battery", "dead_pickup")
		"frame":
			await _salvage_until(func() -> bool: return state.parts.get("tire", 0) >= 4 or state.build.fitted.has("wheels"), ["tires"])
			var parts_cost := {}
			for part in state.car_parts_left():
				var cost: Dictionary = Tech.CAR_PARTS[part].get("cost", {})
				for material: String in cost:
					parts_cost[material] = parts_cost.get(material, 0) + cost[material]
			await _gather_for(parts_cost)
			await _go_to(Shop.at("bay") + Vector3(-3.2, 0, 0), func() -> bool: return main._at_bay())
			for i in 7:
				await _frame()
				if main._at_bay():
					await _tap(main.hud.button("context"))
					await _seconds(0.3)
		"drive":
			await _go_inside()
			await _auto_drive(WorldMap.origin(WorldMap.zone_index(0)))
		"hut":
			await _travel(WorldMap.LANDMARKS["camp_field"])
			await _raise_car(2)
		"sturdy", "double", "fire_truck", "fort":
			await _raise_car(state.build.car_level + 1)
		"camp":
			var build := state.build
			while build.levels["fence"] == 0 and clock < _LIMIT and failures < 12:
				await _gather_for(build.next_level("fence")["cost"])
				await _go_inside()
				await _menu("build")
				await _build_item("track:fence")
				await _tap(main.hud.build_panel.button("done"))
			await _set_camp(true)
			_check(main.car.camp.is_fenced(), "能展开护栏")
		"van":
			await _visit("plan_van")
			await _raise_car(4)
		"tunnel":
			await _travel(WorldMap.LANDMARKS["tunnel"])
			await _salvage_until(func() -> bool: return state.flags.has("tunnel"), ["blockade"])
		"defend":
			if _losses > 0:
				# 输过就先攒料修车、补弹药，不空着手再硬守。
				if state.is_zombie:
					await _cure()
				await _gather_for({"scrap": 40, "parts": 5})
			while _is_early() and state.supplies["ammo"] < 90 and not state.clock.is_night() and clock < _LIMIT and failures < 12:
				await _gather_for({"scrap": 5, "parts": 1})
				await _go_inside()
				await _menu("build")
				while state.recipe_problem("ammo") == "" and state.supplies["ammo"] < 90:
					await _build_item("supply:ammo")
				await _tap(main.hud.build_panel.button("done"))
			await _prepare(1)
			await _wait_for_night()
			await _spend_night()
		"roof_kit", "old_trailer", "cooler", "cooler_pad", "plan_fire", "wreck_fire", "big_gen", "gen_pad", "blast_plate", "synth":
			await _add_guns()
			await _visit(Quests.step(state)["at"])
		"sample", "farm", "filter", "deliver", "lab":
			if id == "lab":
				await _prepare(2)
			await _visit(Quests.step(state)["at"])
			if id == "filter":
				await _recruit_can()
		"final":
			# 车没修好、弹药不够就先去别处攒，不硬上。
			for i in 4:
				if state.flags.has("vaccine"):
					break
				await _prepare(2)
				if state.siege_checklist().all(func(row: Dictionary) -> bool: return row["ready"]) and state.build.armed_slots().size() >= 3:
					break
				if state.build.armed_slots().size() < 3:
					await _gather_for(Catalog.MOUNTS["scatter" if state.build.slots_with("scatter").is_empty() else "mortar"]["cost"])
				else:
					await _gather_for({"scrap": 60, "parts": 12})
			if state.flags.has("vaccine"):
				return
			await _travel(WorldMap.LANDMARKS["synth"])
			await _prepare(2)
			await _wait_for_night()
			await _spend_night()


# ---- 攒料和点树 ----

## 点亮一个节点，前面没亮的先点。
func _light(id: String) -> void:
	var state := main.state
	for other: String in Tech.NODES[id]["needs"]:
		if not state.lit.has(other):
			await _light(other)
	while not state.lit.has(id) and clock < _LIMIT and failures < 12:
		await _gather_for(state.build.project_left("tech:" + id, Tech.NODES[id]))
		await _invest(id)
	await _set_out()
	print("  点亮%s：第 %.1f 分钟，拆了 %d 件，第 %d 天 %02d 点" % [Tech.title(id), clock / 60.0, state.salvaged, state.clock.day, int(state.clock.hour)])


## 点亮了还在背包里的设施，在家就摆出来：篝火摆屋外，别的摆屋里。
func _set_out() -> void:
	for id in main.state.build.homestead.packed(main.state.lit):
		for attempt in 3:
			if not main.flow.is_on_foot() or main.state.clock.is_night() or main.player.position.distance_to(Shop.at("piles")) > 75.0:
				return
			var outside := id == "fire"
			var stand := Shop.at("fire") if outside else Shop.at("straw") + Vector3(-1.4, 0, 0)
			await _go_to(stand, func() -> bool: return Shop.is_inside(main.player.position) != outside and main.player.position.distance_to(stand) < 3.0)
			if not main.flow.is_on_foot() or main.hud.is_dialog_open():
				continue
			if await _put_out(id):
				print("  摆下%s：%s" % [Homestead.title(id), main.state.build.homestead.placed[id].origin])
				break


## 车大了炮台也得跟上：4 级起至少两座，6 级起三座。
func _add_guns() -> void:
	var build := main.state.build
	for id: String in ["scatter", "mortar"]:
		if build.armed_slots().size() >= (3 if build.car_level >= 6 else 2 if build.car_level >= 4 else 1) or not build.slots_with(id).is_empty():
			continue
		await _gather_for(Catalog.MOUNTS[id]["cost"])
		await _go_inside()
		await _menu("build")
		await _build_item("mount:" + id)
		await _tap(main.hud.build_panel.button("done"))


## 料堆里还差这些，一趟趟去捡，够了就停。
func _gather_for(cost: Dictionary) -> void:
	var build := main.state.build
	var missing := func() -> Array:
		return cost.keys().filter(func(id: String) -> bool:
			return Catalog.MATERIALS.has(id) and build.materials[id] < mini(cost[id], build.storage()))
	# 连背着的一起算还缺什么。
	var lacking := func() -> Array:
		return cost.keys().filter(func(id: String) -> bool:
			return Catalog.MATERIALS.has(id) and build.materials[id] + _carried(id) < mini(cost[id], build.storage()))
	while _is_early() and not missing.call().is_empty() and clock < _LIMIT and failures < 12:
		# 前半程料少，真人看着数，够了就回家，不会非把背包塞满。
		while not lacking.call().is_empty() and not _is_full() and clock < _LIMIT and failures < 12:
			var wanted: Array = lacking.call()
			var count := main.state.salvaged
			await _salvage_until(func() -> bool: return main.state.salvaged > count or _is_full(), _props_with(wanted))
		await _drop_off()
	# 攒料时把最后一夜守完了，就不用再攒。
	while not missing.call().is_empty() and clock < _LIMIT and failures < 12 and not main.state.flags.has("vaccine"):
		var wanted: Array = missing.call()
		if not main.flow.is_on_foot():
			# 背着满满一包坐在车里，不下车倒不掉，会原地打转。
			await _go_outside()
		if "steel" in wanted:
			# 熔炉自己炼，先保证废铁和木头够。
			for id: String in ["scrap", "wood"]:
				if build.materials[id] < Factory.RESERVE + 18:
					wanted.append(id)
			if wanted.size() == 1:
				# 料够了，等炉子炼。
				await _close_dialogs()
				if main.state.clock.seconds_left() < 70.0 or main.state.clock.is_night():
					await _prepare(1)
					await _wait_for_night()
					await _spend_night()
				await _seconds(9.0)
				continue
		var before := main.state.salvaged
		# 连背着的一起算够了就回去倒，不用等背包塞满；钢材是炼出来的，炉子要吃的料另外算。
		var enough := {}
		for id: String in wanted:
			if id != "steel":
				enough[id] = mini(cost.get(id, 0) if id in missing.call() else Factory.RESERVE + 36, build.storage())
		await _salvage_until(func() -> bool:
			return main.state.salvaged >= before + 40 or _is_full() or enough.keys().all(func(id: String) -> bool: return build.materials[id] + _carried(id) >= enough[id]), _props_with(wanted))
		await _drop_off()
		if main.state.lit.has("grinder"):
			await _seconds(4.0)


## 能拆出这几种材料的东西。
func _props_with(materials: Array) -> Array:
	return Props.ALL.keys().filter(func(prop: String) -> bool:
		return Props.ALL[prop]["cost"].keys().any(func(id: String) -> bool: return id in materials))


## 身上背着的这种材料，倒进料堆能得多少。散料已经是材料，整件的还剩一半在壳里。
func _carried(id: String) -> int:
	var sum: int = main.state.chips.get(id, 0)
	for prop in main.state.bag:
		sum += Props.ALL[prop]["cost"].get(id, 0) - Props.chipped(prop).get(id, 0)
	return sum


## 还没守住第一次车。
func _is_early() -> bool:
	return main.state.step < Quests.index_of("farm")


func _is_full() -> bool:
	return main.state.bag_used() >= main.state.bag_size()


## 背着的东西送回去：有车送到车边，没车送回修车铺。
func _drop_off() -> void:
	if main.state.is_loaded() and main.flow.state == GameFlow.State.IN_CAR:
		# 背着满满一包坐在车里，不下车倒不掉，会原地空转。
		await _go_outside()
	if not main.state.is_loaded() or not main.flow.is_on_foot():
		return
	var car_near := main.state.build.stage != CarBuild.Stage.PARTS
	for attempt in 6:
		if car_near:
			await _go_to(main.car.exit_spots()[0], func() -> bool: return main._near_pile())
		else:
			await _go_to(Shop.at("piles") + Vector3(0, 0, 1.5), func() -> bool: return Shop.is_home(main.player.position))
		if main.state.clock.is_night():
			await _spend_night()
		await _seconds(0.2)
		if main._near_pile():
			break
	if _is_full():
		# 料堆满了，剩下的不要了。
		main.state.empty_bag()


## 去任务地点，把那一件指定的东西拆了。
func _dismantle(landmark: String, prop: String) -> void:
	var state := main.state
	if state.bag_problem(prop).begins_with("背满"):
		await _drop_off()
	var flag := main.state.step
	while main.state.step == flag and clock < _LIMIT and failures < 12:
		if state.clock.seconds_left() < 60.0:
			await _wait_for_night()
			await _spend_night()
		await _go_to(WorldMap.LANDMARKS[landmark], func() -> bool:
			return main.player.position.distance_to(WorldMap.LANDMARKS[landmark]) < 12.0)
		await _salvage_until(func() -> bool: return main.state.step != flag or main.player.position.distance_to(WorldMap.LANDMARKS[landmark]) > 30.0, [prop])


# ---- 走路和打架 ----

func _walk_to(target: Vector3, close_enough: Callable, limit := 90.0) -> bool:
	if main.shop.has_door() and Shop.is_inside(target) != Shop.is_inside(main.player.position):
		await _pass_door(limit)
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
		while path.size() > 1 and path[0].distance_to(here) < 0.45:
			path.remove_at(0)
		_push_stick(Vector3(path[0].x - here.x, 0, path[0].y - here.y))
		await _frame()
	_push_stick(Vector3.ZERO)
	return false


## 走远路：沿着马路一段段走，到了附近再直走过去。
func _go_to(target: Vector3, close_enough: Callable) -> bool:
	for leg in 60:
		if not main.flow.is_on_foot() or clock > _LIMIT:
			return false
		var here := main.player.position
		if close_enough.call():
			return true
		if here.distance_to(target) < 75.0:
			return await _walk_to(target, close_enough, 60.0)
		var way := WorldMap.route(here, target)
		var ahead := way[0]
		if here.distance_to(way[0]) < 12.0:
			var left := 40.0
			for i in way.size() - 1:
				var length := way[i].distance_to(way[i + 1])
				ahead = way[i].move_toward(way[i + 1], left)
				left -= length
				if left <= 0.0:
					break
		if not await _walk_to(ahead, func() -> bool: return main.player.position.distance_to(ahead) < 4.0, 25.0) and not main.flow.is_on_foot():
			return false
		if main.state.clock.is_night():
			return false
	return false


## 封了门以后寻路过不去，自己人走到门口推门进出。
func _pass_door(limit: float) -> void:
	var out := Shop.at("door") + Vector3(-1.6, 0, 0)
	var inside := Shop.at("door") + Vector3(1.8, 0, 0)
	var entering := not Shop.is_inside(main.player.position)
	var from := out if entering else inside
	var to := inside if entering else out
	if await _walk_to(from, func() -> bool: return main.player.position.distance_to(from) < 0.7, limit):
		var end := clock + 4.0
		while main.player.position.distance_to(to) > 0.6 and clock < end:
			_push_stick(to - main.player.position)
			await _frame()
		_push_stick(Vector3.ZERO)


## 够得着就站住打。返回正在打。
func _fight_nearby() -> bool:
	var player := main.player.position
	var foe := main.battle.nearest(player, main.state.own_weapon().reach() + 0.8, false)
	if foe == null or main.state.is_zombie or not foe.hunting \
			or not main.battle.can_see(player + Vector3.UP * 1.1, foe.chest()):
		_hold_attack(false)
		return false
	_take_weapon()
	_hold_attack(true)
	# 前期的武器一下打不死，边打边退，让它够不着；退到武器快够不着就站住。
	var back := (player - foe.position) * Vector3(1, 0, 1)
	_push_stick(_way_back(back.normalized()) if back.length() - foe.radius < main.state.own_weapon().reach() - 0.5 else Vector3.ZERO)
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
		await _use_medkit()
	if state.food < 40.0 and state.supplies["food"] > 0:
		await _reveal("supply:food")
		await _tap(main.hud.button("food"))
	return true


## 在车里把营地展开或者收起。
func _set_camp(out: bool) -> void:
	if not main.state.build.has_camp() or main.car.camp.is_out() == out:
		return
	await _frame()
	if main.hud.is_dialog_open():
		return
	await _tap(main.hud.button("camp"))
	if main.hud.is_dialog_open():
		# 按下去的那一刻正好弹出对话框，下次再来。
		return
	_check(main.car.camp.is_out() == out, "营地能展开和收起（%s，弹窗 %s，切换中 %s）" % [
		GameFlow.State.keys()[main.flow.state], main.hud.is_dialog_open(), main.switching])


func _go_outside() -> void:
	await _close_dialogs()
	if main.flow.state == GameFlow.State.BUILDING:
		# 改造的时候弹出结局，“完成”那一下点在弹窗上了。
		await _tap(main.hud.build_panel.button("done"))
	if main.flow.state in [GameFlow.State.IN_CAR, GameFlow.State.EXPLORING] and main.car.camp.is_out() and not main.state.clock.is_night() \
			and (main.flow.state == GameFlow.State.IN_CAR or main.hud.button("camp") != null):
		await _set_camp(false)
	if main.flow.state in [GameFlow.State.IN_CAR, GameFlow.State.DRIVING]:
		await _menu("exit")
		if main.hud.is_dialog_open() and main.flow.state != GameFlow.State.EXPLORING:
			# 按下去的那一刻正好弹出对话框（比如刚升完车），和人一样关掉再按一次。
			await _close_dialogs()
			await _menu("exit")
	_check(main.flow.state == GameFlow.State.EXPLORING, "能下车：现在 %s，弹窗 %s" % [GameFlow.State.keys()[main.flow.state], main.hud.is_dialog_open()])


## 坐进车里；骨架车坐上去就是驾驶座，还没有车就回修车铺。
func _go_inside() -> void:
	await _close_dialogs()
	if main.flow.state != GameFlow.State.EXPLORING:
		return
	if main.state.build.stage == CarBuild.Stage.PARTS:
		await _go_to(Shop.at("straw") + Vector3(-1.4, 0, 0), func() -> bool: return Shop.is_inside(main.player.position))
		return
	var button := "context" if main.state.build.is_home() else "drive"
	for attempt in 8:
		var reached := await _go_to(main.car.exit_spots()[0], func() -> bool:
			return main._near_car() and (main._context_text() == "上车" or button == "drive"))
		if reached and main.flow.state == GameFlow.State.EXPLORING:
			await _frame()
			await _tap(main.hud.button(button))
		await _close_dialogs()
		if main.flow.state == GameFlow.State.BUILDING:
			# 路上过了最后一夜，修车的时候弹出结局，“完成”那一下点在弹窗上了。
			await _tap(main.hud.build_panel.button("done"))
		if main.flow.state in [GameFlow.State.IN_CAR, GameFlow.State.DRIVING]:
			return
	_check(false, "能回到车上，人在 %s，地面高 %.1f，车在 %s，提示 %s，%s，%s" % [main.player.position, main.world.height(main.player.position), main.car.position, main._context_text(), "丧尸" if main.state.is_zombie else "人", GameFlow.State.keys()[main.flow.state]])


# ---- 各种事 ----

## 就近拆，直到 done。props 不空时只拆这几种，附近没有就换个地方。
func _salvage_until(done: Callable, props: Array = []) -> void:
	var skipped := {}
	var state := main.state
	var saved: bool = state.flags.has("vaccine")
	while not done.call() and clock < _LIMIT and failures < 12:
		if state.flags.has("vaccine") and not saved:
			# 攒料攒到天黑，顺带把最后一夜守完了，不用再攒。
			return
		if state.clock.is_night() or not state.build.is_home() and state.clock.seconds_left() < 15.0 + main.player.position.distance_to(Shop.at("straw")) / 4.0:
			await _wait_for_night()
			await _spend_night()
		if state.clock.seconds_left() < 240.0 and _topped != state.clock.day:
			_topped = state.clock.day
			await _stock_ammo()
			continue
		if state.build.is_home() and state.clock.seconds_left() < 70.0 and _ready_for != state.clock.day:
			# 天快黑了，先回车里把弹药和护栏备好。
			_ready_for = state.clock.day
			await _prepare(1)
			continue
		if _is_full():
			await _drop_off()
			if state.build.is_home() and state.lit.has("grinder"):
				await _use_factory()
			continue
		await _go_outside()
		var best := -1
		var best_distance := INF
		for spot in main.world.standing_spots():
			if skipped.has(spot.id) or not props.is_empty() and not spot.prop in props or state.bag_problem(spot.prop) != "":
				continue
			var distance := spot.position.distance_to(main.player.position)
			if distance < best_distance:
				best = spot.id
				best_distance = distance
		if best < 0:
			await _go_elsewhere(props)
			skipped.clear()
			continue
		var target := main.world.spot(best)
		var reached := await _walk_to(target.position, func() -> bool:
			if main.player.position.distance_to(target.position) < 4.0 and not main._has_foe():
				_take_tool(target.prop)
			return main._target_spot() == best, 40.0)
		if not reached:
			if main.flow.state == GameFlow.State.EXPLORING:
				skipped[best] = true
			continue
		var before := state.salvaged
		await _frame()
		main.player.face(target.position)
		_take_tool(target.prop)
		_hold_attack(true)
		var end := clock + 14.0
		while main._target_spot() == best and clock < end:
			if _fight_nearby():
				break
			_hold_attack(true)
			await _frame()
		_hold_attack(false)
		if state.salvaged == before and clock >= end:
			skipped[best] = true
	if skipped.size() > 5:
		print("够不着的东西：", skipped.size())


## 附近没有要的了，去还没去过的最近的地方看看；都去过了就等过夜，东西会重新出现。
func _go_elsewhere(props: Array) -> void:
	var here := main._focus()
	var best := -1
	var best_length := INF
	for index in WorldMap.count():
		if WorldMap.arms(index) == 0 or main.world.is_loaded(index) and WorldMap.zone_of(index) < 0 or _visited.has(index):
			continue
		var way := WorldMap.route(here, WorldMap.origin(index))
		var length := Driver.route_length(way) * (0.5 if WorldMap.zone_of(index) >= 0 else 1.0)
		if WorldMap.crosses_tunnel(way) and not main.state.flags.has("tunnel"):
			continue
		if length < best_length:
			best = index
			best_length = length
	if best < 0:
		_visited.clear()
		await _wait_for_night()
		await _spend_night()
		return
	_visited[best] = true
	print("  附近没有%s了，去%s" % [props.slice(0, 3), WorldMap.title(best)])
	if main.state.build.stage != CarBuild.Stage.PARTS:
		await _travel(WorldMap.origin(best))
	else:
		await _go_to(WorldMap.origin(best), func() -> bool: return main.player.position.distance_to(WorldMap.origin(best)) < 20.0)


## 像人一样打开背包，把晶体花在力量、体质和枪法上。
func _spend_crystals() -> void:
	var hero := main.state.hero
	if not hero.can_upgrade_any():
		return
	await _go_inside()
	await _frame()
	await _tap(main.hud.button("bag"))
	var panel := main.hud.bag_panel
	await _tap(panel.tab_button(BagPanel.Tab.HERO))
	for i in 40:
		var best := ""
		for stat: String in ["power", "body", "will", "speed", "luck", "aim"]:
			if hero.upgrade_problem(stat) == "" and (best == "" or hero.levels[stat] < hero.levels[best]):
				best = stat
		if best == "":
			break
		await _tap(panel.grid().button("stat:" + best))
		await _tap(panel.action_button(0))
		_check(i < 39, "晶体花得出去：%s，页 %s，开着 %s，弹窗 %s，切换中 %s，%s" % [best, panel._tab, panel.visible, main.hud.is_dialog_open(), main.switching, GameFlow.State.keys()[main.flow.state]])
	await _tap(panel.close_button())


## 一趟趟攒料往下一级车里投，投满了就升级。
func _raise_car(level: int) -> void:
	var build := main.state.build
	while build.car_level < level and clock < _LIMIT and failures < 12:
		var before := main.state.salvaged
		var left := build.project_left(build.car_project(), build.next_car())
		await _gather_for(left)
		for id: String in left:
			if Components.ALL.has(id) and main.state.parts.get(id, 0) < left[id]:
				await _salvage_until(func() -> bool: return main.state.parts.get(id, 0) >= left[id], _dropping(id))
		await _invest(Garage.CAR)
		if build.car_level < level and main.state.salvaged == before:
			await _salvage_until(func() -> bool: return main.state.salvaged >= before + 14)
	print("  车升到 %d 级：第 %.1f 分钟，拆了 %d 件，人物 %d 级，第 %d 天 %02d 点" % [build.car_level, clock / 60.0, main.state.salvaged, main.state.hero_level(), main.state.clock.day, int(main.state.clock.hour)])


## 拆哪些东西会掉这个部件。
static func _dropping(id: String) -> Array:
	return Props.ALL.keys().filter(func(prop: String) -> bool: return id in Props.ALL[prop].get("comps", []))


## 在成长页里点中一格，把手上的料投进去。
func _invest(id: String) -> void:
	if not (main.flow.is_on_foot() or main.flow.state == GameFlow.State.IN_CAR):
		return
	await _close_dialogs()
	await _menu("tree")
	await _tap(main.hud.tech_panel.tile(id))
	await _tap(main.hud.tech_panel.action_button())
	await _tap(main.hud.tech_panel.close_button())
	await _until_ready()


## 照配方做出现在做得出的最好的一把拿着，晶体够就强化；最好的枪装到炮台上。
func _craft_weapon() -> void:
	var state := main.state
	var book := Gear.WEAPONS.keys() + Gear.PLANS.keys()
	book.sort_custom(func(a: String, b: String) -> bool: return _worth(Gear.sample(a)) > _worth(Gear.sample(b)))
	for id: String in book:
		if _worth(Gear.sample(id)) <= _worth(state.weapons[_best_weapon(_worth)]) if not state.weapons.is_empty() else false:
			break
		if state.weapons.size() >= GameState.MAX_WEAPONS and Gear.is_known(state, id):
			state.scrap_weapon(_best_weapon(func(weapon: Weapon) -> float: return -_worth(weapon)))
		if Gear.make(state, id):
			print("  做了：%s｜%s" % [state.weapons[-1].full_title(), state.weapons[-1].summary()])
			break
	if state.weapons.is_empty():
		return
	state.take_up(_best_weapon(_worth))
	for i in 30:
		if state.strengthen_problem(state.equipped) != "" or state.hero.levels["power"] < 2:
			break
		state.strengthen(state.equipped)
	var gun := _best_weapon(func(weapon: Weapon) -> float: return weapon.gun_dps())
	if state.weapons[gun].is_gun() and state.build.custom_slot() != "" and state.turret_weapon != gun and state.weapons[gun].gun_dps() > 34.0:
		state.turret_weapon = gun
		main.car.rebuild(state.build, state.turret_gun())
	await _frame()


static func _worth(weapon: Weapon) -> float:
	return weapon.melee_damage() / weapon.swing_seconds() * (1.0 + weapon.reach() * 0.2)


func _best_weapon(value: Callable) -> int:
	var best := 0
	for i in main.state.weapons.size():
		if value.call(main.state.weapons[i]) > value.call(main.state.weapons[best]):
			best = i
	return best


func _use_factory() -> void:
	await _go_inside()
	if main.flow.state != GameFlow.State.IN_CAR:
		return
	await _menu("factory")
	var factory := main.state.factory
	var panel := main.hud.factory_panel
	for id: String in Factory.MACHINES:
		if not factory.owns(id):
			if factory.kit(id) != "" or factory.craft_problem(id) == "":
				if factory.kit(id) == "":
					await _tap(panel.machine_tile(id))
					await _tap(panel.action_button(0))
				# 做好了在背包里，再点一下就是拿去车里摆。
				await _tap(panel.machine_tile(id))
				await _tap(panel.action_button(0))
				await _until_ready()
				if main.build_mode.is_open():
					var good := (main.build_mode._site_problem() if main.build_mode._siting != "" else main.build_mode._held_problem()) == ""
					await _tap(main.hud.build_panel.button("confirm" if good else "cancel"))
					await _tap(main.hud.build_panel.button("done"))
					await _until_ready()
				await _menu("factory")
		elif main.state.build.body != "taxi" and factory.levels[id] < 3 and factory.upgrade_problem(id) == "":
			await _tap(panel.machine_tile(id))
			await _tap(panel.action_button(0))
	for i in 3:
		# 留够自己用的才交货，第一张除外。
		if factory.order_problem(i, main.state) == "" and (factory.delivered == 0 or factory.orders[i]["wants"].keys().all(
				func(id: String) -> bool: return factory.stock(id, main.state) >= factory.orders[i]["wants"][id] * 2 + 10)):
			await _tap(panel.order_tile(i))
			await _tap(panel.action_button(0))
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
	# 弹药先够守一夜，再拿剩下的去升级。
	await _menu("build")
	var enough := main.state.siege_ammo() if Quests.step(main.state)["id"] == "final" else 90
	for i in 30:
		if main.state.supplies["ammo"] >= enough or main.state.recipe_problem("ammo") != "":
			break
		await _build_item("supply:ammo")
	await _tap(main.hud.build_panel.button("done"))
	await _repair(8)
	if level > 1:
		await _invest_spare()
	await _menu("build")
	if build.power_used() >= build.power_supply():
		await _build_item("track:battery")
	await _arm()
	if level > 1:
		for id: String in ["ram", "wind"]:
			await _build_item("mount:" + id)
		for track: String in ["armor", "walls"]:
			await _build_item("track:" + track)
	for i in 8:
		if not main.state.recipe_problem("repair") == "" or build.durability() - main.state.car_health < 20.0:
			break
		await _build_item("supply:repair")
	for id: String in ["medkit", "ammo", "ammo", "ammo", "ammo", "ammo", "ammo"]:
		if main.state.supplies[id] < (2 if id == "medkit" else 120) and main.state.recipe_problem(id) == "":
			await _build_item("supply:" + id)
	await _tap(main.hud.build_panel.button("done"))
	await _use_factory()


## 主线正等着钢材和电子件的时候，别的地方先不花。
func _saves_for_quest(cost: Dictionary) -> bool:
	var id: String = Quests.step(main.state)["id"]
	return cost.has("steel") and id in ["sturdy", "power"] or cost.has("electronics") and id in ["filter", "power", "van", "fire_truck", "fort"]


## 在改造界面里：先把炮位装满，再挑级别最低的升，剩下的材料修营地。
func _arm() -> void:
	var build := main.state.build
	for id: String in ["scatter", "flamer", "tesla", "mortar"]:
		if build.slots_with(id).is_empty() and build.mount_problem(id) == "":
			await _build_item("mount:" + id)
	for i in 4:
		var able := build.armed_slots().filter(func(slot: String) -> bool: return build.gun_problem(slot) == "")
		if able.is_empty():
			break
		able.sort_custom(func(a: String, b: String) -> bool: return build.gun_levels[a] < build.gun_levels[b])
		await _build_item("slot:" + able[0])
	for track: String in ["fence", "spikes", "campfire", "lift"]:
		if build.upgrade_problem(track) == "" and not _saves_for_quest(build.next_level(track)["cost"]):
			await _build_item("track:" + track)


func _wait_for_night() -> void:
	var state := main.state
	if not state.clock.is_night() and state.clock.seconds_left() > 60.0 and _topped != state.clock.day:
		_topped = state.clock.day
		await _stock_ammo()
	if not state.build.is_home() and state.lit.has("straw") and state.lit.has("board") and (state.clock.day == 1 or Quests.step(state)["id"] == "last_night"):
		# 门封好了，白天就能上床，睡着时间过得快。
		while not state.clock.is_night() and clock < _LIMIT and failures < 12:
			if main.player.is_resting():
				await _frame()
				continue
			await _go_to(_station_at("straw"), func() -> bool: return main.shop.nearest(main.player.position) == "straw")
			await _frame()
			if main.shop.nearest(main.player.position) == "straw":
				await _tap(main.hud.button("context"))
			await _seconds(0.3)
	if state.build.is_home() and Quests.step(state)["id"] == "defend":
		# 备好了就坐到驾驶座上等。
		await _go_inside()
		while not state.clock.is_night() and clock < _LIMIT and failures < 12:
			if main.flow.state == GameFlow.State.IN_CAR and not main.player.is_resting():
				main.player.teleport(main.car.driver_spot(), rad_to_deg(main.car.basis.get_euler().y), 0.0)
				await _seconds(0.2)
				await _tap(main.hud.button("use"))
			await _seconds(0.3)
	while not main.state.clock.is_night() and clock < _LIMIT and failures < 12:
		var goal := main.state.salvaged + 4
		if main.state.build.is_home() and main.state.clock.seconds_left() > 60.0 and main.world.standing_spots().size() > 20:
			await _salvage_until(func() -> bool: return main.state.salvaged >= goal or main.state.clock.is_night())
			continue
		await _go_inside()
		await _seconds(minf(2.0, main.state.clock.seconds_left() + 0.1))


## 回车上展开营地，守在炮台后面打一夜。没子弹了或者 _style 是 melee 就下车抡武器，伤重了回车里躲着。
func _spend_night() -> void:
	if _on_watch or not main.state.clock.is_night():
		return
	if not main.state.build.is_home():
		await _sleep_in_shop()
		return
	_on_watch = true
	var state := main.state
	if _first_guard == 0.0:
		_first_guard = clock
		print("  第一次守车：第 %.1f 分钟，弹药 %d，护栏 %d 级，人 %d 级" % [clock / 60.0, state.supplies["ammo"], state.build.levels["fence"], state.hero_level()])
	var nights := state.nights
	var began := clock
	var kills := state.kills
	var before := state.car_health
	var lowest := state.health
	var losses := _losses
	var danger := state.danger()
	var ammo: int = state.supplies["ammo"]
	var guns := state.build.armed_slots().map(func(slot: String) -> String: return "%s%d" % [state.build.mounted[slot], state.build.gun_levels[slot]])
	var where_at := WorldMap.title(WorldMap.index_at(main.car.position))
	while state.clock.is_night() and clock - began < 400.0:
		await _close_dialogs()
		var tired := state.health < state.max_health() * 0.35 and state.supplies["medkit"] == 0
		if main.flow.state == GameFlow.State.IN_CAR:
			if _style != "melee" and state.car_health > 0.0:
				await _set_camp(true)
			if main.switching:
				await _until_ready()
			elif state.car_health < state.build.durability() * 0.5 and state.recipe_problem("repair") == "" and state.car_health > 0.0:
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
		_take_weapon()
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
	if state.flags.has("vaccine"):
		# 零号倒下几秒以后才弹出结局，等它弹完再修车。
		await _seconds(main._FALL_SECONDS + 0.5)
	await _close_dialogs()
	print("  第 %d 夜%s：%d 秒，杀 %d，车体 %d → %d，生命最低 %d；%s，车 %d 级，危险 %d，炮台 %s，护栏 %d 级，弹药 %d → %d" % [nights + 1, "守住" if _losses == losses else "没守住",
		clock - began, state.kills - kills, before, state.car_health, lowest, where_at, state.build.car_level, danger, guns, state.build.levels["fence"], ammo, state.supplies["ammo"]])
	_watched += 1
	_on_watch = false
	await _open_relief()
	await _repair(8)


## 还没有小屋的夜里：躲回修车铺，草床上睡到天亮，门破了就打。
func _sleep_in_shop() -> void:
	_on_watch = true
	var state := main.state
	var nights := state.nights
	var began := clock
	var kills := state.kills
	if main.flow.state == GameFlow.State.DRIVING:
		await _menu("exit")
	while state.clock.is_night() and clock - began < 500.0:
		await _close_dialogs()
		if not main.flow.is_on_foot():
			await _until_ready()
			await _frame()
			continue
		if main.player.is_resting():
			await _frame()
			continue
		if not await _stay_alive():
			continue
		var foe := main.battle.nearest(main.player.position, 7.0, true)
		if foe != null and foe.hunting and not main.shop.separates(main.player.position, foe.position):
			var way := foe.position - main.player.position
			_take_weapon()
			if not _fight_nearby():
				_push_stick(way if way.length() > state.weapon().reach() else Vector3.ZERO)
			await _frame()
			continue
		_hold_attack(false)
		if main.shop.nearest(main.player.position) == "straw" and state.lit.has("straw"):
			_push_stick(Vector3.ZERO)
			await _frame()
			await _tap(main.hud.button("context"))
			await _seconds(1.0)
		elif Shop.is_inside(main.player.position) and not state.lit.has("straw"):
			_push_stick(Vector3.ZERO)
			await _seconds(0.5)
		else:
			await _go_to(_station_at("straw"), func() -> bool: return main.shop.nearest(main.player.position) == "straw" or not state.lit.has("straw") and Shop.is_inside(main.player.position))
			await _frame()
	_push_stick(Vector3.ZERO)
	await _until_ready()
	await _close_dialogs()
	if main.player.is_resting():
		await _tap(main.hud.button("context"))
	print("  第 %d 夜在铺子里过：%d 秒，杀 %d，门 %d，生命 %d，昏倒 %d" % [nights + 1, clock - began, state.kills - kills, state.door, state.health, _faints])
	_on_watch = false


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
		await _tap(main.hud.button("context"))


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
		await _build_item("supply:repair")
	await _tap(main.hud.build_panel.button("done"))


## 手上多的料往武器和防御那条线上投。
func _invest_spare() -> void:
	var state := main.state
	await _menu("tree")
	for id: String in ["furnace", "lathe", "grinder"]:
		if Tech.is_open(state.lit, id) and not state.lit.has(id):
			await _tap(main.hud.tech_panel.tile(id))
			await _tap(main.hud.tech_panel.action_button())
	await _tap(main.hud.tech_panel.close_button())


## 坐车去地图上的一处；还没有小屋时骨架车也行。
## 弹药攒到够守一夜。
func _stock_ammo() -> void:
	var state := main.state
	var short := ceili((_ENOUGH_AMMO - state.supplies["ammo"]) / 20.0)
	if short <= 0 or not state.build.is_home() or state.build.armed_slots().is_empty():
		return
	await _gather_for({"scrap": 5 * short, "parts": short})
	await _go_inside()
	if main.flow.state != GameFlow.State.IN_CAR:
		return
	await _menu("build")
	for i in short:
		if main.flow.state == GameFlow.State.BUILDING and state.recipe_problem("ammo") == "":
			await _build_item("supply:ammo")
	if main.flow.state == GameFlow.State.BUILDING:
		await _tap(main.hud.build_panel.button("done"))


func _travel(at: Vector3) -> void:
	if main.car.position.distance_to(at) < 25.0:
		return
	if main.state.build.is_home() and main.state.clock.seconds_left() < 110.0:
		await _prepare(1)
		await _wait_for_night()
	await _spend_night()
	# 车快散架了就先捡点废铁修好再上路，弹药也备一点。
	var state := main.state
	if state.supplies["ammo"] < 45 and _stocked != state.clock.day:
		_stocked = state.clock.day
		await _stock_ammo()
	if state.build.is_home() and state.car_health < state.build.durability() * 0.5:
		await _gather_for({"scrap": ceili((state.build.durability() * 0.8 - state.car_health) / 80.0) * 10})
		await _repair(8)
	await _go_inside()
	await _auto_drive(at)


func _auto_drive(at: Vector3) -> void:
	for attempt in 3:
		if not main.flow.state in [GameFlow.State.IN_CAR, GameFlow.State.DRIVING]:
			await _spend_night()
			await _go_inside()
		await _menu("map")
		await _tap_at(main.hud.map_panel.screen_point(at))
		await _tap(main.hud.map_panel.go_button())
		if main.hud.map_panel.visible:
			await _tap(main.hud.map_panel.close_button())
		var end := clock + 480.0
		while main.driver.is_auto() and clock < end:
			if main.hud.is_dialog_open():
				await _close_dialogs()
			await _frame()
		await _until_ready()
		await _close_dialogs()
		if main.car.position.distance_to(WorldMap.route(at, at)[0]) < 40.0:
			return
	_check(false, "能开到%s，停在 %s，%s，%s" % [WorldMap.title(WorldMap.index_at(at)), main.car.position, GameFlow.State.keys()[main.flow.state], main.hud.ui.toast_text() if main.hud.ui.has_method("toast_text") else ""])


## 开车到附近，再走到任务地点按下按钮。
func _visit(target: String) -> void:
	if main.state.is_zombie and World.LANDMARKS[target].has("look"):
		await _cure()
	var at: Vector3 = WorldMap.LANDMARKS[target]
	for attempt in 12:
		await _travel(at)
		await _go_outside()
		var reached := await _go_to(at, func() -> bool:
			return main.world.nearest_landmark(main.player.position) == target)
		if reached:
			await _frame()
			await _tap(main.hud.button("context"))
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
		await _gather_for(Catalog.FACILITIES["bed"]["cost"])
		await _go_inside()
		await _menu("build")
		await _build_facility("bed")
		await _tap(main.hud.build_panel.button("done"))
	_check(main.state.build.has("bed"), "能放一张床")
	await _gather_for(Quests.CAN_COST)
	await _visit("can")
	_check(main.state.flags.has("can_joined"), "阿灿能上车")


## 去首领的地盘打倒它，最多打 times 次。
func _hunt(id: String, times: int) -> void:
	var state := main.state
	var at := Bosses.place(id)
	var began := clock
	var tries := 0
	var rests := 0
	while not state.felled.has(id) and tries < times and clock < _LIMIT and failures < 12:
		if state.is_zombie:
			await _cure()
		_dress()
		await _craft_weapon()
		await _spend_crystals()
		if state.health < state.max_health() * 0.7 or state.supplies["medkit"] < 2:
			await _rest_up()
		if not state.is_zombie and (state.health < state.max_health() * 0.7 or state.supplies["medkit"] == 0) and rests < 6:
			# 带着伤又没药，去了也是送命。先攒布和玻璃做药。
			rests += 1
			await _gather_for(GameState.RECIPES["medkit"]["cost"])
			continue
		rests = 0
		await _travel(at)
		if state.clock.seconds_left() < 200.0:
			await _wait_for_night()
			await _spend_night()
			continue
		await _go_outside()
		if not await _go_to(at, func() -> bool: return main.player.position.distance_to(at) < 20.0):
			continue
		tries += 1
		var start := clock
		var won := await _duel(id)
		print("  %s第 %d 次：%s，%.0f 秒，生命 %d，急救包 %d，血 %d 成，手上%s，穿着 %s" % [Bosses.ALL[id]["name"], tries, "赢" if won else "没打过", clock - start,
			state.health, state.supplies["medkit"], roundi(Bosses.toughness(state, id) * 10.0), state.weapon().full_title(), state.worn.values()])
	print("  %s一共花了 %.1f 分钟" % [Bosses.ALL[id]["name"], (clock - began) / 60.0])


## 一直打到分出输赢。
func _duel(id: String) -> bool:
	var state := main.state
	_take_weapon()
	var end := clock + 480.0
	while clock < end and not state.felled.has(id):
		if main.switching or not main.flow.is_on_foot() or main.hud.is_dialog_open():
			break
		if state.health < 45.0 and state.supplies["medkit"] > 0:
			await _use_medkit()
		var boss: Boss = null
		for foe in main.battle.foes:
			if foe.kind == id and foe.alive:
				boss = foe
		if boss == null:
			await _seconds(0.3)
			continue
		var pest := main.battle.nearest(main.player.position, state.weapon().reach() + 0.4, false)
		if pest != null and pest != boss and pest.hunting and boss._windup == "":
			_push_stick(Vector3.ZERO)
			_hold_attack(true)
		else:
			_move(boss, true)
		await _frame()
	_push_stick(Vector3.ZERO)
	_hold_attack(false)
	await _until_ready()
	await _close_dialogs()
	return state.felled.has(id)


## 做得出的防具做一套最好的穿上。
func _dress() -> void:
	var state := main.state
	for id in Gear.ARMOR:
		if Gear.problem(state, id) == "" and Gear.make(state, id):
			print("  做了%s" % Gear.name_of(id))
	for slot: String in Gear.SLOTS:
		var best := ""
		for id: String in state.armor:
			if Gear.ARMOR[id]["slot"] == slot and (best == "" or Gear.value_of(state, id, "damage") > Gear.value_of(state, best, "damage")):
				best = id
		if best != "" and state.worn.get(slot, "") != best:
			Gear.wear(state, best)
	main.player.set_look(state)


## 连输两夜，门口有人留了一只箱子，下车去开。
func _open_relief() -> void:
	if main.state.relief == Vector3.INF:
		return
	await _go_outside()
	if await _go_to(main.state.relief, func() -> bool: return main._near_relief()):
		await _frame()
		await _tap(main.hud.button("context"))
		await _close_dialogs()


func _use_medkit() -> void:
	await _reveal("supply:medkit")
	# 翻快捷栏的工夫可能正好变成丧尸，或者昏倒、车被拆烂弹出对话框，那就先不用。
	if not main.state.is_zombie and main.flow.is_on_foot() and not main.hud.is_dialog_open() and not main.switching:
		await _menu("medkit")


## 攒两个急救包，把伤养好。
func _rest_up() -> void:
	var state := main.state
	for i in 3:
		if state.supplies["medkit"] >= 2 or state.recipe_problem("medkit") != "":
			break
		await _go_inside()
		await _menu("build")
		if main.flow.state != GameFlow.State.BUILDING:
			# 正好弹出变丧尸之类的对话框，没进得了改造。
			break
		await _build_item("supply:medkit")
		await _tap(main.hud.build_panel.button("done"))
	if state.health < state.max_health() * 0.7 and state.supplies["medkit"] > 0:
		await _go_outside()
		await _use_medkit()


func _cure() -> void:
	await _salvage_until(func() -> bool: return main.state.supplies["serum"] > 0 or main.state.recipe_problem("serum") == "")
	if main.state.supplies["serum"] == 0:
		await _go_inside()
		await _menu("build")
		await _build_item("supply:serum")
		await _tap(main.hud.build_panel.button("done"))
	await _go_outside()
	await _reveal("supply:serum")
	await _tap(main.hud.button("serum"))
	_check(not main.state.is_zombie, "血清能变回人")
