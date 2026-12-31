extends "res://tests/game_test.gd"
## 沼泽首领菌母：三个菌囊、四招、走远了歇着长血；会躲的机器人和站着硬拼的各打几遍；打赢以后雾散掉。
## 环境变量 FIGHTS 是会躲的打几遍，MOTHER=fight 只打架，SEED 换一种开局，GEAR 换一件武器，REACT 是反应慢几秒。

var _least := 1.0
var _by := {}
## 看见架势过多久才动。
var _react := float(OS.get_environment("REACT")) if OS.has_environment("REACT") else 0.35


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	if OS.get_environment("MOTHER") != "fight":
		await _test_sacs()
		await _test_moves()
	await _test_fights()
	if OS.get_environment("MOTHER") != "fight":
		await _test_after()
	_stop_game()


## 十级上下的装备，车停在路边，人站在巢穴南边的雾里。
func _arrive() -> MireMother:
	await _settle()
	var state := main.state
	state.weapons.clear()
	state.equipped = -1
	state.tool = ""
	var weapon := Gear.sample(OS.get_environment("GEAR") if OS.has_environment("GEAR") else "greatsword")
	weapon.level = 3
	state.gain_weapon(weapon)
	state.supplies["medkit"] = 3
	for piece: String in ["tin_plate", Miasma.MASK]:
		state.armor[piece] = 0
		Gear.wear(state, piece)
	for skill: String in ["body", "power", "speed"]:
		state.hero.levels[skill] = 4
	for flag: String in state.flags.keys():
		if flag.begins_with(Bosses.SAC_FLAG) or flag == Mire.NEST_FLAG:
			state.flags.erase(flag)
	state.boss_losses.clear()
	state.health = state.max_health()
	state.infection = 0.0
	state.canister = 1.0
	state.clock.hour = 9.0
	main.world.refresh_landmarks()
	var home := Bosses.place("mire_mother")
	await _park_at(Vector3(WorldMap.nearest_on_road(home, WorldMap.index_at(home))))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _until_ready()
	main.battle.clear()
	main.player.teleport(home + Vector3(0, 1.0, 21), 0.0, -10.0)
	state.canister = 1.0
	await _seconds(1.0)
	for foe: Zombie in main.battle.foes.duplicate():
		if not foe is MireMother and not foe is MireSac:
			main.battle._remove(foe)
			main.battle._dead[foe.get_meta("roam", -1)] = true
	return _mother()


func _mother() -> MireMother:
	for foe in main.battle.foes:
		if foe is MireMother:
			return foe
	return null


func _sacs() -> Array:
	return main.battle.foes.filter(func(foe: Zombie) -> bool: return foe is MireSac)


## 当成自己打了一下，返回真掉了多少血。
func _hit(foe: Zombie, amount: float) -> float:
	var before := foe.health
	main.battle._mine = true
	main.battle.damage(foe, amount, Vector3.FORWARD)
	main.battle._mine = false
	return before - foe.health if is_instance_valid(foe) else before


func _test_sacs() -> void:
	where = "菌囊："
	var mother := await _arrive()
	_check(mother != null and _sacs().size() == 3, "菌母在，三个菌囊在：%d" % _sacs().size())
	_check(not mother.hunting, "站在二十米外它没发现")
	_check(is_equal_approx(_hit(mother, 100.0), 100.0 * Bosses.LOCKED) and mother.hunting, "菌囊还在时只打得进一成，打了它就醒")
	var sac: MireSac = _sacs()[0]
	var at := Vector2(sac.position.x, sac.position.z)
	_check(Mire.poison(at) > 0.9, "菌囊旁边雾很浓：%.2f" % Mire.poison(at))
	_hit(sac, 99999.0)
	await _frame()
	_check(_sacs().size() == 2 and Mire.poison(at) < 0.01 and Mire.poison(at + Vector2(4.5, 0)) < Miasma.FAINT and Mire.poison(Vector2(-560, -420)) > 0.9, "打破一个，那边散开一块，别处还浓")
	_check(mother.is_weak() and _hit(mother, 100.0) == 100.0 * Bosses.WEAK, "菌母软下来，打它更疼")
	await _seconds(Bosses.SOFT + 0.5)
	_check(not mother.is_weak() and _hit(mother, 100.0) < 11.0, "过一会儿又硬了")
	await _seconds(2.5)
	var called := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("called")).size()
	_check(called == Bosses.MOTHER_CALLS, "叫出来 %d 只" % called)
	main.player.teleport(Vector3(at.x, 1.0, at.y + 1.8), 0.0, 0.0)
	main.state.canister = 0.2
	await _seconds(3.0)
	_check(main.state.canister > 0.22, "站在破掉的菌囊旁边，罐子慢慢补：%.2f" % main.state.canister)
	for other: MireSac in _sacs():
		_hit(other, 99999.0)
	await _seconds(Bosses.SOFT + 0.5)
	_check(absf(_hit(mother, 100.0) - 100.0 * Bosses.HIDE) < 0.1 or mother.is_weak(), "三个都破了，照别的首领那样打得进三成")
	main.player.teleport(Bosses.place("mire_mother") + Vector3(0, 1.0, 46), 0.0, 0.0)
	main.state.health = main.state.max_health()
	await _seconds(0.5)
	var before := mother.health
	await _seconds(3.0)
	_check(not mother.hunting and mother.health > before and mother.position == mother.home, "走远了它歇着，血慢慢回：%.0f 到 %.0f" % [before, mother.health])
	main.battle.clear()
	await _seconds(0.5)
	_check(_mother() != null and _sacs().is_empty() and Mire.holes.size() == 3, "再来时破掉的菌囊还是破的")


## 每招架势摆完以前走开就没事，站着不动就挨打。
func _test_moves() -> void:
	where = "招式："
	for move: String in ["sweep", "burrow", "spore"]:
		for dodge: bool in [false, true]:
			var mother := await _arrive()
			var away: float = {"sweep": 3.5, "burrow": 9.0, "spore": 12.0}[move]
			main.player.teleport(mother.position + Vector3(0, 1.0, away), 0.0, 0.0)
			await _seconds(0.2)
			mother.hunting = true
			mother._windup = ""
			mother._rest = 99.0
			await _seconds(0.3)
			var before := main.state.health
			mother._begin(move, main.player.position, false)
			mother._rest = 99.0
			var start := clock
			while clock - start < 2.2:
				mother._rest = maxf(mother._rest, 9.0)
				if dodge:
					_push_stick(Vector3(0, 0, 1) if move == "sweep" else Vector3(1, 0, 0))
				await _frame()
			_push_stick(Vector3.ZERO)
			_check((main.state.health < before - 3.0) != dodge, "%s，%s：掉 %.0f 血" % [move, "走开" if dodge else "站着", before - main.state.health])
			if move == "spore" and not dodge:
				_check(not Mire.puffs.is_empty(), "落地留一片雾")


func _test_fights() -> void:
	where = "单挑："
	var times := int(OS.get_environment("FIGHTS")) if OS.has_environment("FIGHTS") else 1
	var won := 0
	for i in times:
		var got := await _fight(true)
		won += int(got[0] == "赢")
		print("  会躲的第 %d 遍：%s" % [i + 1, got])
	print("  %d 遍赢 %d 遍" % [times, won])
	if times == 1 and OS.get_environment("MOTHER") != "fight" or OS.get_environment("MOTHER") == "stand":
		var got := await _fight(false)
		print("  站着硬拼：%s" % [got])
		_check(got[0] != "赢", "站着硬拼打不过")


## 返回输赢、秒数、挨了几下、罐子最低、剩几个急救包、三个菌囊各在第几秒破的、菌母剩几成血。
func _fight(smart: bool) -> Array:
	var mother := await _arrive()
	var state := main.state
	var start := clock
	var health := state.health
	var hurts := 0
	var broke: Array[int] = []
	_by.clear()
	var left := 1.0
	_least = 1.0
	var result := "太久"
	while clock - start < 420.0:
		if not is_instance_valid(mother) or not mother.alive:
			result = "赢"
			left = 0.0
			break
		left = mother.health / mother.max_health
		if main.hud.is_dialog_open() or main.switching or not main.player.is_outside():
			result = "输"
			break
		if state.health < health - 3.0:
			hurts += 1
			var by := main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.has_meta("called") and foe.position.distance_to(main.player.position) < 1.6).size()
			var what := "%s%s" % [mother._last, "?丧尸" if by > 0 and health - state.health < 20.0 else ""]
			_by[what] = _by.get(what, 0) + 1
		health = state.health
		_least = minf(_least, state.canister)
		if state.health < 55.0 and state.supplies["medkit"] > 0:
			state.heal()
			health = state.health
		while broke.size() < 3 - Bosses.sacs(state):
			broke.append(roundi(clock - start))
		_steer(mother, smart)
		await _frame()
	_push_stick(Vector3.ZERO)
	_hold_attack(false)
	var seconds := roundi(clock - start)
	await _until_ready()
	await _close_dialogs()
	return [result, seconds, hurts, snappedf(_least, 0.01), state.supplies["medkit"], broke, snappedf(left, 0.01), roundi(state.infection), _by.duplicate()]


func _steer(mother: MireMother, smart: bool) -> void:
	var me := main.player.position
	var out := (me - mother.position) * Vector3(1, 0, 1)
	var target: Zombie = mother
	if mother.soft <= 0.4 and not _sacs().is_empty():
		target = _sacs().reduce(func(a: Zombie, b: Zombie) -> Zombie: return a if a.position.distance_to(me) < b.position.distance_to(me) else b)
	if smart:
		var react: float = mother._moves[mother._windup]["wind"] - mother._windup_left if mother._windup != "" else 0.0
		if react > _react or mother._windup == "burrow" and not mother._fresh:
			var aim := (me - mother._aim) * Vector3(1, 0, 1)
			if mother._windup == "sweep" and out.length() < 5.8:
				_hold_attack(false)
				# 往外退，撞着泥柱就从旁边绕。
				var clear := out.normalized()
				for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.4, -1.4]:
					var way := out.normalized().rotated(Vector3.UP, turn)
					if [0.8, 1.6, 2.4].all(func(far: float) -> bool: return main.world.grid.is_free(me + way * far)):
						clear = way
						break
				_push_stick(clear)
				return
			if mother._windup == "burrow" and aim.length() < 2.4:
				_hold_attack(false)
				_push_stick(aim if aim.length() > 0.5 else out.cross(Vector3.UP))
				return
		# 孢子团飞过来，或者脚下有它留的雾，横着走开。
		if mother._windup == "spore" and mother._windup_left < 0.3 or mother._last == "spore" and mother._windup == "" and mother._rest > 0.8 and aimed(mother, me):
			_hold_attack(false)
			_push_stick(out.cross(Vector3.UP))
			return
		for pest in main.battle.foes:
			if pest.has_meta("called") and pest.position.distance_to(me) < 3.0:
				target = pest
		if main.state.canister < 0.12 and not Mire.holes.is_empty() or main.state.canister < 0.5 and Mire.poison(Vector2(me.x, me.z)) < Miasma.FAINT and target == mother and mother.soft <= 0.0:
			var hole := Mire.holes[0]
			for each in Mire.holes:
				if Vector2(each.x, each.y).distance_to(Vector2(me.x, me.z)) < Vector2(hole.x, hole.y).distance_to(Vector2(me.x, me.z)):
					hole = each
			_hold_attack(false)
			if Vector2(hole.x - me.x, hole.y - me.z).length() < 2.0:
				_push_stick(Vector3.ZERO)
			else:
				_walk(me, Vector3(hole.x, 0, hole.y))
			return
	var way := (target.position - me) * Vector3(1, 0, 1)
	var reach := main.state.weapon().reach() + target.radius
	_hold_attack(way.length() < reach + 0.2)
	if way.length() < reach - 0.3:
		_push_stick(Vector3.ZERO)
		return
	_walk(me, target.position)


## 绕开柱子往那儿走。
func _walk(me: Vector3, to: Vector3) -> void:
	var path := main.world.grid.path(me, to)
	var next := path[mini(2, path.size() - 1)] if not path.is_empty() else Vector2(to.x, to.z)
	_push_stick(Vector3(next.x - me.x, 0, next.y - me.z))


func aimed(mother: MireMother, me: Vector3) -> bool:
	return ((me - mother._aim) * Vector3(1, 0, 1)).length() < 3.6


func _test_after() -> void:
	where = "打赢以后："
	var mother := await _arrive()
	var state := main.state
	for tier: String in state.hero.crystals:
		state.hero.crystals[tier] = 0
	Bosses.lose_to(state, "mire_mother")
	_check(is_equal_approx(Bosses.toughness(state, "mire_mother"), 0.9) and Bosses.missing(state).size() + state.felled.size() >= 5, "输一次它少一成血，不影响疫苗")
	var again := GameState.from_dict(state.to_dict())
	_check(again.boss_losses.get("mire_mother", 0) == 1, "存档记得输过")
	_hit(_sacs()[0], 99999.0)
	mother.health = 1.0
	_hit(mother, 99999.0)
	await _seconds(1.0)
	_check(Bosses.is_down(state, "mire_mother") and not state.felled.has("mire_mother") and Mire.nest_clear and Mire.poison(Vector2(-560, -420)) == 0.0, "雾散了，不算进血样")
	_check(state.hero.crystals.get("blue", 0) >= 6 and state.hero.crystals.get("purple", 0) >= 1, "掉了晶体：%s" % state.hero.crystals)
	await _seconds(3.5)
	_check(_mother() == null and _sacs().is_empty(), "不再长出来")
	where = "净化塔："
	state.build.car_level = 5
	for material: String in ["steel", "electronics", "glow_cap"]:
		state.build.materials[material] = 50
	_check(state.build.mount_problem(Miasma.PURIFIER) == "", "有图纸就能做：" + state.build.mount_problem(Miasma.PURIFIER))
	state.flags.erase(Mire.NEST_FLAG)
	_check(state.build.mount_problem(Miasma.PURIFIER).contains("菌母"), "没图纸说清楚哪儿有：" + state.build.mount_problem(Miasma.PURIFIER))
	main.world.refresh_landmarks()
	main.battle.clear()
	var town := Vector2(-360, 150)
	var ship := Vector2(-596, 264)
	var road := Vector3(WorldMap.nearest_on_road(Vector3(ship.x, 0, ship.y), WorldMap.index_at(Vector3(ship.x, 0, ship.y))))
	await _park_at(Vector3(town.x, 0, town.y))
	await _seconds(0.2)
	_check(Mire.poison(town) > 0.5, "小镇路口有雾")
	state.build.mounted["roof1"] = Miasma.PURIFIER
	await _seconds(0.2)
	_check(Mire.poison(town) == 0.0, "停下来，车周围没有雾")
	await _park_at(road)
	await _seconds(0.2)
	_check(Mire.poison(ship) < Miasma.FAINT and Mire.poison(Vector2(-630, 264)) > Miasma.FAINT, "停在路边，货轮这头没有雾，船那头还有：%.2f %.2f" % [Mire.poison(ship), Mire.poison(Vector2(-630, 264))])
	state.build.mounted.erase("roof1")
	await _seconds(0.2)
	_check(Mire.poison(ship) > 0.5, "拆掉就又漫回来")
