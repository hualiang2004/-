extends "res://tests/test_raiders.gd"
## 沼泽的木台寨子：外面七个、屋里睡五个；摸进去时屋里的不醒，哨子和枪响才起来；毒气桶；栈道上不排队；清掉以后的据点。
## 环境变量 FIGHTS 是正面硬打几遍，RAID=fight 只打架、wade 只蹚水，GEAR 换一件武器。


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	if OS.get_environment("RAID") == "wade":
		await _test_wade()
		_stop_game()
		return
	if OS.get_environment("RAID") != "fight":
		await _test_asleep()
		await _test_gas()
		await _test_creep()
		await _test_wade()
	await _test_fights()
	if OS.get_environment("RAID") != "fight":
		await _test_cleared()
	_stop_game()


## 十级上下的装备，车停在东边马路上，人站到 at。
func _arrive(at: Vector3, yaw := 0.0) -> void:
	await _settle()
	var state := main.state
	state.weapons.clear()
	state.equipped = -1
	state.tool = ""
	var weapon := Gear.sample(OS.get_environment("GEAR") if OS.has_environment("GEAR") else "greatsword")
	weapon.level = 3
	state.gain_weapon(weapon)
	state.supplies["medkit"] = 4
	for piece: String in ["tin_plate", Miasma.MASK]:
		state.armor[piece] = 0
		Gear.wear(state, piece)
	for skill: String in ["body", "power", "speed"]:
		state.hero.levels[skill] = 4
	for flag: String in state.flags.keys():
		if flag.begins_with("stilts_"):
			state.flags.erase(flag)
	state.health = state.max_health()
	state.infection = 0.0
	state.canister = 1.0
	state.clock.hour = 9.0
	await _park_at(Vector3(-362, 0, 8))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	for each in main.holds:
		each._send_off()
	main.player.teleport(at + Vector3.UP * 1.05, yaw, -10.0)
	await _seconds(1.5)
	_calm_zombies()


func _count_awake() -> int:
	return main.hold.men.filter(func(man: Raider) -> bool: return man.awake).size()


func _test_asleep() -> void:
	where = "寨子里睡觉的："
	await _arrive(Vector3(-481, 0, -44))
	var hold := main.hold
	_check(hold.id == "stilts" and hold.men.size() == 12, "%s 里 %d 个人" % [hold.id, hold.men.size()])
	var sleepers := hold.men.filter(func(man: Raider) -> bool: return man.asleep)
	_check(sleepers.size() == 5, "屋里睡着 %d 个" % sleepers.size())
	_check(not hold.alarmed, "站在北边水里没人看见")
	hold.shout(hold.men[1])
	await _seconds(0.3)
	_check(hold.alarmed and hold.men.filter(func(man: Raider) -> bool: return man.asleep).size() == 5, "外面喊起来，屋里的没醒")
	# 喊声传不到大门，可是跑到跟前照样惊动。
	var far := hold.men[0]
	_check(not far.awake, "大门边的没听见北边喊")
	main.player.teleport(far.position - far.post.basis.z * 3.0 + Vector3.UP * 0.1, 0.0, 0.0)
	var start := clock
	while clock - start < 2.0 and not far.awake:
		_push_stick(Vector3(0, 0, 1) if int((clock - start) * 2.0) % 2 == 0 else Vector3(0, 0, -1))
		await _frame()
	_push_stick(Vector3.ZERO)
	_check(far.awake, "跑到大门边那人背后，他转过来了")
	main.battle.noise(MireSights.stilts("asleep")[0].origin, 20.0)
	await _seconds(0.3)
	_check(hold.men.filter(func(man: Raider) -> bool: return man.asleep).is_empty(), "枪一响全起来了")
	await _arrive(Vector3(-481, 0, -44))
	var man: Raider = main.hold.men.filter(func(each: Raider) -> bool: return each.asleep)[0]
	main.battle._mine = true
	main.battle.damage(man, 5.0, Vector3.FORWARD)
	main.battle._mine = false
	_check(not man.alive and not main.hold.alarmed, "睡着的一下放倒，没人醒")


func _test_gas() -> void:
	where = "毒气桶："
	await _arrive(Vector3(-481, 0, -44))
	var hold := main.hold
	var drums := hold._spots("gas_drum")
	_check(drums.size() == 3 and hold._spots("blast_drum").size() == 3, "毒气桶 %d 只，油桶 %d 只" % [drums.size(), hold._spots("blast_drum").size()])
	var at := main.world.spot(drums[0]).position
	var man := _man("raider_blade")
	var boss := _man("raider_boss")
	man.position = at + Vector3(1.5, 0, 0)
	boss.position = at + Vector3(-1.5, 0, 0)
	var before := man.health
	var tough := boss.health
	hold.light(drums[0])
	_check(not main.world.has_spot(drums[0]) and Mire.poison(Vector2(at.x, at.z)) > 0.9, "打破就冒雾")
	await _seconds(4.0)
	_check(is_instance_valid(man) and man.is_choking() and man._windup == "" and before - man.health > 2.5 * Raiders.GAS_HURT, "没戴面罩的咳着掉血：%.0f" % (before - man.health))
	_check(boss.health == tough and not boss.is_choking(), "头目戴着面罩")
	await _seconds(9.5)
	_check(Mire.poison(Vector2(at.x, at.z)) == 0.0 and Mire.puffs.is_empty(), "过一会儿散掉")


## 慢慢走，北边蹚水上来，一个个从背后放倒外面的，看屋里的醒没醒。这里不验输赢，只看走得通。
func _test_creep() -> void:
	where = "三条路："
	for way: Array in [["正门", Vector3(-385, 0, 5)], ["西边小栈道", Vector3(-556, 0, 27)], ["北边蹚水", Vector3(-481, 0, -52)]]:
		await _arrive(way[1])
		var hold := main.hold
		for man: Raider in hold.men.duplicate():
			hold.battle.drop_out(man)
		hold.men.clear()
		for i in Raiders.CREWS["stilts"].size():
			main.state.flags["stilts_down%d" % i] = true
		var goal := MireSights.stilts("boss")[0].origin
		var start := clock
		while clock - start < 90.0 and Vector2(main.player.position.x - goal.x, main.player.position.z - goal.z).length() > 1.2:
			await _frame()
			main.state.health = main.state.max_health()
			_calm_zombies()
			var me := main.player.position
			var path := main.world.grid.path(me, goal)
			var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(goal.x, goal.z)
			_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))
		_push_stick(Vector3.ZERO)
		_check(clock - start < 89.0, "%s走得到大屋：%.0f 秒，停在 %s" % [way[0], clock - start, main.player.position])


## 从北边蹚水靠近水边背对着的那个人：慢慢蹚他听不见，跑着蹚他就转过来。
func _test_wade() -> void:
	where = "北边蹚水："
	for fast: bool in [false, true]:
		await _arrive(Vector3(-481, 0, -44))
		var man: Raider = main.hold.men[3]
		var start := clock
		while clock - start < 25.0 and main.player.position.distance_to(man.position) > 7.0 and man._heard_left <= 0.0:
			var me := main.player.position
			var path := main.world.grid.path(me, man.position)
			var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(man.position.x, man.position.z)
			_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))
			if not fast:
				_drag(0, STICK + Vector2(0, -TouchControls.STICK_RADIUS * 0.5), Vector2.ZERO)
			await _frame()
		var gap := main.player.position.distance_to(man.position)
		_push_stick(Vector3.ZERO)
		_check((fast or gap < 7.1) and (man._heard_left > 0.0) == fast, "%s蹚到 %.1f 米，那人%s" % ["跑着" if fast else "慢慢", gap, "听见了" if fast else "没听见"])


func _raid() -> Array:
	_fight_from = Vector3(-415, 0, 1)
	return await super()


func _test_cleared() -> void:
	where = "寨子变据点："
	await _arrive(Vector3(-415, 0, 1))
	var hold := main.hold
	var state := main.state
	var herbs: int = state.build.materials["herb"]
	for man: Raider in hold.men.duplicate():
		main.battle.damage(man, 99999.0, Vector3.ZERO, false, true)
	_check(hold.is_cleared() and state.build.materials["herb"] == herbs + 10, "清掉了，有药草")
	await _close_dialogs()
	main.player.teleport(MireSights.stilts("cage")[0].origin + Vector3(0, 0.05, 1.5), 0.0, 0.0)
	await _seconds(0.3)
	_check(main._context_text() == "打开笼子" and hold._folk.size() == 1, "笼子里有一个人：%s %d" % [main._context_text(), hold._folk.size()])
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	main.player.teleport(Vector3(-360, 0.05, 180), 0.0, 0.0)
	await _seconds(1.0)
	_check(hold.is_home(), "走远了就有人住进来")
	main.player.teleport(MireSights.stilts("resident")[0].origin + Vector3(1.2, 0.05, 0), 0.0, 0.0)
	await _seconds(2.0)
	_check(hold._folk.size() == 3 and hold.men.is_empty(), "住着三个人")
	_check(hold._folk.all(func(one: ActorModel) -> bool: return absf(one.position.y - main.world.height(one.position)) < 0.1), "都站在台面上")
	main.player.teleport(hold._folk[0].position + Vector3(1.2, 0.05, 0), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "换东西", "能换东西：" + main._context_text())
	state.build.materials["herb"] = 9
	state.build.materials["glow_cap"] = 9
	state.supplies["serum"] = 0
	main._on_context()
	await _seconds(0.3)
	await _dialog(0)
	_check(state.supplies["serum"] == 1 and state.build.materials["herb"] == 5, "药草和荧光菌换到血清")
	_check(hold.shelters(Vector3(-362, 0, 8)), "车停在路边，夜里有人望着")
