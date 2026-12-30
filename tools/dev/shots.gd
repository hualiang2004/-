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
		"drive": _drive, "cabin": _cabin, "build": _build, "bag": _bag, "map": _map, "tree": _tree, "rigs": _rigs, "workshop": _workshop,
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
