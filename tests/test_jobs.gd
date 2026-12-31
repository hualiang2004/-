extends "res://tests/test_raiders.gd"
## 据点派的活：规则、每一步存档、找少年、送病人的三种过法、守大门、天亮不把清掉的营地变回来。
## 环境变量 JOB=boy、patient 或 raid 只跑那一件，FIGHTS 是每件打几遍，平时一遍。

var _gate := JobSites.gate("toll")


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	var only := OS.get_environment("JOB")
	if only == "":
		_test_job_rules()
	await _start_game()
	if only == "":
		await _test_dawn()
		await _test_offer()
	if only in ["", "boy"]:
		await _many("boy", _find_boy)
	if only in ["", "patient"]:
		await _many("patient", _carry)
	if only in ["", "raid"]:
		await _many("raid", _hold_gate)
	if only == "":
		await _test_desert()
		await _test_helpers()
	_stop_game()


# ---- 规则 ----

func _home_state() -> GameState:
	var state := GameState.new()
	state.flags["toll_clear"] = true
	state.flags["toll_home"] = true
	state.clock.day = 5
	return state


func _again(state: GameState) -> GameState:
	return GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))


func _test_job_rules() -> void:
	where = "派活的规则："
	var fresh := GameState.new()
	fresh.jobs.watch(fresh)
	fresh.clock.day = 9
	_check(fresh.jobs.offer(fresh, "toll") == "", "没住上人没有活")
	var state := _home_state()
	var old := state.to_dict()
	old.erase("jobs")
	state = GameState.from_dict(JSON.parse_string(JSON.stringify(old)))
	state.jobs.watch(state)
	_check(state.jobs.offer(state, "toll") == "", "刚住上人那天还没有")
	state.clock.day = 6
	_check(state.jobs.offer(state, "toll") == "boy" and state.jobs.offer(state, "stilts") == "", "旧存档第二天也有第一件")
	state.siege = true
	_check(state.jobs.offer(state, "toll") == "", "合成机那一夜不派")
	state.siege = false
	_check(state.jobs.trades("toll") == Raiders.OFFERS and state.jobs.gift(state, "toll") == 0 and state.jobs.helpers("toll") == 0, "没做完没有好处")
	for id: String in Jobs.ALL:
		_check(state.jobs.offer(state, "toll") == id, "轮到 " + id)
		state.jobs.take(state, id)
		_check(state.jobs.offer(state, "toll") == "" and state.jobs.camp() == "toll" and state.flags.has(Jobs.flag(id)), "一次只有一件")
		for step: String in Jobs.ALL[id]["steps"]:
			state.jobs.step = step
			_check(Quests.side_text(state).contains(state.jobs.line()) and state.jobs.line() != "", "任务下面有一行：" + state.jobs.line())
			var back := _again(state)
			_check(back.jobs.now == id and back.jobs.step == ("ready" if step in ["wait", "fight"] else step), "做到“%s”存得下来" % step)
			_check((back.jobs.target() == null) == (step == "look"), "找人只说大概方向")
		# 做砸一次，明天重来，对面少一个。
		state.jobs.fail(state)
		_check(state.jobs.now == "" and state.jobs.offer(state, "toll") == "" and not state.flags.has(Jobs.flag(id)), "做砸了收干净")
		state.clock.day += Jobs.RETRY_DAYS
		state = _again(state)
		_check(state.jobs.offer(state, "toll") == id and state.jobs.lost(id) == 1, "第二天能重来")
		state.jobs.take(state, id)
		var steel: int = state.build.materials["steel"]
		var xp := state.extra_xp
		state.jobs.finish(state)
		_check(state.build.materials["steel"] == steel + 8 and state.extra_xp == xp + Jobs.PAY_XP, "报酬给对了")
		_check(state.build.count_of(Jobs.ALL[id]["souvenir"]) > 0 if state.build.has_method("count_of") else state.build.found.has(Jobs.ALL[id]["souvenir"]), "纪念品在背包里")
		_check(state.jobs.offer(state, "toll") == "", "做完歇两天")
		state.clock.day += Jobs.NEXT_DAYS
	state = _again(state)
	_check(state.jobs.offer(state, "toll") == "" and state.jobs.next("toll") == "", "三件做完就没有了")
	_check(state.jobs.trades("toll") == Raiders.OFFERS + 1 and state.jobs.helpers("toll") == 2, "好处一直在")
	var fuel := state.fuel
	_check(state.jobs.gift(state, "toll") == 15 and state.jobs.gift(_again(state), "toll") == 0 and state.fuel == fuel + 15, "燃油一天领一次，读档不能再领")
	for pair: Array in [[30.0, 1.0], [31.0, 0.5], [90.0, 0.5], [91.0, 0.0]]:
		state.jobs.now = "patient"
		state.jobs.hurt = pair[0]
		_check(state.jobs.pay_share() == pair[1], "掉 %d 血给 %.1f 份" % pair)
	state.jobs._lost["raid"] = 1
	_check(state.jobs.absent("raid", Raiders.CREWS["raid"]).size() == 1, "输一次少来一个")
	state.jobs._lost["raid"] = 9
	_check(state.jobs.absent("raid", Raiders.CREWS["raid"]).size() == 4, "领头的和弩手总会来")


# ---- 场上 ----

## 收费站住上人了，人站在 at。做到第几件之前的都算做完。
func _camp(id: String, at: Vector3, yaw := 0.0) -> void:
	await _arrive(at, yaw)
	var state := main.state
	for i in Raiders.CREWS["toll"].size():
		state.flags["toll_down%d" % i] = true
	state.flags["toll_clear"] = true
	state.flags["toll_cage"] = true
	state.flags["toll_home"] = true
	state.clock.day = 9
	state.jobs = Jobs.new()
	for each: String in Jobs.ALL:
		if each == id:
			break
		state.jobs._done.append(each)
	state.jobs._ready_day["toll"] = 1
	main._use_state(state)
	await _until_ready()
	await _park_at(Vector3(362.2, 0, 30))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(at, yaw, -10.0)
	await _seconds(1.0)
	_calm_zombies()


## 走到招手的人跟前，点第 index 个按钮。
func _speak(index := 0) -> void:
	var folk: ActorModel = main.holds[0]._folk[0]
	main.player.teleport(folk.position + Vector3(-1.2, 0.05, 0), 0.0, 0.0)
	await _frame()
	await _frame()
	_check(main._context_text() == "说话", "能说话：" + main._context_text())
	main._on_context()
	await _seconds(0.3)
	_check(main.hud.is_dialog_open(), "有话说")
	await _dialog(index)
	await _frame()


func _many(id: String, play: Callable) -> void:
	var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	var won := 0
	var first := int(OS.get_environment("FIRST"))
	for i in range(first, first + rounds):
		seed(500 + i + int(OS.get_environment("SEED")))
		where = "%s第 %d 遍：" % [Jobs.ALL[id]["name"], i + 1]
		await _camp(id, Vector3(350, 0.05, 20))
		var start := clock
		var result: String = await play.call(i)
		_hold_attack(false)
		_push_stick(Vector3.ZERO)
		won += int(main.state.jobs.is_done(id))
		print("%s%s，%.0f 秒，生命 %d，急救包剩 %d，车体 %d/%d" % [where, result, clock - start, main.state.health, main.state.supplies["medkit"], main.state.car_health, main.state.build.durability()])
	print("  %s：%d 遍成 %d 遍" % [Jobs.ALL[id]["name"], rounds, won])


func _test_offer() -> void:
	where = "门口招手："
	await _camp("boy", Vector3(350, 0.05, 20))
	var toll := main.holds[0]
	_check(toll._folk.size() == 2 and toll._folk[0].pose == ActorModel.Pose.WAVE and (toll._lamp as JobLamp).lit, "少年不在，有人招手，灯亮着")
	await _speak(2)
	_check(main.state.jobs.now == "", "走了不算接")
	await _speak(1)
	await _seconds(0.3)
	_check(main.hud.is_dialog_open(), "也能只换东西")
	await _close_dialogs()
	await _speak(0)
	_check(main.state.jobs.now == "boy", "接下了")
	await _seconds(0.5)
	_check(not (toll._lamp as JobLamp).lit and toll._folk[0].pose != ActorModel.Pose.WAVE, "接了灯就灭")
	main.player.teleport(toll._folk[0].position + Vector3(-1.2, 0.05, 0), 0.0, 0.0)
	await _frame()
	main._on_context()
	await _seconds(0.3)
	await _dialog(0)
	_check(main.state.jobs.now == "" and main.state.jobs.lost("boy") == 0, "放得下，不算做砸")


## 清掉的营地过了一夜，铁门和油桶不该又冒出来。
func _test_dawn() -> void:
	where = "天亮："
	await _camp("boy", Vector3(350, 0.05, 20))
	_check(main.holds[0]._spots("camp_gate").is_empty() and main.holds[0]._spots("blast_drum").is_empty(), "住上人以后没有铁门和油桶")
	main.world.refresh_spots([])
	await _seconds(0.3)
	_check(main.holds[0]._spots("camp_gate").is_empty() and main.holds[0]._spots("blast_drum").is_empty(), "天亮以后也没有")


# ---- 找少年 ----

func _find_boy(_round: int) -> String:
	await _speak(0)
	var perch := JobSites.points("boy", "perch")[0].origin * Vector3(1, 0, 1)
	# 从伐木站出发，绕着圈找，听见桶声就往响的地方去。
	await _park_at(Vector3(362.2, 0, -164))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	var start := clock
	var heard := -1.0
	var ring := 0
	var state := main.state
	while clock - start < 420.0 and state.jobs.step == "look":
		await _frame()
		if state.health <= 0.0 or not main.player.is_outside():
			return "倒下了"
		if main.hud.is_dialog_open():
			# 感染满了会弹一个窗问要不要变成丧尸接着玩。
			await _close_dialogs()
		_heal()
		var me := main.player.position
		var far := me.distance_to(perch)
		if heard < 0.0 and far < Jobs.BOY_HEARD:
			heard = clock - start
		if main._context_text() == "带他回去":
			main._on_context()
			break
		var foe := _near_foe(14.0)
		if foe != null:
			_fight(foe)
			continue
		_hold_attack(false)
		var goal := JobSites.points("boy", "foot")[0].origin
		if heard < 0.0:
			goal = Vector3(362, 0, -184) + Vector3(cos(ring * 0.8), 0, -sin(ring * 0.8)) * 32.0
			if me.distance_to(goal) < 4.0:
				ring += 1
		_walk(goal, 1.6)
	_check(heard >= 0.0 and heard < 300.0, "五分钟内听见桶声：%.0f 秒" % heard)
	_check(state.jobs.step == "ride", "把他带上了：底下倒了 %d 只" % state.jobs.down.size())
	var found := clock - start
	_push_stick(Vector3.ZERO)
	await _seconds(15.0)
	_calm_zombies()
	await _park_at(Vector3(362.2, 0, 12))
	await _seconds(0.5)
	_check(main.mates._ones.has("folk_boy"), "坐在车里")
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	await _seconds(0.5)
	await _speak(0)
	_check(state.jobs.is_done("boy"), "送到家")
	return "%.0f 秒听见，%.0f 秒找到" % [heard, found]


func _heal() -> void:
	if main.state.health < main.state.max_health() * 0.4 and main.state.supplies["medkit"] > 0:
		main._on_action("medkit")


func _near_foe(reach: float) -> Zombie:
	var best: Zombie = null
	for foe in main.battle.foes:
		if foe.alive and foe.position.distance_to(main.player.position) < reach:
			reach = foe.position.distance_to(main.player.position)
			best = foe
	return best


func _fight(foe: Zombie) -> void:
	var gap := foe.position.distance_to(main.player.position)
	_hold_attack(gap < main.state.weapon().reach() + 0.4)
	if gap < main.state.weapon().reach() - 0.3:
		main.player._yaw = rad_to_deg(atan2(-(foe.position.x - main.player.position.x), -(foe.position.z - main.player.position.z)))
		_push_stick(Vector3.ZERO)
		return
	_walk(foe.position, 0.0)


func _walk(goal: Vector3, close: float) -> void:
	var me := main.player.position
	if Vector2(goal.x - me.x, goal.z - me.z).length() < close:
		_push_stick(Vector3.ZERO)
		return
	var path := main.world.grid.path(me, goal)
	var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(goal.x, goal.z)
	_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))


# ---- 送病人 ----

## 三种过法轮着来：下车打、冲过去、从野地里绕。
func _carry(round: int) -> String:
	var way := round % 3
	await _speak(0)
	var state := main.state
	_check(state.jobs.now == "patient", "抬上车了")
	state.fuel = 90
	main.player.teleport(Vector3(360, 0.05, 34), 0.0, 0.0)
	main._start_driving()
	await _until_ready()
	main.driver.set_route(Vector3(3, 0, -330))
	var block := main.holds[2]
	if way == 2:
		# 走那条土路，到路口再上来。
		var bent := PackedVector3Array()
		var turned := false
		for point in main.driver.route:
			if point.z < JobSites.TRACK[0].y and not turned:
				turned = true
				for spot in JobSites.TRACK:
					bent.append(Vector3(spot.x, 0, spot.y))
			if point.z > JobSites.TRACK[0].y or point.x < 357.0:
				bent.append(point)
		main.driver.route = bent
	var start := clock
	var fought := false
	var spotted := false
	while clock - start < 500.0 and state.jobs.now == "patient":
		await _frame()
		_heal()
		if block.alarmed and not spotted:
			spotted = true
		if main.hud.is_dialog_open():
			await _seconds(0.3)
			await _dialog(0)
			continue
		if way == 0 and not fought and main.car.position.distance_to(block.center()) < 42.0:
			fought = true
			main.driver.speed = 0.0
			main.driver.route.clear()
			main.driver.stop()
			await _park_at(main.car.position, main.car.rotation.y)
			main._step_outside()
			main.flow.state = GameFlow.State.EXPLORING
			await _until_ready()
			var result := await _clear_out(block)
			if result != "":
				return result
			await _park_at(main.car.position, main.car.rotation.y)
			main._start_driving()
			await _until_ready()
			main.driver.set_route(Vector3(3, 0, -330))
		if main.car.position.distance_to(WorldMap.LANDMARKS["lin"]) < 40.0:
			break
		if main.driver.active and main.driver.route.is_empty():
			print("    停在 %s，再出发" % main.car.position)
			main.driver.set_route(Vector3(3, 0, -330))
			await _seconds(2.0)
	_check(way == 0 or spotted == (way == 1), "路障的人%s" % ("动手了" if way == 1 else "没看见绕过去的车"))
	_check(state.jobs.now == "patient", "人还在车上")
	_check(way != 2 or state.jobs.hurt <= Jobs.CARRY_FULL, "绕土路拿得到全份：掉 %.0f" % state.jobs.hurt)
	var took := clock - start
	var hurt := state.jobs.hurt
	await _park_at(Vector3(3, 0, -330))
	var topic := main.errands.at_lin()
	_check(topic.size() == 2 and str(topic[0]).contains("垫子"), "林婶接手")
	if topic.size() == 2:
		topic[1][0][1].call()
	_check(state.jobs.is_done("patient") and state.build.found.has("lin_cushion"), "交给林婶了")
	return "%s，开了 %.0f 秒，车掉 %.0f，报酬 %s" % [["下车打", "冲过去", "绕过去"][way], took, hurt, "全份" if hurt <= Jobs.CARRY_FULL else "一半" if hurt <= Jobs.CARRY_HALF else "只有垫子"]


func _clear_out(hold: Stronghold) -> String:
	var start := clock
	while clock - start < 240.0:
		await _frame()
		if hold.is_cleared():
			return ""
		if main.state.health <= 0.0 or not main.player.is_outside():
			return "打路障倒下了"
		_heal()
		if hold.men.is_empty():
			_walk(hold.center(), 6.0)
		else:
			_play(hold, true)
	return "路障没打完"


# ---- 守大门 ----

func _hold_gate(_round: int) -> String:
	await _speak(0)
	var state := main.state
	_check(state.jobs.step == "ready", "先准备")
	var raid := main.holds[3]
	var drums := raid._spots("blast_drum").map(func(drum: int) -> Vector3: return main.world.spot(drum).position)
	_check(drums.size() == 2 and drums[0].distance_to(drums[1]) > Raiders.DRUM_REACH, "搬出来两只油桶，不会一起炸")
	for drum: Vector3 in drums:
		_check(JobSites.points("raid", "door").filter(func(pose: Transform3D) -> bool: return pose.origin.distance_to(drum) < Raiders.DRUM_REACH).size() == 2, "一只够得着两个砸门的位置")
	await _park_at(Vector3(361.6, 0, 8))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	state.clock.hour = 17.0
	await _speak(0)
	_check(state.jobs.step == "ready", "太晚了不能开始")
	state.clock.hour = 10.0
	await _speak(0)
	_check(state.jobs.step == "wait" and main.errands._gate != null, "门关上了")
	main.player.teleport(Vector3(356.5, 0.05, -4), 0.0, 0.0)
	var start := clock
	while clock - start < 55.0:
		await _frame()
	_check(raid.men.is_empty(), "一分钟以内没人来")
	var most := 0
	while clock - start < 480.0 and state.jobs.now == "raid" and state.jobs.step != "won":
		await _frame()
		most = maxi(most, raid.men.size())
		if main.hud.is_dialog_open():
			await _close_dialogs()
		_heal()
		if state.health <= 0.0 or not main.player.is_outside():
			break
		if raid.men.is_empty():
			_hold_attack(false)
			_walk(Vector3(357.5, 0, 0), 2.0)
		else:
			_play(raid, true)
	var door := state.jobs.door
	var took := clock - start
	_push_stick(Vector3.ZERO)
	_hold_attack(false)
	if state.jobs.step != "won":
		await _seconds(2.0)
		await _close_dialogs()
		await _until_ready()
		_check(state.jobs.now == "" and state.jobs.lost("raid") == 1, "没守住算做砸")
		return "没守住，门剩 %.0f，来的最多 %d 人，打了 %.0f 秒" % [door, most, took]
	await _seconds(1.0)
	await _speak(0)
	_check(state.jobs.is_done("raid") and main.errands._gate == null, "守住了，门打开")
	return "守住，门剩 %.0f，场上最多 %d 人，打了 %.0f 秒" % [door, most, took]


func _test_desert() -> void:
	where = "守到一半走了："
	await _camp("raid", Vector3(350, 0.05, 20))
	await _speak(0)
	main.state.clock.hour = 10.0
	await _speak(0)
	main.player.teleport(Vector3(360, 0.05, 130), 0.0, 0.0)
	await _seconds(1.0)
	_check(main.state.jobs.now == "" and main.state.jobs.lost("raid") == 1 and main.errands._gate == null, "算做砸，门打开")
	await _close_dialogs()


func _test_helpers() -> void:
	where = "帮着守夜："
	await _camp("boy", Vector3(350, 0.05, 20))
	main.state.jobs._done.assign(Jobs.ALL.keys())
	await _park_at(Vector3(362.2, 0, 16))
	main.state.clock.hour = 23.0
	await _seconds(2.0)
	_check(main.battle._hands.filter(func(hand: Battle.Hand) -> bool: return hand.share < 1.0).size() == 2, "车边站着两个住户：%d" % main.battle._hands.size())
	await _park_at(Vector3(362.2, 0, 160))
	await _seconds(1.0)
	_check(main.battle._hands.filter(func(hand: Battle.Hand) -> bool: return hand.share < 1.0).is_empty(), "离远了没有")
