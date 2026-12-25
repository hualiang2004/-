extends "res://tests/game_test.gd"
## 真的把人走上山、走进打开了底层的楼：脚一直踩着地，丧尸跟得上来，山顶点亮地图，存档读回来还站在山上。归地图专员。


func run() -> void:
	await _start_game()
	await _test_climb()
	await _test_zombie_climbs()
	await _test_saved_on_top()
	await _test_small_hills()
	await _test_walk_in()
	_stop_game()


func _peak() -> Peak:
	var cell := WorldMap.index_of(Summits.WHERE.keys()[0])
	return main.world.cells().filter(func(one: World.Cell) -> bool: return one.index == cell)[0].plan.hills.filter(func(hill: Hill) -> bool: return hill is Peak)[0]


func _stand(at: Vector3) -> void:
	main.player.teleport(at + Vector3.UP * 0.05, 0.0, -14.0)
	main.world.watch = at
	main.world.finish_loading()
	await _seconds(0.3)


## 推着摇杆走到 to 附近，返回走到没有。
func _walk(to: Vector3, seconds := 12.0) -> bool:
	var end := clock + seconds
	while clock < end:
		var way := (to - main.player.position) * Vector3(1, 0, 1)
		if way.length() < 0.6:
			return true
		_push_stick(way.normalized())
		await _frame()
	return false


func _test_climb() -> void:
	var middle := WorldMap.origin(WorldMap.index_of(Summits.WHERE.keys()[0]))
	await _stand(middle + Vector3(59, 0, 0))
	main.battle.clear()
	var peak := _peak()
	await _stand(peak.trail[0] * Vector3(1, 0, 1))
	main.battle.clear()
	main.state.seen.clear()
	var floating := 0.0
	var began := clock
	for point in peak.trail:
		var end := clock + 8.0
		while clock < end:
			var way := (point - main.player.position) * Vector3(1, 0, 1)
			if way.length() < 0.8:
				break
			_push_stick(way.normalized())
			await _frame()
			main.battle.clear()
			if not main.player.is_on_floor():
				floating += tree.root.get_process_delta_time()
	_push_stick(Vector3.ZERO)
	var took := clock - began
	print("上山用了 %.0f 秒，脚离地 %.2f 秒，站在 %.1f 米高" % [took, floating, main.player.position.y])
	_check(main.player.position.y > peak.tall - 1.0, "沿着小路走得上山顶（%.1f 米）" % main.player.position.y)
	_check(absf(main.player.position.y - main.world.height(main.player.position)) < 0.3, "脚底和地面对得上")
	_check(floating < took * 0.05, "上山时脚一直踩着地")
	_check(not main.player.is_high(), "站在山上不算站在高台上")
	_check(main.state.seen.size() < 4, "还没到瞭望屋，地图没亮")
	_check(await _walk(main.world.cell_at(main.player.position).plan.lookouts[0]), "走得到瞭望屋门口")
	_push_stick(Vector3.ZERO)
	await _seconds(0.8)
	_check(main.state.seen.size() >= 15, "从瞭望屋看清了附近 %d 格" % main.state.seen.size())
	# 下山：一路踩着地，不掉下去。
	floating = 0.0
	began = clock
	for i in range(peak.trail.size() - 1, 15, -1):
		var end := clock + 8.0
		while clock < end:
			var way := (peak.trail[i] - main.player.position) * Vector3(1, 0, 1)
			if way.length() < 0.8:
				break
			_push_stick(way.normalized())
			await _frame()
			main.battle.clear()
			if not main.player.is_on_floor():
				floating += tree.root.get_process_delta_time()
	_push_stick(Vector3.ZERO)
	_check(main.player.position.distance_to(peak.trail[16]) < 2.0, "原路走得下来")
	_check(floating < (clock - began) * 0.05, "下山时脚也踩着地")


func _test_zombie_climbs() -> void:
	var peak := _peak()
	var top: Vector3 = main.world.cell_at(peak.trail[0]).plan.lookouts[0]
	await _stand(top)
	main.battle.clear()
	main.state.health = 9999.0
	var foe: Zombie = main.battle._spawn("runner", peak.trail[14])
	_check(foe.position.y > 4.0, "半山腰的丧尸站在坡上（%.1f 米）" % foe.position.y)
	foe.health = 99999.0
	var end := clock + 60.0
	var sunk := 0.0
	while clock < end and foe.position.distance_to(main.player.position) > 1.6:
		foe.alert()
		foe.raider = true
		sunk = maxf(sunk, absf(foe.position.y - main.world.height(foe.position)))
		await _frame()
	_check(foe.position.distance_to(main.player.position) <= 1.6, "丧尸追得上山顶（还差 %.1f 米）" % foe.position.distance_to(main.player.position))
	_check(sunk < 0.05, "丧尸一路贴着地")
	main.battle.clear()
	main.state.health = 100.0


func _test_saved_on_top() -> void:
	main.flow.state = GameFlow.State.EXPLORING
	var before := main.player.position
	main._save()
	main._use_state(GameState.from_dict(SaveFile.new(TEST_SAVE).read()))
	await _until_ready()
	await _seconds(0.5)
	_check(main.player.position.distance_to(before) < 1.0, "在山顶存档，读回来还在山顶（差 %.1f 米）" % main.player.position.distance_to(before))


## 一座土坡、一座有坡道的石头山，照丧尸认的路走上去。
func _test_small_hills() -> void:
	for wanted: Array in [["土坡", Vector2i(2, 2), [Hill.Kind.ROUND]], ["石头山", Vector2i(8, 4), [Hill.Kind.CRAG]], ["红岩", Vector2i(7, 6), [Hill.Kind.MESA]]]:
		var index := WorldMap.index_of(wanted[1])
		await _stand(WorldMap.nearest_on_road(WorldMap.origin(index), index))
		var plan: ZonePlan = main.world.cell_at(main.player.position).plan
		var hill: Hill = plan.hills.filter(func(one: Hill) -> bool: return one.kind in wanted[2] and not one is Peak)[0]
		main.battle.clear()
		var top := Vector3(hill.middle.x, 0, hill.middle.y)
		var path: PackedVector2Array = main.world.grid.path(main.player.position, main.world.grid.way_out(top))
		for point in path:
			await _walk(Vector3(point.x, 0, point.y), 8.0)
			main.battle.clear()
		_push_stick(Vector3.ZERO)
		await _seconds(0.3)
		_check((main.player.position - top).slide(Vector3.UP).length() < 3.5 and main.player.position.y > plan.height(top) - 1.5, "%s走得上顶（离顶 %.1f 米，站在 %.1f 米高，顶 %.1f 米）" % [wanted[0], (main.player.position - top).slide(Vector3.UP).length(), main.player.position.y, plan.height(top)])


func _test_walk_in() -> void:
	var cell: Vector2i = Interiors.WHERE.keys()[0]
	var info: Array = Interiors.WHERE[cell][0]
	var plan := ZonePlan.new(WorldMap.index_of(cell))
	var facade: ZonePlan.Facade = plan.facades.filter(func(one: ZonePlan.Facade) -> bool: return Vector2(one.box.position.x - plan.origin.x, one.box.position.z - plan.origin.z).distance_to(info[0]) < 1.0)[0]
	var way := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(info[1]))
	var door := facade.box.get_center() * Vector3(1, 0, 1) + way * absf((facade.box.size * way).length()) * 0.5
	await _stand(door + way * 3.0)
	main.battle.clear()
	_check(await _walk(door - way * 3.0), "从正门走得进屋")
	_push_stick(Vector3.ZERO)
	await _seconds(0.3)
	_check(main.player.shelter != null and main.player.shelter.closed, "进了屋，头顶有天花板")
	_check(main.player.position.y < 0.2, "站在一楼地板上")
