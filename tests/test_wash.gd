extends "res://tests/game_test.gd"
## 洗车房的巢穴：真从马路边走进大门，绕过睡着的丧尸走到巢穴跟前；站在门口看不见巢穴；屋里是黑的；打掉以后换样子，读档还是。归地图专员。


func run() -> void:
	Landscape.warm_up()
	await _start_game()
	var way: Array[Vector3] = []
	for stop in Nests.points("wash", "path"):
		way.append(stop.origin)
	var nest: Vector3 = Nests.points("wash", "nest")[0].origin
	await _go(way[0] + Vector3(3, 0, 0))
	# 睡着的都站在空地上，离走的那条道够远，彼此不挤。
	var asleep := Nests.points("wash", "doze") + Nests.points("wash", "huddle")
	_check(asleep.size() == 12, "睡着 %d 只" % asleep.size())
	var kinds := Nests.kinds("wash", "doze") + Nests.kinds("wash", "huddle")
	_check([kinds.count("washer"), kinds.count("scrubber"), kinds.count("wiper")] == [5, 3, 4], "洗车工、滚刷人、擦车工各有几只 %s" % [kinds])
	var close := INF
	for sleeper in asleep:
		_check(_is_free(sleeper.origin, 0.3), "睡在 %s 不碰墙和家具" % (Nests.pose("wash").affine_inverse() * sleeper.origin))
		for i in way.size() - 1:
			close = minf(close, sleeper.origin.distance_to(Geometry3D.get_closest_point_to_segment(sleeper.origin, way[i], way[i + 1])))
	_check(close > 1.45, "慢慢走的那条道离最近的一只 %.2f 米" % close)
	for kind: String in ["handle", "pour", "light", "wander", "park"]:
		for spot in Nests.points("wash", kind):
			_check(_is_free(spot.origin, 0.35), "%s 站得下人 %s" % [kind, spot.origin])
	var space := main.world.get_world_3d().direct_space_state
	var seen := 0
	for x: float in [-0.8, 0.0, 0.8]:
		for z: float in [0.2, 2.0, 6.0]:
			for high: float in [0.8, 1.2, 1.9]:
				var from := Nests.pose("wash") * Vector3(x, 1.5, z)
				seen += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(from, nest + Nests.pose("wash").basis * Vector3(0, high, 1.0))).is_empty())
	_check(seen == 0, "站在门口看不见巢穴")
	for spot in Nests.points("wash", "wander"):
		var line: PackedVector2Array = main.world.grid.path(spot.origin, way[-1])
		_check(not line.is_empty() and line[-1].distance_to(Vector2(way[-1].x, way[-1].z)) < 1.5, "外面的丧尸从 %s 摸得进最里面" % spot.origin.round())
	await _walk(way, "从马路边走到巢穴跟前")
	_check(main.player.shelter != null and main.player.shelter.dark, "人在黑屋子里")
	await _seconds(1.5)
	_check(main.sky._adapted < 0.3, "眼前暗下来了 %.2f" % main.sky._adapted)
	var back := way.duplicate()
	back.reverse()
	await _walk(back, "原路退出大门")
	await _seconds(1.5)
	_check(main.sky._adapted > 0.9, "出门又亮了")
	var cell: World.Cell = main.world.cell_at(nest)
	var crows: Crows = main.world._crows["wash"]
	_check(cell.worn[0] == 0 and cell.worn[1] == 0 and not crows.gone, "打掉以前菌脉是活的，乌鸦在天上")
	main.state.flags[Nests.ALL["wash"]["quiet"]] = true
	main.world.refresh_landmarks()
	_check(cell.worn[0] == 1 and crows.gone, "打掉以后菌脉灰了，乌鸦散了")
	await _seconds(Crows._LEAVE + 0.5)
	_check(not crows._flock.visible, "乌鸦飞没影了")
	main.state.flags[Nests.ALL["wash"]["green"]] = true
	main.world.refresh_landmarks()
	_check(cell.worn[1] == 1, "过两天长出草")
	main.world.start(main.state, nest)
	cell = main.world.cell_at(nest)
	await _seconds(0.2)
	_check(cell.worn[0] == 1 and cell.worn[1] == 1 and not crows._flock.visible, "读档以后还是清静的样子")
	_stop_game()


func _is_free(at: Vector3, wide: float) -> bool:
	var shape := CylinderShape3D.new()
	shape.radius = wide
	shape.height = 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, main.world.height(at) + 0.9, at.z))
	query.exclude = [main.player.get_rid()]
	return main.world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _go(at: Vector3) -> void:
	main.world.watch = at
	main.world.finish_loading()
	main.player.teleport(at + Vector3.UP * (main.world.height(at) + 0.1), 0.0, 0.0)
	await _seconds(0.6)


func _walk(stops: Array[Vector3], name: String) -> void:
	var from := clock
	for stop in stops:
		while clock - from < 40.0 and Vector2(main.player.position.x - stop.x, main.player.position.z - stop.z).length() > 0.5:
			main.battle.clear()
			_push_stick(main.player.position.direction_to(Vector3(stop.x, main.player.position.y, stop.z)))
			await _frame()
	_push_stick(Vector3.ZERO)
	_check(clock - from < 40.0, "%s，%d 秒，到了 %s" % [name, clock - from, Nests.pose("wash").affine_inverse() * main.player.position])
