extends "res://tests/test_jobs.gd"
## 洗车房的巢穴：慢慢走不醒、跑和手电和枪声会醒、大门关得住、挨打吐丧尸、走远回血、倒油点火、打掉以后安静。
## 环境变量 NEST=rules 只看规则，=front 冲进去硬打，=sneak 慢慢摸进去一只只放倒，=oil 倒油点火（FIGHTS 几遍、SEED 换开局、REACT 反应慢几秒）。

var _lag_left := 0.0


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	var only := OS.get_environment("NEST")
	if only == "last":
		await _test_smoke()
		await _test_turned()
		await _test_quiet()
	if only in ["", "rules"]:
		await _test_still()
		await _test_wake()
		await _test_run_in()
		await _test_door()
		await _test_spit()
		await _test_oil()
		await _test_smoke()
		await _test_turned()
		await _test_quiet()
	for way: String in ["front", "sneak", "oil"]:
		if not only in ["", way]:
			continue
		var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
		var won := 0
		for i in rounds:
			seed(800 + i + int(OS.get_environment("SEED")))
			where = "%s第 %d 遍：" % [{"front": "硬打", "sneak": "摸进去", "oil": "倒油"}[way], i + 1]
			var result: String = await _raid_nest(way)
			_hold_attack(false)
			_push_stick(Vector3.ZERO)
			won += int(result.begins_with("赢"))
			print("  %s%s，生命 %.0f，急救包剩 %d%s" % [where, result, main.state.health, main.state.supplies["medkit"], "，打到一半变成了丧尸" if main.state.is_zombie else ""])
			if not result.begins_with("赢"):
				await _seconds(1.0)
				await _until_ready()
				await _close_dialogs()
		print("  %s %d 遍赢 %d 遍" % [way, rounds, won])
	_stop_game()


func _here(x: float, z: float) -> Vector3:
	var at := Nests.pose("wash") * Vector3(x, 0, z)
	at.y = main.world.height(at) + 0.05
	return at


func _local(at: Vector3) -> Vector3:
	return Nests.pose("wash").affine_inverse() * at


## 大约第 6 到 8 小时的装备：3 级狼牙棒、一件护甲一顶头盔，车停在南边空地。
func _arrive(at: Vector3, yaw := 0.0) -> void:
	await _settle()
	var state := main.state
	for flag: String in state.flags.keys():
		if flag.begins_with("wash"):
			state.flags.erase(flag)
	main.lair.state = state
	main.world.refresh_landmarks()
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
	state.threat = 2
	state.infection = 0.0
	state.health = state.max_health()
	state.fuel = 40.0
	state.clock.hour = 9.0
	await _park_at(_here(-13, -4))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.set_flashlight(false)
	main.player.teleport(at, yaw, -10.0)
	await _seconds(1.0)


## 外头晃荡的先收走，只看屋里。
func _clear_yard() -> void:
	for i: int in main.lair.strays:
		main.battle.drop_out(main.lair.strays[i])
		main.lair._gone[i] = true
	main.lair.strays.clear()
	for foe: Zombie in main.battle.foes.duplicate():
		if not foe is Sleeper and not foe is NestHeart:
			main.battle.drop_out(foe)


## 推半格摇杆，慢慢走。
func _creep(direction: Vector3) -> void:
	_push_stick(direction)
	if direction.length_squared() > 0.0001:
		_drag(0, STICK + Vector2(0, -TouchControls.STICK_RADIUS * 0.5), Vector2.ZERO)


## 沿着站位表里的路走到第 to 个点。slow 是慢慢走。
func _go_in(slow: bool, to := 99) -> void:
	var stops := Nests.points("wash", "path")
	for i in mini(to + 1, stops.size()):
		await _step_to(stops[i].origin, slow)
	_push_stick(Vector3.ZERO)


func _step_to(stop: Vector3, slow: bool) -> void:
	var start := clock
	while clock - start < 25.0:
		var way := (stop - main.player.position) * Vector3(1, 0, 1)
		if way.length() < 0.4:
			return
		if slow:
			_creep(way)
		else:
			_push_stick(way)
		await _frame()


func _test_still() -> void:
	where = "慢慢走："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	var lair := main.lair
	_check(lair.asleep_count() == 12 and lair.heart != null, "睡着 %d 只" % lair.asleep_count())
	for i in lair.sleepers:
		_check(absf(_local(lair.sleepers[i].position).x) < 4.8, "%s 在屋里" % lair.sleepers[i].kind)
	await _go_in(true)
	_check(lair.asleep_count() == 12, "慢慢走到巢穴跟前，还睡着 %d 只" % lair.asleep_count())
	_check(lair.pace < NestRules.LOUD_PACE, "走得慢，每秒 %.1f 米" % lair.pace)
	main.battle.damage(lair.sleepers[0], 5.0, Vector3.ZERO)
	_check(not lair.sleepers[0].asleep, "挨了一下没死就醒")
	main.battle._mine = true
	main.battle.damage(lair.sleepers[1], 5.0, Vector3.ZERO)
	main.battle._mine = false
	await _seconds(0.3)
	_check(not lair.sleepers.has(1) and lair.asleep_count() == 10, "趁它睡着，一下放倒，别的没醒")


func _test_wake() -> void:
	where = "手电和枪声："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	var lair := main.lair
	await _go_in(true, 1)
	# 第 0 只站着打盹，脸朝北偏外。
	var one := lair.sleepers[0]
	main.player.teleport(one.position - one.basis.z * 2.6, 0.0, 0.0)
	main.player.face(one.position)
	await _seconds(1.6)
	_check(one.asleep, "站在跟前没开手电，不醒")
	main.player.set_flashlight(true)
	main.player.face(one.position)
	await _seconds(0.6)
	_check(one.asleep, "照了半秒多还没醒")
	main.player.face(one.position)
	await _seconds(0.8)
	_check(not one.asleep, "照着脸一秒多，醒了")
	main.player.set_flashlight(false)
	var before := lair.asleep_count()
	main.battle.noise(main.player.position, 9.0)
	_check(lair.asleep_count() >= before - 5, "近处一声闷响，只醒跟前的")
	main.battle.noise(main.player.position, 24.0)
	_check(lair.asleep_count() == 0, "开一枪全醒")


func _test_run_in() -> void:
	where = "跑进去："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	main.state.health = 9999.0
	var lair := main.lair
	await _go_in(false)
	_check(lair.asleep_count() == 0, "跑到里头，还睡着 %d 只" % lair.asleep_count())
	main.state.health = main.state.max_health()


func _test_door() -> void:
	where = "大门："
	await _arrive(_here(1.3, 1.6))
	_clear_yard()
	var lair := main.lair
	_check(main._hold_text() == "关门", "站在门外能关门：%s" % main._hold_text())
	main._use_hold()
	await _seconds(1.2)
	_check(lair._solid and main._hold_text() == "开门", "关上了")
	_check(not main.world.grid.is_free(_here(0.0, 0.0)), "丧尸走不过去")
	var foe := main.battle.post("runner", _here(-0.4, -2.2))
	foe.alert()
	await _seconds(4.0)
	_check(is_instance_valid(foe) and _local(foe.position).z < 0.0, "里头的追不出来 %s" % _local(foe.position))
	_check(main.state.health > main.state.max_health() - 1.0, "隔着门咬不着")
	main.battle.drop_out(foe)
	main._use_hold()
	await _seconds(1.2)
	_check(not lair._solid and main.world.grid.is_free(_here(0.0, 0.0)), "又开了")


## 站着挨打，血和感染一直补满，不让弹窗把游戏停住。
func _endure(seconds: float) -> void:
	var from := clock
	while clock - from < seconds:
		main.state.health = main.state.max_health()
		main.state.infection = 0.0
		await _frame()


func _test_spit() -> void:
	where = "巢穴："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	var lair := main.lair
	for i: int in lair.sleepers.keys():
		main.battle.drop_out(lair.sleepers[i])
		lair._gone[i] = true
	main.player.teleport(_here(-0.4, -24.6), 0.0, 0.0)
	await _seconds(0.5)
	main.state.health = 9999.0
	main.player.face(lair.heart.position)
	_hold_attack(true)
	await _seconds(1.2)
	_hold_attack(false)
	_check(lair.heart.health < lair.heart.max_health and lair.angry, "抡得到，血 %.0f" % lair.heart.health)
	await _seconds(NestRules.SPIT_FIRST + 0.3)
	_check(lair.spat.size() == NestRules.SPIT, "吐出来 %d 只" % lair.spat.size())
	await _endure(NestRules.SPIT_EVERY * 5.0)
	_check(lair.spat.size() <= NestRules.SPIT_LIMIT and lair.spat.size() >= 8, "同时最多十只：%d" % lair.spat.size())
	for foe in lair.spat.duplicate():
		main.battle.drop_out(foe)
	await _seconds(0.2)
	lair.heart.health = 590.0
	await _seconds(0.3)
	_check(lair.spat.size() >= 1 and lair.spat[0].kind == "wiper", "血打到一半多吐一只跑得快的")
	main.player.teleport(_here(20.0, 66.0), 0.0, 0.0)
	await _seconds(6.0)
	_check(not lair.angry and lair._health > 590.0 + 40.0, "走远了慢慢回血 %.0f" % lair._health)
	main.state.health = main.state.max_health()


func _test_oil() -> void:
	where = "倒油："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	var lair := main.lair
	main.state.fuel = 4.0
	await _go_in(true)
	_check(main._hold_text().begins_with("倒油"), "站在巢穴跟前能倒油：%s" % main._hold_text())
	main._use_hold()
	_check(not NestRules.has_oil(main.state, "wash"), "油不够倒不了")
	main.state.fuel = 25.0
	main._use_hold()
	_check(absf(main.state.fuel - 15.0) < 0.1 and lair._oil.size() > 15, "花了 10 份燃油，油淌了 %d 处" % lair._oil.size())
	await _seconds(NestRules.POUR_SECONDS + 0.3)
	_check(lair.asleep_count() == 12, "倒油不吵人")
	var stops := Nests.points("wash", "path")
	for i in range(stops.size() - 1, -1, -1):
		await _step_to(stops[i].origin, true)
	await _step_to(_here(0.0, 3.6), true)
	_push_stick(Vector3.ZERO)
	_check(main._hold_text() == "点火", "退到门外能点火：%s" % main._hold_text())
	main._use_hold()
	# 点着了马上退开，站到路对面看。
	main.player.teleport(_here(8.0, 40.0), 0.0, 0.0)
	await _endure(NestRules.BURN_SECONDS + 1.0)
	_check(lair.asleep_count() == 0, "火一起全醒了")
	_check(absf(lair._health - 1200.0 * (1.0 - NestRules.BURN_SHARE)) < 40.0, "烧掉六成血，剩 %.0f" % lair._health)
	_check(lair.sleepers.size() < 12 or lair.sleepers.values().any(func(one: Sleeper) -> bool: return one.health < one.max_health), "屋里的也烧着了")
	_check(lair._flames.is_empty() and lair._oil.is_empty(), "火灭了，油没了")


## 关着大门烧，屋里没站在火边的也掉血；开着就没有。
func _test_smoke() -> void:
	where = "闷烧："
	for shut: bool in [true, false]:
		await _arrive(_here(8.0, 40.0))
		_clear_yard()
		var lair := main.lair
		lair.shut = shut
		await _seconds(1.5)
		_check(lair._solid == shut, "大门关没关")
		for one: Sleeper in lair.sleepers.values():
			main.battle.drop_out(one)
		# 贴着侧墙根站一只，火只在中间那一溜。
		var foe := main.battle.post("washer", _here(-3.9, -13.5))
		foe.daze(60.0)
		main.state.flags["wash_oil"] = true
		lair._put_oil()
		_check(lair._oil.all(func(at: Vector3) -> bool: return at.distance_to(foe.position) > NestRules.FIRE_REACH + 0.6), "它不在火边")
		lair._ignite()
		await _endure(NestRules.BURN_SECONDS * 0.5)
		var lost := 1.0 - foe.health / foe.max_health
		_check(absf(lost - (NestRules.SMOKE_SHARE * 0.5 if shut else 0.0)) < 0.05, "%s烧一半，它掉了 %.2f" % ["关着门" if shut else "开着门", lost])
		await _endure(NestRules.BURN_SECONDS * 0.5 + 1.0)
		main.battle.drop_out(foe)
		lair.shut = false


## 人变成丧尸，别的都当是同类，巢穴里的照咬。
func _test_turned() -> void:
	where = "变成丧尸："
	await _arrive(_here(0.0, 30.0))
	_clear_yard()
	main.state.turn_into_zombie()
	for kind: String in ["walker", "washer"]:
		main.state.health = main.state.max_health()
		var foe := main.battle.post(kind, _here(0.0, 27.5))
		foe.alert()
		await _seconds(4.0)
		var bitten := main.state.health < main.state.max_health() - 1.0
		_check(bitten == (kind == "washer"), "%s %s" % [kind, "咬了" if bitten else "没咬"])
		main.battle.drop_out(foe)
	main.state.is_zombie = false
	main.state.infection = 0.0


func _test_quiet() -> void:
	where = "打掉以后："
	await _arrive(_here(0.0, 5.0))
	_clear_yard()
	var lair := main.lair
	var state := main.state
	var blue: int = state.hero.crystals["blue"]
	state.fuel = 5.0
	var fuel := state.fuel
	var xp := state.extra_xp
	main.player.teleport(_here(0.0, -23.0), 0.0, 0.0)
	await _seconds(0.3)
	main.battle._mine = true
	main.battle.damage(lair.heart, 9999.0, Vector3.ZERO)
	main.battle._mine = false
	await _seconds(0.5)
	_check(lair.is_quiet() and lair.heart == null, "打掉了")
	_check(state.hero.crystals["blue"] == blue + 3 and state.fuel >= fuel + 19.0 and state.extra_xp == xp + NestRules.XP, "拿到蓝晶体 3、燃油 20、经验 40：%d %.0f %d" % [state.hero.crystals["blue"] - blue, state.fuel - fuel, state.extra_xp - xp])
	_check(Nests.is_calm(_here(30, 20)) and not Nests.is_calm(_here(0, 80)), "六十米里不再长丧尸 %s" % [Nests.calm])
	NestRules.dawn(state)
	_check(not state.flags.has("wash_green"), "第一个天亮还没长草")
	NestRules.dawn(state)
	_check(state.flags.has("wash_green"), "第二个天亮长草了")
	var saved := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(NestRules.is_quiet(saved, "wash"), "存档记得住")
	main._use_state(saved)
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(_here(0.0, 5.0), 0.0, 0.0)
	await _seconds(2.0)
	_check(lair.sleepers.is_empty() and lair.heart == null and lair.strays.is_empty(), "读档以后丧尸没有回来")
	_check(main.battle.foes.all(func(foe: Zombie) -> bool: return not Nests.is_calm(foe.home)), "周围一只也没有")


# ---- 真打一遍 ----

func _raid_nest(way: String) -> String:
	await _arrive(_here(0.0, 7.0))
	var state := main.state
	var lair := main.lair
	var start := clock
	var sneaking := way != "front"
	var downed := 0
	var awake_at_fight := -1
	if sneaking:
		await _clear_front()
		# 进门随手把门关上，外头晃荡的跟不进来。
		await _step_to(_here(0.0, 1.5), true)
		await _step_to(_here(1.1, -1.0), true)
		_push_stick(Vector3.ZERO)
		await _seconds(0.2)
		if main._hold_text() == "关门":
			main._use_hold()
			await _seconds(0.8)
		if way == "sneak":
			downed = await _pick_off()
		else:
			await _go_in(true)
			if main._hold_text().begins_with("倒油"):
				main._use_hold()
				await _seconds(NestRules.POUR_SECONDS + 0.1)
				var stops := Nests.points("wash", "path")
				for i in range(stops.size() - 1, 0, -1):
					await _step_to(stops[i].origin, true)
				await _step_to(_here(1.1, -1.0), true)
				_push_stick(Vector3.ZERO)
				await _seconds(0.2)
				if main._hold_text() == "开门":
					main._use_hold()
					await _seconds(0.8)
				await _step_to(_here(0.0, 1.2), true)
				await _step_to(_here(1.3, 1.0), true)
				_push_stick(Vector3.ZERO)
				await _seconds(0.2)
				if main._hold_text() == "关门":
					main._use_hold()
				await _step_to(_here(0.0, 3.6), true)
				_push_stick(Vector3.ZERO)
				await _seconds(0.2)
				if main._hold_text() == "点火":
					main._use_hold()
				await _hold_out(NestRules.BURN_SECONDS)
				await _step_to(_here(1.3, 1.0), false)
				if main._hold_text() == "开门":
					main._use_hold()
		awake_at_fight = lair.sleepers.size() - lair.asleep_count()
	while clock - start < 330.0:
		await _frame()
		if lair.is_quiet():
			return "赢，%.0f 秒，悄悄放倒 %d 只，动手前醒了 %d 只" % [clock - start, downed, awake_at_fight]
		if state.health <= 0.0 or not main.player.is_outside():
			return "输，%.0f 秒，悄悄放倒 %d 只，巢穴剩 %.0f" % [clock - start, downed, lair._health]
		await _battle_step()
	return "没打完，巢穴剩 %.0f" % lair._health


## 门口晃荡的先收拾了，屋里听不见。
func _clear_front() -> void:
	var from := clock
	while clock - from < 60.0 and main.state.health > 0.0:
		await _frame()
		var foe := _closest_awake(12.0)
		if foe == null or not foe.hunting:
			if foe == null or _flat(foe.position) > 9.0:
				break
		_fight_slow(foe)
	_hold_attack(false)
	_push_stick(Vector3.ZERO)


## 点着火以后在门外撑一会儿，来一只打一只。
func _hold_out(seconds: float) -> void:
	var from := clock
	while clock - from < seconds and main.state.health > 0.0:
		await _frame()
		var foe := _near_foe(9.0)
		if foe != null and foe.hunting and main.battle.can_see(main.player.position + Vector3.UP, foe.chest()):
			_fight_slow(foe)
		else:
			_hold_attack(false)
			_walk(_here(4.0, 9.0), 1.0)


func _battle_step() -> void:
	if main.hud.is_dialog_open():
		await _close_dialogs()
	if (main.state.health < main.state.max_health() * 0.4 or main.state.infection > 80.0) and not main.state.is_zombie and main.state.supplies["medkit"] > 0:
		main._on_action("medkit")
	var foe := _closest_awake(6.0)
	if foe != null:
		_fight_slow(foe)
		return
	var heart := main.lair.heart
	if heart != null and _flat(heart.position) < 2.6:
		_fight_slow(heart)
		return
	_hold_attack(false)
	_walk(_here(0.0, -24.4), 0.3)


func _flat(at: Vector3) -> float:
	return Vector2(at.x - main.player.position.x, at.z - main.player.position.z).length()


func _closest_awake(reach: float) -> Zombie:
	var best: Zombie = null
	for foe in main.battle.foes:
		if foe.alive and not foe is NestHeart and not (foe is Sleeper and (foe as Sleeper).asleep) and _flat(foe.position) < reach \
				and main.battle.can_see(main.player.position + Vector3.UP * 1.1, foe.chest()):
			best = foe
			reach = _flat(foe.position)
	return best


## 反应慢 REACT 秒：它抬手以后隔这么久才退开。
func _fight_slow(foe: Zombie) -> void:
	var react := float(OS.get_environment("REACT")) if OS.has_environment("REACT") else 0.45
	if foe._windup != "" and foe._windup_left < Zombie._WINDUP - react and not foe is NestHeart:
		_push_stick((main.player.position - foe.position) * Vector3(1, 0, 1))
		return
	_fight(foe)


## 沿路慢慢走，够得着的睡着的一只只放倒。返回放倒几只。
func _pick_off() -> int:
	var lair := main.lair
	var downed := 0
	var stops := Nests.points("wash", "path")
	for stop in stops:
		await _step_to(stop.origin, true)
		for i: int in lair.sleepers.keys():
			if not lair.sleepers.has(i) or not lair.sleepers[i].asleep or lair.sleepers[i].position.distance_to(stop.origin) > 4.2 \
					or not main.battle.can_see(main.player.position + Vector3.UP, lair.sleepers[i].chest()):
				continue
			if _closest_awake(7.0) != null and _closest_awake(7.0).hunting:
				return downed
			var one := lair.sleepers[i]
			var from := clock
			while is_instance_valid(one) and one.alive and one.asleep and clock - from < 8.0:
				if _flat(one.position) > 1.7:
					_creep((one.position - main.player.position) * Vector3(1, 0, 1))
				else:
					_push_stick(Vector3.ZERO)
					main.player.face(one.position)
					_hold_attack(true)
				await _frame()
			_hold_attack(false)
			downed += int(not is_instance_valid(one) or not one.alive)
			await _step_to(stop.origin, true)
	_push_stick(Vector3.ZERO)
	return downed
