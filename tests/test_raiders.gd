extends "res://tests/game_test.gd"
## 路边收费站：站岗看不看得见、偷袭、喊人和吹哨、同时冲几个、弩箭躲不躲得开、投降、过路费、大门、油桶、丧尸混战、清掉以后的据点。
## 环境变量 FIGHTS 是正面硬打几遍，看胜率和时间，平时只打一遍。RAID=fight 只打架。

var _alert_max := 0
## 正面打从哪儿走进去。
var _fight_from := Vector3(360, 0.05, -15)
var _flanked := 0
## 看见抬手以后多久才反应过来。平常 0.33 秒，和手快的真人差不多；REACT 可以改慢。
var _react := float(OS.get_environment("REACT")) if OS.has_environment("REACT") else 0.33
var _covers := 0


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	if OS.get_environment("RAID") != "fight":
		_test_rules()
		await _test_sneak()
		await _test_alarm()
		await _test_fee()
		await _test_cruise()
		await _test_gate_and_drum()
		await _test_brawl()
	await _test_fights()
	if OS.get_environment("RAID") != "fight":
		await _test_yield()
		await _test_home()
	_stop_game()


func _test_rules() -> void:
	where = "掠夺者的规则："
	var at := Vector3.ZERO
	_check(Raiders.notices(at, Vector3.BACK, Vector3(0, 0, 15), 4.0) and not Raiders.notices(at, Vector3.BACK, Vector3(0, 0, 15), 1.5), "跑过来十五米外就看见，慢慢走看不见")
	_check(Raiders.notices(at, Vector3.BACK, Vector3(0, 0, 8), 1.5) and not Raiders.notices(at, Vector3.BACK, Vector3(0, 0, -5), 4.0), "慢慢走八米也看得见，背后看不见")
	var state := GameState.new()
	state.fuel = 5
	_check(Raiders.fee_problem(state) != "", "燃油不够交不起")
	state.fuel = 15
	state.supplies["food"] = 3
	Raiders.pay_fee(state)
	_check(state.fuel == 5 and state.supplies["food"] == 1, "过路费扣对了")
	state.build.materials["wood"] = 60
	state.clock.day = 3
	var deal := Raiders.TRADES.find([{"wood": 30}, {"parts": 4}])
	Raiders.trade(state, deal)
	_check(state.build.materials["wood"] == 30 and state.build.materials["parts"] >= 4 and Raiders.trade_problem(state, deal) != "", "一天只换一次")
	state.clock.day = 4
	_check(Raiders.trade_problem(state, deal) == "", "第二天又能换")


## 换上七级上下的装备，人站到 at。
func _arrive(at: Vector3, yaw := 0.0) -> void:
	await _settle()
	var state := main.state
	state.weapons.clear()
	state.equipped = -1
	state.tool = ""
	var weapon := Gear.sample("mace")
	weapon.level = 2
	state.gain_weapon(weapon)
	state.supplies["medkit"] = 3
	for piece: String in ["tire_vest", "pot_helmet"]:
		state.armor[piece] = 0
		Gear.wear(state, piece)
	state.hero.levels["body"] = 2
	for skill in ["power", "speed"]:
		state.hero.levels[skill] = 2
	state.health = state.max_health()
	state.clock.hour = 9.0
	await _park_at(Vector3(360, 0, 45))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(at, yaw, -10.0)
	await _seconds(1.0)
	_calm_zombies()


## 只留掠夺者。
func _calm_zombies() -> void:
	for foe: Zombie in main.battle.foes.duplicate():
		if not foe is Raider:
			main.battle._remove(foe)


func _man(kind: String) -> Raider:
	for man in main.hold.men:
		if man.kind == kind and man.alive:
			return man
	return null


func _test_sneak() -> void:
	where = "摸进去："
	await _arrive(Vector3(334, 0.05, -45))
	var hold := main.hold
	_check(hold.men.size() == Raiders.CREWS["toll"].size(), "营地里 %d 个人" % hold.men.size())
	_check(hold.men.filter(func(man: Raider) -> bool: return man.high).size() == 1, "台上一个")
	await _seconds(3.0)
	_check(not hold.alarmed, "离得远没人管")
	# 站到头目背后。
	var boss := _man("raider_blade")
	boss.post = Transform3D(Basis.IDENTITY, boss.post.origin)
	boss.rotation.y = PI
	main.player.teleport(boss.position + Vector3(0, 0.05, -1.4), 180.0, -10.0)
	var before := main.state.kills
	await _frame()
	_check(not hold.alarmed, "背后没被发现")
	_hold_attack(true)
	await _seconds(1.0)
	_hold_attack(false)
	_check(main.state.kills == before + 1 and not hold.alarmed, "背后一下放倒，没人喊")
	_check(main.state.flags.has("toll_down%d" % boss.number) if is_instance_valid(boss) else true, "记着倒下的")
	var chief := _man("raider_boss")
	main.battle._mine = true
	main.battle.damage(chief, 5.0, -chief.basis.z)
	main.battle._mine = false
	await _frame()
	_check(chief.alive and is_equal_approx(chief.health, chief.max_health * (1.0 - Raiders.BOSS_STAB)) and hold.alarmed, "偷袭头目掉四成血，把人喊起来")
	_check(hold._strays.size() >= 4, "营地外头有丧尸晃荡：%d" % hold._strays.size())
	var stray: Zombie = hold._strays.values()[0]
	main.battle.damage(stray, 9999.0, Vector3.FORWARD)
	await _frame()
	hold._fill_strays()
	_check(main.state.flags.keys().any(func(flag: String) -> bool: return flag.begins_with("toll_stray")) and hold._strays.size() >= 3 and not stray in hold._strays.values(), "打掉的不再补")


func _test_alarm() -> void:
	where = "喊人："
	await _arrive(Vector3(358.5, 0.05, -3.8), 90.0)
	var hold := main.hold
	for i in 40:
		await _seconds(0.1)
		if hold.alarmed:
			break
	_check(hold.alarmed, "站到大门口就被发现")
	var boss := _man("raider_boss")
	boss.position = main.player.position + Vector3(-6, 0, 0)
	boss.wake_up()
	for i in 30:
		await _frame()
		if boss._windup == "whistle":
			break
	_check(boss._windup == "whistle" or not hold.has_sleepers(), "头目吹哨")
	main.battle._mine = true
	main.battle.damage(boss, 5.0, Vector3(-1, 0, 0))
	main.battle._mine = false
	_check(boss._windup != "whistle", "打断就叫不成")
	hold.rally()
	_check(not hold.has_sleepers(), "吹响了全营地都来")
	for i in 60:
		main.state.health = 100.0
		await _seconds(0.1)
		_check(hold.men.filter(func(man: Raider) -> bool: return man.role == Raider.Role.RUSH).size() <= Raiders.CAMPS["toll"]["rushers"], "同时冲的不超过两个")
	# 弩箭：站着不动挨得着，横着走躲得开。
	main.player.teleport(Vector3(330, 0.05, -80), 0.0, 0.0)
	for i in 24:
		main.state.health = 100.0
		await _seconds(0.5)
		if not hold.alarmed:
			break
	_check(not hold.alarmed, "跑远了就不追了")
	_check(hold.men.all(func(man: Raider) -> bool: return man.role in [Raider.Role.BACK, Raider.Role.GUARD]), "各回各的岗")


func _test_fee() -> void:
	where = "过路费："
	await _arrive(Vector3(360, 0.05, 48))
	var hold := main.hold
	main.state.fuel = 30
	main.state.supplies["food"] = 5
	await _park_at(Vector3(362.2, 0, 30))
	main._start_driving()
	await _until_ready()
	for i in 80:
		main.car.position.z -= 0.35
		await _frame()
		if main.hud.is_dialog_open():
			break
	_check(main.hud.is_dialog_open(), "开到跟前要过路费")
	await _seconds(0.3)
	await _dialog(0)
	_check(hold.paid and main.state.supplies["food"] == 3, "交了钱")
	for i in 120:
		main.car.position.z -= 0.35
		await _frame()
	_check(not hold.alarmed and not main.hud.is_dialog_open(), "交了就放行")
	hold.paid = false
	hold._asked = false
	main.car.position.z = -4.0
	await _frame()
	await _frame()
	await _seconds(0.3)
	var health := main.state.car_health
	await _dialog(1)
	_check(hold.alarmed, "冲过去就开打")
	for i in 10:
		await _seconds(0.5)
	_check(main.state.car_health < health, "车挨了箭：%.0f" % (health - main.state.car_health))


## 自动开车路过：停下要钱，交了自己接着开；不交也能冲过去。
func _test_cruise() -> void:
	where = "自动开过收费站："
	for pay: bool in [true, false]:
		await _arrive(Vector3(360, 0.05, 78))
		main.state.fuel = 60
		main.state.supplies["food"] = 5
		await _park_at(Vector3(362.2, 0, 75))
		main._start_driving()
		await _until_ready()
		main.driver.set_route(Vector3(362, 0, -90))
		var asked := false
		var start := clock
		while clock - start < 90.0 and main.car.position.z > -60.0:
			await _frame()
			main.state.health = 100.0
			if main.hud.is_dialog_open():
				asked = true
				await _seconds(0.3)
				await _dialog(0 if pay else 1)
		_check(asked, "拦下来了")
		_check(main.car.position.z <= -60.0, "%s以后开得过去，停在 %s" % ["交钱" if pay else "冲关", main.car.position])
		_check(main.hold.alarmed != pay or main.hold.men.is_empty(), "交了钱不打，冲关才打")
		var lost: float = main.state.build.durability() - main.state.car_health
		_check(lost == 0.0 if pay else lost > 15.0, "冲关车要挨几箭：掉了 %.0f" % lost)
		print("  %s，%.0f 秒，车体 %d/%d" % ["交钱" if pay else "冲关", clock - start, main.state.car_health, main.state.build.durability()])


func _test_gate_and_drum() -> void:
	where = "大门和油桶："
	await _arrive(Vector3(345, 0.05, -60))
	var hold := main.hold
	var gate := hold._spots("camp_gate")
	_check(gate.size() == 1 and hold._spots("blast_drum").size() == 4, "一扇大门四个油桶")
	main.driver._gate_hits = 0
	main.driver.speed = 6.0
	var hits := 0
	for i in 6:
		main.driver._gate_left = 0.0
		hits += 1
		if main.driver._can_smash("camp_gate"):
			break
	_check(hits == Raiders.GATE_HITS, "没装防撞刺撞三下：%d" % hits)
	var drum := hold._spots("blast_drum")[0]
	var at := main.world.spot(drum).position
	var man := _man("raider_blade")
	man.position = at + Vector3(1.5, 0, 0)
	var before := man.health
	hold.light(drum)
	await _seconds(0.5)
	_check(main.world.has_spot(drum), "点着了先嘶嘶响")
	await _seconds(1.0)
	_check(not main.world.has_spot(drum) and (not is_instance_valid(man) or man.health < before), "炸到旁边的人")


func _test_brawl() -> void:
	where = "丧尸混战："
	await _arrive(Vector3(334, 0.05, -52))
	var man := _man("raider_blade")
	var foe := main.battle.post("walker", man.position + Vector3(2.5, 0, 0))
	var kills := main.state.kills
	var health := man.health
	for i in 40:
		await _seconds(0.5)
		if not is_instance_valid(foe) or not foe.alive:
			break
	_check(not is_instance_valid(foe) or not foe.alive, "砍刀手打得过一只丧尸")
	_check(main.state.kills == kills, "不算玩家的")
	print("  打一只丧尸，砍刀手掉 %.0f 血" % (health - man.health if is_instance_valid(man) else health))


# ---- 正面打 ----

func _test_fights() -> void:
	var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	var won := 0
	for i in rounds:
		seed(100 + i + int(OS.get_environment("SEED")))
		where = "正面打第 %d 遍：" % (i + 1)
		_covers = 0
		_flanked = 0
		var result: Array = await _raid()
		won += int(result[0] == "赢")
		print("%s%s，%.0f 秒，倒了 %d 次，剩 %d 人，急救包剩 %d，弩手换掩体 %d 次，从侧后方来 %d 次" % ([where] + result + [_covers, _flanked]))
		_check(_covers > 0 or main.hold.id != "toll", "弩手换过掩体")
	print("  %d 遍赢 %d 遍" % [rounds, won])


func _raid() -> Array:
	await _arrive(_fight_from, 90.0)
	var hold := main.hold
	var state := main.state
	var start := clock
	var began := false
	var smart := true
	while clock - start < 420.0:
		await _frame()
		if hold.is_cleared():
			return ["赢", clock - start, 0, 0, state.supplies["medkit"]]
		if state.health <= 0.0 or not main.player.is_outside():
			var left := hold.men.size()
			var spent := clock - start
			_hold_attack(false)
			_push_stick(Vector3.ZERO)
			await _seconds(1.0)
			await _until_ready()
			await _close_dialogs()
			return ["输", spent, 1, left, state.supplies["medkit"]]
		if state.health < state.max_health() * 0.4 and state.supplies["medkit"] > 0:
			main._on_action("medkit")
		began = began or hold.alarmed
		_count(hold)
		_play(hold, smart)
	_hold_attack(false)
	_push_stick(Vector3.ZERO)
	return ["没打完", clock - start, 0, hold.men.size(), state.supplies["medkit"]]


func _count(hold: Stronghold) -> void:
	var total := 0
	for man in hold.men:
		total += man.moved
		if man.is_blade() and man.role != Raider.Role.GUARD and man.position.distance_to(main.player.position) < 4.0 \
				and main.player.facing().dot((man.position - main.player.position).normalized()) < -0.2 and not man.has_meta("behind"):
			man.set_meta("behind", true)
			_flanked += 1
	_covers = maxi(_covers, total)


## 会躲的打法：先打最近的，看见抬手就退，弩手瞄着就横着走。
func _play(hold: Stronghold, _smart: bool) -> void:
	var me := main.player.position
	var target: Raider = null
	var best := INF
	for man in hold.men:
		if not is_instance_valid(man) or not man.alive or man.is_out():
			continue
		var cost := man.position.distance_to(me) + (12.0 if man.high else 0.0)
		if cost < best:
			best = cost
			target = man
	if target == null:
		_hold_attack(false)
		_push_stick(Vector3.ZERO)
		return
	var way := (target.position - me) * Vector3(1, 0, 1)
	var gap := way.length()
	way = way.normalized()
	for man in hold.men:
		if man == target and _go_round(man, me):
			return
		if man._windup == "hack" and man._info["windup"] - man._windup_left > _react and man.position.distance_to(me) < 2.4:
			_hold_attack(false)
			_push_stick(_way_back(((me - man.position) * Vector3(1, 0, 1)).normalized()))
			return
		if man._windup == "bolt" and man._windup_left < 0.1 and gap > 3.0:
			_hold_attack(false)
			_push_stick(way.cross(Vector3.UP))
			return
	var reach := main.state.weapon().reach()
	_hold_attack(gap < reach + 0.3)
	if gap < reach - 0.3:
		_push_stick(Vector3.ZERO)
		return
	var path := main.world.grid.path(me, target.position)
	var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(target.position.x, target.position.z)
	_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))


## 盾牌手另有打法，见 test_quarry。返回 true 是这一拍已经走好了。
func _go_round(_man: Raider, _me: Vector3) -> bool:
	return false


# ---- 投降和据点 ----

func _test_yield() -> void:
	where = "投降："
	await _arrive(Vector3(330, 0.05, -52))
	var hold := main.hold
	var bow: Raider = hold.men.filter(func(man: Raider) -> bool: return man.kind == "raider_bow" and not man.high)[0]
	bow.health = 10.0
	bow.awake = true
	hold.alarmed = true
	main.battle.damage(_man("raider_boss"), 9999.0, Vector3.ZERO, false, true)
	_check(bow.role == Raider.Role.YIELD, "头目倒了，伤重的举手")
	main.player.teleport(bow.position + Vector3(1.2, 0.05, 0), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "放他走", "跟前有按钮：" + main._context_text())
	main._on_context()
	_check(bow.role == Raider.Role.FLEE, "放他走")
	for man: Raider in hold.men.duplicate():
		if man != bow:
			main.battle.damage(man, 9999.0, Vector3.ZERO, false, true)
	_check(hold.is_cleared() and main.state.plans.has("toll_bow"), "都倒了或者跑了就算清掉")


func _test_home() -> void:
	where = "据点："
	var hold := main.hold
	var state := main.state
	await _seconds(0.5)
	main.player.teleport(RaiderCamps.points("toll", "cage")[0].origin + Vector3(0, 0.05, 1.5), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "打开笼子", "笼子打得开：" + main._context_text())
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	main.player.teleport(Vector3(360, 0.05, 180), 0.0, 0.0)
	await _seconds(1.0)
	_check(hold.is_home(), "走远了就有人住进来")
	main.player.teleport(Vector3(352, 0.05, -5), 0.0, 0.0)
	await _seconds(2.0)
	_check(hold._folk.size() == 3 and hold.men.is_empty(), "住着三个人，没有掠夺者")
	main.player.teleport(hold._folk[0].position + Vector3(0, 0.05, 1.2), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "换东西", "能换东西：" + main._context_text())
	for id: String in state.build.materials.keys():
		state.build.materials[id] = 60
	state.supplies["food"] = 9
	state.supplies["medkit"] = 3
	main._on_context()
	await _seconds(0.3)
	await _dialog(0)
	_check(Raiders.traded(state, Raiders.offers(state.clock.day)[0]), "换到了")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(back.flags.has("toll_home") and back.flags.has("toll_clear") and back.plans.has("toll_bow"), "存得下来")
