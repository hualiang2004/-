extends SceneTree
## 低多边形样板的改前改后图：同一段公路、同一个机位、同一个钟点，拍一套就退出。先 source tools/dev/env.sh，再运行：
##   xvfb-run -a -s "-screen 0 1600x900x24" $GODOT --path . --resolution 1600x900 --fixed-fps 30 \
##     --script res://tools/render_poly.gd -- 目录 old|new dusk|acid|horde side|front|drive

const _SIZE := Vector2i(1600, 900)
## 红土峡谷那一格的公路，车头朝北。
const _START := Vector3(360, 0, 60)
const _HOURS: Dictionary[String, float] = {"dusk": 18.3, "acid": 14.0, "horde": 22.0}
## 机位：[镜头在哪, 看向哪, 视角]，车自己的坐标。
const _VIEWS: Dictionary[String, Array] = {
	"side": [Vector3(5.5, 2.6, 8.5), Vector3(-1.5, 1.6, -8), 55.0],
	"front": [Vector3(7.0, 1.9, -8.5), Vector3(-1.6, 1.7, -5.5), 60.0],
	"drive": [Vector3(0, 5.2, 9.5), Vector3(0, 1.5, -14), 62.0]}


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	var fresh := words[1] == "new"
	root.size = _SIZE
	# 软件渲染很慢，走位时不画 3D。
	root.disable_3d = true
	seed(7)
	if fresh:
		PolyRoadside.swap_sculpts()
	var game: RefCounted = load("res://tests/game_test.gd").new()
	game.tree = self
	await game._start_game()
	await game._settle()
	var main: Main = game.main
	main.state.gift()
	# 炮塔别开火，免得丧尸被打得发红。
	main.state.supplies["ammo"] = 0
	await game._park_at(_START)
	await game._menu("drive")
	await game._seconds(1.5)
	if fresh:
		Poly.dress(main)
		PolyRoadside.add_to(main, _START)
		Poly.show_preset(main, words[2])
	main.state.clock.hour = _HOURS[words[2]]
	await game._seconds(1.0)
	main.battle.clear()
	if words[2] == "horde":
		_crowd(main)
		for i in 10:
			await game._frame()
		main.battle.process_mode = Node.PROCESS_MODE_DISABLED
	var view := _VIEWS[words[3]]
	var camera := Camera3D.new()
	main.add_child(camera)
	var car := main.car.global_transform
	camera.global_transform = Transform3D(Basis.IDENTITY, car * view[0]).looking_at(car * view[1])
	camera.fov = view[2]
	camera.near = 0.2
	camera.far = 230.0
	camera.make_current()
	main.hud.visible = false
	root.disable_3d = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var times: Array[float] = []
	for i in 9:
		await RenderingServer.frame_post_draw
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	times.sort()
	var title := "%s_%s_%s" % [words[2], words[3], words[1]]
	root.get_texture().get_image().save_jpg(words[0].path_join(title + ".jpg"), 0.93)
	print("%s  绘制 %d 次，三角面 %d，软件渲染一帧中位 %.0f 毫秒（只能比相对快慢）" % [title,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), times[4]])
	SaveFile.new(game.TEST_SAVE).erase()
	# 刚拍完时引擎还在后台忙，正常退出会卡住。
	OS.kill(OS.get_process_id())


## 车前面放十四只丧尸，每次站位一样。
func _crowd(main: Main) -> void:
	for i in 14:
		var foe := main.battle._spawn("walker" if i % 4 else "runner", main.car.position + Vector3((i % 5 - 2) * 1.8 + sin(i * 3.1) * 0.9, 0, -8.0 - i * 0.75))
		foe.rotation.y = PI
