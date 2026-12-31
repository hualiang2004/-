extends "res://tests/game_test.gd"
## 上车的伙伴：冷库救小满、锯树干救大山，在车里走动、说话，大山连着出门砍树，开车走人不落下。

## 大山连着出门几趟，验收要 50 趟卡住不超过 5 次。环境变量 TRIPS 能改多。
const _TRIPS := 12


func run() -> void:
	SaveFile.new(TEST_SAVE).erase()
	await _start_game()
	await _settle()
	main.state.build.grow_to(5)
	for id: String in ["kitchen", "chair"]:
		_furnish(id)
	await _test_cold_store()
	await _test_logger()
	await _test_cabin()
	await _test_apart()
	await _test_trips()
	await _test_left_behind()
	await _test_chased()
	_stop_game()


func _beds(count: int) -> void:
	for i in count - Crew.beds(main.state):
		_furnish("bed")
	main.car.rebuild(main.state.build)


func _furnish(id: String) -> void:
	var spot := main.state.build.suggest_anywhere(id)
	main.state.build.found[id] = 1
	main.state.build.place(id, spot.at, spot.turn, spot.storey)


func _test_cold_store() -> void:
	where = "冷库："
	var state := main.state
	var pose := World.landmark_pose("xiaoman")
	await _park_at(Vector3(364, 0, 108), 0.0)
	main._step_outside()
	await _until_ready()
	_check(main.battle.foes.filter(func(foe: Zombie) -> bool: return foe.position.distance_to(pose.origin) < 7.0).size() >= Crew.COLD_GUARD, "门外守着 %d 只" % Crew.COLD_GUARD)
	var place: Node3D = main.world._cells[WorldMap.index_at(pose.origin)].landmarks["xiaoman"]
	var front := place.global_transform * Vector3(0, 0, 1.2)
	main.player.teleport(front, 90.0, -10.0)
	await _frame()
	_check(main.world.nearest_landmark(main.player.position) == "xiaoman", "走到冷库跟前有按钮")
	main._use_landmark("xiaoman")
	_check(not state.crew.has("xiaoman") and not main.hud.is_blocking(), "丧尸没打完不开门")
	for foe in main.battle.foes.duplicate():
		main.battle.damage(foe, 9999.0, Vector3.ZERO)
	await _seconds(0.3)
	state.health = state.max_health()
	_check(state.flags.has("cold_clear"), "打完了门就能开")
	state.build.placed = state.build.placed.filter(func(item: Placement) -> bool: return item.id != "bed")
	main._use_landmark("xiaoman")
	await _seconds(0.3)
	await _dialog()
	_check(not state.crew.has("xiaoman"), "没有床不肯上车")
	_beds(2)
	_check(Crew.beds(state) == 2, "摆得下两张床：%d" % Crew.beds(state))
	main._use_landmark("xiaoman")
	await _seconds(0.3)
	await _dialog()
	_check(state.crew.has("xiaoman") and main.world.nearest_landmark(front) != "xiaoman", "小满上车，冷库不再有按钮")


func _test_logger() -> void:
	where = "大山："
	var state := main.state
	var at := WorldMap.LANDMARKS["logger"]
	_check(WorldMap.LANDMARKS.has("logger"), "有伐木站")
	await _park_at(at + Vector3(0, 0, 14), 0.0)
	state.supplies["medkit"] = 0
	main._use_landmark("logger")
	await _seconds(0.3)
	await _dialog()
	_check(not state.crew.has("dashan"), "没有急救包救不了")
	state.supplies["medkit"] = 1
	_beds(3)
	_check(Crew.beds(state) == 3, "摆得下三张床：%d" % Crew.beds(state))
	main._use_landmark("logger")
	await _seconds(0.3)
	await _dialog()
	_check(state.crew.has("dashan") and state.supplies["medkit"] == 0 and state.flags.has("logger_trunk"), "锯开树干，大山上车")
	await _seconds(0.3)
	_check(main.mates.one("dashan") != null and main.mates.one("xiaoman") != null, "两个人都在车上")


## 人不站在家具里，也不出墙；白天坐着、做饭，夜里躺在自己床上。
func _test_cabin() -> void:
	where = "车里的伙伴："
	var state := main.state
	await _park_at(WorldMap.LANDMARKS["logger"] + Vector3(0, 0, 14), 0.0)
	state.crew["dashan"]["rest"] = 99
	state.clock.hour = 8.0
	await _seconds(1.0)
	var cook := main.mates.one("xiaoman")
	_check(cook.model.pose == ActorModel.Pose.COOK, "早上小满在灶台边")
	state.clock.hour = 10.0
	var walked := false
	for i in 40:
		await _seconds(0.2)
		walked = walked or not cook.way.is_empty()
	_check(walked and cook.way.is_empty() and cook.model.pose != ActorModel.Pose.COOK, "做完饭走开，走得到")
	var room := state.build.room(cook.storey)
	_check(room.grow(0.05).has_point(cook.at + Vector3.UP * 0.3), "人在屋里 %s %s" % [cook.at, room])
	var spot := cook.model.global_position
	var out := cook.model.global_basis * Vector3(0, 0, -1.0)
	main.player.teleport(spot + out, rad_to_deg(atan2(out.x, out.z)), -10.0)
	await _frame()
	_check(main._use_text() == "和小满说话", "走到跟前能说话：" + main._use_text())
	main._use_item()
	state.clock.hour = 22.0
	await _seconds(0.5)
	var lying: Array = ["xiaoman", "dashan"].map(func(id: String) -> bool: return main.mates.one(id).model.pose == ActorModel.Pose.LIE or not main.mates.one(id).way.is_empty())
	_check(not lying.has(false), "夜里都去床上 %s" % [lying])
	state.clock.hour = 10.0
	state.crew["dashan"].erase("rest")
	main.battle.end_night()
	main.battle.clear()


## 停在去采石岭的路上，找第 index 处附近有五棵树以上的。
func _park_in_woods(index: int) -> void:
	var road := WorldMap.route(WorldMap.LANDMARKS["bay"], WorldMap.LANDMARKS["synth"])
	var left := index
	for i in road.size() - 1:
		for step in floori(road[i].distance_to(road[i + 1]) / 25.0):
			var at := road[i].lerp(road[i + 1], (step + 0.5) * 25.0 / road[i].distance_to(road[i + 1]))
			if _woods.is_empty() or not _woods.has(at):
				var plan := ZonePlan.new(WorldMap.index_at(at))
				_woods[at] = plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return spot.prop in ["tree", "pine"] and spot.position.distance_to(at) < Mates.REACH).size()
			if _woods[at] < 5:
				continue
			if left == 0:
				var way := road[i + 1] - road[i]
				await _park_at(at, atan2(-way.x, -way.z))
				main.mates.one("dashan").wait = 0.5
				return
			left -= 1


var _woods: Dictionary[Vector3, int] = {}


func _test_trips() -> void:
	where = "砍树："
	var state := main.state
	var mates := main.mates
	var goal := int(OS.get_environment("TRIPS")) if OS.has_environment("TRIPS") else _TRIPS
	var got := 0
	var brought := func(made: Dictionary, _at: Vector3) -> void: got += made["wood"]
	mates.brought.connect(brought)
	var before := clock
	var seen := clock
	var trips := mates.trips
	var park := 0
	var fenced := 0
	await _park_in_woods(0)
	while mates.trips - trips < goal and clock - seen < 200.0:
		var now := mates.trips
		state.clock.hour = 10.0
		state.build.materials["wood"] = 0
		main.battle.clear()
		await _seconds(1.0)
		if mates.trips != now:
			seen = clock
			if (mates.trips - trips) * 2 >= goal and not main.car.camp.is_fenced():
				# 后一半围上护栏，从门里进出。
				state.build.levels["fence"] = 1
				state.build.camp.put_usual("fence")
				main.car.camp.deploy()
				fenced = mates.trips
		if mates.one("dashan").mode == Mates.Mode.INSIDE and mates.one("dashan").wait > 6.0:
			# 附近砍光了，沿着路往前开一段再停。
			park += 1
			await _park_in_woods(park)
			seen = clock
	for i in 60:
		if mates.one("dashan").mode == Mates.Mode.INSIDE:
			break
		await _seconds(1.0)
		main.battle.clear()
	mates.brought.disconnect(brought)
	print("  大山 %d 趟，换地方 %d 次，%.0f 秒，卡住 %d 次，被吓回 %d 次" % [mates.trips - trips, park, clock - before, mates.stucks, mates.scares])
	_check(mates.trips - trips >= goal, "连着出门 %d 趟" % (mates.trips - trips))
	_check(main.car.camp.is_fenced() and mates.trips > fenced + 2, "围着护栏也能进出 %d 趟" % (mates.trips - fenced))
	main.car.camp.stow()
	state.build.take_camp("fence")
	_check(mates.stucks <= maxi(1, goal / 10), "卡住 %d 次" % mates.stucks)


## 发动车时他还在外面：几秒里都算上了车，肩上的料也在。
func _test_left_behind() -> void:
	where = "开车走人："
	var state := main.state
	var mates := main.mates
	for round_ in 3:
		await _park_in_woods(round_ + 1)
		state.clock.hour = 10.0
		var it := mates.one("dashan")
		it.wait = 0.0
		for i in 40:
			await _seconds(0.5)
			main.battle.clear()
			if it.mode == [Mates.Mode.OUT, Mates.Mode.CHOP, Mates.Mode.BACK][round_]:
				break
		_check(it.mode != Mates.Mode.INSIDE, "他在外面")
		main._start_driving()
		await _until_ready()
		await _seconds(Mates.BOARD_SECONDS + 0.5)
		_check(it.mode == Mates.Mode.INSIDE and not it.model.visible and not state.crew["dashan"].has("load"), "开车后他在车里")
		main.flow.state = GameFlow.State.IN_CAR


## 丧尸来了往回跑；被扑倒就躺一天，不会死。
func _test_chased() -> void:
	where = "被追："
	var state := main.state
	var mates := main.mates
	await _park_in_woods(4)
	main._step_outside()
	await _until_ready()
	state.clock.hour = 10.0
	var it := mates.one("dashan")
	it.wait = 0.0
	for i in 60:
		await _seconds(0.5)
		if it.mode == Mates.Mode.CHOP:
			break
	_check(it.mode == Mates.Mode.CHOP, "出来砍树了")
	main.player.teleport(main.car.position + Vector3(0, 0.05, 45), 0.0, 0.0)
	main.battle.clear()
	var foe := main.battle.post("walker", it.model.position + Vector3(4, 0, 0))
	foe.alert()
	await _seconds(0.4)
	_check(it.mode == Mates.Mode.FLEE, "看见丧尸就跑")
	it.health = 1.0
	foe.position = it.model.position + Vector3(0.3, 0, 0)
	await _seconds(0.2)
	_check(it.mode == Mates.Mode.DOWN and Crew.is_resting(state, "dashan"), "被扑倒，歇到明天")
	await _seconds(4.5)
	_check(it.mode == Mates.Mode.INSIDE and state.crew.has("dashan"), "回到床上")


## 三个人都没椅子坐时，也各站各的。
func _test_apart() -> void:
	where = "各站各的："
	var state := main.state
	Crew.join(state, "baizhi")
	state.crew["dashan"]["rest"] = 99
	state.build.placed = state.build.placed.filter(func(item: Placement) -> bool: return not item.id in ["chair", "sofa", "armchair"])
	state.clock.hour = 10.0
	await _seconds(10.0)
	var ones: Array = state.crew.keys().map(func(id: String) -> Mates.One: return main.mates.one(id)).filter(func(it: Mates.One) -> bool: return it.mode == Mates.Mode.INSIDE and it.model.pose != ActorModel.Pose.LIE)
	for i in ones.size():
		for j in i:
			_check(ones[i].storey != ones[j].storey or ones[i].at.distance_to(ones[j].at) > 0.4, "%s和%s没叠在一起：%.2f" % [ones[i].id, ones[j].id, ones[i].at.distance_to(ones[j].at)])
	_check(ones.size() >= 2, "车里有 %d 个人站着" % ones.size())
	state.crew.erase("baizhi")
	state.crew["dashan"].erase("rest")
