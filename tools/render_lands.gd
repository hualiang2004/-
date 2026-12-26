extends SceneTree
## 每种地貌拍一张，看整张大地图的画风。先 source tools/dev/env.sh，再运行：
##   xvfb-run -a -s "-screen 0 1600x900x24" $GODOT --path . --resolution 1600x900 --fixed-fps 30 \
##     --script res://tools/render_lands.gd -- 目录 [画面名字…]

const _SIZE := Vector2i(1600, 900)
## [哪种地貌或哪一格, 几点, 站在格子里的哪儿, 朝哪边, 开着车吗]
const _VIEWS: Dictionary[String, Array] = {
	"city_day": ["C", 10.0, Vector3(3, 0, 24), 0.0, false],
	"city_drive": ["C", 15.0, Vector3(0, 0, 40), 0.0, true],
	"farm_day": ["F", 11.0, Vector3(5, 0, 30), 25.0, false],
	"pine_morning": ["N", 7.2, Vector3(5, 0, 30), 10.0, false],
	"birch_day": ["B", 13.0, Vector3(5, 0, 30), 10.0, false],
	"burnt_dusk": ["D", 17.9, Vector3(5, 0, 30), 10.0, false],
	"lake_day": ["L", 11.0, Vector3(5, 0, 30), 40.0, false],
	"snow_day": ["S", 12.0, Vector3(5, 0, 30), 10.0, false],
	"quarry_day": ["Q", 15.0, Vector3(5, 0, 30), 20.0, false],
	"canyon_day": ["X", 12.0, Vector3(0, 0, 40), 0.0, true],
	"burnt_day": ["D", 11.0, Vector3(5, 0, 30), 10.0, false],
	"pine_day": ["N", 11.0, Vector3(5, 0, 30), 10.0, false],
	"canyon_walk": ["X", 11.0, Vector3(9, 0, 30), 20.0, false],
	"canyon_dusk": ["X", 18.3, Vector3(0, 0, 40), 0.0, true],
	"river_day": ["R", 9.0, Vector3(5, 0, 30), 180.0, false],
	"road_night": ["F", 22.0, Vector3(0, 0, 40), 0.0, true],
	"horde": ["X", 22.0, Vector3(0, 0, 40), 0.0, true],
	"acid": ["X", 14.5, Vector3(0, 0, 40), 0.0, true],
	"acid_street": [Vector2i(2, 6), 14.0, Vector3(3, 0, 20), 0.0, false],
	"acid_square": [Vector2i(2, 6), 14.0, Vector3(6, 0, 2), 90.0, false],
	"acid_wood": [Vector2i(0, 3), 14.0, Vector3(3, 0, 20), 15.0, false],
	"dusk_street": [Vector2i(2, 6), 18.5, Vector3(3, 0, 20), 0.0, false],
	"dusk_wood": [Vector2i(0, 3), 18.5, Vector3(3, 0, 20), 15.0, false],
	"night_wood": [Vector2i(0, 3), 23.0, Vector3(3, 0, 20), 50.0, false],
	"horde_wood": [Vector2i(0, 3), 23.0, Vector3(3, 0, 20), 50.0, false],
	"night_street": [Vector2i(2, 6), 23.0, Vector3(3, 0, 20), 0.0, false],
	"day_street": [Vector2i(2, 6), 11.0, Vector3(3, 0, 20), 0.0, false],
	"day_square": [Vector2i(2, 6), 11.0, Vector3(6, 0, 2), 90.0, false],
}

## 直接写世界坐标的：[几点, 站在哪儿, 朝哪边, 抬头几度]
const _SPOTS: Dictionary[String, Array] = {
	"steppe_trees": [9.5, Vector2(118, -180), 25.0, -2.0],
	"steppe_house": [15.0, Vector2(107, -209), -70.0, 0.0],
	"steppe_lake": [16.0, Vector2(126, -200), -120.0, -4.0],
	"steppe_porch": [16.0, Vector2(97, -134), 180.0, -3.0],
	"steppe_camp": [11.0, Vector2(40, -161), -90.0, -2.0],
	"steppe_gate": [11.0, Vector2(10, -150), -60.0, -2.0],
	"meadow_road": [10.0, Vector2(-140, -352), 100.0, -6.0],
	"meadow_city": [10.0, Vector2(225, 0), 60.0, -3.0],
	"pine_deep": [16.0, Vector2(-230, -130), -160.0, -3.0],
	"farm_barn": [16.0, Vector2(-20, -370), 90.0, -4.0],
	"lake_side": [8.5, Vector2(300, -90), -20.0, -3.0],
	"river_side": [10.0, Vector2(150, 280), -30.0, -3.0],
	"mesa": [16.0, Vector2(560, -10), 120.0, -3.0],
	"snow_side": [10.0, Vector2(830, -420), 180.0, -3.0],
	"birch_side": [16.0, Vector2(130, -480), -90.0, -3.0],
	"steppe_road": [11.0, Vector2(96, -236), -40.0, -4.0],
	"steppe_dusk": [18.2, Vector2(118, -180), 25.0, -2.0],
	"home_front": [10.0, Vector2(-9, -9), -90.0, 4.0],
	"home_side": [15.0, Vector2(2, 14), -40.0, 4.0],
	"shop_row": [11.0, Vector2(3, 114), 40.0, 8.0],
	"block": [15.0, Vector2(-2, 158), -160.0, 8.0],
	"house": [10.0, Vector2(0, 41), -73.0, 6.0],
	"barn": [10.0, Vector2(1, -365), 106.0, 6.0],
	"cabin": [10.0, Vector2(2, -805), -72.0, 6.0],
	"station": [15.0, Vector2(356, 117), -70.0, 4.0],
	"motel": [15.0, Vector2(363, 176), -71.0, 5.0],
	"clinic": [15.0, Vector2(-1, 135), -74.0, 6.0],
	"bus": [11.0, Vector2(-2, 160), 60.0, 0.0],
	"steppe_night": [22.0, Vector2(118, -180), 25.0, -2.0],
}


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	root.size = _SIZE
	root.disable_3d = true
	var game: RefCounted = load("res://tests/game_test.gd").new()
	game.tree = self
	for title: String in _VIEWS.keys() + _SPOTS.keys():
		if words.size() > 1 and not title in words:
			continue
		seed(7)
		await game._start_game()
		# 云端画得慢，别让它自己换成流畅画质。
		game.main._slow_seconds = -1e9
		if _SPOTS.has(title):
			await _stand(game, _SPOTS[title])
			await _shoot(title, words[0])
		else:
			await _take(game, title, words[0])
	SaveFile.new(game.TEST_SAVE).erase()
	# 刚拍完时引擎还在后台忙，正常退出会卡住。
	OS.kill(OS.get_process_id())


func _stand(game: RefCounted, spot: Array) -> void:
	var main: Main = game.main
	var at := Vector3(spot[1].x, 0, spot[1].y)
	main.battle.clear()
	main.state.clock.hour = spot[0]
	for i in 2:
		main.world.watch = at
		main.world.finish_loading()
		main.player.teleport(at + Vector3.UP * (main.world.height(at) + 0.05), spot[2], spot[3])
		await game._seconds(3.0)
		main.state.clock.hour = spot[0]
	await game._seconds(0.2)


func _take(game: RefCounted, title: String, folder: String) -> void:
	var view := _VIEWS[title]
	var main: Main = game.main
	var cell: Array = [WorldMap.index_of(view[0])] if view[0] is Vector2i else range(WorldMap.count()).filter(
			func(i: int) -> bool: return WorldMap.land(i) == view[0] and (not view[4] or WorldMap.is_paved(i)))
	var at := WorldMap.origin(cell[cell.size() / 2]) + (view[2] as Vector3)
	main.state.clock.hour = view[1]
	if view[4]:
		await game._settle()
		main.state.gift()
		main.state.supplies["ammo"] = 0
		await game._park_at(at)
		await game._menu("drive")
	else:
		# 站的地方可能在坡上，先等地形摆好再问高低。
		main.world.watch = at
		main.world.finish_loading()
		main.player.teleport(at + Vector3.UP * (main.world.height(at) + 0.05), view[3], -8.0)
	if "sky" in main and "forced" in main.sky:
		main.sky.set("forced", "acid" if title.begins_with("acid") else ("horde" if title.begins_with("horde") else ""))
	await game._seconds(2.5)
	main.state.clock.hour = view[1]
	if title == "horde":
		main.battle.clear()
		for i in 14:
			var foe := main.battle._spawn("walker" if i % 4 else "runner", main.car.position + Vector3((i % 5 - 2) * 1.8 + sin(i * 3.1) * 0.9, 0, -8.0 - i * 0.75))
			foe.rotation.y = PI
		for i in 10:
			await game._frame()
		main.battle.process_mode = Node.PROCESS_MODE_DISABLED
	elif view[0] is Vector2i:
		# 指定了格子的都放三只丧尸，看各种天色下认不认得出。
		main.battle.clear()
		# 每次都是同样几只，改前改后才好比。
		main.battle._random.seed = 5
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(view[3]))
		for i in 3:
			main.battle._spawn(["walker", "runner", "walker"][i], at + ahead * [7.0, 10.0, 14.0][i] + ahead.cross(Vector3.UP) * [-2.5, 2.0, 4.5][i]).rotation.y = deg_to_rad(view[3]) + PI
		for i in 6:
			await game._frame()
		main.battle.process_mode = Node.PROCESS_MODE_DISABLED
	await _shoot(title, folder)


func _shoot(title: String, folder: String) -> void:
	root.disable_3d = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var times: Array[float] = []
	for i in 5:
		await RenderingServer.frame_post_draw
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	times.sort()
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var faces := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	root.get_texture().get_image().save_jpg(folder.path_join(title + ".jpg"), 0.92)
	root.disable_3d = true
	print("%s  绘制 %d 次，三角面 %d，软件渲染一帧中位 %.0f 毫秒（只能比相对快慢）" % [title, draws, faces, times[2]])
