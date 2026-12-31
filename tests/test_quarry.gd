extends "res://tests/test_raiders.gd"
## 占矿的营地：钻机响着听不见、停了就听见、关柴油机骗人、砍绳子砸斗、盾牌手怎么破、三条路各走一遍、清掉以后。
## 环境变量 QUARRY=fight 只正面打（FIGHTS 几遍、SEED 换开局），=sneak 只摸进去，=rules 只看机关。

const _MIDDLE := Vector3(720, 0, 111)


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	var only := OS.get_environment("QUARRY")
	if only in ["", "rules"]:
		await _test_noise()
		await _test_diesel()
		await _test_bucket()
		await _test_shield()
		await _test_drop()
	if only in ["", "sneak"]:
		await _test_sneak_in()
		await _test_blunder()
	if only in ["", "drive"]:
		await _test_ramp()
	if only in ["", "fight"]:
		await _test_fights()
	if only in ["", "rules"]:
		await _test_left_behind()
		await _test_settled()
	_stop_game()


func _at(x: float, z: float, high := 0.0) -> Vector3:
	return _MIDDLE + Vector3(x, high + 0.05, z)


## 换上车 4 级上下的装备，人站到矿坑里的一处。
func _arrive(at: Vector3, yaw := 0.0) -> void:
	await _settle()
	var state := main.state
	for flag: String in state.flags.keys():
		if flag.begins_with("yard"):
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
	# 照机器人玩到车 4 级时的样子。
	state.hero.levels["body"] = 4
	state.hero.levels["power"] = 5
	state.hero.levels["speed"] = 4
	state.health = state.max_health()
	state.clock.hour = 9.0
	await _park_at(_at(-14, -64))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.player.teleport(at, yaw, -10.0)
	await _seconds(1.0)
	_calm_zombies()


## 场上只留这一个，别的当作早就倒下了。
func _only(man: Raider) -> void:
	for other: Raider in main.hold.men.duplicate():
		if other != man:
			main.state.flags["yard_down%d" % other.number] = true
			main.hold.men.erase(other)
			main.battle.drop_out(other)


func _pit() -> Quarry:
	return main.hold as Quarry


func _test_noise() -> void:
	where = "钻机声："
	await _arrive(_at(-14, -40, 0.9))
	var hold := _pit()
	_check(hold != null and hold.men.size() == 6, "坑里六个人")
	for man in hold.men:
		_check(absf(man.position.y - main.world.height(man.position)) < 0.1, "%s 站在地上" % man.kind)
	hold.clock = 1.0
	await _frame()
	_check(hold.is_loud(), "钻机响着")
	hold.clock = Raiders.RIG_ON + 0.5
	await _frame()
	_check(not hold.is_loud(), "停下来了")
	var boss := _man("raider_miner")
	_check(boss.role == Raider.Role.CHECK, "头目去矿石斗底下看")
	await _seconds(4.0)
	_check(boss._flat(hold._points("bucket")[0].origin) < 2.0, "走到斗底下了，差 %.1f 米" % boss._flat(hold._points("bucket")[0].origin))
	await _seconds(12.0)
	_check(boss.role == Raider.Role.GUARD and boss._flat(boss.post.origin) < 1.0, "看完回自己的岗")
	# 背后跑过去：响着没事，停了马上听见。
	var man := _man("raider_shield")
	_only(man)
	for loud: bool in [true, false]:
		hold.clock = 2.0 if loud else Raiders.RIG_ON + 1.0
		await _frame()
		for i in 20:
			man.rotation.y = 0.0
			man._look_clock = 0.0
			main.player.teleport(man.position + Vector3(-1.0 + i * 0.16, 0.05, 2.2), 0.0, 0.0)
			hold.clock = 2.0 if loud else Raiders.RIG_ON + 1.0
			await _frame()
		_check(hold.alarmed != loud, "钻机%s，在背后跑：%s" % ["响着" if loud else "停着", "被听见" if hold.alarmed else "没听见"])


func _test_diesel() -> void:
	where = "柴油机："
	await _arrive(_at(-14, -40, 0.9))
	var hold := _pit()
	# 弩手就站在柴油机上头那一层，得先把他放倒。
	main.battle.damage(_man("raider_bow"), 9999.0, Vector3.ZERO, false, true)
	main.player.teleport(_at(-2.6, 16.0, 2.6), 0.0, 0.0)
	await _seconds(0.3)
	_check(main._context_text() == "关柴油机", "跟前有按钮：" + main._context_text())
	main._on_context()
	await _frame()
	_check(hold.off and not hold.is_loud() and not hold._works.is_lit(), "钻机停了，灯灭了")
	# 躲远一点看他们来不来。
	main.player.teleport(_at(-14, -40, 0.9), 0.0, 0.0)
	var came := {}
	var engine := hold._points("diesel")[0].origin
	var start := clock
	while clock - start < 120.0:
		await _seconds(0.25)
		for man in hold.men:
			if not man.is_chief() and man._flat(engine) < 3.0:
				if not came.has(man.number):
					came[man.number] = clock - start
	print("  来看柴油机的：%s（第几个：第几秒）" % came)
	_check(came.size() >= Raiders.CHECK_MOST, "骗来两个：%d" % came.size())
	_check(came.values().all(func(at: float) -> bool: return at > Raiders.CHECK_EVERY), "都隔了一阵才来")
	_check(not hold.alarmed, "没人被惊动")


func _test_bucket() -> void:
	where = "矿石斗："
	await _arrive(_at(2.0, -13.6, 5.2))
	var hold := _pit()
	_check(main._context_text() == "砍绳子", "跟前有按钮：" + main._context_text())
	var boss := _man("raider_miner")
	hold.clock = Raiders.RIG_ON - 0.1
	await _seconds(4.0)
	_check(not hold.alarmed, "趴在顶上没被发现")
	var before := boss.health
	main._on_context()
	await _seconds(1.2)
	_check(is_equal_approx(before - boss.health, Raiders.BUCKET_DAMAGE), "砸中头目：掉 %.0f" % (before - boss.health))
	_check(boss.stunned > 0.0 and hold.alarmed, "砸晕了，都听见了")
	_check(main._context_text() != "砍绳子" and main.state.flags.has(Quarry.BUCKET_FLAG), "只能砸一次")


func _test_shield() -> void:
	where = "盾牌手："
	await _arrive(_at(-4.6, 8.0))
	var hold := _pit()
	var man := _man("raider_shield")
	var hit := func(from: Vector3) -> float:
		var before := man.health
		main.battle._mine = true
		main.battle.damage(man, 50.0, from)
		main.battle._mine = false
		return before - man.health
	man.awake = true
	man.role = Raider.Role.COVER
	var ahead := -man.basis.z
	var front: float = hit.call(-ahead)
	_check(absf(front - 5.0) < 0.1, "正面只打进一成：%.1f" % front)
	var back: float = hit.call(ahead)
	_check(absf(back - 50.0) < 0.1 and not man.is_shielded(), "背后全打进去，盾歪了：%.1f" % back)
	_check(absf(float(hit.call(-ahead)) - 50.0) < 0.1, "歪着的时候正面也打得进")
	await _seconds(Raiders.SHIELD_OPEN + 0.2)
	_check(man.is_shielded(), "两秒后又顶上了")
	main.battle.smash(man, 20.0, -ahead)
	_check(not man.is_shielded(), "车撞、油桶炸也能震歪")
	await _seconds(Raiders.SHIELD_OPEN + 0.2)
	man.position = main.player.position + Vector3(0, 0, -1.6)
	main.battle.stomp(main.player.position)
	_check(not man.is_shielded() and man._open_left <= 0.6, "震开歪半秒：%.2f" % man._open_left)
	# 推一下把人顶退。
	_only(man)
	hold.alarmed = true
	main.player.teleport(_at(-4.6, 6.0), 0.0, 0.0)
	man.position = main.player.position + Vector3(0, -0.05, -1.2)
	man.rotation.y = PI
	var was := main.player.position
	var health := main.state.health
	for i in 150:
		await _frame()
		if main.state.health < health:
			break
	await _seconds(0.4)
	var moved := Vector2(main.player.position.x - was.x, main.player.position.z - was.z).length()
	_check(main.state.health < health and absf(moved - Raiders.SHIELD_PUSH) < 0.4, "推一下掉 %.0f 血，退 %.1f 米" % [health - main.state.health, moved])


## 从台阶上跳下去：钻机停着时底下的人转过来看，响着时没人理。
func _test_drop() -> void:
	where = "跳下去："
	for loud: bool in [true, false]:
		await _arrive(_at(-14, -40, 0.9))
		var hold := _pit()
		var man := _man("raider_shield")
		_only(man)
		man.position = _at(6.0, 4.0)
		man.post = Transform3D(Basis(Vector3.UP, -PI * 0.5), man.position)
		man.rotation.y = PI * 0.5
		hold.clock = 1.0 if loud else Raiders.RIG_ON + 1.0
		main.player.teleport(_at(13.0, -4.4, 2.7), 90.0, 0.0)
		await _frame()
		_check(main.world.height(main.player.position) < 1.0, "脚下是坑底")
		await _seconds(1.2)
		_check((man._heard_left > 0.0 or hold.alarmed) != loud, "钻机%s，跳下来%s" % ["响着" if loud else "停着", "有人听见" if man._heard_left > 0.0 or hold.alarmed else "没人听见"])


# ---- 摸进去 ----

## 斜梯一层层往下，只在钻机响的时候动，停了就站住，一路摸到头目身后放一下。
func _test_sneak_in() -> void:
	where = "跟着机器声摸进去："
	var made := 0
	var rounds := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	for i in rounds:
		seed(300 + i + int(OS.get_environment("SEED")))
		await _arrive(_at(32.0, 9.0, 7.8))
		var hold := _pit()
		var got := await _creep(hold, true)
		made += int(got)
		print("  第 %d 遍：%s，倒了 %d 个，%.0f 秒" % [i + 1, "摸到头目身后" if got else "半路被发现，在 %s" % (main.player.position - _MIDDLE), 6 - hold.men.size(), clock - _began])
	_check(made >= ceili(rounds * 0.6), "多数摸得到头目身后：%d/%d" % [made, rounds])


## 不管响不响一直跑，一定被发现。
func _test_blunder() -> void:
	where = "不管机器声乱跑："
	await _arrive(_at(32.0, 9.0, 7.8))
	var hold := _pit()
	hold.clock = 12.0
	_check(not await _creep(hold, false), "被发现了，在 %s" % (main.player.position - _MIDDLE))


var _began := 0.0


## 从斜梯顶上走到头目身后。careful 是只在响的时候动。摸到了返回 true，喊起来了返回 false。
func _creep(hold: Quarry, careful: bool) -> bool:
	_began = clock
	# 数字是先去放倒第几个。
	var stops: Array = [_at(29, 7.6), _at(29, -0.6), _at(25, -1.0), _at(21, 0.4), _at(21, 8.6), _at(18.5, 9.0), _at(19.0, 0.0), 3, _at(18.0, 8.6), _at(13, 7.6), _at(13, -0.6), _at(11.0, -5.6), 5]
	var leg := 0
	while clock - _began < 240.0:
		await _frame()
		main.state.health = main.state.max_health()
		if hold.alarmed:
			_push_stick(Vector3.ZERO)
			_hold_attack(false)
			return false
		if careful and (not hold.is_loud() or hold.clock > Raiders.RIG_ON - 1.0):
			_push_stick(Vector3.ZERO)
			_hold_attack(false)
			continue
		var me := main.player.position
		var goal: Vector3
		var close := 0.8
		if stops[leg] is int:
			var prey: Raider = null
			for man in hold.men:
				if man.number == stops[leg]:
					prey = man
			if prey == null:
				leg += 1
				_hold_attack(false)
				continue
			goal = prey.position + prey.basis.z * 1.2
			close = 0.9
			if prey.is_chief() and prey.position.distance_to(me) < 1.9 and (-prey.basis.z).dot((me - prey.position).normalized()) < 0.0:
				_push_stick(Vector3.ZERO)
				return true
			_hold_attack(prey.position.distance_to(me) < 1.9)
			if prey.position.distance_to(me) < 1.9:
				goal = prey.position
		else:
			goal = stops[leg]
			if Vector2(goal.x - me.x, goal.z - me.z).length() < close:
				leg += 1
				continue
		var way := goal - me
		if leg > 9:
			var path := main.world.grid.path(me, goal)
			if path.size() > 2:
				way = Vector3(path[2].x - me.x, 0, path[2].y - me.z)
		_push_stick(way * Vector3(1, 0, 1))
	_push_stick(Vector3.ZERO)
	return false


# ---- 开车 ----

## 车从坡道冲进去：撞开大门、他们老远就听见，车停在坑底下来打。
func _test_ramp() -> void:
	where = "开车下坡道："
	await _arrive(_at(-14, -58))
	await _settle()
	await _park_at(_at(-14, -52), PI)
	await _menu("drive")
	main.state.car_health = main.state.build.durability()
	main.state.fuel = main.state.build.tank()
	var hold := _pit()
	var start := clock
	_hold_pedal("gas", true)
	while clock - start < 40.0 and main.car.position.z < _MIDDLE.z - 6.0:
		await _frame()
	_hold_pedal("gas", false)
	_check(main.car.position.z >= _MIDDLE.z - 8.0, "撞开门开到坑底：%s，%.0f 秒" % [main.car.position - _MIDDLE, clock - start])
	_check(hold.alarmed, "车声把人喊起来了")


# ---- 正面打 ----

func _raid() -> Array:
	_fight_from = _at(-14, -19.0, 3.4)
	return await super()


## 盾牌手：贴上去骗他推，一抬手就绕到侧面，露空了再打。
func _go_round(man: Raider, me: Vector3) -> bool:
	if not man.is_shielded():
		return false
	for other in main.hold.men:
		# 旁边还有人正要砍，先躲那一下。
		if other != man and other._windup == "hack" and other._info["windup"] - other._windup_left > _react and other.position.distance_to(me) < 2.4:
			return false
	var out := (me - man.position) * Vector3(1, 0, 1)
	var gap := out.length()
	if gap > 3.0:
		return false
	out = out.normalized()
	if out.dot(-man.basis.z) < 0.3:
		_hold_attack(true)
		_push_stick(-out if gap > 1.2 else Vector3.ZERO)
		return true
	_hold_attack(false)
	if man._windup == "hack" and man._info["windup"] - man._windup_left > _react:
		var side := signf((-man.basis.z).cross(out).y)
		_push_stick(Vector3.UP.cross(out) * (side if side != 0.0 else 1.0) - out * clampf(gap - 1.4, -0.4, 0.4))
	else:
		_push_stick(-out if gap > 1.5 else Vector3.ZERO)
	return true


# ---- 清掉以后 ----

## 打到坑外老远，坑里剩下的离人太远被收走了：走回来他还在，倒过的不回来，照样能清掉。
func _test_left_behind() -> void:
	where = "引到远处打："
	await _arrive(_at(-14, -40, 0.9))
	var hold := _pit()
	hold.rally()
	main.player.teleport(_at(-14, -82), 0.0, 0.0)
	var last: Raider = null
	for man in hold.men:
		if last == null or man.position.z > last.position.z:
			last = man
	var number := last.number
	last.position = _at(-2.0, 14.0, 2.6)
	last.set_process(false)
	last.role = Raider.Role.GUARD
	last.awake = false
	last.post.origin = last.position
	await _seconds(1.5)
	_check(not hold.men.any(func(man: Raider) -> bool: return man.number == number), "离人九十多米的被收走了")
	for man: Raider in hold.men.duplicate():
		main.battle.damage(man, 99999.0, Vector3.ZERO, false, true)
	await _seconds(1.0)
	_check(hold.men.is_empty() and not hold.is_cleared(), "场上没人了，还差一个没倒")
	main.player.teleport(_at(-14, -50), 0.0, 0.0)
	await _seconds(0.5)
	_check(hold.men.size() == 1 and hold.men[0].number == number, "走回来只剩他一个，现在 %d 个" % hold.men.size())
	for man: Raider in hold.men.duplicate():
		main.battle.damage(man, 99999.0, Vector3.ZERO, false, true)
	await _seconds(0.5)
	_check(hold.is_cleared(), "他倒下就算清掉")


func _test_settled() -> void:
	where = "清掉以后："
	await _arrive(_at(9.0, -8.0))
	var hold := _pit()
	var state := main.state
	var steel: int = state.build.materials["steel"]
	for man: Raider in hold.men.duplicate():
		main.battle.damage(man, 99999.0, Vector3.ZERO, false, true)
	await _seconds(0.5)
	_check(hold.is_cleared() and state.build.materials["steel"] == steel + 18, "都倒了就算清掉，钢材 18")
	_check(not hold.is_loud() and hold.handy(_at(-2.6, 16.0, 2.6)) == "", "钻机停了，机关不用管了")
	main.player.teleport(_at(9.0, -10.6, 2.6), 0.0, 0.0)
	await _seconds(0.3)
	_check(main._context_text() == "打开笼子", "笼子打得开：" + main._context_text())
	main._on_context()
	await _seconds(0.3)
	await _close_dialogs()
	main.player.teleport(_at(-14, -170), 0.0, 0.0)
	await _seconds(1.0)
	_check(hold.is_home(), "走远了就有人住进来")
	main.player.teleport(_at(-3.0, 3.0), 0.0, 0.0)
	await _seconds(2.0)
	_check(hold._folk.size() == 3 and hold.men.is_empty() and hold._works == null, "住着三个人，机器撤了")
	main.player.teleport(hold._folk[0].position + Vector3(0, 0.05, 1.2), 0.0, 0.0)
	await _frame()
	_check(main._context_text() == "换东西", "能换东西：" + main._context_text())
	state.build.materials["stone"] = 60
	main._on_context()
	await _seconds(0.3)
	await _dialog(0)
	_check(state.build.materials["stone"] == 36, "石头换到零件和电子件")
	var vein: ZonePlan.Spot = null
	for spot in main.world.standing_spots():
		if spot.prop == "vein_copper" and Yard.pit().has_point(Vector2(spot.position.x, spot.position.z)):
			vein = spot
	_check(vein != null, "铜矿露出来了")
	if vein != null:
		state.take_spot(vein)
		_check(state.taken[vein.id] == state.nights + GameState.PIT_NIGHTS, "五天长一次")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(back.flags.has("yard_home") and back.flags.has("yard_clear"), "存得下来")
