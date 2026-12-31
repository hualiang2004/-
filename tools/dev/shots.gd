extends SceneTree
## 每次都在同样的地方、同样的时间拍一组截图，改动前后好对比，主控看图把关。
## 用 tools/dev/shots.sh 运行，后面可以只写几个名字，例如 shots.sh town night。

const _SIZE := Vector2i(1600, 900)

var _game: RefCounted
var _folder := ""


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	_folder = words[0]
	var only := words.slice(1)
	root.size = _SIZE
	# 软件渲染一帧要一秒多，走位和加载时不画 3D，拍的那一刻才画。
	root.disable_3d = true
	_game = load("res://tests/game_test.gd").new()
	_game.tree = self
	var views: Dictionary[String, Callable] = {
		"title": _title, "shop": _shop, "town": _town, "forest": _forest, "dusk": _dusk, "night": _night,
		"drive": _drive, "cabin": _cabin, "build": _build, "bag": _bag, "map": _map, "tree": _tree, "rigs": _rigs, "mates_cook": _mates.bind(8.0), "mates_sit": _mates.bind(10.0), "mates_night": _mates.bind(22.0), "mates_chop": _mates_out, "mates_doctor": _mates_doctor, "cold": _cold, "relief": _relief, "workshop": _workshop, "raid_gate": _raid_gate, "raid_fight": _raid_fight, "raid_fee": _raid_fee, "raid_home": _raid_home, "raid_cage": _raid_cage, "mire_mask": _mire.bind(0.12, true), "mire_choke": _mire.bind(1.0, false), "mire_doctor": _mire_doctor, "mire_road": _mire_road, "mire_way": _mire_at.bind(Vector3(-600, 0.05, 42), Vector3(-592, 0, 29)), "mother_far": _mother.bind(Vector3(0, 0, 13), ""), "mother_root": _mother.bind(Vector3(4, 0, 10), "burrow"), "mother_mound": _mother.bind(Vector3(4, 0, 10), "mound"), "mire_clean": _clean, "mother_husk": _mother.bind(Vector3(3, 0, -13.5), "broken"), "stilts_gate": _stilts.bind(Vector3(-425, 0, 3), Vector3(-450, 0, 5), ""), "stilts_gas": _stilts.bind(Vector3(-471.5, 0, -3.4), Vector3(-481, 0, -1), "gas"), "stilts_bed": _stilts.bind(Vector3(-485.2, 0, 7.6), Vector3(-487, 0, 4), ""), "stilts_home": _stilts.bind(Vector3(-471.5, 0, 6), Vector3(-480, 0, 1), "home"), "mire_lurk": _mire_lurk,
	}
	for name in views:
		if only.is_empty() or name in only:
			await _game._start_game(name == "title")
			await views[name].call()
			await _snap(name)
	_game._stop_game()
	SaveFile.new(_game.TEST_SAVE).erase()
	for problem: String in only:
		if not views.has(problem):
			printerr("没有这个画面：%s。有：%s" % [problem, views.keys()])
	# 刚拍完时引擎还在后台忙，马上退出会一直卡住，等几秒再走。
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until:
		await process_frame
	quit(1 if _game.failures > 0 else 0)


func _snap(name: String) -> void:
	# 等地面、草和贴图都摆好。
	await _game._seconds(1.0)
	root.disable_3d = false
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _folder.path_join(name + ".jpg")
	root.disable_3d = true
	image.save_jpg(path, 0.9)
	print("%s  绘制 %d 次，三角面 %d" % [path,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## 站到世界里的一处，几点钟，朝哪边看。
func _stand(at: Vector3, hour: float, yaw := 0.0) -> void:
	_game.main.state.clock.hour = hour
	_game.main.player.teleport(at + Vector3(0, 0.05, 0), yaw, -10.0)
	await _game._seconds(2.5)


func _title() -> void:
	pass


func _shop() -> void:
	await _stand(Shop.at("bay") + Vector3(-6.0, 0, 4.0), 9.0, -60.0)


func _town() -> void:
	await _stand(WorldMap.origin(WorldMap.zone_index(0)) + Vector3(3, 0, 20), 10.0)


func _forest() -> void:
	await _stand(WorldMap.origin(WorldMap.zone_index(5)) + Vector3(3, 0, 20), 14.0)


func _dusk() -> void:
	await _stand(WorldMap.origin(WorldMap.zone_index(1)) + Vector3(3, 0, 20), 18.3)


func _night() -> void:
	await _stand(WorldMap.origin(WorldMap.zone_index(0)) + Vector3(3, 0, 20), 22.0)


func _drive() -> void:
	await _game._settle()
	await _game._park_at(WorldMap.origin(WorldMap.zone_index(0)) + Vector3(0, 0, 30))
	await _game._menu("drive")
	await _game._seconds(1.0)


func _cabin() -> void:
	await _game._settle()


func _build() -> void:
	await _game._settle()
	_game.main.state.gift()
	await _game._menu("build")


## 林子边展开营地，锯木架和钻机在干活。
func _rigs() -> void:
	await _camp_with_rigs()
	var main: Node = _game.main
	var trees: Array = main.world.standing_spots().filter(func(spot: ZonePlan.Spot) -> bool: return spot.prop in ["tree", "pine"] and spot.position.distance_to(main.car.position) < Factory.DIG_REACH)
	print("22 米内有 %d 棵树" % trees.size())
	main.state.factory.levels["sawmill"] = 1
	main.state.factory.jobs["sawmill"] = {"done": 38.4, "need": 40.0}
	main.player.teleport(main.car.transform * Vector3(-7.5, 0.05, 3.5), 0.0, -8.0)
	var way: Vector3 = main.car.transform * Vector3(-1.5, 0, 0) - main.player.position
	main.player.teleport(main.player.position, rad_to_deg(atan2(-way.x, -way.z)), -8.0)
	await _game._seconds(1.4)


## 五级车里住着小满和大山，几点钟的样子。人站在车头往后看。
func _mates(hour: float) -> void:
	await _crew()
	var main: Node = _game.main
	main.state.crew["dashan"]["rest"] = 99
	main.state.clock.hour = hour
	for i in 12:
		main.state.clock.hour = hour
		await _game._seconds(0.5)
	main.player.teleport(main.car.from_room(Vector3(0.0, 0.05, 0.4)), rad_to_deg(main.car.rotation.y) + 180.0, -14.0)


func _crew() -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.build.grow_to(5)
	for id: String in ["kitchen", "bed", "bed", "bed", "bed", "table", "chair", "sofa", "lamp"]:
		var spot: Placement = main.state.build.suggest_anywhere(id)
		main.state.build.found[id] = 1
		main.state.build.place(id, spot.at, spot.turn, spot.storey)
	for id in Crew.ALL:
		Crew.join(main.state, id)
	main.car.rebuild(main.state.build)
	await _game._park_at(WorldMap.origin(WorldMap.zone_index(5)) + Vector3(0, 0, 30))
	main.state.clock.hour = 10.0
	main.battle.clear()


## 白芷白天在桌边捣药。
func _mates_doctor() -> void:
	await _crew()
	var main: Node = _game.main
	main.state.crew.erase("xiaoman")
	main.state.crew.erase("dashan")
	main.state.build.placed = main.state.build.placed.filter(func(item: Placement) -> bool: return item.id in ["table", "kitchen", "lamp"])
	main.car.rebuild(main.state.build)
	await _game._seconds(6.0)
	var it: Mates.One = main.mates.one("baizhi")
	var frame: Transform3D = main.car.frame(it.storey)
	var toward: Vector3 = frame.basis * Basis(Vector3.UP, it.facing) * Vector3(0.9, 0, -0.35).normalized()
	main.player.teleport(it.model.global_position + toward * 1.0, rad_to_deg(atan2(toward.x, toward.z)), -12.0)
	await _game._seconds(0.5)


func _mates_out() -> void:
	await _crew()
	var main: Node = _game.main
	main._step_outside()
	await _game._until_ready()
	var it: Mates.One = main.mates.one("dashan")
	it.wait = 0.0
	for i in 200:
		await _game._seconds(0.5)
		main.battle.clear()
		if it.mode == Mates.Mode.BACK:
			break
	await _game._seconds(1.5)
	var way: Vector3 = -it.model.global_basis.z
	main.player.teleport(it.model.position + way * 4.0 + way.cross(Vector3.UP) * 2.0 + Vector3.UP * 0.05, rad_to_deg(atan2(way.x, way.z)), -6.0)


func _cold() -> void:
	await _game._settle()
	var main: Node = _game.main
	await _game._park_at(Vector3(364, 0, 108))
	main._step_outside()
	await _game._until_ready()
	await _game._seconds(0.5)
	main.battle.clear()
	var place: Node3D = main.world._cells[WorldMap.index_at(WorldMap.LANDMARKS["xiaoman"])].landmarks["xiaoman"]
	var front: Vector3 = place.global_transform * Vector3(0.4, 0, 2.2)
	var look: Vector3 = place.global_position - front
	main.player.teleport(front, rad_to_deg(atan2(-look.x, -look.z)), -6.0)


## 人站在收费站门外的马路上。
func _raid(at: Vector3) -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 10.0
	await _game._park_at(Vector3(364, 0, 45))
	main._step_outside()
	await _game._until_ready()
	main.player.teleport(at, 90.0, -6.0)
	await _game._seconds(1.0)
	for foe: Zombie in main.battle.foes.duplicate():
		if not foe is Raider:
			main.battle._remove(foe)


func _raid_gate() -> void:
	await _raid(Vector3(362, 0.05, -15))


func _raid_fight() -> void:
	await _raid(Vector3(362, 0.05, -15))
	_game.main.hold.refuse()
	_game.main.state.health = 9999.0
	await _game._seconds(4.0)
	_game.main.player.teleport(_game.main.player.position, 90.0, -6.0)


func _raid_fee() -> void:
	await _raid(Vector3(362, 0.05, -15))
	_game.main._on_fee_due()
	await _game._seconds(0.5)


func _raid_home() -> void:
	await _raid(Vector3(330, 0.05, 160))
	var main: Node = _game.main
	for i in Raiders.CREWS["toll"].size():
		main.state.flags["toll_down%d" % i] = true
	Raiders.clear(main.state, "toll")
	main.hold.move_in()
	var way := RaiderCamps.points("toll", "resident")[1]
	_look_at(way * Vector3(1.0, 0.05, 3.2), way.origin)
	await _game._seconds(2.0)


func _raid_cage() -> void:
	await _raid(Vector3(330, 0.05, 160))
	var cage := RaiderCamps.points("toll", "cage")[0]
	var main: Node = _game.main
	for i in Raiders.CREWS["toll"].size():
		main.state.flags["toll_down%d" % i] = true
	_look_at(cage * Vector3(0.6, 0.05, 4.6), cage.origin)
	await _game._seconds(1.0)


## 站在货轮边的浓雾里：戴着面罩、罐子剩 left 成，或者没戴、已经吸了一阵。
func _mire(left: float, masked: bool) -> void:
	await _mire_at(Vector3(-588, 0.05, 236), Vector3(-592, 0, 264))
	var state: GameState = _game.main.state
	if masked:
		state.armor[Miasma.MASK] = 0
		Gear.wear(state, Miasma.MASK)
	else:
		state.infection = 40.0
	_game.main.player.set_look(state)
	state.canister = left
	await _game._seconds(3.0)


func _mire_doctor() -> void:
	await _mire_at(Vector3(-404.2, 0.7, 126.6), Vector3(-404.0, 0, 122.0))


## 开车进小镇路口那片雾。
func _mire_road() -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 10.0
	await _game._park_at(Vector3(-360, 0, 150))
	await _game._menu("drive")
	await _game._seconds(4.0)


## 车停在去货轮的路边，车顶装了净化塔。
func _clean() -> void:
	var main: Node = _game.main
	main.state.build.car_level = 5
	main.state.build.mounted["roof1"] = Miasma.PURIFIER
	await _mire_at(Vector3(WorldMap.nearest_on_road(Vector3(-590, 0, 264), WorldMap.index_at(Vector3(-590, 0, 264)))), Vector3(-590, 0, 264))
	await _game._seconds(4.0)


## 菌母。what：burrow 是菌须钻出来那一下，broken 是打破了北边的菌囊。
func _mother(off: Vector3, what: String) -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 10.0
	main.state.armor[Miasma.MASK] = 0
	Gear.wear(main.state, Miasma.MASK)
	main.player.set_look(main.state)
	await _game._park_at(Vector3(WorldMap.nearest_on_road(Vector3(-560, 0, -420), WorldMap.index_at(Vector3(-560, 0, -420)))))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _game._until_ready()
	var at := Vector3(-560, 0, -420) + off
	_look_at(Vector3(at.x, main.world.height(at) + 0.05, at.z), Vector3(-560, 0, -420) if what != "broken" else Vector3(-560, 0, -430))
	await _game._seconds(1.0)
	for foe: Zombie in main.battle.foes:
		if foe is MireMother:
			foe.hunting = true
			foe._rest = 99.0
			if what == "burrow":
				foe._begin("burrow", main.player.position + Vector3(-1.6, 0, -1.6), false)
				await _game._seconds(0.95)
			if what == "mound":
				# 鼓到四成和九成的各一个，停在那儿给人看。
				for part: Array in [[Vector3(-1.8, 0, -2.0), 0.4], [Vector3(1.6, 0, -2.6), 0.9]]:
					var root := MireRoot.new(main.battle.effects, main.player.position + part[0], 1.0)
					main.battle.add_child(root)
					root._process(part[1])
					root.set_process(false)
			if what == "broken":
				foe.lose_sac(0)
	if what == "broken":
		for foe: Zombie in main.battle.foes.duplicate():
			if foe is MireSac and foe.number == 0:
				main.battle.drop_out(foe)
		await _game._seconds(4.0)


## 木台寨子。what：gas 打破一只毒气桶，home 是清掉以后。
func _stilts(at: Vector3, to: Vector3, what: String) -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 10.0
	if what == "home":
		Raiders.clear(main.state, "stilts")
		main.state.flags["stilts_home"] = true
		main.world.refresh_landmarks()
	main.state.armor[Miasma.MASK] = 0
	Gear.wear(main.state, Miasma.MASK)
	main.player.set_look(main.state)
	await _game._park_at(Vector3(-362, 0, 8))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _game._until_ready()
	_look_at(Vector3(at.x, main.world.height(at) + 0.05, at.z), to)
	await _game._seconds(1.0)
	if what == "gas":
		var hold: Stronghold = main.hold
		var drum: int = hold._spots("gas_drum")[0]
		var place: Vector3 = main.world.spot(drum).position
		for i in 3:
			hold.men[i].position = place + Vector3(1.2 - i, 0, 1.0 + 0.5 * i)
			hold.men[i].high = false
		hold.light(drum)
		await _game._seconds(2.0)


## 站在小镇街上，雾里有东西走过来。
func _mire_lurk() -> void:
	await _mire(0.6, true)
	var main: Node = _game.main
	var me: Vector3 = main.player.position
	for i in 3:
		main.battle.post("walker", me + Vector3(-2.0 + i * 2.6, 0, 6.0 + i * 5.0))
	await _game._seconds(0.3)


## 连输两夜的早上，车门口的箱子。
func _relief() -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 8.0
	main.state.beaten = 1
	main.state.wreck_car(main._by_door())
	main._show_relief()
	await _game._menu("exit")
	main.battle.clear()
	var box: Vector3 = main.state.relief
	var side: Vector3 = main.car.transform.basis.x
	_look_at(Vector3(box.x, main.world.height(box) + 0.05, box.z) + side * 1.4 + main.car.transform.basis.z * 1.0, box - side * 1.0)
	await _game._seconds(0.6)


func _mire_at(at: Vector3, to: Vector3) -> void:
	await _game._settle()
	var main: Node = _game.main
	main.state.clock.hour = 10.0
	await _game._park_at(WorldMap.nearest_on_road(at, WorldMap.index_at(at)))
	main._step_outside()
	main.flow.state = GameFlow.State.EXPLORING
	await _game._until_ready()
	main.battle.clear()
	_look_at(Vector3(at.x, main.world.height(at) + 0.05, at.z), to)
	await _game._seconds(1.0)
	main.battle.clear()


func _look_at(from: Vector3, to: Vector3) -> void:
	var way := to - from
	_game.main.player.teleport(from, rad_to_deg(atan2(-way.x, -way.z)), -6.0)


func _workshop() -> void:
	await _camp_with_rigs()
	await _game._menu("factory")
	_game.main.hud.factory_panel._choose("facility:sawmill")


func _camp_with_rigs() -> void:
	await _game._settle()
	var main: Node = _game.main
	for i in 6:
		main.state.gift()
	for node in Tech.NODES:
		main.state.lit[node] = true
	main.state.build.grow_to(4)
	for track: String in ["fence", "campfire", "sawmill", "drill"]:
		main.state.build.levels[track] = 1
		main.state.build.camp.put_usual(track)
	main.car.rebuild(main.state.build)
	await _game._park_at(WorldMap.origin(WorldMap.zone_index(5)) + Vector3(0, 0, 30))
	main.state.clock.hour = 10.0
	main.battle.clear()
	main.car.camp.deploy()
	await _game._seconds(1.5)


func _bag() -> void:
	await _game._menu("bag")


func _map() -> void:
	for index in WorldMap.count():
		_game.main.state.seen[index] = true
	await _game._menu("map")


func _tree() -> void:
	await _game._menu("tree")
