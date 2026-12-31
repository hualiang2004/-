extends "res://tests/game_test.gd"
## 木料堆的营地：真从马路边绕上后山，从坡顶顺着滚木的槽走下来到火堆边；换成有人住的样子，读档以后还是。归地图专员。


func run() -> void:
	Landscape.warm_up()
	await _start_game()
	# 只看场地，占着的人算已经清掉了。
	main.state.flags["timber_clear"] = true
	var at := func(x: float, z: float) -> Vector3: return Vector3(Timber.MIDDLE.x + x, 0, Timber.MIDDLE.y + z)
	await _go(at.call(-19.0, -15.0))
	var stops: Array[Vector3] = [at.call(-21.0, -4.0)]
	for i in range(1, Timber._TRAIL.size()):
		stops.append(at.call(Timber._TRAIL[i].x, Timber._TRAIL[i].y))
	await _walk(stops, "绕上后山")
	_check(main.player.position.y > Timber.TOP - 0.6, "站到了坡顶，离地 %.1f 米" % main.player.position.y)
	await _walk([at.call(-14.2, 28.0), at.call(-13.6, 22.0), at.call(-10.4, 12.0), at.call(-10.4, 4.0), at.call(-2.6, -0.6)] as Array[Vector3], "顺着滚木的槽下来")
	_check(main.player.position.y < 0.3, "到了火堆边")
	var cell: World.Cell = main.world.cell_at(at.call(0, 0))
	var drums := cell.plan.outfits[0].only_before
	_check(drums.all(func(id: int) -> bool: return cell.models.has(id)), "占着的时候油桶、夹子和滚木都在")
	main.state.flags[TimberSights.HOME] = true
	main.world.refresh_landmarks()
	_check(not drums.any(func(id: int) -> bool: return cell.models.has(id)) and cell.worn[0] == 1, "清掉以后换了样子，油桶没了")
	await _go(Vector3.ZERO)
	await _go(at.call(0, -8))
	cell = main.world.cell_at(at.call(0, 0))
	_check(cell.worn[0] == 1 and not drums.any(func(id: int) -> bool: return cell.models.has(id)), "走远了再回来还是有人住的样子")
	_stop_game()


func _go(at: Vector3) -> void:
	main.world.watch = at
	main.world.finish_loading()
	main.player.teleport(at + Vector3.UP * (main.world.height(at) + 0.1), 0.0, 0.0)
	await _seconds(0.6)


func _walk(stops: Array[Vector3], name: String) -> void:
	var from := clock
	for stop in stops:
		while clock - from < 60.0 and Vector2(main.player.position.x - stop.x, main.player.position.z - stop.z).length() > 0.8:
			main.battle.clear()
			_push_stick(main.player.position.direction_to(Vector3(stop.x, main.player.position.y, stop.z)))
			await _frame()
	_push_stick(Vector3.ZERO)
	_check(clock - from < 60.0, "%s，%d 秒，到了 %s" % [name, clock - from, main.player.position - Vector3(Timber.MIDDLE.x, 0, Timber.MIDDLE.y)])
