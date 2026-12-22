extends "res://tests/test_case.gd"
## 只测规则，不加载画面。


func run() -> void:
	_test_flow_rejects_illegal_switches()
	_test_clock()
	_test_hero()
	_test_foes()
	_test_cruise_distance_is_frame_rate_independent()
	_test_road_has_no_gaps()
	_test_zones_are_playable()
	_test_catalog_is_complete()
	_test_materials()
	_test_factory()
	_test_orders()
	_test_driving_road()
	_test_upgrades()
	_test_placement_rules()
	_test_bodies()
	_test_guns()
	_test_camp()
	_test_storeys()
	_test_synthesis()
	_test_assembly()
	_test_weapons()
	_test_random_building_never_breaks()
	_test_everything_can_be_built()
	_test_infection()
	_test_story_order()
	_test_save_round_trip()
	_test_whole_game_save()
	_test_damaged_saves()
	_test_old_layout()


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
	_check(hero.upgrade("body") and state.max_health() == 112.0 and hero.total_level() == 2, "三颗白晶升一级体质，生命上限 +12")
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
				_check(Foes.ALL.has(kind), "认得出 " + kind)
				seen[kind] = true
	_check(seen.size() == Foes.ALL.size(), "十种丧尸都会来：%s" % [seen.keys()])
	_check(not "riot" in Foes.wave(0, 0, 60, false) and Foes.toughness(5) > Foes.toughness(1), "头一夜没有防暴尸，往后越来越硬")
	var state := GameState.new()
	var first := state.night_waves()
	state.nights = 6
	var later := state.night_waves()
	_check(later[0] > first[0], "一夜比一夜多")
	state.wreck_car()
	_check(state.night_waves()[0] < later[0] and state.beaten == 1, "没守住的话，下一夜会少来一些")


## 每个区域：东西不重叠、不占车位，任务地点和绝大多数东西都走得到。
func _test_zones_are_playable() -> void:
	for zone in ZonePlan.ZONES.size():
		var plan := ZonePlan.new(zone)
		var name: String = ZonePlan.ZONES[zone]["name"]
		var overlaps := 0
		var stuck: Array[String] = []
		var grid := WalkGrid.new()
		for wall in plan.walls:
			if wall.box.position.y < 1.5:
				grid.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
		for i in plan.spots.size():
			var spot := plan.spots[i]
			if not Props.ALL[spot.prop].get("walk", false):
				grid.block(spot.foot(), 1)
			for j in range(i + 1, plan.spots.size()):
				overlaps += int(plan.spots[j].foot().grow(-0.05).intersects(spot.foot()))
			overlaps += int(spot.foot().intersects(ZonePlan.PARKING))
		for spot in plan.spots:
			var path := grid.path(Vector3(3, 0, 0), spot.position)
			var edge := Vector2(spot.position.x, spot.position.z).clamp(spot.foot().position, spot.foot().end)
			if path.is_empty() or path[-1].distance_to(path[-1].clamp(spot.foot().position, spot.foot().end)) > World.REACH:
				stuck.append("%s %s" % [spot.prop, edge])
		_check(overlaps == 0, "%s的东西不重叠，也不占车位（%d 处）" % [name, overlaps])
		_check(stuck.is_empty(), "%s的东西都走得到：%s" % [name, stuck])
		_check(plan.spots.size() > 150 and plan.foes.size() > 8, "%s够热闹" % name)
		for landmark in plan.landmarks:
			var path := grid.path(Vector3(3, 0, 0), plan.landmarks[landmark])
			var at := Vector2(plan.landmarks[landmark].x, plan.landmarks[landmark].z)
			_check(path.size() > 0 and path[-1].distance_to(at) < 1.6, "%s的任务地点走得到：%s" % [name, landmark])
	var again := ZonePlan.new(0)
	_check(again.spots[50].position == ZonePlan.new(0).spots[50].position, "同一个区域每次都一样")


## 清单里每样东西都有外形、造价合理、编号认得出来。
func _test_catalog_is_complete() -> void:
	var problems: Array[String] = []
	var costs: Array[Dictionary] = []
	for track in Catalog.TRACKS:
		for level: Dictionary in Catalog.TRACKS[track]["levels"]:
			_check_project(level, costs, problems)
	for id in Catalog.BODIES:
		_check_project(Catalog.BODIES[id], costs, problems)
	for id in GameState.RECIPES:
		costs.append(GameState.RECIPES[id]["cost"])
	for id in Catalog.MOUNTS:
		costs.append(Catalog.MOUNTS[id]["cost"])
		if PartModels.mount_parts(id).is_empty():
			problems.append("挂件没有外形 " + id)
	for id in Catalog.FACILITIES:
		if not PartModels.FACILITIES.has(id):
			problems.append("设施没有外形 " + id)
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
	for zone in ZonePlan.ZONES.size():
		for spot in ZonePlan.new(zone).spots:
			if not Props.ALL.has(spot.prop):
				problems.append("区域里有没定义的物件 " + spot.prop)
			if spot.hidden != "":
				hidden[spot.hidden] = true
	_check(problems.is_empty(), "清单完整：%s" % [problems])
	_check(hidden.size() == Catalog.FACILITIES.keys().filter(Catalog.is_found_item).size(), "每件装饰都藏在某个物件里")
	var sheet: Texture2D = load(Icons.SHEET)
	_check(sheet.get_height() == Icons.rows() * Icons.SIZE and Icons.order().size() == 225,
		"图标集和清单对得上（加了东西要重新运行 tools/render_icons.gd）")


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
	var state := GameState.new()
	_fill(state.build)
	_check(_place(state.build, "sofa") and _place(state.build, "locker"), "出租车里也能摆家具，高的矮的都行")
	_fill(state.build)
	state.build.mount("roof_box")
	state.build.mount("scatter")
	_fill(state.build)
	state.build.upgrade_gun("gun1")
	state.build.welded.add("car_door", -1, Transform3D.IDENTITY)
	var before := state.build.materials.duplicate()
	_check(state.build.body_problem("fire") != "", "消防车要先把家升级")
	# 换车是大工程：有多少投多少，投满了才能换。
	state.parts = {"tire": 3, "engine": 1, "duck": 2}
	var put := state.build.invest("body:van", Catalog.BODIES["van"], state.parts)
	var progress := state.build.project_progress("body:van", Catalog.BODIES["van"])
	_check(put["tire"] == 3 and state.parts == ({"duck": 2} as Dictionary[String, int]) and progress > 0.3 and progress < 1.0 \
		and state.build.materials["scrap"] == before["scrap"] - put["scrap"], "材料和部件都投得进去：%.2f" % progress)
	state.change_body("van")
	_check(state.build.body == "taxi" and state.build.body_problem("van").begins_with("还差"), "没投满换不了：" + state.build.body_problem("van"))
	before = state.build.materials.duplicate()
	_fund(state.build, "van")
	state.change_body("van")
	_check(state.build.body == "van" and state.build.placed.size() == 3 and state.build.has("grinder") and state.build.mounted == ({"gun1": "turret", "gun2": "scatter"} as Dictionary[String, String]) \
		and state.build.gun_levels["gun1"] == 2, "换车后家具和炮台跟着搬过去")
	_check(_is_sound(state.build), "搬过去的家具都摆得好好的")
	_check(state.parts.get("car_door", 0) == 1, "焊的部件退回包里")
	var scrap: int = before["scrap"] + Catalog.MOUNTS["roof_box"]["cost"]["scrap"]
	_check(state.build.materials["scrap"] == scrap, "挂件的材料全额退回，投过的不再扣第二次")
	_check(not state.build.invested.has("body:van"), "工程做完就清掉")


## 炮台有专门的炮位，开局就送一座，能一级级升，拆下全额退。
func _test_guns() -> void:
	var build := CarBuild.new()
	_check(build.mounted == ({"gun1": "turret"} as Dictionary[String, String]) and build.gun_levels["gun1"] == 1, "开局车顶就有机枪塔")
	_fill(build)
	_check(build.mount("roof_box") and build.mounted["roof1"] == "roof_box", "炮台不和行李抢车顶")
	var before := build.materials.duplicate()
	var weak := build.gun_damage("gun1")
	while build.gun_problem("gun1") != "已满级":
		for material in Catalog.MATERIALS:
			build.materials[material] = 999
		_check(build.upgrade_gun("gun1"), "能升级炮台")
	_check(build.gun_levels["gun1"] == 5 and build.gun_damage("gun1") > weak * 4.0, "满级比一级狠得多")
	for material in Catalog.MATERIALS:
		build.materials[material] = 0
	_check(build.unmount("gun1") and build.materials["scrap"] == 24 + 20 + 34 + 48 + 68, "拆下退回升级用的材料")
	build.materials = before
	_check(build.armed_slots().is_empty() and build.custom_slot() == "", "拆下以后炮位空出来")
	_fill(build)
	build.mount("scatter")
	_fill(build)
	build.mount("turret")
	_fill(build)
	_check(build.mount_problem("flamer").begins_with("没有空位") and build.custom_slot() == "gun2", "出租车只有两个炮位")
	build.upgrade("posts")
	_fill(build)
	_check(build.mount("flamer") and build.mounted["post1"] == "flamer", "落地炮架多一个炮位")
	_fill(build)
	build.upgrade_gun("gun2")
	var again := CarBuild.from_dict(JSON.parse_string(JSON.stringify(build.to_dict())))
	_check(again.mounted == build.mounted and again.gun_levels == build.gun_levels, "炮台存得住")
	# 0.6.0 的存档里机枪塔占着车顶。
	var old := build.to_dict()
	old.erase("guns")
	old["mounted"] = {"roof1": "turret", "nose": "ram"}
	again = CarBuild.from_dict(JSON.parse_string(JSON.stringify(old)))
	_check(again.mounted == ({"gun1": "turret", "nose": "ram"} as Dictionary[String, String]), "老存档的机枪塔搬到炮位上")
	old["mounted"] = {}
	_check(CarBuild.from_dict(old).armed_slots() == (["gun1"] as Array[String]), "老存档没有炮台就送一座")


## 车外营地：护栏围成一圈不留缝，啃坏了能修，天亮全好。
func _test_camp() -> void:
	var state := GameState.new()
	_check(not state.build.has_camp(), "开局没有营地")
	_fill(state.build)
	_check(state.build.upgrade("fence") and state.build.has_camp() and state.build.camp_value("fence", "health") > 100.0, "能造护栏")
	for body in Catalog.BODIES:
		for lifted: bool in [false, true]:
			var boxes := Catalog.body_boxes(body, Catalog.BODIES[body]["rows"])
			var box: AABB = boxes.reduce(func(all: AABB, one: AABB) -> AABB: return all.merge(one))
			var space := Camp.area_for(box, lifted)
			var panels := Camp.lay_out(space)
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
				var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(0.2, 0, 0.3))
				for panel in panels:
					var size := panel.along.abs() * panel.length + panel.outward.abs() * Camp.THICK + Vector3.UP
					grid.block_box(pose, AABB(panel.at - size * 0.5, size), 1)
				grid.block_box(pose, box, 1)
				var inside := pose * Vector3(box.end.x + 1.2, 0, 0)
				var path := grid.path(pose * Vector3(0, 0, -20), inside)
				_check(grid.is_free(inside) and path[-1].distance_to(Vector2(inside.x, inside.z)) > 1.0, "%s斜 %.1f 停，丧尸钻不进来" % [body, yaw])
			_check(space.has_point(Vector2(Camp.lift_spot(box).x, Camp.lift_spot(box).z)) or not lifted, "升降架在护栏里")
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
	state.start_trip()
	_check(not state.camp_out, "上路前营地收起来")


## 每样家具来一件，攒温馨度。
func _furnish(build: CarBuild) -> void:
	for id in Catalog.FACILITIES:
		_fill(build)
		if Catalog.is_found_item(id):
			build.gain_found(id)
		if not build.has(id) and not Catalog.is_machine(id) and Catalog.FACILITIES[id].get("power", 0) >= 0:
			_place(build, id)


## 加盖楼层：车更高，楼上一样能摆东西，上下两层互不相干。
func _test_storeys() -> void:
	for body: String in Catalog.BODIES:
		var build := CarBuild.new()
		build.body = body
		build._update_shell()
		var top := build.welded.base[-1].end.y
		_check(build.place_problem("chair", Vector3(0, 0, 0.8), 0.0, {}, 1) == "还没有这一层", "没盖楼不能摆楼上")
		build.welded.add("car_door", -1, Transform3D(Basis.IDENTITY, Vector3(0, top, 0.5)))
		build.levels["walls"] = 3
		build.levels["floor"] = 2
		for storey in 3:
			if storey == 1:
				_furnish(build)
			if storey > 0:
				_fund_track(build, "storey")
				_check(build.upgrade("storey") and build.storeys() == storey + 1, "%s能加到 %d 层：%s" % [Catalog.BODIES[body]["name"], storey + 1, build.upgrade_problem("storey")])
			_fill(build)
			var spot := build.suggest("chair", storey)
			_check(build.place("chair", spot.at, spot.turn, storey) and build.placed[-1].storey == storey, "第 %d 层能摆椅子" % (storey + 1))
			if storey == 1:
				_furnish(build)
		_check(build.upgrade_problem("storey") == "已满级" and build.welded.base[-1].end.y > top + 3.0, "车真的变高了")
		_check(build.welded.pieces[0].pose.origin.y > top + 3.0, "焊在车顶上的跟着升上去")
		_check(_is_sound(build), "三层各摆各的")
		_check(_same(_through_json(CarBuild.from_dict(_through_json(build.to_dict())).to_dict()), _through_json(build.to_dict())), "楼层能存档")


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
	_check(_weapon(["receiver", "pipe", "exhaust"]).gun_dps() > _weapon(["receiver", "pipe"]).gun_dps() * 1.5 \
		and _weapon(["receiver", "pipe", "exhaust"]).title() == "双管霰弹枪", "多接一根管子多打一倍")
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

	var state := GameState.new()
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
	var owned := state.part_count()
	var parts := state.weapons[1].ids.size()
	_check(state.scrap_weapon(1).size() == ceili(parts * 0.5) and state.part_count() == owned + ceili(parts * 0.5), "拆掉收回一半部件")
	# 强化要晶体，越往后越贵，总会更强。
	_check(state.strengthen_problem(0) != "" and not state.strengthen(0), "没有晶体不能强化")
	var damage := state.weapons[0].melee_damage()
	while state.weapons[0].level < Weapon.MAX_LEVEL:
		for tier in Hero.TIERS:
			state.hero.crystals[tier] = 9
		state.strengthen(0)
	_check(state.weapons[0].melee_damage() >= damage * 2.0 and state.strengthen_problem(0) == "已经强化到顶", "强化到顶伤害翻倍")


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
	var state := GameState.new()
	for i in 20:
		state.hurt(1.0, 9.0)
	_check(state.must_choose(), "被咬多了必须做选择")
	state.turn_into_zombie()
	_check(state.is_zombie and not state.must_choose() and state.max_health() > 100.0, "变成丧尸能继续玩")
	_check(state.weapon().is_empty() and state.salvage_speed() > 1.5, "丧尸不能用武器，但拆东西更快")
	_check(not state.use_serum(), "没有血清变不回来")
	state.supplies["serum"] = 1
	_check(state.use_serum() and not state.is_zombie and state.infection == 0.0 and state.health <= state.max_health(), "血清能变回人")
	state.food = 0.0
	_check(state.max_health() == 50.0, "饿着肚子生命上限减半")
	state.fuel = 5.0
	var car := state.car_health
	state.start_trip()
	_check(state.car_health == car - 20.0 and state.fuel == 0.0, "没油也能开，但会伤车")


## 按顺序做完每一步，任务一步步推进，最后到自由模式。
func _test_story_order() -> void:
	var state := GameState.new()
	_check(Quests.zone_problem(state, 1) != "" and Quests.zone_problem(state, 3) != "", "一开始只能待在小镇")
	var actions: Dictionary[String, Callable] = {
		"salvage": func() -> void: state.salvaged = 6,
		"grind": func() -> void: state.factory.ground = 4,
		"order": func() -> void: state.factory.delivered = 1,
		"lathe": func() -> void: state.build.placed.append(state.build.suggest("lathe")),
		"gun": func() -> void: state.build.gun_levels["gun1"] = 2,
		"camp": func() -> void: state.flags["camp"] = true,
		"craft": func() -> void: state.weapons[0].add("duck"),
		"stat": func() -> void: state.hero.levels["body"] = 1,
		"sample": func() -> void: state.flags["sample"] = true,
		"van": func() -> void: state.build.body = "van",
		"night": func() -> void: state.clock.skip_to_dawn(); state.clock.day = 2,
		"farm": func() -> void: state.flags["met_lin"] = true,
		"filter": func() -> void: state.flags["filter"] = true,
		"deliver": func() -> void: state.flags["herb"] = true,
		"lab": func() -> void: state.flags["synth"] = true,
		"final": func() -> void: state.flags["vaccine"] = true,
	}
	var order_ok := true
	for step in Quests.STEPS.slice(0, -1):
		order_ok = order_ok and Quests.step(state)["id"] == step["id"] and Quests.advance(state) == 0
		if step.has("target"):
			order_ok = order_ok and ZonePlan.new(step["zone"]).landmarks.has(step["target"]) and Quests.zone_problem(state, step["zone"]) == ""
		actions[step["id"]].call()
		order_ok = order_ok and Quests.advance(state) == 1
	_check(order_ok and Quests.step(state)["id"] == "free", "主线能从头走到尾，每一步要去的地方都开放")
	state = GameState.new()
	state.flags = {"synth": true}
	state.zone = Quests.LAB_ZONE
	state.clock.hour = DayClock.DUSK - 0.01
	state.pass_time(1.0)
	_check(state.siege and state.night_waves().size() == 5, "守合成机那一夜有五波")
	state.start_trip()
	_check(not state.siege and state.night_waves().size() == 3, "丢下合成机走了就得重来")


func _test_whole_game_save() -> void:
	var state := GameState.new()
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for spot in ZonePlan.new(0).spots.slice(0, 60):
		state.salvage(spot.prop, spot.loot_seed, spot.hidden)
		state.taken[0][spot.id] = true
	state.unload()
	state.factory.tick(20.0, state)
	_check(state.factory.jobs.has("grinder") and not state.factory.trunk.is_empty(), "分解到一半")
	state.car_pose = Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 0, -20))
	_fund(state.build, "van")
	state.change_body("van")
	state.build.invested["body:fire"] = {"scrap": 30, "tire": 2}
	state.hero.crystals["blue"] = 7
	state.hero.levels["luck"] = 2
	state.clock.hour = 21.5
	state.waves_done = 1
	for i in 8:
		state.weapons[0].add("duck")
		_weld_somewhere(state.build.welded, "stop_sign", random)
	state.flags["met_lin"] = true
	state.nights = 2
	state.infection = 40.0
	var file := SaveFile.new(TEST_SAVE)
	file.write(state.to_dict())
	var again := GameState.from_dict(file.read())
	for key in state.to_dict():
		if key != "saved_at":
			_check(_same(_through_json(state.to_dict())[key], _through_json(again.to_dict())[key]), "整局进度读档后一致：" + key)
	_check(again.car_pose.is_equal_approx(state.car_pose), "车停在哪里记得住")
	_check(again.weapons[0].ids.size() == Weapon.LIMIT and again.build.welded.pieces.size() == 8 and again.taken[0].size() == 60, "武器、焊接和拆过的东西都还在")
	file.erase()
	var broken := GameState.from_dict({"weapons": [5, [{"id": "没有"}]], "taken": "坏", "health": -5, "flags": 3, "supplies": [], "zone": 99})
	_check(broken.health >= 1.0 and broken.zone == ZonePlan.ZONES.size() - 1 and broken.weapon().is_empty(), "坏掉的存档不会崩溃")


## 比较两份存档，小数允许有极小误差。
static func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(key: Variant) -> bool: return b.has(key) and _same(a[key], b[key]))
	if a is Array and b is Array:
		if a.size() == 4 and a.all(func(value: Variant) -> bool: return value is float):
			# 四元数整体取反还是同一个朝向。
			return absf(absf(Quaternion(a[0], a[1], a[2], a[3]).dot(Quaternion(b[0], b[1], b[2], b[3]))) - 1.0) < 0.0001
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _same(a[i], b[i]))
	if a is float and b is float:
		return absf(a - b) < 0.0001
	return a == b


func _test_flow_rejects_illegal_switches() -> void:
	var flow := GameFlow.new(2)
	_check(not flow.try_enter_car(), "已在车内不能再上车")
	_check(not flow.try_depart(0), "目的地不能是当前区域")
	_check(not flow.try_depart(2), "目的地必须存在")
	flow.try_exit_car()
	_check(not flow.try_depart(1), "人不在车上不能开走")
	flow.try_enter_car()
	flow.try_start_building()
	_check(not flow.try_depart(1) and not flow.try_exit_car(), "改造时不能开走或下车")
	flow.try_finish_building()
	flow.try_depart(1)
	_check(not flow.try_exit_car(), "巡航中不能下车")
	_check(not flow.try_start_building(), "巡航中不能改造")
	_check(not flow.try_arrive(), "没到不能停")
	flow.tick_cruise(1.0)
	flow.skip_to_arrival()
	_check(not flow.has_arrived(), "快进后仍要经过减速")
	for i in 200:
		flow.tick_cruise(FRAME)
	_check(flow.try_arrive() and flow.zone_index == 1, "到达后换到新区域")


func _test_cruise_distance_is_frame_rate_independent() -> void:
	const SECONDS := 60.0
	for delta: float in [1.0 / 60.0, FRAME, 0.25]:
		var flow := GameFlow.new(2)
		flow.try_depart(1, SECONDS)
		var total := 0.0
		var spent := 0.0
		while not flow.has_arrived() and spent < 200.0:
			total += flow.tick_cruise(delta)
			spent += delta
		_check(absf(total - GameFlow.ROUTE) < 0.1 and absf(spent - SECONDS) < 2.0, "巡航的路程和时间与帧率无关（%s 秒一帧，用了 %.1f 秒）" % [delta, spent])


## 连续开 10 分钟，道路块之间始终没有缝，车前车后始终够长。
func _test_road_has_no_gaps() -> void:
	var road := RoadLoop.new()
	var gaps := 0
	var short := 0
	for frame in 30 * 60 * 10:
		road.advance(15.0 * FRAME)
		var centers: Array[float] = []
		for slot in RoadLoop.COUNT:
			centers.append(road.center_z(slot))
		centers.sort()
		for i in range(1, centers.size()):
			if absf(centers[i] - centers[i - 1] - RoadLoop.CHUNK_LENGTH) > 0.001:
				gaps += 1
		var half := RoadLoop.CHUNK_LENGTH * 0.5
		if centers[0] - half > -160.0 or centers[-1] + half < RoadLoop.CHUNK_LENGTH - 0.001:
			short += 1
	_check(gaps == 0, "道路块之间没有缝")
	_check(short == 0, "车前盖过雾的尽头，车后至少留一整块")


func _test_materials() -> void:
	var build := CarBuild.new()
	var lost := build.gain({"scrap": 1000, "wood": 5})
	_check(build.materials["scrap"] == build.storage() and lost == {"scrap": 1000 - build.storage()}, "超过上限的部分带不走")
	var state := GameState.new()
	var first := state.salvage("sedan", 42)
	var second := GameState.new().salvage("sedan", 42)
	_check(first["comps"] == second["comps"] and first["supplies"] == second["supplies"], "同一件东西每次拆出的一样，读档刷不出更好的")
	_check(first["comps"].size() == 3 and state.bag == (["sedan"] as Array[String]) and state.build.materials["scrap"] == 0, "拆汽车得到三件部件，剩下的壳背在身上")


## 垃圾、材料和成品的账要对得上。
func _test_factory() -> void:
	var state := GameState.new()
	var factory := state.factory
	_check(state.build.has("grinder"), "车上自带分解机")
	for prop: String in ["toilet", "fridge", "cones"]:
		state.salvage(prop, 1)
	_check(state.bag.size() == 3 and state.build.materials["plastic"] == 0, "拆下来先背着，不会凭空变成材料")
	_check(state.unload().size() == 3 and state.bag.is_empty() and factory.trunk_count() == 3, "倒进后备箱")
	var events: Array[Dictionary] = []
	for i in 40 * 30:
		events.append_array(factory.tick(FRAME, state))
	_check(events.size() == 3, "三件都分解完")
	_check(state.build.materials["scrap"] == 4 and state.build.materials["plastic"] == 6 and state.build.materials["cloth"] == 1, "分解出的材料和清单一致：%s" % state.build.materials)
	_check(factory.per_minute("plastic") == 6 and factory.totals["plastic"] == 6, "产量记得对")
	_check(factory.stall("grinder", state).begins_with("后备箱空"), "没有垃圾会说明原因")

	for i in GameState.BAG_SIZE:
		_check(state.bag_problem("chair") == "", "背包还装得下")
		state.salvage("chair", 1)
	_check(state.bag_problem("chair") != "" and state.bag_problem("bricks") == "", "背包满了会提醒，没有垃圾的东西照样能拆")
	for i in 100:
		factory.store("chair")
	_check(factory.trunk_count() == state.build.trunk() and state.unload().is_empty(), "后备箱有上限，装不下的留在背包里")

	_check(state.build.craft_problem("lathe").begins_with("工坊"), "车床要先升级工坊")
	factory.gain_experience(5000)
	_check(factory.level() == Factory.MAX_LEVEL and factory.experience_left() == 0, "工坊能升到满级")
	_fund(state.build, "van")
	state.change_body("van")
	_fill(state.build)
	_check(_place(state.build, "lathe"), "能造车床")
	_fill(state.build)
	state.build.materials["scrap"] = 150
	state.build.materials["plastic"] = 150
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
	_check(state.build.remove_problem(0) != "" and state.build.placed[0].id == "grinder", "分解机不能拆")

	# 无人机按距离捡，不碰藏着装饰的。
	state.build.placed.append(state.build.suggest("drone"))
	factory.paused = {"grinder": true}
	factory.trunk.clear()
	factory.levels["drone"] = 1
	_check(factory.stall("drone", state) == "停车后才能飞", "开在路上无人机不飞")
	state.plan = ZonePlan.new(0)
	var found := factory.tick(27.0, state).filter(func(event: Dictionary) -> bool: return event["machine"] == "drone")
	_check(found.size() == 1 and state.taken[0].has(found[0]["spot"]) and factory.trunk_count() == 1, "无人机捡回一件")
	factory.catch_up(3600.0, state)
	var hidden := state.plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return spot.hidden != "" and state.taken[0].has(spot.id))
	_check(factory.trunk_count() == state.build.trunk() and hidden.is_empty(), "离开一小时，无人机把后备箱装满就停")
	var taken := state.taken[0].size()
	state.finish_night()
	_check(state.taken[0].size() < taken, "过一夜有些东西会重新出现")


func _test_orders() -> void:
	var state := GameState.new()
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
	_check(Quests.step(damaged)["id"] == "night", "0.3.0 的存档接着原来的任务")


## 中间车道永远开得过去，两边才有东西。
func _test_driving_road() -> void:
	var widest: float = Catalog.BODIES["fire"]["half"]
	var blocked := 0
	for trip in 50:
		var road := Roadside.new(3, trip)
		for i in road.things.size():
			road.travelled = road.things[i].at
			blocked += road.touching(0.0, widest, -4.0, 4.0).size()
			if road.things[i].kind != Roadside.Kind.SIDE:
				blocked += int(not i in road.touching(road.things[i].x, widest, -4.0, 4.0))
	_check(blocked == 0, "自动巡航走中间不会撞车，开过去就能碰到")
	var flow := GameFlow.new(2)
	flow.try_depart(1, 75.0)
	var spent := 0.0
	while not flow.has_arrived() and spent < 200.0:
		flow.tick_cruise(FRAME, GameFlow.MANUAL_BOOST)
		spent += FRAME
	_check(spent < 52.0, "自己踩油门到得更快：%.0f 秒" % spent)


func _test_upgrades() -> void:
	var build := CarBuild.new()
	build.materials["wood"] = 0
	build.materials["scrap"] = 0
	_check(not build.upgrade("walls") and build.levels["walls"] == 0, "没材料不能升级")
	_fill(build)
	_check(build.upgrade("walls") and build.materials["wood"] == build.storage() - Catalog.TRACKS["walls"]["levels"][0]["cost"]["wood"], "升级扣材料")
	build = _van()
	_fill(build)
	_check(build.upgrade_problem("length").begins_with("先升到"), "家的等级不够不能加长车厢")

	_check(build.mount("roof_box") and build.mounted["roof1"] == "roof_box", "挂件装到第一个空位")
	_fill(build)
	build.mount("roof_box")
	build.mount("roof_box")
	_check(build.storage() == Catalog.BASE_STORAGE + 30, "三个储物箱上限加 30")
	_check(build.unmount("roof2") and build.storage() == Catalog.BASE_STORAGE + 20, "拆下后上限恢复")

	# 七种机器都装上以后还放得下一张床。
	build = _van()
	build.workshop = Factory.MAX_LEVEL
	build.ensure_grinder()
	for id: String in Factory.MACHINES:
		if not build.has(id):
			_fill(build)
			build.placed.append(build.suggest(id))
	_fill(build)
	_check(_is_sound(build) and _place(build, "bed"), "机器装满还能放床")

	# 供电：基础 5，小风车 +2，用掉 7 以后不能拆小风车，也不能再加用电的东西。
	build = _van()
	_fill(build)
	build.mount("wind")
	for i in 7:
		_fill(build)
		_place(build, "lamp")
	_check(build.comfort() == 3, "同样的东西只算一次温馨度")
	_check(build.power_used() == 7 and build.power_supply() == 7, "用电合计正确")
	_fill(build)
	_check(build.craft_problem("lamp").begins_with("供电不够"), "超载时不让造")
	_check(not build.unmount("roof1"), "会导致断电时不让拆")
	build.remove(0)
	build.remove(0)
	_check(build.unmount("roof1"), "拆掉用电的东西后就能拆")


func _test_placement_rules() -> void:
	var build := _van()
	_fill(build)
	_check(build.place("bed", Vector3(-0.5, 0, 2.9), 0), "床能放在车尾")
	_check(build.place_problem("table", Vector3(-0.4, 0, 3.0), 0) == "和床撞上了", "不能重叠")
	_check(build.place_problem("table", Vector3(1.0, 0, 1.0), 0) != "", "不能超出车厢")
	_check(build.place_problem("table", Vector3(0.0, 0.5, 1.0), 0) != "", "家具不能悬在半空")
	_check(build.place("table", Vector3(0.5, 0, 1.0), 45), "转四十五度也能放")
	_check(build.place_problem("chair", Vector3(0.10, 0, 1.36), 0) == "", "转过的家具按真正的外形算，旁边还能塞把椅子")
	# 桌上放台灯，搬桌子时台灯跟着走，收桌子时一起收。
	var lamp := build.suggest("desk_lamp")
	_fill(build)
	_check(is_equal_approx(lamp.at.y, 0.725) and build.place("desk_lamp", lamp.at, lamp.turn), "小东西优先摆到桌上")
	var offset := lamp.at - build.placed[1].at
	_check(build.move(1, Vector3(0.6, 0, 0.6), 45) and build.placed[2].at.is_equal_approx(Vector3(0.6, 0, 0.6) + offset), "搬桌子时台灯跟着走")
	_check(build.move_problem(1, Vector3(-0.5, 0, 2.9), 0) != "", "搬到床上不行")
	var wood := build.materials["wood"]
	_check(build.remove(1) and build.placed.size() == 1 and build.materials["wood"] == wood + Catalog.FACILITIES["table"]["cost"]["wood"], "收桌子时台灯一起收，材料全额退")
	_check(build.move(0, Vector3(0.5, 0, 2.9), 180), "搬动时不和自己冲突")
	# 挂墙、吊顶、铺地。
	_check(build.place_problem("clock", Vector3(0, 1.3, 1), 0) == "要挂在墙上" and build.place_problem("clock", Vector3(-1, 1.3, 1), 90) != "", "钟只能贴着墙挂")
	_check(build.place("clock", Vector3(-1, 1.3, 1), 0) and build.wall_of(build.placed[-1]) == "left", "钟能挂在左墙")
	_check(build.place("pendant", Vector3(0, 2.0, 1), 0) and build.place_problem("pendant", Vector3(0, 1.5, 2), 0) != "", "灯要吊在车顶")
	_check(build.place("long_rug", Vector3(0.4, 0, 2.5), 0), "地毯能铺在床下面")
	_check(not build.place("bear", Vector3(-0.5, 0, 0.5), 0), "没捡到的装饰不能放")
	build.gain_found("bear")
	_check(build.place("bear", Vector3(-0.5, 0, 0.5), 0) and not build.found.has("bear"), "捡到后能放")
	# 每一样东西在每辆车里都有推荐的位置，朝向和墙对得上。
	for body: String in Catalog.BODIES:
		for id in Catalog.FACILITIES:
			var empty := CarBuild.new()
			empty.body = body
			var spot := empty.suggest(id)
			_check(empty.place_problem(id, spot.at, spot.turn) == "", "%s里放得下%s" % [Catalog.BODIES[body]["name"], Catalog.FACILITIES[id]["name"]])


## 随机乱点一万次，规则始终成立，读档后完全一致。
func _test_random_building_never_breaks() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var broken := 0
	for game in 10:
		var build := CarBuild.new()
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
			if random.randf() < 0.1:
				_fund_track(build, "storey")
			build.upgrade(Catalog.TRACKS.keys()[random.randi() % Catalog.TRACKS.size()])
		2:
			build.mount(Catalog.MOUNTS.keys()[random.randi() % Catalog.MOUNTS.size()])
		3:
			if not build.mounted.is_empty():
				build.unmount(build.mounted.keys()[random.randi() % build.mounted.size()])
		4:
			if Catalog.is_found_item(facility):
				build.gain_found(facility)
		5, 6:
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
				var body: String = Catalog.BODIES.keys()[random.randi() % Catalog.BODIES.size()]
				_fund(build, body)
				build.change_body(body)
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


## 放到推荐的位置。
func _place(build: CarBuild, id: String) -> bool:
	var spot := build.suggest_anywhere(id)
	return build.place(id, spot.at, spot.turn, spot.storey)


## 挨个区域拆过去，能换到最好的车、把车体全部升满、达到最高的家的等级，没有死路。
func _test_everything_can_be_built() -> void:
	var state := GameState.new()
	var build := state.build
	var reached: Array[String] = ["铁皮壳子 0"]
	var salvaged := 0
	for zone in ZonePlan.ZONES.size():
		for spot in ZonePlan.new(zone).spots:
			state.salvage(spot.prop, spot.loot_seed, spot.hidden)
			salvaged += 1
			# 拆一件大约十秒，机器同时在干活。
			state.unload()
			state.factory.tick(10.0, state)
			_run_workshop(state)
			_invest(state)
			for id: String in ["van", "fire"]:
				if build.body != "fire" and build.body_problem(id) == "":
					state.change_body(id)
					reached.append("%s %d" % [Catalog.BODIES[id]["name"], salvaged])
			if salvaged % 6 == 0:
				_build_what_we_can(build)
			while reached.filter(func(text: String) -> bool: return not "车" in text).size() <= build.home_level():
				reached.append("%s %d" % [Catalog.HOME_LEVELS[build.home_level()]["name"], salvaged])
	print("自动拆完所有区域，拆到第几件时达到：%s；共 %d 件，部件 %d 种" % [reached, salvaged, state.parts.size()])
	_check(build.body == "fire" and build.home_level() == Catalog.HOME_LEVELS.size() - 1, "能换到消防车，家能到顶级")
	print("还没升满的：", Catalog.TRACKS.keys().filter(func(track: String) -> bool: return not build.next_level(track).is_empty()))
	# 东西每晚会重新出现，材料总能再攒；只要仓库存得下，就没有死路。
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


## 多的材料往大工程里投，留够造别的东西的。
func _invest(state: GameState) -> void:
	var build := state.build
	var key := "body:van" if build.body == "taxi" else ("body:fire" if build.body == "van" else "track:storey")
	var info: Dictionary = Catalog.BODIES[key.get_slice(":", 1)] if key.begins_with("body") else build.next_level("storey")
	var rest_done := Catalog.TRACKS.keys().all(func(track: String) -> bool: return Catalog.TRACKS[track]["levels"].any(func(level: Dictionary) -> bool: return level.get("project", false)) or build.next_level(track).is_empty())
	if info.is_empty() or key == "track:storey" and not rest_done:
		return
	build.invest(key, info, state.parts)
	if key == "track:storey":
		build.upgrade("storey")


## 能造的机器都造上，订单能交就交。
func _run_workshop(state: GameState) -> void:
	for id in Factory.MACHINES:
		# 先攒车，再把多的投进机器。
		if state.build.body == "taxi" and id != "lathe":
			continue
		if state.build.body != "fire" and id in ["press", "refinery", "lab", "drone"]:
			continue
		if not state.build.has(id):
			_place(state.build, id)
		elif state.factory.levels[id] < (5 if state.build.body == "fire" else 3 if id == "grinder" else 2):
			state.factory.upgrade(id)
	for i in Factory.ORDER_SLOTS:
		if state.build.body == "fire" or state.factory.level() < 3:
			state.factory.deliver(i, state)


func _build_what_we_can(build: CarBuild) -> void:
	for track: String in ["length", "walls", "floor", "battery", "engine", "suspension", "armor", "fence", "campfire", "spikes", "lift", "posts", "beacon"]:
		var next := build.next_level(track)
		if next.get("project", false):
			build.invest("track:" + track, next, {})
		build.upgrade(track)
	for id: String in ["awning", "antenna", "barrel", "solar", "lights"]:
		if build.slots_with(id).is_empty():
			build.mount(id)
	# 床占 8 格，最后再看放不放得下。
	var wanted: Array = Catalog.FACILITIES.keys().filter(func(id: String) -> bool:
		return Catalog.FACILITIES[id].has("comfort") and id != "bed")
	for id: String in wanted + ["bed"]:
		var owned := build.placed.any(func(item: Placement) -> bool: return item.id == id)
		if not owned and build.craft_problem(id) == "":
			_place(build, id)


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
	build.mount("awning")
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

	var build := CarBuild.from_dict({"body": "van",
		"materials": "坏数据", "levels": {"armor": 99, "不存在": 3}, "paint": -1,
		"mounted": {"nose": "solar", "roof1": "不存在", "roof4": "solar", "roof2": "turret"},
		"placed": [{"id": "不存在"}, 5, {"id": "table", "x": 0, "y": 0}, {"id": "sofa", "x": 0, "y": 0}],
	})
	_check(build.levels["armor"] == 3 and build.mounted == ({"gun1": "turret"} as Dictionary[String, String]) and build.gun_levels == ({"gun1": 1} as Dictionary[String, int]), "认不出的内容跳过，不影响其他部分")
	_check(build.placed.size() == 3 and build.has("grinder") and _is_sound(build), "老存档里叠在一起的家具会自己挪开")
	build = CarBuild.from_dict({"body": "taxi", "wallpaper": 0, "placed": [
		{"id": "sofa", "at": [0, 0, 1], "turn": 0}, {"id": "table", "at": [0, 0, 1], "turn": 0}, {"id": "bed", "at": "坏"}]})
	_check(build.has("sofa") and not build.has("table") and build.materials["wood"] >= Catalog.FACILITIES["table"]["cost"]["wood"], "叠在一起的退回材料")


## 0.4.0 的存档：按格子摆的家具换算过来，位置大致不变，焊的部件退回包里。
func _test_old_layout() -> void:
	var state := GameState.from_dict({"parts": {"duck": 1}, "car": {"body": "van", "levels": {"length": 1},
		"welded": [{"id": "car_door", "at": [1, 1, 0], "turn": [0, 0, 0, 1]}],
		"placed": [{"id": "grinder", "x": 0, "y": 0, "rot": 0}, {"id": "bed", "x": 1, "y": 4, "rot": 0},
			{"id": "sofa", "x": 2, "y": 0, "rot": 2}, {"id": "cactus", "x": 0, "y": 3, "rot": 0}, {"id": "stove", "x": 0, "y": 5, "rot": 0}]}})
	var build := state.build
	_check(build.placed.size() == 5 and _is_sound(build), "老存档的家具一件不少，都摆得下")
	var spots := {}
	for item in build.placed:
		spots[item.id] = item
	_check(spots["grinder"].at.x < 0.0 and spots["sofa"].at.x > 0.0 and spots["sofa"].turn == 180.0 and spots["bed"].at.z > 2.0, "原来靠哪边现在还靠哪边")
	_check(build.welded.pieces.is_empty() and state.parts.get("car_door", 0) == 1 and state.parts["duck"] == 1, "焊的部件退回包里")


## 一下子把换车要的东西投满。
func _fund(build: CarBuild, body: String) -> void:
	build.invested["body:" + body] = Catalog.BODIES[body]["cost"].merged(Catalog.BODIES[body].get("comps", {}))


func _fund_track(build: CarBuild, track: String) -> void:
	var next := build.next_level(track)
	if not next.is_empty():
		build.invested["track:" + track] = next["cost"].merged(next.get("comps", {}))


func _van(with_grinder := false) -> CarBuild:
	var build := CarBuild.new()
	_fill(build)
	_fund(build, "van")
	build.change_body("van")
	# 大多数测试只看摆放和用电，先把自带的分解机拿走。
	if not with_grinder:
		build.placed.clear()
	return build


## 每种材料装满。
func _fill(build: CarBuild) -> void:
	for material in Catalog.MATERIALS:
		build.materials[material] = Catalog.BASE_STORAGE


func _through_json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))
