extends "res://tests/game_test.gd"
## 主角的三个技能：急闪冲多远、撞上东西怎么停，震开推谁不推谁，硬撑减多少伤，冷却怎么算、怎么存。

var _spot := Vector3.ZERO


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	_test_numbers()
	await _start_game()
	await _arrive()
	await _test_dash()
	await _test_stops()
	await _test_stomp()
	await _test_raiders()
	await _test_brace()
	await _test_refusals()
	_stop_game()


## 不开画面就能查的：等级、冷却、存档、睡觉。
func _test_numbers() -> void:
	where = "规则："
	var state := GameState.new()
	_check(Skills.ALL.keys().all(func(id: String) -> bool: return not state.skills.knows(state, id)), "一开始什么都不会")
	_check(Skills.learns(4) == ["急闪"] and Skills.learns(8) == ["震开"] and Skills.learns(11) == ["硬撑"] and Skills.learns(5).is_empty(), "四、八、十一级各学会一个")
	state.extra_xp = Hero.LEVELS[7]
	_check(state.skills.knows(state, "dash") and state.skills.knows(state, "stomp") and not state.skills.knows(state, "brace"), "八级会两个")
	state.extra_xp = Hero.LEVELS[-1]
	var old := state.to_dict()
	old.erase("skills")
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(old)))
	_check(Skills.ALL.keys().all(func(id: String) -> bool: return loaded.skills.problem(loaded, id) == ""), "旧存档到了等级的，读进来三个都会、都能用")
	Skills.enabled = ["dash"]
	_check(loaded.skills.knows(loaded, "dash") and not loaded.skills.knows(loaded, "stomp") and Skills.learns(8).is_empty(), "试玩时能只开一个")
	Skills.enabled = ["dash", "stomp", "brace"]
	state.build.stage = CarBuild.Stage.HOME
	state.skills.start("stomp")
	state.skills.start("brace")
	state.skills.brace(state)
	state.skills.tick(3.0)
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(is_equal_approx(again.skills.left("stomp"), 37.0) and is_equal_approx(again.skills.bracing, 5.0) and again.skills.problem(again, "stomp") != "", "冷却和硬撑都存进存档")
	_check(GameState.from_dict({"skills": {"left": {"dash": 9999, "x": 3}, "bracing": "坏的"}}).skills.left("dash") == Skills.ALL["dash"]["wait"], "存档里写坏了也不会一直用不了")
	again.finish_night(true)
	_check(again.skills.left("stomp") == 0.0 and again.skills.left("brace") == 0.0, "在车里睡过一夜全部恢复")
	state.infection = 80.0
	state.skills.rest()
	_check(state.skills.problem(state, "brace") != "" and state.skills.problem(state, "dash") == "", "感染到八十不能硬撑")
	state.infection = 79.0
	state.skills.brace(state)
	_check(state.infection == 94.0 and not state.must_choose(), "按一下不会当场变丧尸")
	state.turn_into_zombie()
	_check(state.skills.bracing == 0.0 and Skills.ALL.keys().all(func(id: String) -> bool: return state.skills.problem(state, id) != ""), "变成丧尸三个都不能用")


## 满级，车停在镇上，人站在马路上。
func _arrive() -> void:
	await _settle()
	main.state.extra_xp = Hero.LEVELS[-1]
	main.state.clock.hour = 9.0
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	_spot = main.car.position + Vector3(0, 0, -14)
	await _reset()


## 回到马路中间，丧尸清空，技能都好了。
func _reset() -> void:
	_push_stick(Vector3.ZERO)
	main.battle.clear()
	main.state.skills.rest()
	main.state.health = main.state.max_health()
	main.state.infection = 0.0
	main.player.teleport(_spot + Vector3.UP * 0.1, 0.0, -10.0)
	await _seconds(0.3)
	main.battle.clear()


func _use(id: String) -> bool:
	main._on_action("skill:" + id)
	return main.state.skills.left(id) > Skills.ALL[id]["wait"] - 0.5


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 只站着、不动手的丧尸。
func _dummy(kind: String, offset: Vector3) -> Zombie:
	var foe := main.battle._spawn(kind, main.player.position + offset)
	foe._cooldown = 99.0
	foe._skill_left = 99.0
	return foe


func _test_dash() -> void:
	where = "急闪："
	for way: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.ZERO]:
		await _reset()
		var from := main.player.position
		if way != Vector3.ZERO:
			_push_stick(way)
		var wanted := way if way != Vector3.ZERO else -main.player.facing()
		_check(_use("dash"), "能用")
		_push_stick(Vector3.ZERO)
		await _seconds(0.2)
		var half := _flat(main.player.position, from)
		await _seconds(0.4)
		var gone := main.player.position - from
		_check(absf(_flat(main.player.position, from) - 3.6) < 0.15 and gone.normalized().dot(wanted) > 0.98, "往 %s 冲了 %.2f 米" % [wanted, _flat(main.player.position, from)])
		_check(half > 2.0, "前快后慢，半程已经 %.2f 米" % half)
		_check(not _use("dash") or main.state.skills.left("dash") < Skills.ALL["dash"]["wait"] - 0.4, "冷却时不能再用")
	await _reset()
	var foe := _dummy("walker", Vector3(0, 0, -1.2))
	foe.stunned = 9.0
	main.player.model.rotation.y = 0.0
	main.battle._attack_left = 0.0
	_check(main.battle.player_attack(), "抡起来了")
	_use("dash")
	await _seconds(1.5)
	_check(foe.health == foe.max_health, "急闪断掉正在挥的那一下")


func _test_stops() -> void:
	where = "急闪撞上东西："
	await _reset()
	var from := main.player.position
	var foe := _dummy("fat", Vector3(0, 0, -1.6))
	foe.stunned = 9.0
	_push_stick(Vector3.FORWARD)
	_use("dash")
	await _seconds(0.4)
	_push_stick(Vector3.ZERO)
	_check(main.player.position.z > foe.position.z, "穿不过丧尸：走了 %.2f 米" % _flat(main.player.position, from))
	# 对着车冲。
	await _reset()
	main.player.teleport(Vector3(main.car.position.x, _spot.y + 0.1, main.car.nearest_point(_spot).z - 1.2), 0.0, 0.0)
	await _seconds(0.3)
	_push_stick(Vector3.BACK)
	_use("dash")
	await _seconds(0.6)
	_push_stick(Vector3.ZERO)
	_check(not main.car.covers(main.player.position, -0.1), "撞在车上停住，没钻进去")
	# 三米高的台子，离边两米。
	await _reset()
	var deck := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 0.4, 4)
	shape.shape = box
	deck.add_child(shape)
	main.add_child(deck)
	deck.position = _spot + Vector3.UP * 3.0
	main.player.teleport(deck.position + Vector3.UP * 0.3, 0.0, 0.0)
	await _seconds(0.4)
	_push_stick(Vector3.FORWARD)
	_use("dash")
	await _seconds(0.1)
	_push_stick(Vector3.ZERO)
	await _seconds(0.6)
	_check(main.player.position.y > deck.position.y and _spot.z - main.player.position.z > 1.0, "冲到台子边停住：离中间 %.2f 米" % (_spot.z - main.player.position.z))
	_check(main.skill_problem("stomp") != "", "站在台子上不能震开")
	deck.free()


func _test_stomp() -> void:
	where = "震开："
	for kind: String in ["walker", "worker", "runner", "wolf", "spitter", "screamer", "bomber", "fat", "riot", "brute"]:
		await _reset()
		var foe := _dummy(kind, Vector3(1.6, 0, 0))
		var from := foe.position
		var me := main.player.position
		_push_stick(Vector3.FORWARD)
		_check(_use("stomp"), "能用")
		await _seconds(0.2)
		_check(_flat(main.player.position, me) < 0.2 and foe.stunned <= 0.0, "脚落地前人站着不动，丧尸也没事")
		_push_stick(Vector3.ZERO)
		from = foe.position
		await _seconds(0.17)
		var dazed := foe.stunned
		await _seconds(1.0)
		var back := _flat(foe.position, from)
		if kind in Skills.STEADY:
			_check(dazed <= 0.0, "%s不受影响" % Foes.info(kind)["name"])
		elif kind in Skills.HEAVY:
			_check(dazed > 0.3 and dazed <= 0.5 and foe.stunned <= 0.0, "%s只停一下：%.2f" % [Foes.info(kind)["name"], dazed])
		else:
			_check(dazed > 1.3 and back > 3.6 and back < 4.2, "%s退 %.2f 米，晕 %.2f 秒" % [Foes.info(kind)["name"], back, dazed])
		_check(foe.health == foe.max_health, "不伤血")
	await _reset()
	var far := _dummy("walker", Vector3(4.2, 0, 0))
	var near := _dummy("walker", Vector3(0, 0, -13))
	var away := _dummy("walker", Vector3(0, 0, -17))
	for foe: Zombie in [far, near, away]:
		foe.hunting = false
	_use("stomp")
	await _seconds(0.4)
	_check(far.stunned <= 0.0, "三米外的推不动")
	_check(near.hunting and not away.hunting, "响声传十五米")
	await _reset()
	var boss := main.battle._spawn("captain", main.player.position + Vector3(0, 0, -2.5)) as Boss
	boss._begin("slam" if boss._moves.has("slam") else boss._moves.keys()[0], main.player.position, false)
	var move := boss._windup
	_use("stomp")
	await _seconds(0.36)
	_check(move != "" and boss._windup == move and boss.stunned <= 0.0, "首领照样出招")


func _test_raiders() -> void:
	where = "震开掠夺者："
	await _reset()
	var men: Array[Raider] = []
	for i in 3:
		var man := Raider.new(main.battle, ["raider_blade", "raider_bow", "raider_boss"][i], main.holds[0], i)
		main.battle.enlist(man, main.player.position + Vector3(1.8, 0, 0).rotated(Vector3.UP, TAU * i / 3.0))
		man.sleeper = i == 1
		men.append(man)
	await _frame()
	main.battle.stomp(main.player.position)
	_check(is_equal_approx(men[0].stunned, 0.5) and is_equal_approx(men[1].stunned, 0.5) and men[2].stunned <= 0.0, "砍刀手和弩手停一下，头目没反应")
	_check(men[1].awake and not men[1].asleep, "睡着的吵醒了")
	for man in men:
		main.battle.drop_out(man)
		man.queue_free()


func _test_brace() -> void:
	where = "硬撑："
	await _reset()
	var state := main.state
	for piece: String in ["riot_suit"]:
		state.armor[piece] = 0
		Gear.wear(state, piece)
	state.hurt(20.0, 0.0)
	var plain := state.max_health() - state.health
	var swing := state.swing_seconds()
	state.health = state.max_health()
	_check(_use("brace"), "能用")
	await _seconds(0.25)
	_check(state.skills.bracing <= 0.0 and state.infection == 0.0, "还没起效")
	await _seconds(0.2)
	_check(state.infection == 15.0, "感染 +15")
	state.hurt(20.0, 0.0)
	_check(absf(state.max_health() - state.health - plain * 0.5) < 0.01, "穿着防具再减半")
	_check(absf(swing / state.swing_seconds() - 1.2) < 0.001, "出手快两成")
	_check(absf(await _walk() - 4.6 * 1.15) < 0.2, "跑快一成半")
	await _seconds(state.skills.bracing + 0.2)
	_check(state.skills.bracing == 0.0 and is_equal_approx(state.swing_seconds(), swing), "八秒到了")
	_check(absf(await _walk() - 4.6 * 0.85) < 0.2, "过后跑慢")
	await _seconds(state.skills.tired + 0.1)
	_check(absf(await _walk() - 4.6) < 0.2, "五秒后恢复")
	_check(state.skills.left("brace") > 270.0, "冷却五分钟")


## 走一小段，返回每秒几米。
func _walk() -> float:
	main.player.teleport(_spot + Vector3.UP * 0.05, 0.0, -10.0)
	_push_stick(Vector3.FORWARD)
	await _seconds(0.2)
	var from := main.player.position
	var start := clock
	await _seconds(1.0)
	var pace := _flat(main.player.position, from) / (clock - start)
	_push_stick(Vector3.ZERO)
	return pace


func _test_refusals() -> void:
	where = "用不了的时候："
	await _reset()
	main.player.jump()
	await _seconds(0.1)
	_check(main.skill_problem("dash") != "" and main.skill_problem("stomp") != "" and main.skill_problem("brace") == "", "腾空时不能急闪和震开")
	await _seconds(1.0)
	_check(main.skill_problem("dash") == "" and main.skill_problem("stomp") == "", "落地就能用")
	for state: GameFlow.State in [GameFlow.State.IN_CAR, GameFlow.State.DRIVING, GameFlow.State.GUNNING, GameFlow.State.BUILDING]:
		main.flow.state = state
		_check(Skills.ALL.keys().all(func(id: String) -> bool: return main.skill_problem(id) != ""), "%s时都不能用" % GameFlow.State.keys()[state])
	main.flow.state = GameFlow.State.EXPLORING
	main.state.health = 1.0
	await _seconds(0.5)
	_check(main.state.skills.left("brace") == 0.0 and main.state.skills.left("dash") == 0.0, "血见底不会自己放")
	main.state.skills.start("dash")
	main.state.health = 0.0
	main.battle.player_down.emit()
	await _until_ready()
	await _close_dialogs()
	_check(main.state.skills.left("dash") > 0.0, "昏倒不会把冷却清掉")
