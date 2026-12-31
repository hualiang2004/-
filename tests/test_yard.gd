extends "res://tests/game_test.gd"
## 占矿的营地：真开着车从大门下到坑底再倒出来，真走着斜梯下去，清掉以后矿露出来、能敲，再读档也还在。归地图专员。


func run() -> void:
	Landscape.warm_up()
	await _start_game()
	await _test_outfits()
	await _test_stairs()
	await _settle()
	await _test_drive()
	_stop_game()


func _go(at: Vector3) -> void:
	main.world.watch = at
	main.world.finish_loading()
	main.player.teleport(at + Vector3.UP * (main.world.height(at) + 0.1), 0.0, 0.0)
	await _seconds(0.6)


func _at(x: float, z: float) -> Vector3:
	return Vector3(Yard.MIDDLE.x + x, 0, Yard.MIDDLE.y + z)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _shown() -> int:
	var cell: World.Cell = main.world.cell_at(_at(0, 0))
	return cell.plan.outfits[0].only_after.filter(func(id: int) -> bool: return cell.models.has(id)).size()


## 占着的时候门关着、矿盖着；旗子一立，门没了、矿露出来，敲过的不会再长出来。
func _test_outfits() -> void:
	await _go(_at(0, 5))
	var cell: World.Cell = main.world.cell_at(_at(0, 0))
	var outfit := cell.plan.outfits[0]
	var vein := cell.plan.spot(outfit.only_after[0])
	_check(_shown() == 0 and outfit.only_before.all(func(id: int) -> bool: return cell.models.has(id)), "占着的时候门和油桶在，矿没露出来")
	main.state.flags[YardSights.HOME] = true
	main.state.flags["yard_clear"] = true
	main.world.refresh_landmarks()
	_check(_shown() == 6 and not outfit.only_before.any(func(id: int) -> bool: return cell.models.has(id)), "清掉以后六处矿露出来，门和油桶没了")
	_check(not main.world.grid.is_free(vein.position), "露出来的矿挡路")
	main.state.taken[vein.id] = true
	await _go(Vector3.ZERO)
	_check(main.world.cell_at(_at(0, 0)) == null, "走远了这一格收起来")
	await _go(_at(0, 5))
	_check(_shown() == 5 and main.world.grid.is_free(vein.position), "敲掉的那处不再长出来，也不挡路")


## 从大门外开进去，一路到坑底，再倒回来。
func _test_drive() -> void:
	main.state.flags[YardSights.HOME] = true
	main.state.flags["yard_clear"] = true
	main.state.car_health = main.state.build.durability()
	main.state.fuel = main.state.build.tank()
	var start := _at(-14, -52)
	main.world.watch = start
	main.world.finish_loading()
	await _park_at(start, PI)
	await _menu("drive")
	var health := main.state.car_health
	var tall := 0.0
	var tilt := 0.0
	for way: String in ["gas", "brake"]:
		var from := clock
		_hold_pedal(way, true)
		while clock - from < 30.0 and (main.car.position.z < _at(0, -6).z if way == "gas" else main.car.position.z > _at(0, -48).z):
			await _frame()
			main.battle.clear()
			tall = maxf(tall, main.car.position.y)
			tilt = maxf(tilt, Footing.tilt(main.car.transform))
		_hold_pedal(way, false)
		_check(clock - from < 30.0, "%s：%d 秒，停在 %s" % ["开下坑底" if way == "gas" else "倒出大门", clock - from, (main.car.position - _at(0, 0)).round()])
		if way == "gas":
			# 松了油门滑到坑底停住。
			await _seconds(2.5)
			_check(main.car.position.y < 0.6, "车到了坑底，离地 %.1f 米" % main.car.position.y)
	_check(tall > 3.0 and tilt < 18.0 and main.state.car_health == health, "翻过坑沿 %.1f 米，最歪 %.0f 度，车体 %d 掉到 %d" % [tall, tilt, health, main.state.car_health])
	await _tap(main.hud.button("park"))


## 从坑沿顺着三段斜梯走到坑底，再走回去。
func _test_stairs() -> void:
	var stops: Array[Vector3] = [_at(32, 9), _at(29, 7.6), _at(29, -0.6), _at(25, -1), _at(21, 0.4), _at(21, 8.6), _at(17, 9), _at(13, 7.6), _at(13, -0.6), _at(9, 1)]
	await _go(stops[0])
	for down: bool in [true, false]:
		var way := stops.duplicate()
		if not down:
			way.reverse()
		main.player.teleport(way[0] + Vector3.UP * (main.world.height(way[0]) + 0.1), 0.0, 0.0)
		await _seconds(0.5)
		var from := clock
		for stop: Vector3 in way.slice(1):
			while clock - from < 60.0 and _flat(main.player.position, stop) > 0.7:
				main.battle.clear()
				_push_stick(main.player.position.direction_to(Vector3(stop.x, main.player.position.y, stop.z)))
				await _frame()
		_push_stick(Vector3.ZERO)
		_check(clock - from < 60.0 and absf(main.player.position.y - main.world.height(way[-1])) < 0.5, "顺着斜梯走%s，%d 秒，到了 %s" % ["下去" if down else "上来", clock - from, main.player.position - _at(0, 0)])
