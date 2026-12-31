extends "res://tests/test_case.gd"
## 只测规则，不加载画面。


func run() -> void:
	_test_flow_rejects_illegal_switches()
	_test_clock()
	_test_hero()
	_test_foes()
	_test_bosses()
	_test_tools()
	_test_first_car()
	_test_tech()
	_test_quiet_nights()
	_test_catalog_is_complete()
	_test_materials()
	_test_factory()
	_test_rigs()
	_test_crew()
	_test_miasma()
	_test_orders()
	_test_upgrades()
	_test_placement_rules()
	_test_bodies()
	_test_guns()
	_test_camp()
	_test_car_levels()
	_test_level_from_old_save()
	_test_gear()
	_test_synthesis()
	_test_assembly()
	_test_weapons()
	_test_quick_bar()
	_test_random_building_never_breaks()
	_test_everything_can_be_built()
	_test_infection()
	_test_story_order()
	_test_old_save()
	_test_save_round_trip()
	_test_whole_game_save()
	_test_damaged_saves()


## 时间自己走，天黑天亮各只响一次，快慢和帧率无关。
func _test_clock() -> void:
	for delta: float in [FRAME, 1.0]:
		var clock := DayClock.new()
		clock.hour = DayClock.DAWN
		var turns: Array[String] = []
		var spent := 0.0
		while turns.size() < 4 and spent < 5000.0:
			spent += delta
			var turned := clock.tick(delta)
			if turned != "":
				turns.append(turned)
		_check(turns == (["dusk", "dawn", "dusk", "dawn"] as Array[String]) and clock.day == 3 \
			and absf(spent - 2.0 * (DayClock.DAY_SECONDS + DayClock.NIGHT_SECONDS)) < 4.0, "两天两夜走得准：%s，用了 %.0f 秒" % [turns, spent])
	var night := DayClock.new()
	night.hour = 23.0
	_check(night.is_night() and night.night_progress() > 0.3, "晚上十一点是夜里")
	night.skip_to_dawn()
	_check(night.day == 2 and not night.is_night(), "跳到天亮是第二天")

	var state := GameState.new()
	state.clock.hour = DayClock.DUSK - 0.01
	var food := state.food
	_check(state.pass_time(1.0) == "dusk" and state.waves_done == 0 and state.food < food, "天黑了，肚子也会饿")
	state.build.materials["scrap"] = 40
	var lost := state.wreck_car()
	_check(lost == {"scrap": 10} and state.build.materials["scrap"] == 30 and state.car_health > 0.0 and not state.clock.is_night(), "车被拆烂会丢四分之一材料，然后天亮")


func _test_hero() -> void:
	var state := GameState.new()
	var hero := state.hero
	_check(hero.upgrade_problem("body") != "" and not hero.upgrade("body") and not hero.can_upgrade_any(), "没有晶体不能升")
	state.gain_crystal("white")
	hero.crystals["white"] = 3 + Hero.MERGE
	_check(hero.upgrade("body") and state.max_health() == 112.0 and hero.levels["body"] == 1, "三颗白晶升一级体质，生命上限 +12")
	_check(hero.merge("white") and hero.crystals["blue"] == 1 and hero.crystals["white"] == 0 and hero.merge_problem("gold") != "", "四颗合成一颗更好的")
	var before := [state.melee_damage(), state.gun_power(), state.swing_seconds(), state.forge_luck()]
	for stat in Hero.STATS:
		while hero.levels[stat] < Hero.MAX_LEVEL:
			for tier in Hero.TIERS:
				hero.crystals[tier] = 99
			if not hero.upgrade(stat):
				break
	_check(hero.levels.values().all(func(level: int) -> bool: return level == Hero.MAX_LEVEL) and hero.cost("luck").is_empty(), "每一项都能升满")
	_check(state.melee_damage() > before[0] and state.gun_power() > before[1] and state.swing_seconds() < before[2] and state.forge_luck() > before[3], "升了就有用")
	state.hurt(1.0, 10.0)
	_check(state.infection > 0.0 and state.infection < 5.0, "抵抗高，咬了也不容易感染")
	var again := Hero.new()
	again.load_dict(_through_json(hero.to_dict()))
	_check(again.levels == hero.levels and again.crystals == hero.crystals, "人物等级和晶体能存档")


## 首领：掉落每个只给一次，特殊晶体镶得上取得下，图纸照着做得出来，旧存档的抗体照样让最后一夜少几波，存档都记得。
func _test_bosses() -> void:
	var state := _settled()
	for id: String in Bosses.ALL:
		var info := Bosses.ALL[id]
		_check(ActorModel.LOOKS.has(id) or ActorModel.LOOKS.has(info["look"]), info["name"] + "有样子")
		for move: String in info["moves"]:
			_check(info["moves"][move]["wind"] >= 0.8, "%s的%s看得清起手" % [info["name"], move])
		_check(Bosses.TIPS[id].length() <= 25, "%s怎么打，一行说完" % info["name"])
		var got := Bosses.fell(state, id)
		_check(got[0] == "blood:" + id and got.size() >= 2 and got.all(func(thing: String) -> bool: return Bosses.title(thing) != ""), "%s掉血样和别的：%s" % [info["name"], got.map(Bosses.title)])
		_check(Bosses.fell(state, id).is_empty(), "只给一次")
	_check(state.gems.size() == 6 and state.plans.size() == Gear.PLANS.size() - 1 and state.antibody == 0, "六颗晶体、四张图纸，不再掉抗体")
	Raiders.clear(state, "toll")
	_check(state.plans.size() == Gear.PLANS.size(), "弹簧弩的图纸是清掉收费站给的")
	state.antibody = 2
	_check(Bosses.waiting(state).is_empty(), "打过的不再等人")

	# 特殊图纸不看等级，品质和词条是定死的。
	for id: String in Gear.PLANS:
		var fresh := GameState.new()
		_check(Gear.problem(fresh, id) == "还没找到图纸", "没图纸做不了")
		state.weapons.clear()
		for part: String in Gear.PLANS[id]["parts"]:
			state.gain_part(part, Gear.PLANS[id]["parts"][part])
		for material: String in Gear.PLANS[id]["cost"]:
			state.build.materials[material] = Gear.PLANS[id]["cost"][material]
		_check(Gear.problem(state, id) == "" and Gear.make(state, id), "做得出" + Gear.name_of(id))
		var made := state.weapons[0]
		_check(made.kind() == Gear.PLANS[id]["kind"] and made.perks.size() == Gear.PLANS[id]["perks"].size() and made.title() == Gear.name_of(id), "%s 是 %s" % [made.full_title(), made.kind()])
		_check(Gear.card(state, id)["owned"], "看得出已经有了")

	# 镶晶体。
	var weapon := Gear.sample("spear")
	state.weapons.assign([weapon, Gear.sample("riot_maul")])
	var before := weapon.swing_seconds()
	_check(Bosses.fit(state, 0, "quick") and state.gems["quick"] == 0 and weapon.has_perk("quick") and weapon.swing_seconds() < before, "镶上轻快晶体出手更快")
	_check(not Bosses.fit(state, 1, "quick"), "一颗只能镶一把")
	_check(Bosses.fit(state, 0, "crit") and state.gems["quick"] == 1 and not weapon.has_perk("quick") and weapon.has_perk("crit"), "换一颗，原来那颗退回来")
	state.felled = {"alpha": true}
	state.met = {"captain": true}
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(again.weapons[0].gem == "crit" and again.weapons[1].plan == "riot_maul" and again.weapons[1].title() == "防暴长锤", "镶着的和特殊武器读档还在")
	_check(again.gems == state.gems and again.plans == state.plans and again.antibody == 2 and again.felled == state.felled and again.met == state.met, "打过谁、见过谁、手上有什么都记得")
	again.scrap_weapon(0)
	_check(again.gems["crit"] == 1, "拆掉武器，晶体退回来")
	_check(GameState.from_dict(_through_json(GameState.new().to_dict())).gems.is_empty(), "旧存档没有首领也读得了")
	var won := GameState.new()
	won.flags["vaccine"] = true
	won = GameState.from_dict(_through_json(won.to_dict()))
	_check(won.plans.has("zero_arc") and won.gems.get("zap", 0) == 1, "以前守赢了却没拿到零号东西的存档，读档时补上")
	won = GameState.from_dict(_through_json(won.to_dict()))
	_check(won.gems["zap"] == 1, "只补一次")
	_check(Gear.sample("oil_thrower").gun_dps() > Gear.sample("flamer").gun_dps() * 2.5, "火油喷枪比普通喷火器狠得多")

	# 输一次弱一成，最多弱三成，存档记得，打赢就不算了。零号有自己的算法。
	var weak: Array[float] = []
	var loser := GameState.new()
	for i in 4:
		weak.append(Bosses.toughness(loser, "alpha"))
		Bosses.lose_to(loser, "alpha")
	Bosses.lose_to(loser, "zero")
	Bosses.lose_to(loser, "")
	_check(weak[0] == 1.0 and is_equal_approx(weak[1], 0.9) and is_equal_approx(weak[2], 0.8) and is_equal_approx(weak[3], 0.7), "输给首领，它的血少一些：%s" % [weak])
	loser = GameState.from_dict(_through_json(loser.to_dict()))
	_check(loser.boss_losses == {"alpha": 4} and Bosses.toughness(loser, "croaker") == 1.0, "输过几次存档记得，不连累别的首领")
	loser.extra_xp = Hero.LEVELS[-1]
	_check(Bosses.health_scale(loser, "croaker") == 1.0 and is_equal_approx(Bosses.health_scale(loser, "alpha"), 0.7) and Bosses.health_scale(loser, "zero") == 1.0, "人物升级，首领的血不跟着涨，输过的照样打折")
	Bosses.fell(loser, "alpha")
	_check(loser.boss_losses.is_empty(), "打赢了就不记了")
	var tough := [Bosses.health_scale(loser, "foreman")]
	for id: String in ["captain", "croaker", "oiler"]:
		Bosses.fell(loser, id)
		tough.append(Bosses.health_scale(loser, "foreman"))
	_check(tough == [1.0, 1.2, 1.4, 1.4] and Bosses.health_scale(loser, "zero") == 1.0, "打倒过两个首领，剩下的更经打，零号不变：%s" % [tough])

	# 抗体：少两波，最后一波一只不少。
	state.siege = true
	var short := state.night_waves()
	state.antibody = 0
	var long := state.night_waves()
	_check(long.size() - short.size() == 2 and short[-1] == long[-1] and short[0] == long[0], "两份抗体少守两波：%s 变成 %s" % [long, short])
	state.siege = false


## 第 5 到 8 夜各换一种来法。
func _test_night_kinds() -> void:
	var state := _settled()
	state.build.car_level = 5
	var kinds: Array[String] = []
	for threat in 7:
		state.threat = threat
		kinds.append(state.night_kind())
	_check(kinds == ["", "", "both", "guns", "heavy", "mixed", ""], "第 5 到 8 夜各有来法，别的夜照旧：%s" % [kinds])
	var come := func() -> Array:
		var waves := state.night_waves()
		return range(waves.size()).map(func(i: int) -> Array[String]: return Foes.wave(state.danger(), i, waves[i], false, false, state.night_kind(), state.small_car()))
	state.threat = 2
	var both: Array = come.call()
	_check(both.map(func(wave: Array) -> int: return wave.size()) == [2, 4, 4], "两头夹：%s" % [both])
	var all: Array = both[0] + both[1] + both[2]
	_check(all.count("fat") == 1 and both[2][-1] == "fat" and not "riot" in all, "两头夹只在最后压一只胖子")
	state.threat = 3
	var guns: Array = come.call()
	_check(guns.map(func(wave: Array) -> int: return wave.size()) == [2, 4, 5], "堵炮台：%s" % [guns])
	_check(guns.all(func(wave: Array) -> bool: return range(wave.size()).all(func(i: int) -> bool: return (wave[i] == "spitter") == (i % 3 == 0))), "每三只里第一只是吐酸者")
	state.threat = 4
	_check(come.call() == [["fat"], ["fat", "worker"], ["brute", "fat"]], "大个子：%s" % [come.call()])
	state.wreck_car()
	_check(state.night_kind() == "heavy" and come.call() == [["fat"], ["fat", "worker"], ["brute"]], "输了重来还是大个子，最后只来巨尸：%s" % [come.call()])
	var loaded := GameState.from_dict(_through_json(state.to_dict()))
	_check(loaded.night_kind() == "heavy" and loaded.night_waves() == state.night_waves(), "存档读回来，来法不变")
	state.beaten = 0
	state.build.car_level = 3
	_check(not "brute" in come.call()[2] and "fat" in come.call()[2], "车不到 4 级，巨尸换成胖子")
	state.threat = 5
	state.build.car_level = 5
	var mixed: Array = come.call()
	_check(mixed.map(func(wave: Array) -> int: return wave.size()) == [3, 4, 6] and not "fat" in mixed[1] and not "fat" in mixed[2] and not "riot" in mixed[2], "第 8 夜 5 级车后两波少一只，防暴尸换成安全帽：%s" % [mixed])
	state.build.car_level = 6
	state.build.body = "fire"
	_check(come.call()[1].count("fat") == 1 and come.call()[2].has("riot"), "换了大车，第二波多一只胖子，防暴尸压阵：%s" % [come.call()])
	state.build.car_level = 7
	var lasts := range(6, 11).map(func(threat: int) -> int: state.threat = threat; return state.night_waves()[-1])
	var sorted := lasts.duplicate()
	sorted.sort()
	_check(lasts == sorted and lasts[1] - lasts[0] <= 2 and lasts[0] > 0, "第 8 夜以后一夜夜加回来，不会一下多一倍：%s" % [lasts])
	state.build.car_level = 5
	state.siege = true
	_check(state.night_kind() == "" and state.night_waves().size() == 5, "最后一夜不受影响")


## 连着输：头一夜照旧抢，第二夜起不抢，车剩八成，早上门口有一只箱子，一轮只有一次。
func _test_losing_streak() -> void:
	var state := GameState.new()
	state.build.car_level = 3
	var door := Vector3(4, 0, 6)
	state.build.materials["scrap"] = 40
	_check(state.wreck_car(door) == {"scrap": 10} and is_equal_approx(state.car_health, state.build.durability() * 0.6) and state.relief == Vector3.INF, "头一回输照旧被抢，车剩六成，没有箱子")
	_check(state.wake_health() == 40.0, "头一回输，醒来四十生命")
	_check(state.wreck_car(door).is_empty() and state.build.materials["scrap"] == 30 and is_equal_approx(state.car_health, state.build.durability() * 0.8), "第二回不抢了，车剩八成")
	_check(state.relief == door and is_equal_approx(state.wake_health(), state.max_health() * 0.6) and state.wake_health(true) == 40.0, "门口有箱子，醒来有六成生命，守合成机的照旧")
	state = GameState.from_dict(_through_json(state.to_dict()))
	_check(state.relief == door, "没开的箱子读档后还在")
	var ammo: int = state.supplies["ammo"]
	var medkits: int = state.supplies["medkit"]
	state.take_relief()
	_check(state.supplies["ammo"] == ammo + 90 and state.supplies["medkit"] == medkits + 2, "箱子里有弹药和急救包")
	state = GameState.from_dict(_through_json(state.to_dict()))
	_check(state.relief == Vector3.INF, "开过的箱子读档后不会再来")
	var given: Array[int] = []
	for level in range(4, 8):
		state.build.car_level = level
		given.append(state.relief_box()["ammo"])
	state.build.car_level = 3
	_check(given == [90, 120, 150, 150] and state.relief_box()["medkit"] == 2, "车越大箱子里弹药越多：%s" % [given])
	state.wreck_car(door)
	state.wreck_car(door)
	_check(state.relief == Vector3.INF, "接着再输也没有第二只")
	state.finish_night()
	state.wreck_car(door)
	_check(state.relief == Vector3.INF, "守住以后重新算，输一回没有")
	state.siege = true
	_check(state.wreck_car(door).is_empty() and is_equal_approx(state.car_health, state.build.durability() * 0.6) and state.relief == Vector3.INF, "守合成机输了还是老样子")
	state.wreck_car(door)
	_check(state.relief == door, "守住以后又连输两回，还会有一只")


## 换上消防车以后，每多连输一夜，来的总数都要更少。
func _test_softer_after_loss() -> void:
	var state := GameState.new()
	state.build.car_level = 6
	for threat in range(10, 14):
		state.threat = threat
		var totals: Array[int] = []
		for lost in 4:
			state.beaten = lost
			totals.append(state.night_waves().reduce(func(sum: int, count: int) -> int: return sum + count, 0))
		_check(range(3).all(func(i: int) -> bool: return totals[i + 1] < totals[i]), "第 %d 档，连输零到三夜来的总数：%s" % [threat, totals])
	state.threat = 10
	state.beaten = 0
	_check(state.night_waves() == [4, 7, 9], "头一次碰到的夜不变：%s" % [state.night_waves()])


## 守输了说得出原因：谁砸的，最缺的一两样。
func _test_guard_log() -> void:
	var state := _settled()
	state.build.mounted.clear()
	state.build.levels["fence"] = 0
	state.build.camp = CampPlan.new()
	var guard: GuardLog = state.guard
	guard.begin(5, state)
	_check(guard.culprit() == "", "没挨砸就不说是谁")
	_check(guard.reasons(state)[0].begins_with("一座炮台都没有") and guard.reasons(state).size() == 2, "没炮台、没护栏：%s" % [guard.reasons(state)])
	state.build.mounted["gun1"] = "turret"
	state.build.gun_levels["gun1"] = 1
	guard.hit("riot", 60.0)
	guard.hit("walker", 40.0)
	guard.hit("", 99.0)
	_check("防暴尸" in guard.culprit() and "6 成" in guard.culprit(), "砸得最狠的是谁：" + guard.culprit())
	_check("护甲厚" in guard.reasons(state)[0], "打不动的说要升级：%s" % [guard.reasons(state)])
	state.supplies["ammo"] = 0
	state.clock.hour = 1.35
	guard.tick(9.0, state, false, 1)
	_check("01:20" in guard.reasons(state)[0] and "酸堵哑了 9 秒" in guard.reasons(state)[1], "弹药打光、炮台被堵：%s" % [guard.reasons(state)])
	state.clock.hour = 3.0
	state.build.camp.ring["fence"] = true
	state.build.levels["fence"] = 1
	guard.tick(9.0, state, false, 0)
	_check("01:20" in guard.reasons(state)[0] and "营地" in guard.reasons(state)[1], "营地没展开：%s" % [guard.reasons(state)])
	var loaded := GuardLog.new()
	loaded.load_dict(_through_json(guard.to_dict()))
	_check(loaded.to_dict() == guard.to_dict(), "记录存得下、读得回")
	guard.begin(5, state)
	_check(guard.seconds == 18.0, "同一夜接着记")
	state.car_health = state.build.durability() * 0.3
	guard.begin(6, state)
	_check(guard.hits.is_empty() and "3 成" in guard.reasons(state)[0], "新的一夜从头记，车没修好会说：%s" % [guard.reasons(state)])
	state.car_health = state.build.durability()
	guard.begin(7, state)
	state.supplies["ammo"] = 100
	guard.tick(100.0, state, true, 0)
	state.build.mounted["gun2"] = "turret"
	state.build.gun_levels["gun2"] = 1
	_check(guard.reasons(state).size() == 1 and "火力" in guard.reasons(state)[0], "样样都备了，就说火力不够：%s" % [guard.reasons(state)])
	loaded.load_dict({"hits": {"没这种": 3}, "dry": "坏的"})
	loaded.load_dict([])
	_check(not loaded.hits.has("没这种"), "坏的记录读得过去")


## 越强的丧尸越耐打，掉的晶体越好；夜越深来的越多越杂。
func _test_foes() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 6
	var worth := {}
	for kind in Foes.ALL:
		var total := 0.0
		for i in 2000:
			for tier in Foes.drops(kind, false, 0.0, random):
				total += pow(Hero.MERGE, Hero.TIERS.find(tier))
		worth[kind] = total / 2000.0
	_check(worth["walker"] < worth["spitter"] and worth["spitter"] < worth["fat"] and worth["fat"] < worth["brute"], "越强的掉得越好：%s" % worth)
	_check(range(50).all(func(_i: int) -> bool: return Foes.drops("walker", true, 0.0, random).any(func(tier: String) -> bool: return tier != "white")), "精英一定掉好晶体")
	var seen := {}
	for night in 8:
		for wave in 5:
			for kind in Foes.wave(night, wave, 12, wave == 4, wave == 3):
				_check(not Foes.info(kind).is_empty(), "认得出 " + kind)
				seen[kind] = true
	_check(seen.has("zero") and seen.size() == Foes.ALL.size(), "九种丧尸都会来，最后一波跟着零号：%s" % [seen.keys()])
	_check(not "riot" in Foes.wave(0, 0, 60, false) and Foes.toughness(5) > Foes.toughness(1), "头一夜没有防暴尸，往后越来越硬")
	var hats := range(3).map(func(wave: int) -> int: return Foes.wave(0, wave, 4, false).count("worker"))
	_check(hats.max() <= 2 and hats.max() > 0, "头一回守车，一波最多两只安全帽：%s" % [hats])
	_check(Quests.index_of("camp") < Quests.index_of("defend"), "先造护栏再守夜")
	_test_night_kinds()
	_test_guard_log()
	var state := _settled()
	var first := state.night_waves()
	state.threat = 6
	_check(state.danger() == state.build.car_level, "车还小的时候，丧尸不会凶过车的等级")
	var small := state.build.car_level
	state.build.car_level = Catalog.CAR_LEVELS.size()
	var steps := range(5, 11).map(func(threat: int) -> int: state.threat = threat; return state.danger())
	_check(steps == [5, 6, 6, 7, 7, 8], "守过六夜以后两夜才凶一档：%s" % [steps])
	state.build.car_level = small
	state.threat = 6
	var later := state.night_waves()
	_check(later[-1] > first[-1], "一夜比一夜多")
	state.wreck_car()
	_check(state.night_waves()[-1] < later[-1] and state.beaten == 1, "没守住的话，下一夜会少来一些")
	_test_losing_streak()
	_test_softer_after_loss()
	state.siege = true
	state.build.materials["scrap"] = 40
	_check(state.wreck_car().is_empty() and state.build.materials["scrap"] == 40 and state.car_health > state.build.durability() * 0.5, "守合成机输了不丢材料")
	state.threat = 3
	state.siege = true
	var retry := state.night_waves()
	state.siege_losses = 0
	_check(not retry.is_empty() and retry[4] < state.night_waves()[4], "最后一夜输过，下一次来得少")
	state.siege_losses = 1
	state.siege = false
	state.finish_night()
	_check(state.beaten == 0 and state.siege_losses == 1 and GameState.from_dict(_through_json(state.to_dict())).siege_losses == 1, "中间守住普通的一夜，最后一夜输过几次还记得")
	state.threat = 9
	state.siege = true
	_check(state.danger() == GameState.SIEGE_DANGER, "拖几天再守最后一夜，丧尸不会更凶")
	state.siege = false
	_check(state.siege_checklist().size() == 4 and state.siege_checklist().any(func(item: Dictionary) -> bool: return not item["ready"]), "守最后一夜前说得出还差什么")
	var guns := GameState.new()
	guns.build.car_level = 4
	_arm(guns.build, "gun1", "turret")
	var one := guns.siege_ammo()
	_arm(guns.build, "gun2", "mortar")
	_check(one >= 90 and guns.siege_ammo() > one + 80, "炮台越多，最后一夜要备的弹药越多：%d、%d" % [one, guns.siege_ammo()])


## 每样东西要拿对工具：没做出来的说去哪做，做了没拿的说该拿哪件，武器不能当工具。
func _test_tool_in_hand() -> void:
	var state := GameState.new()
	_check(not state.has_tool("axe") and not state.hold_tool("axe") and state.tool_for("tree") == "" and state.bag_problem("tree").contains("石斧"), "没有斧头就说要石斧")
	state.build.materials.merge({"wood": 90, "stone": 90, "scrap": 90}, true)
	for id: String in ["bench", "stone"]:
		Tech.invest(state, id)
	_check(state.tool == "axe" and state.hand_problem("tree") == "" and state.bag_problem("ore").contains("石镐"), "石斧做好就在手上，敲矿还要石镐")
	Tech.invest(state, "pick")
	_check(state.tool == "pick" and state.tool_for("vein_stone") == "" and state.tool_for("tree") == "axe" and state.hand_problem("tree") == "要拿石斧才砍得动", "拿着镐子砍不了树")
	_check(state.bag_problem("vein_iron") == "" and state.bag_problem("vein_copper").contains("铁镐") and state.bag_problem("vein_sulfur").contains("铁镐"), "铜矿和硫磺矿要铁镐")
	_check(state.tool_for("branches") == "" and state.tool_for("stones") == "", "树枝和碎石拿什么都能捡")
	state.gain_weapon(Weapon.of(["pipe", "saw_blade"]))
	_check(state.tool == "pick" and state.weapon() != state.own_weapon() and state.weapon().targets() == 1, "得到武器不抢手上的工具，工具一下只打一个")
	_check(state.hold(0) and state.tool == "" and state.weapon() == state.own_weapon() and state.tool_for("tree") == "axe", "换回武器，武器砍不了树")
	Tech.invest(state, "crowbar")
	_check(state.tool == "crowbar" and state.tool_for("fridge") == "" and Tech.tool_name(state, "axe") == "铁斧" and Tech.tool_name(state, "pick") == "铁镐", "铁工具一次换三件")
	var saved := _through_json(state.to_dict()) as Dictionary
	_check(GameState.from_dict(saved).tool == "crowbar", "读档还拿着撬棍")
	# 以前的存档没有镐子这一项，石斧石镐是一起做的。
	saved.erase("tool")
	saved["car"]["lit"].erase("pick")
	var old := GameState.from_dict(saved)
	_check(old.tool == "" and old.has_tool("pick") and old.lit.has("pick"), "旧存档的石镐还在")
	saved = _through_json(state.to_dict())
	saved["car"]["lit"] = ["bench", "stone"]
	_check(not GameState.from_dict(saved).has_tool("pick"), "新存档只做了石斧就没有石镐")
	for prop: String in Props.ALL:
		var id := Props.tool_of(prop)
		_check(id == "" or Tech.TOOLS[id]["names"][Props.TOOL.get(prop, 1)] != "", "%s要的工具真的有" % prop)


## 工具一档比一档快，拆不动的会说清楚要什么。
func _test_tools() -> void:
	var state := GameState.new()
	_check(state.bag_problem("branches") == "" and state.bag_problem("tree") != "" and state.bag_problem("sedan") != "", "空手只能捡树枝石头")
	state.lit["stone"] = true
	var slow := state.salvage_seconds("pine")
	_check(state.bag_problem("tree") == "" and state.bag_problem("sedan") != "", "有了石斧能砍树")
	state.salvage("pine", 1)
	state.unload()
	var few := state.build.materials["wood"]
	state.lit["crowbar"] = true
	var fast := state.salvage_seconds("pine")
	state.salvage("pine", 1)
	state.unload()
	var more := state.build.materials["wood"] - few
	_check(state.bag_problem("sedan").contains("扳手"), "报废车要扳手")
	state.lit["wrench"] = true
	state.lit["power"] = true
	state.build.materials["wood"] = 0
	state.salvage("pine", 1)
	state.unload()
	_check(state.bag_problem("sedan") == "" and slow > fast * 1.8 and fast > state.salvage_seconds("pine") * 2.0, "越往后砍得越快：%.1f、%.1f、%.1f 秒" % [slow, fast, state.salvage_seconds("pine")])
	_check(few == 8 and more == few and state.build.materials["wood"] == few, "同一棵树用什么工具都一样多：%d、%d、%d" % [few, more, state.build.materials["wood"]])
	_check(Tech.per_hit({"stone": true}, "tree") == 1 and Tech.per_hit({"crowbar": true}, "tree") == 2 and Tech.per_hit({"power": true}, "tree") == 4, "工具越好一下掉得越多")
	state = GameState.new()
	for i in GameState.POCKETS:
		state.salvage("branches", i)
	_check(state.bag_problem("branches").contains("家里"), "背满了要回家")
	_test_chips()
	_test_tool_in_hand()
	state.lit["cart"] = true
	_check(state.bag_size() == GameState.POCKETS + GameState.CART_ROOM and state.bag_problem("branches") == "", "手推车能多背")


## 边砍边得：不管分几下，拿到的加起来一样多；砍到一半存档，读回来不会重复给。
func _test_chips() -> void:
	for prop: String in Props.ALL:
		var whole := GameState.new()
		var bits := GameState.new()
		for state: GameState in [whole, bits]:
			state.lit = {"stone": true, "crowbar": true, "grinder": true}
		var once := whole.salvage(prop, 7)
		var first := bits.chip(prop, 7, 0.0, 0.3)
		bits.chip(prop, 7, 0.3, 0.71)
		var last := bits.salvage(prop, 7, "", false, 0.71)
		_check(bits.chips == whole.chips and bits.parts == whole.parts and bits.supplies == whole.supplies and bits.bag == whole.bag and bits.bag_used() == whole.bag_used(), "分几下砍都一样多：" + prop)
		_check(_empty_hits(prop) == 0, "每砍一下都有东西：%s 空了 %d 下" % [prop, _empty_hits(prop)])
		_check(once["comps"].size() >= last["comps"].size() and first.has("materials"), "说得出每一下拿到什么：" + prop)
		if not prop in Props.RAW:
			whole.lit.erase("grinder")
			whole.unload()
			for material: String in Props.ALL[prop]["cost"]:
				_check(whole.build.materials[material] == Props.ALL[prop]["cost"][material], "壳和掰下来的合起来是整件：%s %s" % [prop, material])
	var state := GameState.new()
	state.lit["stone"] = true
	state.chip("pine", 3, 0.0, 0.5)
	state.cut[12] = 0.5
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(back.chips == state.chips and is_equal_approx(back.chip_load, 0.5) and back.cut == state.cut, "散料和砍到一半的树都存得住")
	_check(back.bag_used() == 0 and back.is_loaded() and back.unload().is_empty() and back.build.materials["wood"] == state.chips["wood"] and not back.is_loaded(), "散料倒进料堆")



## 从头砍到剩最后一下，有几下什么都没掉。最后一下连壳一起拿走，不算。
func _empty_hits(prop: String) -> int:
	var empty := 0
	for lit: Dictionary in [{"stone": true}, {"crowbar": true}, {"power": true}]:
		var state := GameState.new()
		state.lit.assign(lit)
		var cut := 0.0
		while state.next_cut(prop, 7, cut) < 1.0:
			var next := state.next_cut(prop, 7, cut)
			var got := state.chip(prop, 7, cut, next)
			empty += int(got.values().all(func(part: Dictionary) -> bool: return part.is_empty()))
			cut = next
	return empty


## 七样部件一样样装上去，装齐了能开，盖上铁皮就是家。
func _test_first_car() -> void:
	var state := GameState.new()
	_check(state.next_car_part() == "" and state.car_parts_left().size() == 7 and not state.build.is_home(), "开局没有车")
	state.gain_part("tire", 4)
	_check(state.next_car_part() == "" and not state.fit_car_part("wheels"), "没有车架什么都装不上")
	state.flags["kit_frame"] = true
	state.gain_part("engine")
	state.gain_part("battery")
	state.gain_part("steering")
	_fill(state.build)
	var order: Array[String] = []
	while state.next_car_part() != "":
		order.append(state.next_car_part())
		_check(state.fit_car_part(order[-1]), "装得上 " + order[-1])
	_check(order.size() == 7 and order[0] == "frame" and state.build.stage == CarBuild.Stage.FRAME and state.build.car_level == 1, "七样装齐，骨架车能开：%s" % [order])
	_check(state.parts.is_empty() and state.fuel >= 15.0, "部件用掉了，油箱里有一点油")
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(again.build.stage == CarBuild.Stage.FRAME and again.car_parts_left().is_empty(), "骨架车记得住")
	state.lit["cart"] = true
	_fill(state.build)
	_check(Garage.invest(state)["scrap"] == Catalog.CAR_LEVELS[1]["cost"]["scrap"] and state.build.is_home() and not state.has_cart(), "盖上铁皮就是小屋，手推车收起来了")


## 解锁树没有死路：每个节点都有名字、图标，造价投得满，前后两步隔得不远。
func _test_tech() -> void:
	var problems: Array[String] = []
	for id in Tech.NODES:
		var info := Tech.NODES[id]
		if not Tech.LINES.has(info["line"]) or not Icons.order().has(info["icon"]):
			problems.append("图标或分类有误 " + id)
		for other: String in info["needs"]:
			if not Tech.NODES.has(other) or Tech.NODES[other]["era"] > info["era"]:
				problems.append("前置有误 " + id)
		for material: String in info["cost"]:
			if not Catalog.MATERIALS.has(material):
				problems.append("材料有误 " + id)
	for id in Catalog.FINDS:
		# 净化塔的图纸在菌母身上，不摆在地上。
		if not WorldMap.LANDMARKS.has(id) and id != Bosses.SIDE["mire_mother"]["flag"]:
			problems.append("大件不在地图上 " + id)
	for id in Tech.CAR_PARTS:
		if Car.frame_parts(id).is_empty():
			problems.append("车的部件没有外形 " + id)
	_check(problems.is_empty(), "解锁树完整：%s" % [problems])
	var state := GameState.new()
	_check(not Tech.reachable(state).is_empty() and Tech.reachable(state).size() <= 3 and Tech.reachable(state).has("bench") and Tech.ready_count(state) == 0, "一开始只能做一两样：%s" % [Tech.reachable(state)])
	state.build.materials["wood"] = 5
	_check(Tech.invest(state, "bench") == {"wood": 5} and not state.lit.has("bench") and Tech.invest(state, "stone").is_empty(), "材料能分几次投，前面的没亮不能投后面的")
	state = GameState.from_dict(_through_json(state.to_dict()))
	state.build.materials["wood"] = Tech.NODES["bench"]["cost"]["wood"] - 5
	state.build.materials["stone"] = Tech.NODES["bench"]["cost"]["stone"] + 7
	Tech.invest(state, "bench")
	_check(state.lit.has("bench") and state.build.materials["stone"] == 7, "投满就点亮，只收要用的")


## 头几夜没有尸潮，骨架车引来一小波，住进小屋以后一夜比一夜难。
func _test_quiet_nights() -> void:
	var state := GameState.new()
	_check(state.night_waves().is_empty(), "没有车的夜里没有尸潮")
	state.build.stage = CarBuild.Stage.FRAME
	_check(state.night_waves().is_empty(), "头几夜都安静")
	state.nights = GameState.QUIET_NIGHTS
	var small := state.night_waves()
	state.build.stage = CarBuild.Stage.HOME
	_arm(state.build, "gun1", "turret")
	var first := state.night_waves()
	state.threat = 8
	_check(small.size() == 2 and first.size() == 3 and first[-1] < state.night_waves()[-1], "骨架车引来一小波，小屋以后越来越难：%s、%s、%s" % [small, first, state.night_waves()])


## 清单里每样东西都有外形、造价合理、编号认得出来。
func _test_catalog_is_complete() -> void:
	var problems: Array[String] = []
	var costs: Array[Dictionary] = []
	for track in Catalog.TRACKS:
		for level: Dictionary in Catalog.TRACKS[track]["levels"]:
			_check_project(level, costs, problems)
	for info in Catalog.CAR_LEVELS:
		_check_project(info.merged({"project": true}), costs, problems)
	for id in GameState.RECIPES:
		costs.append(GameState.RECIPES[id]["cost"])
	for id in Catalog.MOUNTS:
		costs.append(Catalog.MOUNTS[id]["cost"])
	for id in Catalog.FACILITIES:
		if not Catalog.is_found_item(id):
			costs.append(Catalog.FACILITIES[id]["cost"])
	for cost in costs:
		for material: String in cost:
			if not Catalog.MATERIALS.has(material) or cost[material] > Catalog.BASE_STORAGE:
				problems.append("造价有误 %s" % cost)
	for id in Props.ALL:
		var info := Props.ALL[id]
		for material: String in info["cost"]:
			if not Catalog.MATERIALS.has(material):
				problems.append("物件材料有误 " + id)
		for part: String in info["comps"]:
			if not Components.ALL.has(part):
				problems.append("物件部件有误 " + id)
		for kind: String in info.get("holds", []):
			if not Props.SUPPLIES.has(kind):
				problems.append("物件补给有误 " + id)
	var hidden := {}
	for index in WorldMap.count():
		for spot in ZonePlan.new(index).spots:
			if not Props.ALL.has(spot.prop):
				problems.append("区域里有没定义的物件 " + spot.prop)
			if spot.hidden != "":
				hidden[spot.hidden] = true
	_check(problems.is_empty(), "清单完整：%s" % [problems])
	_check(hidden.size() == Catalog.FACILITIES.keys().filter(func(id: String) -> bool: return Catalog.is_found_item(id) and not Catalog.FACILITIES[id].has("gift")).size(), "每件装饰都藏在某个物件里")


## 大工程能分很多次投，造价不受仓库上限管；要的部件得真的有。
func _check_project(info: Dictionary, costs: Array[Dictionary], problems: Array[String]) -> void:
	if not info.get("project", false):
		costs.append(info["cost"])
		return
	for material: String in info["cost"]:
		if not Catalog.MATERIALS.has(material):
			problems.append("工程材料有误 " + material)
	for id: String in info.get("comps", {}):
		if not Components.ALL.has(id):
			problems.append("工程部件有误 " + id)


func _test_bodies() -> void:
	var state := _settled()
	_fill(state.build)
	_check(_place(state.build, "sofa") and _place(state.build, "locker"), "出租车里也能摆家具，高的矮的都行")
	_fill(state.build)
	state.grow_car(3)
	_mount(state.build, "roof_box")
	_mount(state.build, "scatter")
	_fill(state.build)
	state.build.upgrade_gun("gun1")
	state.build.welded.add("car_door", -1, Transform3D.IDENTITY)
	var before := state.build.materials.duplicate()
	# 升车是大工程：有多少投多少，投满了、图纸也有了才升。
	state.build.flags.erase("plan_van")
	state.parts = {"tire": 1, "engine": 1, "duck": 2}
	var key := state.build.car_project()
	var put := Garage.invest(state)
	var progress := state.build.project_progress(key, state.build.next_car())
	_check(put["tire"] == 1 and state.parts == ({"duck": 2} as Dictionary[String, int]) and progress > 0.3 and progress < 1.0 \
		and state.build.materials["scrap"] == before["scrap"] - put["scrap"], "材料和部件都投得进去：%.2f" % progress)
	_fund(state.build)
	state.raise_car()
	_check(state.build.car_level == 3 and state.build.raise_problem().contains("面包车图纸"), "没有图纸升不了：" + state.build.raise_problem())
	state.build.flags["plan_van"] = true
	state.build.invested[key]["tire"] = 1
	state.raise_car()
	_check(state.build.car_level == 3 and state.build.raise_problem().begins_with("还差"), "没投满升不了：" + state.build.raise_problem())
	before = state.build.materials.duplicate()
	_fund(state.build)
	state.raise_car()
	_check(state.build.car_level == 4 and state.build.body == "van" and state.build.placed.size() == 3 and state.build.has("grinder") and state.build.mounted == ({"gun1": "turret", "gun2": "scatter"} as Dictionary[String, String]) \
		and state.build.gun_levels["gun1"] == 2, "换车后家具和炮台跟着搬过去")
	_check(_is_sound(state.build), "搬过去的家具都摆得好好的")
	_check(state.parts.get("car_door", 0) == 1, "焊的部件退回包里")
	_check(state.build.materials["scrap"] == before["scrap"] and state.build.kits == ({"roof_box/1": 1} as Dictionary[String, int]), "挂件收回背包，投过的不再扣第二次")
	_check(not state.build.invested.has(key), "工程做完就清掉")


## 炮台有专门的炮位，点亮以后送一座，能一级级升，拆下全额退。
func _test_guns() -> void:
	var build := _hut()
	_check(build.mounted == ({"gun1": "turret"} as Dictionary[String, String]) and build.gun_levels["gun1"] == 1, "车顶有一座机枪塔")
	_fill(build)
	_check(_mount(build, "roof_box") and build.mounted["roof1"] == "roof_box", "炮台不和行李抢车顶")
	var before := build.materials.duplicate()
	var weak := build.gun_damage("gun1")
	_check(build.upgrade_gun("gun1") and build.gun_problem("gun1").begins_with("车辆 4 级"), "炮台能升到几级看车：" + build.gun_problem("gun1"))
	build.grow_to(7)
	while build.gun_problem("gun1") != "已满级":
		for material in Catalog.MATERIALS:
			build.materials[material] = 999
		_check(build.upgrade_gun("gun1"), "能升级炮台")
	_check(build.gun_levels["gun1"] == 5 and build.gun_damage("gun1") > weak * 4.0, "满级比一级狠得多")
	for material in Catalog.MATERIALS:
		build.materials[material] = 0
	_check(build.unmount("gun1") and build.materials["scrap"] == 0 and build.kits.get("turret/5", 0) == 1, "拆下来收进背包，升过的级还在")
	_check(build.fit("turret/5", "gun2") and build.gun_levels["gun2"] == 5 and not build.kits.has("turret/5"), "换个炮位装回去还是五级")
	var paid: int = Catalog.MOUNTS["turret"]["cost"]["scrap"]
	for times in Catalog.GUN_COSTS:
		paid += ceili(Catalog.MOUNTS["turret"]["cost"]["scrap"] * times)
	_check(not build.fit("turret/5", "gun1") and build.unmount("gun2") and build.recycle("mount:turret/5") and absi(build.materials["scrap"] - paid) <= 4, "拆成材料，升级用的也还")
	build.materials = before
	_check(build.armed_slots().is_empty() and build.custom_slot() == "", "拆下以后炮位空出来")
	build = _hut()
	build.unmount("gun1")
	_check(build.mount_problem("scatter") == "车辆 3 级（加固小屋）解锁" and build.mount_problem("tesla").contains("5 级"), "车载武器跟着车辆等级解锁：" + build.mount_problem("scatter"))
	build.grow_to(3)
	_fill(build)
	_mount(build, "scatter")
	_fill(build)
	_mount(build, "turret")
	_fill(build)
	build.make_mount("scatter")
	_check(build.fit_problem("scatter/1").begins_with("没有空位") and build.recycle("mount:scatter/1") and build.custom_slot() == "gun2", "出租车只有两个炮位")
	build.upgrade("posts")
	_check(build.packed().has("camp:post1") and build.open_slots("scatter").is_empty(), "炮架还在背包里，没有炮位")
	build.camp.put_usual("post1")
	_fill(build)
	_check(_mount(build, "scatter") and build.mounted["post1"] == "scatter", "落地炮架多一个炮位")
	_fill(build)
	build.upgrade_gun("gun2")
	var again := CarBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	_check(again.mounted == build.mounted and again.gun_levels == build.gun_levels, "炮台存得住")
	_test_first_ammo()
	build.take_camp("post1")
	_check(build.kits == ({"scatter/1": 1} as Dictionary[String, int]) and not build.mounted.has("post1") and build.packed().has("camp:post1"), "收起炮架，上面的炮台一起进背包")


## 车外营地：护栏围成一圈不留缝，啃坏了能修，天亮全好。
func _test_camp() -> void:
	var state := _settled()
	_check(not state.build.has_camp(), "没造护栏就没有营地")
	_fill(state.build)
	_check(state.build.upgrade("fence") and not state.build.has_camp() and state.build.packed().has("camp:fence"), "护栏造好先收在背包里")
	state.build.camp.put_usual("fence")
	_check(state.build.has_camp() and not state.build.packed().has("camp:fence") and state.build.camp_value("fence", "health") > 100.0, "能造护栏")
	for body in Catalog.BODIES:
		for lifted: bool in [false, true]:
			var boxes := Catalog.body_boxes(body, Catalog.BODIES[body]["rows"])
			var box: AABB = boxes.reduce(func(all: AABB, one: AABB) -> AABB: return all.merge(one))
			var plan := CampPlan.new()
			plan.put_usual("fence")
			if lifted:
				plan.put_usual("lift")
			var space := plan.area(box)
			var panels := Camp.lay_out(space, lifted)
			var total := 0.0
			var gates := 0
			for panel in panels:
				total += panel.length
				gates += int(panel.gate)
				_check(not space.has_point(Vector2(panel.at.x, panel.at.z) + Vector2(panel.outward.x, panel.outward.z) * 0.1), "护栏外侧朝外")
			_check(absf(total - (space.size.x + space.size.y) * 2.0) < 0.01 and gates == 2, "%s的护栏首尾相接，两扇门" % body)
			# 一圈护栏真的把里外隔开，斜着停也一样。
			for yaw: float in [0.0, 0.4, 0.785]:
				var grid := WalkGrid.new()
				grid.add_patch(WorldMap.home_index(), WalkGrid.Patch.new(WorldMap.home_index()))
				var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(0.2, 0, 0.3))
				for panel in panels:
					var size := panel.along.abs() * panel.length + panel.outward.abs() * Camp.THICK + Vector3.UP
					grid.block_box(pose, AABB(panel.at - size * 0.5, size), 1)
				grid.block_box(pose, box, 1)
				var inside := pose * Vector3(box.end.x + 1.2, 0, 0)
				var path := grid.path(pose * Vector3(0, 0, -20), inside)
				_check(grid.is_free(inside) and path[-1].distance_to(Vector2(inside.x, inside.z)) > 1.0, "%s斜 %.1f 停，丧尸钻不进来" % [body, yaw])
			_check(not lifted or space.encloses(CampPlan.footprint("lift", plan.spots["lift"], box)), "升降架在护栏里")
	state.fence = {2: 10.0, 3: 0.0}
	state.car_health = state.build.durability()
	_fill(state.build)
	_check(state.make("repair") and state.fence[3] == GameState.FENCE_MEND, "修车时护栏也补一点")
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(again.fence == state.fence and not again.camp_out, "护栏的伤存得住")
	state.camp_out = true
	_check(GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict()))).camp_out, "营地开着也存得住")
	state.finish_night()
	_check(state.fence.is_empty(), "天亮护栏修好")


## 每样家具来一件，攒温馨度。
func _furnish(build: CarBuild) -> void:
	for id in Catalog.FACILITIES:
		_fill(build)
		if Catalog.is_found_item(id):
			build.gain_found(id)
		if not build.has(id) and not Catalog.is_machine(id) and Catalog.FACILITIES[id].get("power", 0) >= 0:
			_place(build, id)


## 每一级都比上一级大、比上一级结实；加长、盖楼时车里的东西都还在，楼上一样能摆东西。
func _test_car_levels() -> void:
	var build := _hut()
	build.lit["grinder"] = true
	var sizes: Array[float] = []
	for level in range(2, Catalog.CAR_LEVELS.size() + 1):
		if level > 2:
			var top := build.welded.base[-1].end.y
			var storeys := build.storeys()
			var body := build.body
			build.welded.add("car_door", -1, Transform3D(Basis.IDENTITY, Vector3(0, top, 0.5)))
			var kept := build.placed.size()
			build.grow_to(level)
			_check(build.placed.size() == kept, "升到 %d 级，家具一件没少" % level)
			if build.body == body:
				_check(build.storeys() == storeys or build.welded.pieces[0].pose.origin.y > top + 1.5, "焊在车顶上的跟着升上去")
			build.welded.pieces.clear()
		for storey in build.storeys():
			_fill(build)
			var spot := build.suggest("chair", storey)
			_check(_put(build, "chair", spot.at, spot.turn, storey) and build.placed[-1].storey == storey, "%d 级车第 %d 层能摆椅子" % [level, storey + 1])
		_furnish(build)
		_check(build.place_problem("chair", Vector3(0, 0, 0.8), 0.0, {}, build.storeys()) == "还没有这一层", "没盖楼不能摆楼上")
		_check(_is_sound(build), "%d 级车里的东西摆得好好的" % level)
		_check(_same(_through_json(CarBuild.from_dict(_through_json(build.to_dict())).to_dict()), _through_json(build.to_dict())), "%d 级车能存档" % level)
		sizes.append(build.room().size.x * build.room().size.z * build.storeys())
	_check(range(sizes.size() - 1).all(func(i: int) -> bool: return sizes[i] < sizes[i + 1] \
		and Catalog.CAR_LEVELS[i + 1]["durability"] < Catalog.CAR_LEVELS[i + 2]["durability"] and Catalog.CAR_LEVELS[i + 1].get("soak", 0.0) < Catalog.CAR_LEVELS[i + 2]["soak"]), "越往后越大越结实：%s" % [sizes])
	var state := _settled()
	for level in range(1, 8):
		var card := Garage.card(state, level)
		_check(card["name"] != "" and Icons.order().has(card["icon"]) and card["done"] == (level <= 2) and (level == 1 or not card["gives"].is_empty()), "%d 级的说明齐全" % level)
	_check(Garage.card(state, 3)["problem"].begins_with("还差") and Garage.card(state, 5)["problem"] == "先升到 4 级", "说得出还差什么")
	_check(Garage.wagon_card(state)["next"]["problem"].contains("3 级"), "3 级才能挂拖斗")


## 1.0.0 的存档没有等级：按开的车和楼层折算，车不缩水，投过的材料不白花。
func _test_level_from_old_save() -> void:
	for case: Array in [["taxi", 0, 0, 2], ["taxi", 2, 0, 3], ["van", 0, 0, 4], ["van", 2, 1, 5], ["fire", 0, 0, 6], ["fire", 1, 2, 7], ["taxi", 0, 2, 2]]:
		var build := CarBuild.from_dict({"body": case[0], "stage": 2, "levels": {"length": case[1], "storey": case[2], "fence": 2},
			"lit": ["frame", "hut", "scatter", "tesla", "grinder"], "materials": {"steel": 5}, "invested": {"body:fire": {"scrap": 30, "tire": 2}, "tech:van": {"steel": 3}},
			"mounted": {"gun1": "tesla", "gun2": "turret"}, "guns": {"gun1": 4}})
		_check(build.car_level == case[3] and build.body == case[0], "%s 算 %d 级" % [case, build.car_level])
		_check(build.rows() >= Catalog.BODIES[case[0]]["rows"] + case[1] * 2 and build.storeys() >= 1 + case[2], "车没有缩水")
		_check(build.levels["fence"] == 2 and build.mounted.size() == 2 and build.gun_levels["gun1"] == 4, "造好的东西都留着")
		_check(build.materials["scrap"] >= 30 and build.materials["steel"] >= 8 and build.returned == ({"tire": 2} as Dictionary[String, int]) and build.invested.is_empty(), "投到一半的退回来")
		var again := CarBuild.from_dict(_through_json(build.to_dict()))
		_check(again.car_level == build.car_level and again.rows() == build.rows() and again.storeys() == build.storeys(), "再存一次也一样")
	var state := GameState.from_dict({"car": {"body": "taxi", "stage": 1, "lit": ["frame"]}, "salvaged": 60, "kills": 20, "step": "hut", "flags": ["plan_van"],
		"weapons": [{"ids": ["nailer", "pipe", "pipe", "pipe", "pipe"], "style": "gatling", "quality": 3}]})
	_check(state.build.car_level == 1 and state.hero_level() >= 4 and state.flags.has("plan_van") and state.weapons[0].kind() == "gatling", "旧存档的人物等级按做过的事算，武器照样能用：%d 级" % state.hero_level())


## 人物等级教会武器和防具；穿上真的少受伤，脱掉就没了。
## 越往后学的武器一秒打得越多；前期的一次只打得到一个，得打好几下。
func _test_weapon_ladder(state: GameState) -> void:
	var walker: float = Foes.ALL["walker"]["health"]
	for id: String in ["club", "spear"]:
		var made := Gear.sample(id)
		_check(ceili(walker / made.melee_damage()) >= 6 and made.targets() == 1, "%s打死一只游荡者要 %d 下" % [made.title(), ceili(walker / made.melee_damage())])
	var best := {}
	for id: String in Gear.WEAPONS:
		var made := Gear.sample(id)
		var level := Gear.level_of(id)
		var worth := made.gun_dps() if made.is_gun() else made.melee_damage() / made.swing_seconds()
		best[level] = maxf(best.get(level, 0.0), worth)
	var before := 0.0
	for level in range(1, Hero.LEVELS.size() + 1):
		if best.has(level) and level != 6 and level != 8:
			_check(best[level] > before, "%d 级学会的比以前的强：每秒 %.0f" % [level, best[level]])
			before = best[level]
	var held := Gear.sample("axe")
	var plain := held.melee_damage()
	held.level = Weapon.MAX_LEVEL
	_check(is_equal_approx(held.melee_damage(), plain * 1.5) and held.upgrade_cost().is_empty(), "强化五级到顶，多一半伤害")
	var old := Weapon.new()
	old.load_data({"ids": ["pipe", "engine"], "style": "hammer", "quality": 3, "perks": ["leech"], "level": 9})
	_check(old.level == 9 and old.quality == 3 and old.has_perk("leech") and old.melee_damage() > 100.0, "以前合成的好武器还是好武器：%.0f" % old.melee_damage())
	_check(state.build.durability() == 180 and Foes.ALL["walker"]["car"] < 0.5 and not Foes.ALL["brute"].has("car"), "小个子啃不动车，大个子才拆得动")


func _test_gear() -> void:
	var state := _settled()
	_check(state.hero_level() == 1 and Gear.learns(1).has("spear") and not Gear.is_known(state, "machete"), "一级会做短棍和长矛")
	for level in range(1, Hero.LEVELS.size() + 1):
		_check(not Gear.learns(level).is_empty(), "%d 级学得到东西：%s" % [level, Gear.learns(level)])
		for id in Gear.learns(level):
			var card := Gear.card(state, id)
			_check(card["name"] != "" and card["stats"].size() >= 2 and not card["cost"].is_empty() and card["cost"].keys().all(func(item: String) -> bool: return Catalog.MATERIALS.has(item) or Components.ALL.has(item)), "说明齐全 " + id)
	_check(Gear.WEAPONS.size() == Weapon.KINDS.size() - 1, "每种武器都有固定做法")
	_test_weapon_ladder(state)
	state.kills = 90
	_check(state.hero_level() == 3 and state.hero_progress().x == 360 - Hero.LEVELS[2], "打丧尸能升级")
	_check(Gear.problem(state, "axe") == "人物 5 级学会" and Gear.problem(state, "machete").begins_with("还缺"), "没学会、缺材料都说得清楚")
	state.extra_xp = 9999
	_check(state.hero_level() == 12 and state.hero_progress() == Vector2i.ZERO, "能到满级")
	for id: String in Gear.WEAPONS:
		_fill(state.build)
		for part in Components.ALL:
			state.parts[part] = 5
		state.weapons.clear()
		state.equipped = -1
		_check(Gear.make(state, id) and state.weapons[-1].kind() == id and state.weapons[-1].quality == 0, "做得出" + Gear.name_of(id))
	state.armor.clear()
	state.health = 100.0
	state.hurt(20.0, 10.0)
	var bare := [100.0 - state.health, state.infection]
	for id: String in Gear.ARMOR:
		_fill(state.build)
		_check(Gear.make(state, id) and not Gear.make(state, id), "%s做一件就够" % Gear.name_of(id))
	_check(state.worn == ({"body": "riot_suit", "head": "riot_helmet"} as Dictionary[String, String]), "做出更好的自动换上")
	state.health = 100.0
	state.infection = 0.0
	state.hurt(20.0, 10.0)
	_check(is_equal_approx(100.0 - state.health, bare[0] * 0.56) and is_equal_approx(state.infection, bare[1] * 0.55), "防暴全套挡掉 44%%：%.1f、%.1f" % [100.0 - state.health, state.infection])
	state.hero.crystals["white"] = 16
	state.hero.crystals["blue"] = 3
	while Gear.strengthen(state, "riot_suit"):
		pass
	_check(state.armor["riot_suit"] == 3 and is_equal_approx(Gear.totals(state)["damage"], 0.50), "强化三级再多挡 6%")
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(again.worn == state.worn and again.armor == state.armor and again.hero_level() == 12, "防具存得住")
	Gear.wear(state, "weld_mask")
	_check(Gear.acid_share(state) == 0.5, "焊工面罩挡一半酸液")
	state.is_zombie = true
	_check(Gear.totals(state)["damage"] == 0.0, "变成丧尸穿不了")
	state.is_zombie = false
	Gear.take_off(state, "head")
	Gear.take_off(state, "body")
	_check(Gear.totals(state)["damage"] == 0.0 and state.armor.size() == Gear.ARMOR.size(), "脱下来还在包里")
	Weapon.forging = true
	# 没学会的种类炉子里出不来，只会变成短棍，也不是枪。
	state = _settled()
	state.parts = {"burner": 1, "pipe": 1}
	var chosen: Array[String] = ["burner", "pipe"]
	_check(Gear.forge_warning(state, Weapon.of(chosen)).begins_with("喷火器 10 级学会"), "丢进去之前先提醒")
	var made := state.synthesize(chosen)
	_check(made.kind() == "club" and not made.is_gun() and made.muzzles().is_empty(), "没学会就只出短棍")
	Weapon.forging = false


func _test_assembly() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var floating := 0
	for game in 60:
		var welded := Assembly.new()
		welded.add(Components.ALL.keys()[random.randi() % Components.ALL.size()], -1, Transform3D.IDENTITY)
		for i in 9:
			_weld_somewhere(welded, Components.ALL.keys()[random.randi() % Components.ALL.size()], random)
		for i in range(1, welded.pieces.size()):
			# 每一件都贴着它所在的那一件。
			var piece := welded.pieces[i]
			var parent := welded.pieces[piece.parent]
			var box := parent.pose * Components.bounds(parent.id)
			floating += int(not box.grow(0.03).intersects(piece.pose * Components.bounds(piece.id)))
		# 随便挪动几件，仍然贴着，而且顺序没乱。
		for i in 5:
			var index := random.randi_range(1, welded.pieces.size() - 1)
			var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
			var hit := welded.snap(welded.bounds().get_center() - direction * 6.0 + Vector3(random.randf_range(-2, 2), 0, 0), direction, welded.family(index))
			if hit == null:
				floating += 1
				continue
			var moving := welded.pieces[index]
			var placed := welded.move(index, hit, random.randi_range(0, 7) * 45.0, 0.0)
			floating += int(welded.pieces[placed] != moving)
			for j in range(1, welded.pieces.size()):
				floating += int(welded.pieces[j].parent >= j or welded.pieces[j].parent < 0)
			var parent := welded.pieces[moving.parent]
			floating += int(not (parent.pose * Components.bounds(parent.id)).grow(0.03).intersects(moving.pose * Components.bounds(moving.id)))
	_check(floating == 0, "随便怎么拼，部件都贴在一起（悬空 %d 件）" % floating)

	var welded := Assembly.new()
	welded.add("pipe", -1, Transform3D.IDENTITY)
	welded.add("saw_blade", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.8)))
	welded.add("duck", 1, Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.1)))
	welded.add("knife", 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.4)))
	_check(welded.remove(1) == (["saw_blade", "duck"] as Array[String]) and welded.pieces.size() == 2 and welded.pieces[1].parent == 0,
		"拆下一件，贴在上面的一起掉，其他的不动")
	while welded.add("duck", 0, Transform3D.IDENTITY):
		pass
	_check(welded.pieces.size() == welded.limit, "装满以后不能再装")


## 随便放什么，合出来都是一把认得出来的武器。
func _test_weapons() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var all := Components.ALL.keys()
	var seen := {}
	var broken := 0
	for game in 600:
		var weapon := Weapon.new()
		for i in random.randi_range(1, Weapon.LIMIT):
			weapon.add(all[random.randi() % all.size()])
		for kind in weapon.options():
			weapon.style = kind
			seen[kind] = true
			var parts := WeaponModels.parts_of(weapon)
			broken += int(weapon.kind() != kind or parts.is_empty() or weapon.title() == "" or weapon.melee_damage() <= 8.0)
			for part: Array in parts:
				broken += int(not (part[0] as Vector3).is_finite() or part[0].length() > 2.2 or part[0].z < -0.6)
			for muzzle in weapon.muzzles():
				broken += int(muzzle.pose.origin.z < 0.3)
		var again := Weapon.new()
		again.load_data(_through_json({"weapon": weapon.to_dict()})["weapon"])
		broken += int(again.ids != weapon.ids or again.kind() != weapon.kind())
	for kind in _weapon(["nailer", "pipe", "pipe", "pipe", "pipe"]).options():
		seen[kind] = true
	_check(broken == 0, "乱放部件也不会出错（异常 %d 处）" % broken)
	_check(seen.size() == Weapon.KINDS.size() - 1, "每一种武器都合得出来，缺 %s" % [Weapon.KINDS.keys().filter(func(id: String) -> bool: return not seen.has(id))])

	var wanted: Dictionary[String, Array] = {
		"club": ["pipe"], "staff": ["pipe", "mop"], "machete": ["knife"], "axe": ["pipe", "saw_blade"], "hammer": ["pipe", "engine"],
		"mace": ["plank", "nails"], "spear": ["mop", "knife"], "scythe": ["mop", "sickle"], "greatsword": ["rebar", "car_door"],
		"chainsaw": ["saw_blade", "engine"], "baton": ["pipe", "battery"], "gauntlet": ["boxing", "spring"],
		"smg": ["nailer", "pipe", "pipe"], "rifle": ["nailer", "pipe"], "shotgun": ["receiver", "pipe"], "flamer": ["burner", "pipe"], "arc": ["coil", "pipe"],
		"gatling": ["nailer", "pipe", "pipe", "pipe", "pipe"],
	}
	for kind in wanted:
		_check(_weapon(wanted[kind]).kind() == kind, "%s 合成%s：%s" % [wanted[kind], Weapon.KINDS[kind]["name"], _weapon(wanted[kind]).title()])
	var plain := _weapon(["pipe"])
	var heavy := _weapon(["pipe", "engine"])
	_check(heavy.melee_damage() > plain.melee_damage() * 2.0 and heavy.swing_seconds() > plain.swing_seconds(), "装上发动机更狠也更慢")
	_check(not plain.is_gun() and not _weapon(["receiver"]).is_gun(), "光有管子或者光有机匣不是枪")
	_check(is_equal_approx(_weapon(["receiver", "pipe", "exhaust"]).gun_dps(), 40.0) and is_equal_approx(_weapon(["receiver", "pipe"]).gun_dps(), 40.0) \
		and _weapon(["receiver", "pipe", "exhaust"]).title() == "双管霰弹枪", "枪的伤害写死，多接管子不加")
	var both := _weapon(["pipe", "saw_blade", "engine"])
	_check(both.kind() == "chainsaw" and both.options().size() >= 3, "同一堆部件能换样子：%s" % [both.options()])
	both.style = "axe" if both.kind() != "axe" else "hammer"
	_check(both.kind() != "chainsaw" and both.copy().kind() == both.kind(), "随机出来的样子会记住")


## 合成是随机的：种类、品质、词条都不由玩家挑，部件越多、运气越好，出好东西的机会越大。
func _test_synthesis() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 8
	var counts: Array[int] = [0, 0, 0, 0, 0]
	var lucky: Array[int] = [0, 0, 0, 0, 0]
	for i in 4000:
		counts[Weapon.roll_quality(0.0, random)] += 1
		lucky[Weapon.roll_quality(1.2, random)] += 1
	_check(range(4).all(func(i: int) -> bool: return counts[i] > counts[i + 1]) and counts[4] > 20, "越好的品质越少见：%s" % [counts])
	_check(lucky[4] > counts[4] * 2 and lucky[0] < counts[0], "运气好，好东西就多：%s" % [lucky])
	var kinds := {}
	for i in 200:
		var made := _weapon(["pipe", "saw_blade", "engine", "battery", "car_door"])
		made.roll(0.0, random)
		kinds[made.kind()] = true
		_check(made.perks.size() == Weapon.QUALITIES[made.quality]["perks"] and made.full_title() != "", "词条数和品质对得上")
		var again := Weapon.new()
		again.load_data(_through_json({"weapon": made.to_dict()})["weapon"])
		_check(again.to_dict() == made.to_dict(), "品质和词条能存档")
	_check(kinds.size() >= 4, "同样的部件每次出的不一样：%s" % [kinds.keys()])
	var fists := Weapon.new()
	_check(fists.swing_seconds() > 0.7 and _weapon(["pipe"]).swing_seconds() > 0.6 and _weapon(["pipe", "engine"]).swing_seconds() <= Weapon.SWING_LIMITS.y, \
		"挥一下有起手和收招，不会快得看不清：拳头 %.2f 秒" % fists.swing_seconds())

	var state := _settled()
	_check(state.synthesize_problem().contains("收起来") and not Tech.is_open_now("forge") and not Tech.reachable(GameState.new()).has("forge"), "合成先收起来了")
	# 玩法还留着，打开了照样能用。
	Weapon.forging = true
	_check(state.synthesize() == null and state.synthesize_problem() != "", "没有部件合不出来")
	state.parts = {"pipe": 2, "saw_blade": 1, "duck": 5}
	var chosen: Array[String] = ["pipe", "saw_blade"]
	var weapon := state.synthesize(chosen)
	_check(weapon.ids == chosen and state.part_count() == 6 and state.weapons[-1] == weapon, "丢进去的部件用掉了")
	weapon = state.synthesize()
	_check(weapon.ids.size() >= GameState.FORGE_PARTS.x and state.part_count() == 6 - weapon.ids.size(), "不挑就随便抓几件")
	while state.weapons.size() < GameState.MAX_WEAPONS:
		state.gain_part("duck", 3)
		state.synthesize()
	state.gain_part("duck", 3)
	_check(state.synthesize_problem().begins_with("武器架满了"), "武器架有上限")
	Weapon.forging = false
	var owned := state.part_count()
	var parts := state.weapons[1].ids.size()
	_check(state.scrap_weapon(1).size() == ceili(parts * 0.5) and state.part_count() == owned + ceili(parts * 0.5), "拆掉收回一半部件")
	# 强化要晶体，越往后越贵，总会更强。
	_check(state.strengthen_problem(0) != "" and not state.strengthen(0), "没有晶体不能强化")
	var damage := state.weapons[0].melee_damage()
	while state.weapons[0].level < Weapon.MAX_LEVEL:
		for tier in Hero.TIERS:
			state.hero.crystals[tier] = 9
		_fill(state.build)
		state.strengthen(0)
	_check(state.weapons[0].melee_damage() >= damage * 1.49 and state.strengthen_problem(0) == "已经强化到顶", "强化到顶伤害多一半")


func _weapon(ids: Array) -> Weapon:
	var typed: Array[String] = []
	typed.assign(ids)
	return Weapon.of(typed)


func _weld_somewhere(assembly: Assembly, id: String, random: RandomNumberGenerator) -> void:
	var box := assembly.base[random.randi() % assembly.base.size()] if not assembly.base.is_empty() else assembly.bounds()
	var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()
	var hit := assembly.raycast(box.get_center() + direction * 9.0, -direction)
	if hit != null:
		assembly.add(id, hit.piece, Assembly.pose_on(id, hit, random.randi_range(0, 7) * 45.0, random.randi_range(0, 2) * 45.0))


func _test_infection() -> void:
	var early := GameState.new()
	early.hurt(1.0, 9.0)
	early.hurt(1.0, 9.0)
	early.hurt(1.0, 9.0)
	_check(early.infection < 15.0, "头几天咬了三口也不容易感染：%.0f" % early.infection)
	for i in 60:
		early.health = 100.0
		early.hurt(1.0, 9.0)
	_check(early.infection == GameState.SAFE_INFECTION and not early.must_choose(), "做不了血清以前，感染涨不满，不会被逼成丧尸")
	early.infection = 100.0
	_check(not early.must_choose(), "以前的存档感染满了也不逼")
	early.infection = 60.0
	early.health = early.max_health()
	early.supplies["medkit"] = 1
	_check(early.heal() and early.infection == 60.0 - GameState.MEDKIT_CLEAN and not early.heal(), "没受伤也能用急救包压感染")
	early.infection = 100.0
	early.supplies["serum"] = 1
	_check(early.must_choose(), "手上有血清就要做选择")
	var state := _settled()
	for i in 20:
		state.hurt(1.0, 9.0)
	_check(state.must_choose(), "住进小屋以后，被咬多了必须做选择")
	state.turn_into_zombie()
	_check(state.is_zombie and not state.must_choose() and state.max_health() > 100.0, "变成丧尸能继续玩")
	_check(state.weapon().is_empty() and state.salvage_seconds("chair") < Tech.salvage_seconds(state.lit, "chair", state.piece_count("chair", 1), 1.0), "丧尸不能用武器，但拆东西更快")
	_check(not state.use_serum(), "没有血清变不回来")
	state.supplies["serum"] = 1
	_check(state.use_serum() and not state.is_zombie and state.infection == 0.0 and state.health <= state.max_health(), "血清能变回人")
	state.food = 0.0
	_check(state.max_health() == 50.0, "饿着肚子生命上限减半")
	state.fuel = 5.0
	_check(state.burn_fuel(400.0) and not state.burn_fuel(400.0) and state.fuel == 0.0, "开车按里程烧油")


func _test_story_order() -> void:
	var state := GameState.new()
	var fit := func(id: String) -> void: state.build.fitted[id] = true
	var actions: Dictionary[String, Callable] = {
		"radio": func() -> void: state.flags["radio"] = true,
		"last_night": func() -> void: Quests.spend_night(state),
		"city_exit": func() -> void: state.flags["city_exit"] = true,
		"gather": func() -> void: state.salvaged = 4,
		"unload": func() -> void: state.build.gain({"wood": 3, "stone": 2}),
		"trees": func() -> void: state.flags["trees"] = true,
		"fire": func() -> void: Tech.light(state, "fire_pit"); Tech.light(state, "straw"); state.build.homestead.put_back("fire"),
		"night": func() -> void: state.clock.skip_to_dawn(); state.clock.day = 2,
		"chassis": func() -> void: state.flags["kit_frame"] = true,
		"engine": func() -> void: state.gain_part("engine"),
		"battery": func() -> void: fit.call("battery"),
		"frame": func() -> void: state.build.stage = CarBuild.Stage.FRAME,
		"drive": func() -> void: state.flags["drove"] = true,
		"hut": func() -> void: state.build.car_level = 2,
		"turret": func() -> void: _arm(state.build, "gun1", "turret"),
		"sturdy": func() -> void: state.build.car_level = 3,
		"forge": func() -> void: state.lit["forge"] = true; state.gain_weapon(Weapon.of(["plank", "duck", "knife"])),
		"defend": func() -> void: state.threat = 1,
		"sample": func() -> void: state.flags["sample"] = true,
		"camp": func() -> void: state.flags["camp"] = true,
		"farm": func() -> void: state.flags["met_lin"] = true,
		"filter": func() -> void: state.flags["filter"] = true,
		"deliver": func() -> void: state.flags["herb"] = true,
		"van": func() -> void: state.build.car_level = 4,
		"tunnel": func() -> void: state.flags["tunnel"] = true,
		"lab": func() -> void: state.flags[Quests.BIG_PARTS] = true,
		"double": func() -> void: state.build.car_level = 5,
		"old_trailer": func() -> void: state.build.levels["trailer"] = 2,
		"fire_truck": func() -> void: state.build.car_level = 6,
		"fort": func() -> void: state.build.car_level = 7,
		"blood": func() -> void:
			_check(Quests.target(state) != null and Quests.side_text(state).contains("鼓喉"), "凑血样时指着去哪里、还缺谁的")
			for id in Bosses.missing(state):
				Bosses.fell(state, id),
		"final": func() -> void: state.flags["vaccine"] = true,
	}
	var hints := {}
	var wrong: Array[String] = []
	for step in Quests.STEPS.slice(0, -1):
		var id: String = step["id"]
		if id == "forge":
			# 合成收起来以后，这一步自己就过了。
			continue
		if Quests.step(state)["id"] != id or Quests.advance(state) != 0:
			wrong.append(id + " 提前完成")
		if Bosses.HINTS.has(id):
			hints[id] = Quests.side_text(state).contains(Bosses.ALL[Bosses.HINTS[id]]["name"]) and Bosses.known(state).has(Bosses.HINTS[id])
		if actions.has(id):
			actions[id].call()
		elif not Tech.NODES.has(id):
			state.flags[id] = true
		else:
			Tech.light(state, id)
			if id == "bench":
				_check(Quests.advance(state) == 0 and state.build.packed().has("home:bench"), "工作台做好先进背包，摆下才算完成")
				state.build.homestead.put_back("bench")
		if Quests.advance(state) != (2 if id == "sample" else 1):
			wrong.append(id + " 没有推进")
	_check(wrong.is_empty() and Quests.step(state)["id"] == "free", "主线能从头走到尾：%s" % [wrong])
	_check(hints.size() == Bosses.HINTS.size() and hints.values().all(func(told: bool) -> bool: return told), "路过首领附近的几步都提一句，地图上也标：%s" % hints)
	# 血样是后来加的：停在启动合成机前面的旧存档要先凑血样，已经启动的不用。
	var late := GameState.new()
	late.flags.merge({"sample": true, "herb": true}, true)
	late.step = Quests.index_of("synth")
	_check(Quests.step(GameState.from_dict(_through_json(late.to_dict())))["id"] == "blood", "旧存档没启动合成机，先凑血样")
	for id in Bosses.missing(late):
		late.felled[id] = true
	late.step = Quests.index_of("synth")
	var ready := GameState.from_dict(_through_json(late.to_dict()))
	Quests.advance(ready)
	_check(Quests.step(ready)["id"] == "synth", "首领早打完的旧存档直接启动")
	late.felled.clear()
	late.flags["synth"] = true
	late.step = Quests.index_of("final")
	_check(Quests.step(GameState.from_dict(_through_json(late.to_dict())))["id"] == "final", "已经启动合成机的旧存档什么都不用补")
	# 林婶的熔炉：没有就给一台，“熔炉”也算学会；交过滤芯的旧存档读进来补一台，只补一次；车上有了就不再给。
	var kind := GameState.new()
	kind.flags["herb"] = true
	kind = GameState.from_dict(_through_json(kind.to_dict()))
	_check(kind.lit.has("furnace") and kind.build.found.get("furnace", 0) == 1, "交过滤芯的旧存档补一台熔炉")
	kind = GameState.from_dict(_through_json(kind.to_dict()))
	_check(kind.build.found.get("furnace", 0) == 1 and not kind.gain_lin_furnace(), "只送一次")
	var rich := GameState.new()
	rich.build.gain_found("furnace")
	_check(not rich.gain_lin_furnace() and rich.build.found["furnace"] == 1, "已经有熔炉的不再给")
	# 以前做好就自动放好的旧存档：都还摆在原来的地方，背包里不会多出一份。
	var settled := GameState.new()
	for id: String in ["bench", "fire_pit", "straw", "furnace"]:
		settled.lit[id] = true
	for track: String in ["fence", "campfire", "posts"]:
		settled.build.levels[track] = 1
	var early: Dictionary = _through_json(settled.to_dict())
	for key: String in ["homestead", "camp", "kits"]:
		_check(early["car"].erase(key), "新存档里才有 " + key)
	var moved := GameState.from_dict(early).build
	_check(moved.homestead.placed.size() == 4 and moved.homestead.placed["bench"].origin == Shop.at("bench"), "旧存档的工作台还在原处")
	_check(moved.camp.has("fence") and moved.camp.has("campfire") and moved.camp.has("post1") and moved.packed().is_empty(), "旧存档的营地照原样立着：%s" % [moved.packed()])
	# 样本挪到了造小屋前面。走过那里却没拿的旧存档回头补上，拿过的接着走。
	var old := _settled()
	old.step = Quests.index_of("camp")
	_check(Quests.step(GameState.from_dict(_through_json(old.to_dict())))["id"] == "sample", "旧存档没拿过样本，就先去拿")
	old.flags["sample"] = true
	var resumed := GameState.from_dict(_through_json(old.to_dict()))
	_check(Quests.step(resumed)["id"] == "camp", "拿过样本的旧存档接着走")
	old.step = Quests.index_of("sample")
	Quests.advance(old)
	_check(Quests.index_of("camp") <= old.step or Quests.step(old)["id"] in ["turret", "defend"], "已经有小屋的不用再出一次城：%s" % Quests.step(old)["id"])
	state = _settled()
	state.flags["synth"] = true
	state.car_pose.origin = WorldMap.origin(WorldMap.zone_index(Quests.LAB_ZONE))
	state.clock.hour = DayClock.DUSK - 0.01
	state.pass_time(1.0)
	_check(state.siege and state.night_waves().size() == 5, "守合成机那一夜有五波")
	state.siege = false
	state.car_pose = GameState.bay_pose()
	state.clock.hour = DayClock.DUSK - 0.01
	state.pass_time(1.0)
	_check(not state.siege and state.night_waves().size() == 3, "车不在研究所，合成机就守不成")


func _test_whole_game_save() -> void:
	var state := _settled()
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for spot in ZonePlan.new(WorldMap.zone_index(0)).spots.slice(0, 60):
		state.salvage(spot.prop, spot.loot_seed, spot.hidden)
		state.take_spot(spot)
	state.unload()
	state.factory.tick(20.0, state)
	_check(state.factory.jobs.has("grinder") and not state.factory.trunk.is_empty(), "分解到一半")
	state.car_pose = Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 0, -20))
	state.gain_weapon(Weapon.of(["sign_pole", "knife"]))
	state.grow_car(4)
	state.build.invested["car:5"] = {"scrap": 30, "wood": 2}
	state.armor = {"cloth_coat": 1}
	state.worn = {"body": "cloth_coat"}
	state.hero.crystals["blue"] = 7
	state.hero.levels["luck"] = 2
	state.clock.hour = 21.5
	state.waves_done = 1
	for i in 8:
		state.weapons[0].add("duck")
		_weld_somewhere(state.build.welded, "stop_sign", random)
	state.flags["met_lin"] = true
	state.nights = 2
	state.seen = {3: true, 52: true}
	state.dropped = {"at": [4.0, 5.5], "bag": ["chair"], "chips": {"wood": 3}, "load": 0.5}
	state.pin = Vector3(30, 0, -40)
	state.foot = Vector3(7, 0, 8)
	state.door = 33.0
	state.infection = 40.0
	var file := SaveFile.new(TEST_SAVE)
	file.write(state.to_dict())
	var again := GameState.from_dict(file.read())
	for key in state.to_dict():
		if key != "saved_at":
			_check(_same(_through_json(state.to_dict())[key], _through_json(again.to_dict())[key]), "整局进度读档后一致：" + key)
	_check(again.car_pose.is_equal_approx(state.car_pose), "车停在哪里记得住")
	_check(again.weapons[0].ids.size() == Weapon.LIMIT and again.build.welded.pieces.size() == 8 and again.taken == state.taken and again.taken.size() == 60 and again.seen.size() == 2, "武器、焊接和拆过的东西都还在")
	# 旧地图上的存档：进度都在，拆过什么清掉，车挪到马路上。
	var moved := state.to_dict()
	moved.erase("map")
	moved["car_at"] = [40.0, -60.0, 1.0]
	var settled := GameState.from_dict(_through_json(moved))
	var road := WorldMap.route(settled.car_pose.origin, settled.car_pose.origin)[0]
	_check(settled.taken.is_empty() and settled.pin == Vector3.INF and settled.build.car_level == 4 and settled.weapons.size() == state.weapons.size(), "换了地图，车和武器都还在")
	_check(settled.car_pose.origin.distance_to(road) < 0.5 and settled.foot == Vector3.INF, "换了地图，车停在马路上，人在车里：%s" % settled.car_pose.origin)
	file.erase()
	var broken := GameState.from_dict({"weapons": [5, [{"id": "没有"}]], "taken": "坏", "health": -5, "flags": 3, "supplies": [], "seen": [999, "坏"], "dropped": 4, "foot": [1]})
	_check(broken.health >= 1.0 and broken.foot == GameState.START and broken.weapon().is_empty(), "坏掉的存档不会崩溃")


## 比较两份存档，小数允许有极小误差。
static func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(key: Variant) -> bool: return b.has(key) and _same(a[key], b[key]))
	if a is Array and b is Array:
		if a.size() == 4 and a.all(func(value: Variant) -> bool: return value is float) and Quaternion(a[0], a[1], a[2], a[3]).is_normalized():
			# 四元数整体取反还是同一个朝向。
			return absf(absf(Quaternion(a[0], a[1], a[2], a[3]).dot(Quaternion(b[0], b[1], b[2], b[3]))) - 1.0) < 0.0001
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _same(a[i], b[i]))
	if a is float and b is float:
		return absf(a - b) < 0.0001
	return a == b


func _test_flow_rejects_illegal_switches() -> void:
	var flow := GameFlow.new()
	_check(flow.is_on_foot() and not flow.try_go(GameFlow.State.CRUISING) and not flow.try_go(GameFlow.State.GUNNING), "人在外面不能巡航、不能上炮台")
	_check(flow.try_go(GameFlow.State.BUILDING) and not flow.try_go(GameFlow.State.DRIVING) and flow.try_finish_building() and flow.is_on_foot(), "在修车铺里打开合成炉，关掉还在外面")
	_check(flow.try_go(GameFlow.State.DRIVING) and flow.is_moving() and not flow.try_go(GameFlow.State.BUILDING), "开着车不能改造")
	_check(flow.try_go(GameFlow.State.EXPLORING) and flow.try_go(GameFlow.State.IN_CAR), "停车下来，再上车")
	_check(flow.try_go(GameFlow.State.CRUISING) and not flow.try_go(GameFlow.State.EXPLORING), "巡航中不能跳车")
	_check(flow.try_go(GameFlow.State.DRIVING) and flow.try_go(GameFlow.State.CRUISING) and flow.try_go(GameFlow.State.IN_CAR), "巡航和自己开能来回换")
	flow.try_go(GameFlow.State.BUILDING)
	_check(flow.try_finish_building() and flow.state == GameFlow.State.IN_CAR and not flow.try_finish_building(), "改造完回到车里")


func _test_materials() -> void:
	var build := _hut()
	var lost := build.gain({"scrap": 1000, "wood": 5})
	_check(build.materials["scrap"] == build.storage() and lost == {"scrap": 1000 - build.storage()}, "超过上限的部分带不走")
	var state := _settled()
	var first := state.salvage("sedan", 42)
	var second := _settled().salvage("sedan", 42)
	_check(first["comps"] == second["comps"] and first["supplies"] == second["supplies"], "同一件东西每次拆出的一样，读档刷不出更好的")
	_check(first["comps"].size() == 3 and state.bag == (["sedan"] as Array[String]), "拆汽车得到三件部件，剩下的壳背在身上")


## 垃圾、材料和成品的账要对得上。
func _test_factory() -> void:
	var state := _settled()
	var factory := state.factory
	_check(state.build.has("grinder"), "小屋里自带分解机")
	for prop: String in ["toilet", "fridge", "cones"]:
		state.salvage(prop, 1)
	_check(state.bag.size() == 3 and state.build.materials["plastic"] == 0, "拆下来先背着，不会凭空变成材料")
	_check(state.unload().size() == 3 and state.bag.is_empty() and factory.trunk_count() == 3, "倒进后备箱")
	var events: Array[Dictionary] = []
	for i in 40 * 30:
		events.append_array(factory.tick(FRAME, state))
	_check(events.size() == 3, "三件都分解完")
	_check(state.build.materials["scrap"] == 5 and state.build.materials["plastic"] == 7 and state.build.materials["cloth"] == 1, "分解出的材料和清单一致：%s" % state.build.materials)
	_check(factory.per_minute("plastic") > 0 and factory.totals["plastic"] == 7, "产量记得对")
	_check(factory.stall("grinder", state).begins_with("没有垃圾"), "没有垃圾会说明原因")

	for i in state.bag_size():
		_check(state.bag_problem("chair") == "", "背包还装得下")
		state.salvage("chair", 1)
	_check(state.bag_problem("chair") != "", "背包满了会提醒")
	for i in 100:
		factory.store("chair")
	_check(factory.trunk_count() == state.build.trunk() and state.unload().is_empty(), "后备箱有上限，装不下的留在背包里")

	state.lit.erase("lathe")
	_check(state.build.craft_problem("lathe").contains("车床"), "车床要先在解锁树上点亮：" + state.build.craft_problem("lathe"))
	state.lit["lathe"] = true
	factory.gain_experience(5000)
	_check(factory.level() == Factory.MAX_LEVEL and factory.experience_left() == 0, "工坊能升到满级")
	state.grow_car(4)
	_fill(state.build)
	_check(_place(state.build, "lathe"), "能造车床")
	_fill(state.build)
	state.build.materials["scrap"] = 150
	state.build.materials["plastic"] = 150
	state.build.materials["parts"] = 0
	_check(state.build.craft_problem("lathe").begins_with("已经有"), "每种机器只要一台")
	factory.trunk.clear()
	factory.jobs.clear()
	var scrap := state.build.materials["scrap"]
	var plastic := state.build.materials["plastic"]
	var parts := state.build.materials["parts"]
	factory.tick(100.5, state)
	_check(state.build.materials["parts"] == parts + 20 and state.build.materials["scrap"] == scrap - 33 and state.build.materials["plastic"] == plastic - 11,
		"车床一百秒做十份，手上还有一份在做：%s" % [[state.build.materials, scrap, plastic, parts]])
	factory.paused["lathe"] = true
	parts = state.build.materials["parts"]
	factory.tick(100.0, state)
	_check(state.build.materials["parts"] == parts, "停机后不再用材料")
	factory.paused.clear()
	factory.tick(3600.0, state)
	_check(state.build.materials["scrap"] >= Factory.RESERVE and state.build.materials["plastic"] >= Factory.RESERVE, "加工不会把原材料吃光")
	factory.paused.clear()
	_fill(state.build)
	_check(factory.upgrade("lathe") and is_equal_approx(factory.speed("lathe"), Factory.SPEED_STEP), "机器升级后更快")
	for id in Factory.MACHINES:
		factory.levels[id] = Factory.MAX_LEVEL - 1
		for material: String in factory.upgrade_cost(id):
			_check(factory.upgrade_cost(id)[material] <= state.build.storage(), "满级造价存得下 " + id)
	_check(state.build.placed[0].id == "grinder" and state.build.remove(0) and not factory.owns("grinder") and state.build.recycle_problem("facility:grinder") != "", "分解机能收回背包，不能拆成材料")
	_check(_place(state.build, "grinder") and factory.owns("grinder"), "再摆出来接着用")

	# 无人机按距离捡，不碰藏着装饰的。
	state.build.placed.append(state.build.suggest("drone"))
	factory.paused = {"grinder": true}
	factory.trunk.clear()
	factory.levels["drone"] = 1
	_check(factory.stall("drone", state) == "停车后才能飞", "开在路上无人机不飞")
	var plan := ZonePlan.new(WorldMap.zone_index(0))
	state.scout = func() -> Array: return plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return not state.taken.has(spot.id))
	var found := factory.tick(27.0, state).filter(func(event: Dictionary) -> bool: return event["machine"] == "drone")
	_check(found.size() == 1 and state.taken.has(found[0]["spot"]) and factory.trunk_count() == 1, "无人机捡回一件")
	factory.catch_up(3600.0, state)
	var hidden := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return spot.hidden != "" and state.taken.has(spot.id))
	_check(factory.trunk_count() == state.build.trunk() and hidden.is_empty(), "离开一小时，无人机把后备箱装满就停")
	var taken := state.taken.size()
	for i in GameState.RESTOCK_NIGHTS:
		state.finish_night()
	_check(state.taken.size() < taken, "过几夜东西会重新出现")


## 锯木架和钻机：立在展开的营地里，只采车边真的树和矿，料直接进料堆。
## 伙伴：一人一张床，每天吃一份，没得吃慢一半，热饭只管当天，存得下来。
func _test_miasma() -> void:
	where = "毒雾："
	var state := GameState.new()
	state.build = _van()
	state.supplies["serum"] = 1
	var hold_breath := func(thick: float, in_car: bool, seconds: float) -> void:
		for i in roundi(seconds * 10.0):
			Miasma.breathe(state, thick, in_car, 0.1)
	hold_breath.call(0.14, false, 60.0)
	_check(state.infection == 0.0, "很淡的地方没事")
	hold_breath.call(1.0, false, 50.0)
	_check(is_equal_approx(state.infection, 50.0), "不戴面罩，最浓处一秒涨一点，现在 %.1f" % state.infection)
	state.infection = 0.0
	hold_breath.call(1.0, true, 40.0)
	_check(is_equal_approx(state.infection, 10.0), "车里漏进来四分之一")
	state.infection = 0.0
	state.worn["body"] = "riot_suit"
	state.armor["riot_suit"] = 3
	hold_breath.call(1.0, false, 10.0)
	_check(is_equal_approx(state.infection, 10.0), "护甲挡不住雾")
	state.infection = 0.0
	state.armor[Miasma.MASK] = 0
	Gear.wear(state, Miasma.MASK)
	hold_breath.call(1.0, false, Miasma.LAST * 0.95)
	_check(state.infection == 0.0 and state.canister < 0.06 and Miasma.strain(state, 1.0) > 0.8, "戴着面罩最浓处撑得住近两分半，快空时喘得厉害")
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(absf(again.canister - state.canister) < 0.001 and Miasma.has_mask_on(again), "罐子剩多少存得住")
	hold_breath.call(1.0, false, 25.0)
	_check(state.canister == 0.0 and state.infection > 8.0, "空了就和没戴一样")
	hold_breath.call(0.0, false, Miasma.AIR_FILL * 0.5)
	_check(absf(state.canister - 0.5) < 0.01, "离开雾 45 秒补满")
	state.build.placed.append(Placement.new(Miasma.FILTER, Vector3(0, 0, 1), 0.0))
	state.infection = 40.0
	hold_breath.call(1.0, true, 10.0)
	_check(is_equal_approx(state.canister, 1.0) and is_equal_approx(state.infection, 35.0), "装了过滤器的车里，雾里也能补罐子、退感染")
	hold_breath.call(1.0, true, 60.0)
	_check(is_equal_approx(state.infection, Miasma.CLEAN_TO), "退到 20 为止")
	state.is_zombie = true
	state.infection = 100.0
	hold_breath.call(1.0, false, 5.0)
	_check(state.infection == 100.0 and not Miasma.has_mask_on(state), "丧尸不怕雾")
	_check(CarBuild.new().craft_problem(Miasma.FILTER) != "", "没有船用滤网造不了过滤器")
	state.is_zombie = false
	for id: String in {"herb": 3, "glass": 1}:
		state.build.materials[id] = 5
	state.supplies["medkit"] = 0
	_check(state.make("herb_medkit") and state.supplies["medkit"] == 1 and state.build.materials["herb"] == 2, "三份药草做一个急救包")
	var old := state.to_dict()
	old.erase("canister")
	(old["car"]["materials"] as Dictionary).erase("herb")
	again = GameState.from_dict(_through_json(old))
	_check(again.canister == 1.0 and again.build.materials["herb"] == 0, "老存档照样读得进来")
	for lot in 3:
		var tree := ZonePlan.Spot.new()
		tree.prop = "fallen_trunk"
		tree.id = 900000 + lot
		_check(not state.flags.has("mire_road"), "三棵树没锯完，路不算通")
		state.take_spot(tree)
	_check(state.flags.has("mire_road") and state.taken[900000] == -1, "三棵都锯开，路就通了，不再长回来")


func _test_crew() -> void:
	where = "伙伴："
	var state := GameState.new()
	state.build = _van()
	var build := state.build
	build.placed.clear()
	_check(Crew.bed_problem(state) != "", "没有床不能上人")
	for i in 2:
		build.placed.append(Placement.new("bed", Vector3(i, 0, 1), 0.0))
	_check(Crew.bed_problem(state) == "", "两张床能多住一个")
	Crew.join(state, "xiaoman")
	_check(Crew.bed_problem(state) != "", "第二个人还要一张床")
	Crew.join(state, "dashan")
	build.placed.append(Placement.new("kitchen", Vector3(0, 0, 2), 0.0))
	state.supplies["food"] = 2
	state.food = 40.0
	var plain := state.max_health()
	var lines: Array[String] = []
	Crew.morning(state, lines)
	_check(state.supplies["food"] == 0 and state.food == 40.0 + Crew.HOT_MEAL, "两人吃两份，热饭加饱食")
	_check(state.hot_meal and state.max_health() == plain + Crew.HOT_HEALTH, "热饭加生命上限")
	var fast := Crew.pace(state, "dashan")
	Crew.morning(state, lines)
	_check(not state.hot_meal and state.max_health() == plain and is_equal_approx(Crew.pace(state, "dashan"), fast * Crew.HUNGRY), "没得吃，热饭没有加成，干活慢一半")
	Crew.knock_out(state, "dashan")
	_check(Crew.is_resting(state, "dashan"), "被扑倒要歇着")
	state.crew["dashan"]["load"] = {"wood": 12}
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check(back.crew.size() == 2 and back.crew["dashan"]["load"]["wood"] == 12 and Crew.is_resting(back, "dashan") and back.crew["xiaoman"].get("hungry", false), "存得下来 %s" % back.crew)
	state.clock.day += 1
	_check(not Crew.is_resting(state, "dashan"), "第二天就好了")
	Crew.join(state, "baizhi")
	state.supplies["food"] = 9
	state.supplies["serum"] = 1
	build.materials["herb"] = 10
	for i in 3:
		Crew.morning(state, lines)
	_check(state.supplies["serum"] == Crew.SERUM_KEEP and build.materials["herb"] == 10 - 2 * Crew.SERUM_HERBS, "白芷一天一支血清，存够就停")
	state.supplies["serum"] = 0
	state.supplies["food"] = 0
	Crew.morning(state, lines)
	_check(state.supplies["serum"] == 0, "饿着不做血清")
	state.infection = 60.0
	state.finish_night()
	_check(is_equal_approx(state.infection, 60.0 - 20.0 - Crew.NURSED), "她在车上，睡一觉多退感染：%.0f" % state.infection)


func _test_rigs() -> void:
	var state := GameState.new()
	state.build = _van()
	state.factory = Factory.new(state.build)
	var build := state.build
	var factory := state.factory
	for id: String in ["sawmill", "drill"]:
		build.lit.erase("lathe")
		_check(factory.craft_problem(id) == "先在“成长”里点亮“车床和弹药机”", "%s 要电动工具，也要车床：%s" % [id, factory.craft_problem(id)])
		build.lit["lathe"] = true
		_fill(build)
		_check(Factory.info(id)["cost"]["steel"] == {"sawmill": 10, "drill": 16}[id], "造价照写的来，不再乘")
		_check(factory.craft(id) and not factory.owns(id) and factory.kit(id) == "camp:" + id, "造好先在背包里")
		build.camp.put_usual(id)
		_check(factory.owns(id) and factory.kit(id) == "" and factory.craft_problem(id) == "已满级", "摆出来就能用，只造一台")
	_check(build.power_used() == 2, "各用 1 份电")
	var plan := ZonePlan.new(WorldMap.zone_index(0))
	plan.spots.clear()
	var add := func(prop: String, away: float) -> ZonePlan.Spot:
		var spot := ZonePlan.Spot.new()
		spot.id = 900 + plan.spots.size()
		spot.prop = prop
		spot.position = state.car_pose.origin + Vector3(away, 0, 0)
		plan.spots.append(spot)
		return spot
	var trees: Array = [add.call("tree", 8.0), add.call("pine", 12.0), add.call("tree", 21.0)]
	var far: ZonePlan.Spot = add.call("tree", Factory.DIG_REACH + 1.0)
	var kept: ZonePlan.Spot = add.call("pine", 5.0)
	kept.fixed = true
	var iron: ZonePlan.Spot = add.call("vein_iron", 9.0)
	var car: ZonePlan.Spot = add.call("sedan", 6.0)
	for material in build.materials:
		build.materials[material] = 20
	state.fuel = 20
	state.clock.hour = 10.0
	_check(factory.stall("sawmill", state) == "停好车、展开营地才干活", "开在路上不干活")
	state.scout = func() -> Array: return plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return not state.taken.has(spot.id))
	_check(factory.stall("sawmill", state) != "", "营地没展开也不干活")
	state.camp_out = true
	_check(factory.stall("sawmill", state) == "" and factory.stall("drill", state) == "", "展开就开工")
	state.clock.hour = 23.0
	_check(factory.stall("sawmill", state) == "天黑了，先停着", "夜里停")
	state.clock.hour = 10.0
	state.cut[trees[1].id] = 0.5
	factory.tick(2.0, state)
	var first := factory.tick(39.0, state)
	_check(first.size() == 1 and first[0]["spot"] == trees[0].id and build.materials["wood"] == 26, "四十秒放倒最近的一棵：%s" % [first])
	factory.tick(20.0, state)
	_check(state.taken.has(iron.id) and state.fuel == 19 and build.materials["scrap"] == 30, "一分钟敲一块矿，烧 1 份油")
	factory.tick(20.0, state)
	_check(state.taken.has(trees[1].id) and build.materials["wood"] == 30, "被人砍掉一半的只给剩下一半：%d" % build.materials["wood"])
	build.materials["wood"] = roundi(build.storage() * Factory.DIG_STOP)
	factory.jobs.clear()
	_check(factory.stall("sawmill", state) == "料堆够满了，树先留着", "木头到八成就停：" + factory.stall("sawmill", state))
	build.materials["wood"] = 20
	_check(factory.stall("drill", state) == "附近的矿挖完了，换个地方停", "矿挖完了说一声")
	add.call("vein_stone", 7.0)
	state.fuel = Factory.FUEL_RESERVE
	_check(factory.stall("drill", state).begins_with("燃油留底"), "给车留够油")
	state.clock.hour = 23.0
	var made := factory.catch_up(4.0 * 3600.0, state)
	_check(made.get("wood", 0) == 6 and state.taken.has(trees[2].id) and factory.stall("sawmill", state) == "天黑了，先停着", "离开四小时，把够得着的采完：%s" % [made])
	_check(not state.taken.has(far.id) and not state.taken.has(kept.id) and not state.taken.has(car.id), "太远的、开局要用的、不是树的都不碰")
	_check(factory.upgrade_problem("sawmill") == "" or factory.upgrade_problem("sawmill").begins_with("还缺"), "能在工坊里升级")
	var again := CarBuild.from_dict(build.to_dict())
	_check(again.camp.has("sawmill") and again.camp.has("drill") and again.levels["drill"] == 1, "读档后还立着")


func _test_orders() -> void:
	var state := _settled()
	var factory := state.factory
	_check(factory.order_problem(0, state) != "" and not factory.deliver(0, state), "东西不够不能交")
	var ammo := state.supplies["ammo"]
	state.build.materials["scrap"] = 10
	_check(factory.deliver(0, state) and state.build.materials["scrap"] == 2 and state.supplies["ammo"] == ammo + 20 and factory.experience == 20, "交货得到报酬和经验")
	_check(factory.order_problem(0, state).begins_with("下一张"), "交完等下一张")
	factory.tick(30.0, state)
	_check(factory.orders[0].has("wants"), "新订单来了")
	# 每个等级要的东西都存得下，也造得出来。
	var broken: Array[String] = []
	for workshop in range(1, Factory.MAX_LEVEL + 1):
		state.build.workshop = workshop
		for i in 200:
			var order := factory._new_order()
			for id: String in order["wants"]:
				if order["wants"][id] <= 0 or Catalog.MATERIALS.has(id) and order["wants"][id] > state.build.storage() \
						or id == "fuel" and order["wants"][id] > state.build.tank():
					broken.append("%d 级 %s %d" % [workshop, id, order["wants"][id]])
	_check(broken.is_empty(), "订单要的都存得下：%s" % [broken.slice(0, 5)])
	var again := GameState.from_dict(_through_json(state.to_dict()))
	_check(_same(_through_json(again.factory.to_dict()), _through_json(factory.to_dict())), "订单读档后一致")
	var damaged := GameState.from_dict({"factory": {"orders": [3, {"wants": {"没有": 1}}], "trunk": {"没有": 2}, "jobs": {"grinder": {"need": 1, "item": "没有"}}, "levels": 3}, "step": 4.0})
	damaged.factory.tick(1.0, damaged)
	_check(damaged.factory.orders[1].has("wants") and damaged.factory.trunk.is_empty() and damaged.factory.jobs.is_empty(), "坏订单换成新的")
	_check(Quests.step(damaged)["id"] == "radio", "认不出的任务从头开始")


func _test_upgrades() -> void:
	var build := _hut()
	build.materials["wood"] = 0
	build.materials["scrap"] = 0
	_check(not build.upgrade("walls") and build.levels["walls"] == 0, "没材料不能升级")
	_fill(build)
	_check(build.upgrade("walls") and build.materials["wood"] == build.storage() - Catalog.TRACKS["walls"]["levels"][0]["cost"]["wood"], "升级扣材料")
	build = _van()
	_fill(build)

	_check(_mount(build, "roof_box") and build.mounted["roof1"] == "roof_box", "挂件装到第一个空位")
	_fill(build)
	_mount(build, "roof_box")
	_mount(build, "roof_box")
	_check(build.storage() == Catalog.BASE_STORAGE + 120, "三个储物箱上限加 120")
	_check(build.unmount("roof2") and build.storage() == Catalog.BASE_STORAGE + 80, "拆下后上限恢复")

	# 七种机器都装上以后还放得下一张床。
	build = _van()
	build.workshop = Factory.MAX_LEVEL
	_place(build, "grinder")
	for id: String in Factory.MACHINES:
		if not build.has(id) and not Factory.is_rig(id):
			_fill(build)
			build.placed.append(build.suggest(id))
	_fill(build)
	_check(_is_sound(build) and _place(build, "bed"), "机器装满还能放床")

	# 供电：基础 5，小风车 +2，用掉 7 以后不能拆小风车，也不能再加用电的东西。
	build = _van()
	_fill(build)
	_mount(build, "wind")
	for i in 7:
		_fill(build)
		_place(build, "lamp")
	_check(build.comfort() == 3, "同样的东西只算一次温馨度")
	_check(build.power_used() == 7 and build.power_supply() == 7, "用电合计正确")
	_fill(build)
	_check(build.craft("lamp") and build.carry_problem("lamp").begins_with("供电不够") and not _place(build, "lamp"), "超载时能造，摆不出来")
	_check(not build.unmount("roof1"), "会导致断电时不让拆")
	build.remove(0)
	build.remove(0)
	_check(build.unmount("roof1"), "拆掉用电的东西后就能拆")


func _test_placement_rules() -> void:
	var build := _van()
	_fill(build)
	_check(_put(build, "bed", Vector3(-0.5, 0, 2.9), 0), "床能放在车尾")
	_check(build.place_problem("table", Vector3(-0.4, 0, 3.0), 0) == "和床撞上了", "不能重叠")
	_check(build.place_problem("table", Vector3(1.0, 0, 1.0), 0) != "", "不能超出车厢")
	_check(build.place_problem("table", Vector3(0.0, 0.5, 1.0), 0) != "", "家具不能悬在半空")
	_check(_put(build, "table", Vector3(0.5, 0, 1.0), 45), "转四十五度也能放")
	_check(build.place_problem("chair", Vector3(0.10, 0, 1.36), 0) == "", "转过的家具按真正的外形算，旁边还能塞把椅子")
	# 桌上放台灯，搬桌子时台灯跟着走，收桌子时一起收。
	var lamp := build.suggest("desk_lamp")
	_fill(build)
	_check(is_equal_approx(lamp.at.y, 0.725) and _put(build, "desk_lamp", lamp.at, lamp.turn), "小东西优先摆到桌上")
	var offset := lamp.at - build.placed[1].at
	_check(build.move(1, Vector3(0.6, 0, 0.6), 45) and build.placed[2].at.is_equal_approx(Vector3(0.6, 0, 0.6) + offset), "搬桌子时台灯跟着走")
	_check(build.move_problem(1, Vector3(-0.5, 0, 2.9), 0) != "", "搬到床上不行")
	var wood := build.materials["wood"]
	_check(build.remove(1) and build.placed.size() == 1 and build.materials["wood"] == wood and build.found == ({"table": 1, "desk_lamp": 1} as Dictionary[String, int]), "收桌子时台灯一起收回背包")
	_check(build.recycle("facility:table") and build.materials["wood"] == wood + Catalog.FACILITIES["table"]["cost"]["wood"] and not build.found.has("table"), "不要了能拆成材料，全额退")
	_check(build.move(0, Vector3(0.5, 0, 2.9), 180), "搬动时不和自己冲突")
	# 挂墙、吊顶、铺地。
	_check(build.place_problem("clock", Vector3(0, 1.3, 1), 0) == "要挂在墙上" and build.place_problem("clock", Vector3(-1, 1.3, 1), 90) != "", "钟只能贴着墙挂")
	_check(_put(build, "clock", Vector3(-1, 1.3, 1), 0) and build.wall_of(build.placed[-1]) == "left", "钟能挂在左墙")
	_check(_put(build, "pendant", Vector3(0, 2.0, 1), 0) and build.place_problem("pendant", Vector3(0, 1.5, 2), 0) != "", "灯要吊在车顶")
	_check(_put(build, "long_rug", Vector3(0.4, 0, 2.5), 0), "地毯能铺在床下面")
	_check(not build.place("bear", Vector3(-0.5, 0, 0.5), 0) and build.craft_problem("bear") != "", "没捡到的装饰不能放，也造不了")
	build.gain_found("bear")
	_check(_put(build, "bear", Vector3(-0.5, 0, 0.5), 0) and not build.found.has("bear"), "捡到后能放")
	# 每一样东西在每辆车里都有推荐的位置，朝向和墙对得上。
	for body: String in Catalog.BODIES:
		for id in Catalog.FACILITIES:
			var empty := _hut()
			empty.body = body
			var spot := empty.suggest(id)
			_check(empty.place_problem(id, spot.at, spot.turn) == "", "%s里放得下%s" % [Catalog.BODIES[body]["name"], Catalog.FACILITIES[id]["name"]])


## 随机乱点一万次，规则始终成立，读档后完全一致。
## 快捷栏：新东西自己进空格，拿掉的不会自己回来，武器少了一把也不会错位，存得住。
func _test_quick_bar() -> void:
	var state := GameState.new()
	var bar := state.quick
	for i in 6:
		var made := Weapon.new()
		made.ids.assign(["pipe"])
		state.gain_weapon(made)
	state.supplies["serum"] = 0
	bar.refresh(state)
	_check(range(8).map(func(i: int) -> String: return bar.key(state, i)) == ["weapon:0", "weapon:1", "", "", "", "", "supply:medkit", "supply:food"], "第一排放两把武器、急救包和食物，中间四格留给工具")
	_check(range(8, 12).map(func(i: int) -> String: return bar.key(state, i)) == ["weapon:2", "weapon:3", "weapon:4", "weapon:5"], "多的武器去第二排")
	bar.put(state, 12, "weapon:4")
	bar.put(state, 0, "weapon:4")
	_check(bar.key(state, 0) == "weapon:4" and bar.key(state, 12) == "weapon:0", "挪到别的格子上，两格对调")
	var third := state.weapons[3]
	state.scrap_weapon(1)
	bar.refresh(state)
	_check(bar.key(state, 1) == "" and state.weapons[int(bar.key(state, 9).get_slice(":", 1))] == third and bar.key(state, 0) == "weapon:3", "拆了一把，别的格子还是原来那几把")
	bar.clear(state, 6)
	bar.refresh(state)
	_check(bar.find(state, "supply:medkit") == -1, "拿掉的不会自己回来")
	state.supplies["food"] = 0
	bar.refresh(state)
	_check(bar.key(state, 7) == "supply:food", "吃完了格子留着")
	# 做好等着摆的排队进来，摆出去就让位。
	for id: String in ["bench", "fire", "furnace"]:
		state.lit[Homestead.ITEMS[id]["node"]] = true
	state.build.homestead.place("bench", Vector3.ZERO, 0.0)
	bar._noted.clear()
	bar.refresh(state)
	var waiting := state.build.packed().keys()
	_check(bar.key(state, 5) == "kit:" + waiting[0] and QuickBar.count(state, bar.key(state, 5)) == 1, "做好的先进快捷栏：%s" % [waiting])
	state.supplies["serum"] = 1
	bar.refresh(state)
	_check(bar.find(state, "supply:serum") >= 0, "血清一定有格子")
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	again.quick.refresh(again)
	_check(range(QuickBar.SIZE).all(func(i: int) -> bool: return again.quick.key(again, i) == bar.key(state, i)), "存档以后还是这样排")
	var old := state.to_dict()
	old.erase("quick")
	again = GameState.from_dict(old)
	again.quick.refresh(again)
	_check(again.quick.key(again, 0) == "weapon:%d" % again.equipped and again.quick.find(again, "supply:food") == -1, "旧存档自己排好，手上那把在最左边")
	old["quick"] = {"slots": ["weapon:99", 3, "junk", "weapon:-1"], "noted": "坏的"}
	again = GameState.from_dict(old)
	again.quick.refresh(again)
	_check(again.quick.key(again, 0) == "weapon:%d" % again.equipped, "坏掉的快捷栏重新排")
	_check(not QuickBar.fits("junk:fridge") and not QuickBar.fits("supply:ammo") and QuickBar.fits("kit:home:bench"), "大件和子弹不能放")
	# 武器格满了，拿起不在栏里的那把：只顶自己排进来的，玩家亲手放的不动。
	state = GameState.new()
	bar = state.quick
	for i in 8:
		var made := Weapon.new()
		made.ids.assign(["pipe"])
		state.gain_weapon(made)
	bar.refresh(state)
	_check(bar.left_out, "武器放不下会记着提醒")
	state.take_up(1)
	_check(state.take_up(6) and not bar.left_out, "放不下的那把拿在手上就能进快捷栏")
	_check(bar.key(state, 0) == "weapon:0" and bar.key(state, 1) == "weapon:6" and bar.key(state, 12) == "weapon:1", "占刚才手上那把的格子，那把挪到第二排")
	bar.put(state, 1, "weapon:6")
	state.take_up(7)
	_check(bar.key(state, 1) == "weapon:6" and bar.key(state, 0) == "weapon:7", "刚才那把是亲手放的，就顶另一把")
	bar = GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict()))).quick
	_check(bar._mine.size() == 1 and bar._mine.has(bar._slots[1]), "哪格是亲手放的也存着")
	bar = state.quick
	for i in QuickBar.SIZE:
		if bar.key(state, i) == "":
			bar._slots[i] = "supply:serum"
		bar._mine[bar._slots[i]] = true
	bar._slots[0] = "supply:serum"
	var layout := func() -> Array: return range(QuickBar.SIZE).map(func(i: int) -> String: return bar.key(state, i))
	var full: Array = layout.call()
	state.equipped = 0
	_check(not state.take_up(7) and layout.call() == full and state.equipped == 7, "全是亲手放的就一格不动，由界面请玩家挑一格")
	bar.clear(state, 14)
	_check(state.take_up(7) and bar.key(state, 14) == "weapon:7", "有空格先用空格")
	state.scrap_weapon(7)
	bar.refresh(state)
	_check(bar.find(state, "weapon:%d" % state.equipped) >= 0, "手上那把拆了，换上来的那把也在栏里")
	_check(state.hold(1) and state.equipped == 1 and not state.hold(1) and not state.hold(50), "点哪把拿哪把")
	_test_quick_tools()


## 工具默认在第一排，借走格子的摆设让位，玩家亲手放的不动，旧存档里原来的东西也不动。
func _test_quick_tools() -> void:
	var state := GameState.new()
	var bar := state.quick
	state.lit["bench"] = true
	bar.refresh(state)
	_check(bar.key(state, 5) == "kit:home:bench", "工具没做出来以前，格子借给等着摆的")
	for id: String in Tech.TOOLS:
		for node: String in ["stone", "pick", "crowbar", "wrench"]:
			state.lit[node] = true
	bar.refresh(state)
	_check(range(2, 6).map(func(i: int) -> String: return bar.key(state, i)) == ["tool:axe", "tool:pick", "tool:crowbar", "tool:wrench"], "四件工具排在第一排中间：%s" % [bar.to_dict(state)["slots"]])
	_check(bar.find(state, "kit:home:bench") >= QuickBar.ROW, "让位的摆设去第二排接着等")
	bar.clear(state, 3)
	bar.refresh(state)
	_check(bar.find(state, "tool:pick") == -1 and state.has_tool("pick"), "拿掉的工具不自己回来，也没有丢")
	# 1.4.0 以前只有八格：四把武器、药、吃的、两件摆设。
	var old := GameState.new()
	for i in 4:
		var made := Weapon.new()
		made.ids.assign(["pipe"])
		old.gain_weapon(made)
	old.lit["stone"] = true
	old.lit["bench"] = true
	var saved := old.to_dict()
	saved["quick"] = {"slots": ["weapon:0", "weapon:1", "weapon:2", "weapon:3", "supply:medkit", "supply:food", "", ""], "noted": [], "mine": [0, 1, 2, 3]}
	old = GameState.from_dict(saved)
	old.quick.refresh(old)
	_check(range(6).map(func(i: int) -> String: return old.quick.key(old, i)) == saved["quick"]["slots"].slice(0, 6), "旧存档里原来的格子不动")
	_check(old.quick.find(old, "tool:axe") in [6, 7], "旧存档的斧头也在第一排")


func _test_random_building_never_breaks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var broken := 0
	for game in 10:
		var build := _hut()
		for step in 1000:
			_random_action(build, random)
			broken += int(not _is_sound(build))
		broken += int(not _same(_through_json(CarBuild.from_dict(_through_json(build.to_dict())).to_dict()), _through_json(build.to_dict())))
	_check(broken == 0, "随机改造一万步，没有出现重叠、超载或负数（异常 %d 次）" % broken)


func _random_action(build: CarBuild, random: RandomNumberGenerator) -> void:
	var facility: String = Catalog.FACILITIES.keys()[random.randi() % Catalog.FACILITIES.size()]
	var storey := random.randi() % build.storeys()
	var spot := Placement.new(facility, Vector3(0, build.room().size.y, 0), 0.0)
	if random.randf() < 0.2:
		spot = build.suggest(facility, storey)
	else:
		spot.at = Vector3(random.randf_range(-1.6, 1.6), spot.at.y if spot.on() == "ceiling" else 0.0, random.randf_range(-0.2, 7.0))
		spot.turn = random.randi() % 24 * 15.0
		if spot.on() == "small":
			spot.at.y = build.support_at(Vector2(spot.at.x, spot.at.z), {}, storey)
	match random.randi() % 10:
		0:
			build.gain(Props.ALL.values()[random.randi() % Props.ALL.size()]["cost"])
		1:
			build.upgrade(Catalog.TRACKS.keys()[random.randi() % Catalog.TRACKS.size()])
		2:
			_mount(build, Catalog.MOUNTS.keys()[random.randi() % Catalog.MOUNTS.size()])
		3:
			if not build.mounted.is_empty():
				build.unmount(build.mounted.keys()[random.randi() % build.mounted.size()])
		4:
			if Catalog.is_found_item(facility):
				build.gain_found(facility)
		5, 6:
			build.craft(facility)
			build.place(facility, spot.at, spot.turn, storey)
		7:
			if not build.placed.is_empty():
				var index := random.randi() % build.placed.size()
				if random.randf() < 0.3:
					build.remove(index)
				else:
					if build.placed[index].on() != spot.on():
						spot = build.suggest(build.placed[index].id, build.placed[index].storey)
					build.move(index, spot.at, spot.turn)
		8:
			if random.randf() < 0.1:
				if build.car_level < Catalog.CAR_LEVELS.size():
					_fund(build)
					build.raise()
		9:
			_weld_somewhere(build.welded, Components.ALL.keys()[random.randi() % Components.ALL.size()], random)


func _is_sound(build: CarBuild) -> bool:
	for material in build.materials:
		if build.materials[material] < 0:
			return false
	if build.power_used() > build.power_supply():
		return false
	for i in build.placed.size():
		if build.place_problem(build.placed[i].id, build.placed[i].at, build.placed[i].turn, {i: true}, build.placed[i].storey) != "":
			return false
	return true


## 背包里没有就先造一件，放到推荐的位置。
func _place(build: CarBuild, id: String) -> bool:
	var spot := build.suggest_anywhere(id)
	return _put(build, id, spot.at, spot.turn, spot.storey)


func _put(build: CarBuild, id: String, at: Vector3, turn: float, storey := 0) -> bool:
	return (build.found.get(id, 0) > 0 or build.craft(id)) and build.place(id, at, turn, storey)


## 直接装上一座一级炮台，不收材料。
func _arm(build: CarBuild, slot: String, id: String) -> void:
	build.mounted[slot] = id
	build.gun_levels[slot] = 1


## 背包里没有就先造一件，装到第一个空位上。
func _mount(build: CarBuild, id: String) -> bool:
	var free := build.open_slots(id)
	if build.best_kit(id) == "" and not free.is_empty():
		build.make_mount(id)
	return not free.is_empty() and build.fit(build.best_kit(id), free[0])


## 从修车铺出发由近到远一格格拆过去，顺便估一估每一步要玩多久。
## 能把树点满、换到最好的车、把车体全部升满、达到最高的家的等级，没有死路。
func _test_everything_can_be_built() -> void:
	var state := GameState.new()
	var home := WorldMap.LANDMARKS["bay"]
	var cells := range(WorldMap.count())
	cells.sort_custom(func(a: int, b: int) -> bool: return WorldMap.origin(a).distance_to(home) < WorldMap.origin(b).distance_to(home))
	var plans: Dictionary[int, ZonePlan] = {}
	var reached: Array[String] = []
	var spent := 0.0
	var done := {}
	var before := []
	for turn in cells.size() + 1:
		if state.lit.size() == Tech.NODES.size() and state.build.car_level == 7 and state.build.home_level() == Catalog.HOME_LEVELS.size() - 1 and state.parts.size() == Components.ALL.size():
			break
		# 工具换代以后，前面拆不动的地方再走一遍。
		var tools := [Tech.tier(state.lit), state.lit.has("wrench"), state.lit.has("cart")]
		var again := tools != before or turn == cells.size()
		before = tools
		for index: int in cells.slice(0 if again else turn, turn + 1):
			if not plans.has(index):
				plans[index] = ZonePlan.new(index)
			var plan := plans[index]
			for mark in plan.landmarks:
				if Catalog.FINDS.has(mark) and state.build.car_level > 0:
					state.flags[mark] = true
			for spot in plan.spots:
				if done.has(spot.id):
					continue
				var problem := state.bag_problem(spot.prop)
				if problem.begins_with("背满"):
					# 走回去倒一趟。
					spent += 20.0
					state.unload()
					if state.bag_used() > state.bag_size() / 2:
						# 料堆满了，用不上的就不要了。
						state.empty_bag()
				if state.bag_problem(spot.prop) != "":
					continue
				done[spot.id] = true
				var took := state.salvage_seconds(spot.prop) + 3.5
				spent += took
				state.salvage(spot.prop, spot.loot_seed, spot.hidden)
				state.factory.tick(took, state)
				_grow(state, reached, spent)
	print("自动拆了 %d 件，第几分钟达到：%s" % [state.salvaged, "，".join(reached)])
	print("还没点亮的：%s；还没升满的：%s" % [Tech.NODES.keys().filter(func(id: String) -> bool: return not state.lit.has(id)),
		Catalog.TRACKS.keys().filter(func(track: String) -> bool: return not state.build.next_level(track).is_empty())])
	var build := state.build
	_check(state.lit.size() == Tech.NODES.keys().filter(Tech.is_open_now).size(), "解锁树能点满")
	_check(build.car_level == 7 and build.home_level() == Catalog.HOME_LEVELS.size() - 1, "车能升到 7 级，家能到顶级")
	# 东西会重新长出来，材料总能再攒；只要仓库存得下，就没有死路。
	for i in 12:
		for material in Catalog.MATERIALS:
			build.materials[material] = maxi(build.materials[material], build.storage())
		_build_what_we_can(build)
		_invest(state)
		state.gain_part("plank", 2)
		state.gain_part("sheet")
	_check(Catalog.TRACKS.keys().all(func(track: String) -> bool: return build.next_level(track).is_empty()), "车体能全部升满：%s" % build.levels)
	_check(state.parts.size() == Components.ALL.size(), "每种部件都能拆到，缺 %s" % [
		Components.ALL.keys().filter(func(id: String) -> bool: return not state.parts.has(id))])


## 手上的东西能用就用掉：装车、点树、造机器、换车。
func _grow(state: GameState, reached: Array[String], spent: float) -> void:
	var note := func(what: String) -> void: reached.append("%s %d" % [what, roundi(spent / 60.0)])
	if state.next_car_part() != "":
		state.fit_car_part(state.next_car_part())
		if state.build.stage != CarBuild.Stage.PARTS:
			note.call("骨架车")
	if state.salvaged % 4 == 0:
		if state.bag.size() > 3 and not state.build.is_home():
			spent += 5.0
		state.unload()
		for id in Tech.NODES:
			if not Tech.reachable(state).has(id) or id in ["pack", "train", "kitchen", "solar"] and not state.build.is_home():
				continue
			Tech.invest(state, id)
			if state.lit.has(id):
				note.call(Tech.title(id))
				for item in state.build.homestead.packed(state.lit):
					state.build.homestead.put_back(item)
		if state.build.car_level == 1:
			Garage.invest(state)
			if state.build.is_home() and not state.build.has("grinder"):
				_place(state.build, "grinder")
			if state.build.is_home():
				note.call("小屋")
	if state.build.is_home() and state.salvaged % 30 == 0:
		_run_workshop(state)
		_invest(state, note)
		_build_what_we_can(state.build)


## 多的材料往下一级车里投，留够造别的东西的。拖车是任务给的，到 5 级就算有了。
func _invest(state: GameState, note := Callable()) -> void:
	var level := state.build.car_level
	Garage.invest(state)
	if state.build.car_level > level and note.is_valid():
		note.call(Catalog.CAR_LEVELS[level]["name"])
	if state.build.car_level >= 5:
		state.build.levels["trailer"] = maxi(2, state.build.levels["trailer"])
		Garage.invest_wagon(state)


## 能造的机器都造上，订单能交就交。
func _run_workshop(state: GameState) -> void:
	for id in Factory.MACHINES:
		# 先攒车，再把多的投进机器。
		if state.build.body == "taxi" and id != "lathe":
			continue
		if state.build.body != "fire" and id in ["press", "refinery", "lab", "drone"]:
			continue
		if Factory.is_rig(id) and not state.factory.owns(id):
			if state.factory.craft(id):
				state.build.camp.put_usual(id)
		elif not state.factory.owns(id):
			_place(state.build, id)
		elif state.factory.levels[id] < (5 if state.build.body == "fire" else 3 if id == "grinder" else 2):
			state.factory.upgrade(id)
	for i in Factory.ORDER_SLOTS:
		if state.build.body == "fire" or state.factory.level() < 3:
			state.factory.deliver(i, state)


func _build_what_we_can(build: CarBuild) -> void:
	for track: String in ["walls", "floor", "battery", "engine", "suspension", "armor", "fence", "campfire", "spikes", "lift", "posts", "beacon"]:
		var next := build.next_level(track)
		if next.get("project", false):
			build.invest("track:" + track, next, {})
		build.upgrade(track)
	for id: String in ["awning", "antenna", "barrel", "solar", "lights"]:
		if build.slots_with(id).is_empty():
			_mount(build, id)
	# 床占 8 格，最后再看放不放得下。
	var wanted: Array = Catalog.FACILITIES.keys().filter(func(id: String) -> bool:
		return Catalog.FACILITIES[id].has("comfort") and id != "bed")
	for id: String in wanted + ["bed"]:
		var owned := build.placed.any(func(item: Placement) -> bool: return item.id == id)
		if not owned and (build.found.get(id, 0) > 0 or build.craft_problem(id) == ""):
			_place(build, id)


## 0.9.0 的存档版本是 2：当作没有，从头开始；画质设置还认。
func _test_old_save() -> void:
	var file := SaveFile.new(TEST_SAVE)
	file.erase()
	var old := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	old.store_string(JSON.stringify({"version": 2, "car": {"body": "van"}, "nights": 9, "quality": "low"}))
	old.close()
	_check(file.read().is_empty() and file.read(2).get("quality") == "low", "旧版存档不读进新玩法，设置照用")
	var state := GameState.from_dict(file.read())
	_check(state.build.stage == CarBuild.Stage.PARTS and state.nights == 0, "从两手空空开始")
	file.erase()


func _test_save_round_trip() -> void:
	var build := _van(true)
	_fill(build)
	for id: String in ["bed", "neon", "bear", "clock", "pendant", "round_rug", "table", "candle"]:
		_fill(build)
		if Catalog.is_found_item(id):
			build.gain_found(id)
		_check(_place(build, id), "放得下 " + id)
	build.gain_found("bear")
	build.placed[-1].off = true
	build.wallpaper = 3
	build.flooring = 2
	_fill(build)
	_mount(build, "awning")
	build.upgrade("armor")
	build.next_paint()
	var file := SaveFile.new(TEST_SAVE)
	file.erase()
	_check(file.read().is_empty(), "没有存档时从头开始")
	_check(file.write({"car": build.to_dict()}), "能写存档")
	_check(_same(_through_json(CarBuild.from_dict(file.read()["car"]).to_dict()), _through_json(build.to_dict())), "读档后车完全一致")


func _test_damaged_saves() -> void:
	var file := SaveFile.new(TEST_SAVE)
	file.erase()
	file.write({"mark": 1})
	file.write({"mark": 2})
	var broken := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	broken.store_string('{"mark": 2, "ver')
	broken.close()
	_check(file.read().get("mark") == 1.0, "存档写坏时用上一份")
	file.erase()

	var build := CarBuild.from_dict({"body": "van", "stage": 2, "lit": ["grinder", "不存在"], "fitted": 5,
		"materials": "坏数据", "levels": {"armor": 99, "不存在": 3}, "paint": -1,
		"mounted": {"nose": "solar", "roof1": "不存在", "roof4": "solar", "gun1": "turret"},
		"placed": [{"id": "不存在"}, 5, {"id": "table", "at": [0, 0, 1], "turn": 0}, {"id": "sofa", "x": 0, "y": 0}],
	})
	_check(build.levels["armor"] == 3 and build.mounted == ({"gun1": "turret"} as Dictionary[String, String]) and build.gun_levels == ({"gun1": 1} as Dictionary[String, int]), "认不出的内容跳过，不影响其他部分")
	_check(build.placed.size() == 1 and build.found == ({"grinder": 1} as Dictionary[String, int]) and _is_sound(build), "没写位置的家具跳过，分解机总会有一台等着摆")
	build = CarBuild.from_dict({"body": "taxi", "wallpaper": 0, "placed": [
		{"id": "sofa", "at": [0, 0, 1], "turn": 0}, {"id": "table", "at": [0, 0, 1], "turn": 0}, {"id": "bed", "at": "坏"}]})
	_check(build.has("sofa") and not build.has("table") and build.found == ({"table": 1} as Dictionary[String, int]), "叠在一起的收回背包")


## 一下子把下一级车要的东西投满。
func _fund(build: CarBuild) -> void:
	var next := build.next_car()
	build.invested[build.car_project()] = next["cost"].merged(next.get("comps", {}))


func _van(with_grinder := false) -> CarBuild:
	var build := _hut()
	_fill(build)
	build.grow_to(4)
	# 大多数测试只看摆放和用电，先把自带的分解机拿走。
	if not with_grinder:
		build.placed.clear()
		build.found.clear()
	return build


## 每种材料装满。
func _fill(build: CarBuild) -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = Catalog.BASE_STORAGE


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


## 住进小屋、树全点亮、料堆是空的，中后期的规则从这里测起。
func _settled() -> GameState:
	var state := GameState.new()
	state.build = _hut()
	state.factory = Factory.new(state.build)
	state.car_health = state.build.durability()
	return state


func _hut() -> CarBuild:
	var build := CarBuild.new()
	for id in Tech.CAR_PARTS:
		build.fitted[id] = true
	for id in Tech.NODES:
		build.lit[id] = true
	build.stage = CarBuild.Stage.HOME
	for id in Catalog.FINDS:
		build.flags[id] = true
	build.on_tech()
	_place(build, "grinder")
	_arm(build, "gun1", "turret")
	return build


## 第一座炮台带一箱弹药，只送一次；老存档里早就有炮台的不补。
func _test_first_ammo() -> void:
	var state := GameState.new()
	state.build = _hut()
	state.build.mounted.clear()
	state.build.kits.clear()
	state.supplies["ammo"] = 0
	_fill(state.build)
	_check(state.make_mount("turret") == GameState.FIRST_AMMO and state.supplies["ammo"] == GameState.FIRST_AMMO, "第一座炮台送弹药")
	state.build.kits.clear()
	_fill(state.build)
	_check(state.make_mount("turret") == 0 and state.supplies["ammo"] == GameState.FIRST_AMMO, "拆掉重做也不再送")
	var old := GameState.new()
	old.build = _hut()
	_fill(old.build)
	_check(not old.build.armed_slots().is_empty() and old.make_mount("turret") == 0, "已经有炮台的旧存档不补")
