extends "res://tests/test_raiders.gd"
## 木料堆：走到火堆边、动了箱子才有人出来；捕兽夹夹谁、滚木压谁；从后山进、把丧尸引过去；清掉以后。
## 环境变量 AMBUSH=rules 只看机关，=hill 只从后山打，=fire 只从正门走进火堆（FIGHTS 几遍、SEED 换开局、REACT 反应慢几秒）。

const _MIDDLE := Vector3(246, 0, -581)


var _back_left := 0.0


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	var only := OS.get_environment("AMBUSH")
	if only in ["", "rules"]:
		await _test_quiet()
		await _test_bait()
		await _test_traps()
		await _test_logs()
		await _test_thud()
		await _test_lure()
		await _test_settled()
	if only in ["", "hill"]:
		await _test_hill()
	if only in ["", "fire"]:
		await _test_fights()
	_stop_game()


func _at(x: float, z: float, high := 0.0) -> Vector3:
	return _MIDDLE + Vector3(x, high + 0.05, z)


## 装备和占矿的营地那一组一样，车停在路边。
func _arrive(at: Vector3, yaw := 0.0) -> void:
	await _settle()
	var state := main.state
	for flag: String in state.flags.keys():
		if flag.begins_with("timber"):
			state.flags.erase(flag)
	state.weapons.clear()
	state.equipped = -1
	state.tool = ""
	var weapon := Gear.sample("mace")
	weapon.level = 3
	state.gain_weapon(weapon)
	state.supplies["medkit"] = 3
	for piece: String in ["tire_vest", "pot_helmet"]:
		state.armor[piece] = 1
		Gear.wear(state, piece)
	state.hero.levels["body"] = 4
	state.hero.levels["power"] = 5
	state.hero.levels["speed"] = 4
	state.health = state.max_health()
	state.clock.hour = 9.0
	await _park_at(_at(-30, -20))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(at, yaw, -10.0)
	await _seconds(1.0)
	_calm_zombies()


func _yard() -> LogYard:
	return main.hold as LogYard


func _one(kind: String, number: int) -> Raider:
	for man in main.hold.men:
		if man.kind == kind and man.number == number:
			return man
	return null


# ---- 埋伏 ----

func _test_quiet() -> void:
	where = "看着没人："
	await _arrive(_at(-10, -17))
	var hold := _yard()
	_check(hold != null and hold.men.size() == 7, "藏着七个人")
	if hold == null:
		return
	for man in hold.men:
		_check(absf(man.position.y - main.world.height(man.position)) < 0.1, "%s 站在地上" % man.kind)
	await _walk_to([_at(0, -17), _at(0, -9.0)])
	await _seconds(3.0)
	_check(not hold.alarmed and hold._whistled < 0.0, "进了大门，没走到火堆边，没人出来")
	var boss := _man("raider_logger")
	await _walk_to([_at(-1.4, -4.6)])
	await _seconds(0.2)
	_check(hold.alarmed or boss._windup == "whistle", "走到火堆边，头目吹哨")
	await _seconds(Raiders.AMBUSH_WHISTLE + 0.3)
	_check(hold.alarmed and hold.men.all(func(man: Raider) -> bool: return man.awake), "七个人都出来了")


func _test_bait() -> void:
	where = "动箱子："
	await _arrive(_at(-2.0, -10.4))
	var hold := _yard()
	await _walk_to([_at(-3.2, -5.1)])
	await _seconds(0.5)
	_check(not hold.alarmed and hold._whistled < 0.0, "站在箱子跟前，还没人出来")
	main.player.face(_at(-3.4, -4.2))
	_hold_attack(true)
	await _seconds(0.4)
	_hold_attack(false)
	await _seconds(Raiders.AMBUSH_WHISTLE + 0.3)
	_check(hold.alarmed, "动手搜箱子，全出来了")


# ---- 机关 ----

func _test_traps() -> void:
	where = "捕兽夹："
	await _arrive(_at(-13.4, -12.0))
	var hold := _yard()
	_check(hold._traps.size() == 6, "六个夹子，现在 %d 个" % hold._traps.size())
	var health := main.state.health
	var start := clock
	while clock - start < 5.0 and hold._traps.size() == 6:
		_push_stick(Vector3(0, 0, 1))
		await _frame()
	_check(hold._traps.size() == 5 and main.state.health < health, "踩中掉 %.0f 血" % (health - main.state.health))
	var stuck := main.player.position
	await _seconds(Raiders.TRAP_HOLD - 0.4)
	_check(main.player.position.distance_to(stuck) < 0.3, "推着摇杆也走不动")
	await _seconds(1.0)
	_push_stick(Vector3.ZERO)
	_check(main.player.position.distance_to(stuck) > 0.5, "过两秒就能走了")
	_check(not hold.alarmed, "离得远，没惊动他们")
	var man := _one("raider_blade", 0)
	var trap: int = hold._traps[0]
	health = man.health
	man.position = main.world.spot(trap).position
	await _frame()
	await _frame()
	_check(is_equal_approx(health - man.health, Raiders.TRAP_DAMAGE) and man.stunned > 1.5, "他们自己踩中也一样：掉 %.0f，站住 %.1f 秒" % [health - man.health, man.stunned])
	var foe := main.battle.post("walker", main.world.spot(hold._traps[0]).position)
	await _frame()
	await _frame()
	_check(foe.stunned > 1.5 and hold._traps.size() == 3, "丧尸踩中也一样")
	# 拆一个。
	await _arrive(_at(-13.4, -11.0))
	hold = _yard()
	var before: int = main.state.bag.size() + main.state.chips.get("scrap", 0)
	main.player.face(_at(-13.4, -9.6))
	_hold_attack(true)
	await _seconds(6.0)
	_hold_attack(false)
	_check(hold._traps.size() == 5 and main.state.health == main.state.max_health(), "站在旁边能拆掉，没夹着")
	_check(main.state.bag.size() + main.state.chips.get("scrap", 0) > before, "拆出废铁")


func _test_logs() -> void:
	where = "滚木："
	await _arrive(_at(0, 31.2, 6.0))
	var hold := _yard()
	_check(main._context_text() == "砍绳子", "跟前有按钮：" + main._context_text())
	await _seconds(3.0)
	_check(not hold.alarmed, "站在坡顶没被发现")
	main._on_context()
	await _seconds(1.0)
	_check(not hold.alarmed and hold.men.size() == 7, "刚滚下去还没人知道")
	await _seconds(4.0)
	print("  中间一垛：倒了 %d 个" % (7 - hold.men.size()))
	_check(hold.men.size() <= 5, "没回头的当场放倒两个")
	_check(hold.alarmed, "剩下的全吵起来了")
	_check(main._context_text() != "砍绳子", "一垛只能砍一次")
	# 打起来以后再压。
	var man := _one("raider_blade", 2)
	_check(man != null, "还有一个砍刀手")
	if man != null:
		main.player.teleport(_at(-10.4, 31.2, 6.0), 0.0, 0.0)
		await _frame()
		man.position = _at(-10.4, 14.0, 1.2)
		man.health = man.max_health
		main._on_context()
		var start := clock
		var low := man.health
		while clock - start < 3.5 and is_instance_valid(man) and man.alive:
			await _frame()
			low = minf(low, man.health)
			if low < man.max_health - 100.0:
				break
		_check(absf(man.max_health - low - Raiders.ROLL_DAMAGE) < 1.0 and man.stunned > 1.0, "冲上来的压着掉 %.0f 血，倒地 %.1f 秒" % [man.max_health - low, man.stunned])
	# 人自己站在下面也压。
	await _arrive(_at(10.4, 14.0, 1.2))
	main.state.health = 9999.0
	hold = _yard()
	hold.light(hold._racks.filter(func(rack: int) -> bool: return main.world.spot(rack).position.x > _MIDDLE.x + 5.0)[0])
	await _seconds(3.0)
	_check(main.state.health < 9950.0, "玩家站在底下也压：掉 %.0f" % (9999.0 - main.state.health))
	main.state.health = main.state.max_health()


## 带着一群丧尸从营地西边绕过去，藏着的自己跳出来打。
func _test_thud() -> void:
	where = "闷响："
	await _arrive(_at(-13.8, 33.0, 5.8))
	var hold := _yard()
	# 谁身边 5 米内没有同伙，谁就是落单的。
	var near := func(man: Raider) -> int:
		return hold.men.filter(func(other: Raider) -> bool: return other != man and other.position.distance_to(man.position) < Raiders.AMBUSH_THUD).size()
	var lone: Array[Raider] = hold.men.filter(func(man: Raider) -> bool: return not man.is_chief() and near.call(man) == 0)
	_check(lone.size() >= 1 and lone.size() <= 2, "落单的有 %d 个" % lone.size())
	if lone.is_empty():
		return
	main.battle.damage(lone[0], 9999.0, Vector3.ZERO)
	await _seconds(Raiders.AMBUSH_WHISTLE + 0.4)
	_check(hold.men.size() == 6 and not hold.alarmed, "放倒落单的，没人听见")
	var paired: Array[Raider] = hold.men.filter(func(man: Raider) -> bool: return not man.is_chief() and near.call(man) > 0)
	main.battle.damage(paired[0], 9999.0, Vector3.ZERO)
	await _seconds(0.3)
	_check(not hold.alarmed and hold._whistled >= 0.0, "放倒身边有同伙的，头目吹哨")
	await _seconds(Raiders.AMBUSH_WHISTLE + 0.3)
	_check(hold.alarmed and hold.men.size() == 5, "剩下的全出来了")


func _test_lure() -> void:
	where = "引丧尸："
	await _arrive(_at(-24, -14))
	var hold := _yard()
	var foes: Array[Zombie] = []
	for i in 6:
		foes.append(main.battle.post("walker", _at(-29.0 + i * 1.6, -20.0)))
		foes[i].alert()
	main.state.health = 9999.0
	main.state.infection = 0.0
	var start := clock
	var out := {}
	# 走走停停，别把它们甩掉。
	for stop: Vector3 in [_at(-22, -8), _at(-21.5, -3), _at(-22.5, 3), _at(-26, 8), _at(-31, 12)]:
		await _walk_to([stop])
		while clock - start < 40.0 and not foes.any(func(foe: Variant) -> bool: return is_instance_valid(foe) and (foe as Zombie).alive and (foe as Zombie)._flat(main.player.position) < 5.0):
			main.state.infection = 0.0
			await _frame()
		main.state.health = 9999.0
		main.state.infection = 0.0
	while clock - start < 60.0 and foes.any(func(foe: Variant) -> bool: return is_instance_valid(foe) and (foe as Zombie).alive):
		await _seconds(0.5)
		main.state.health = 9999.0
		main.state.infection = 0.0
		for man in hold.men:
			if man._flat(man.post.origin) > 2.0:
				out[man.number] = true
	var left := foes.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and (foe as Zombie).alive).size()
	var hurt := hold.men.filter(func(man: Raider) -> bool: return man.health < man.max_health).size() + 7 - hold.men.size()
	print("  %.0f 秒，六只丧尸剩 %d 只，掠夺者出来 %d 个、伤了 %d 个，自己%s" % [clock - start, left, out.size(), hurt, "被发现了" if hold.alarmed else "没被发现"])
	_check(left <= 4 and out.size() >= 2, "藏着的人跳出来打丧尸")
	main.state.health = main.state.max_health()


# ---- 从后山进 ----

## 慢慢走到坡顶，砍中间那垛；剩下的冲上来，再砍两边的，最后在坡顶打。
func _test_hill() -> void:
	where = "从后山进："
	var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	var won := 0
	var fell := 0
	for i in rounds:
		seed(500 + i + int(OS.get_environment("SEED")))
		await _arrive(_at(-13.8, 33.0, 5.8))
		var hold := _yard()
		var state := main.state
		var start := clock
		await _walk_to([_at(0, 31.0, 6.0)])
		_check(not hold.alarmed, "绕到坡顶没被发现")
		main._on_context()
		await _seconds(4.6)
		var first := 7 - hold.men.size()
		var result := "没打完"
		var cut := 0
		while clock - start < 360.0:
			await _frame()
			if hold.is_cleared():
				result = "赢"
				break
			if state.health <= 0.0 or not main.player.is_outside():
				result = "输"
				break
			if state.health < state.max_health() * 0.4 and state.supplies["medkit"] > 0:
				main._on_action("medkit")
			if cut < 2 and _cut_next(hold):
				cut += 1
				continue
			_play(hold, true)
		_hold_attack(false)
		_push_stick(Vector3.ZERO)
		won += int(result == "赢")
		fell += first
		print("  第 %d 遍：第一垛放倒 %d 个，%s，%.0f 秒，剩 %d 人，血 %.0f，急救包剩 %d" % [i + 1, first, result, clock - start, hold.men.size(), state.health, state.supplies["medkit"]])
		if result == "输":
			await _seconds(1.0)
			await _until_ready()
			await _close_dialogs()
	print("  从后山 %d 遍赢 %d 遍" % [rounds, won])
	_check(fell >= rounds * 2, "滚木每遍至少放倒两个")


## 那一道上正有人往上冲，人又在绳子边，就砍。返回砍没砍。
func _cut_next(hold: LogYard) -> bool:
	if hold._rope_by(main.player.position) < 0:
		return false
	var lane := main.player.position.x
	if not hold.men.any(func(man: Raider) -> bool: return absf(man.position.x - lane) < 3.0 and man.position.z < _MIDDLE.z + 26.0 and man.position.z > _MIDDLE.z + 2.0):
		return false
	main._on_context()
	return true


## 从大门走到火堆边，等他们都出来再打。听见哨子先退回大门外头，STAY=1 是站在火堆边硬打。
func _raid() -> Array:
	_fight_from = _at(0, -6.5)
	_back_left = 3.5 if OS.get_environment("STAY") == "" else 0.0
	return await super()


func _play(hold: Stronghold, smart: bool) -> void:
	if (hold as LogYard)._whistled >= 0.0 or hold.alarmed and _back_left > 0.0:
		var out := _at(1.5, -17.5) - main.player.position
		_back_left -= 1.0 / 30.0
		if _back_left > 0.0 and out.length() > 1.0:
			_hold_attack(false)
			_push_stick(out * Vector3(1, 0, 1))
			return
	super(hold, smart)


# ---- 清掉以后 ----

func _test_settled() -> void:
	where = "清掉以后："
	await _arrive(_at(13.2, -3.4))
	var hold := _yard()
	var state := main.state
	var wood: int = state.build.materials["wood"]
	for man: Raider in hold.men.duplicate():
		main.battle.damage(man, 99999.0, Vector3.ZERO, false, true)
	await _seconds(0.5)
	_check(hold.is_cleared() and state.build.materials["wood"] == wood + 60, "都倒了就算清掉，木头 60")
	main.player.teleport(hold._points("cage")[0].origin + Vector3(0, 0.05, 2.4), 0.0, 0.0)
	await _seconds(0.3)
	_check(main._context_text() == "打开笼子", "笼子打得开：" + main._context_text())
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	main.player.teleport(_at(-160, -17), 0.0, 0.0)
	await _seconds(1.0)
	_check(hold.is_home(), "走远了就有人住进来")
	main.player.teleport(_at(0, -9), 0.0, 0.0)
	await _seconds(2.0)
	_check(hold._folk.size() == 3 and hold.men.is_empty() and hold._spots("bear_trap").is_empty() and hold._spots("log_rack").is_empty(), "住着三个人，夹子和滚木都收了")
	main.player.teleport(hold._folk[0].position + Vector3(0, 0.05, 1.2), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "换东西", "能换东西：" + main._context_text())
	wood = state.build.materials["wood"]
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	_check(state.build.materials["wood"] == wood + Raiders.WOOD_GIFT, "头一次来白拿 20 木头")
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	_check(state.build.materials["wood"] == wood + Raiders.WOOD_GIFT, "同一天再来就没有了")
	state.clock.day += 1
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	_check(state.build.materials["wood"] == wood + Raiders.WOOD_GIFT * 2, "第二天又有")


func _walk_to(stops: Array) -> void:
	var start := clock
	for stop: Vector3 in stops:
		while clock - start < 40.0 and Vector2(main.player.position.x - stop.x, main.player.position.z - stop.z).length() > 0.5:
			_push_stick((stop - main.player.position) * Vector3(1, 0, 1))
			await _frame()
	_push_stick(Vector3.ZERO)
