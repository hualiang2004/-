extends "res://tests/game_test.gd"
## 马路上下坡：手开、自动巡航、挂着车厢都翻得过山口，半坡倒得回去，山口上展得开营地、开得起自动巡航。归地图专员。

const _WEST := Vector3(30, 0, Grade.ROAD)
const _EAST := Vector3(330, 0, Grade.ROAD)
const _TOP := Vector3(168, 0, Grade.ROAD)

## 一趟里记下来的：最高、最歪、轮子离地最远、离马路中线最远。
var _tall := 0.0
var _tilt := 0.0
var _gap := 0.0
var _off := 0.0


func run() -> void:
	Landscape.warm_up()
	_test_shape()
	await _start_game()
	await _settle()
	main.state.flags["tunnel"] = true
	await _test_by_hand()
	await _test_camp_on_top()
	await _test_cruise_from_top()
	await _test_convoy(3)
	_stop_game()


## 路面顺着连下来，不陡，路面和路肩左右是平的，格子和格子接得上。
func _test_shape() -> void:
	var steep := 0.0
	var sideways := 0.0
	var x := Grade.CLIMB[0].x - 4.0
	while x < Grade.CLIMB[-1].x + 4.0:
		steep = maxf(steep, rad_to_deg(atan(absf(Grade.along(x + 1.0) - Grade.along(x)))))
		for out: float in [-9.0, -5.0, 5.0, 9.0]:
			sideways = maxf(sideways, absf(Grade.lift(Vector2(x, Grade.ROAD + out)) - Grade.along(x)))
		x += 1.0
	_check(steep > 8.0 and steep < 13.0, "上下坡最陡 %.1f 度" % steep)
	_check(sideways < 0.01, "路面左右是平的，最多差 %.2f 米" % sideways)
	var plans: Dictionary[Vector2i, ZonePlan] = {}
	for y in [1, 2]:
		for column in range(2, 6):
			plans[Vector2i(column, y)] = ZonePlan.new(WorldMap.index_of(Vector2i(column, y)))
	var seam := 0.0
	for cell in plans:
		var area := WorldMap.area(plans[cell].index)
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not plans.has(cell + way):
				continue
			for i in 60:
				var at := Vector2(area.end.x, lerpf(area.position.y, area.end.y, i / 60.0)) if way == Vector2i.RIGHT else Vector2(lerpf(area.position.x, area.end.x, i / 60.0), area.end.y)
				if Grade.lift(at) > 0.0:
					seam = maxf(seam, absf(plans[cell].height(Vector3(at.x, 0, at.y)) - plans[cell + way].height(Vector3(at.x, 0, at.y))))
	_check(seam < 0.05, "格子之间的地面接得上，最多差 %.2f 米" % seam)
	for cell in plans:
		var plan := plans[cell]
		var buried := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return absf(spot.position.y - plan.height(spot.position)) > 0.4).map(func(spot: ZonePlan.Spot) -> String: return "%s %s" % [spot.prop, spot.position.round()])
		_check(not Grade.touches(plan.index) or buried.is_empty(), "%s 的东西都踩在地上：%s" % [cell, buried])


func _line_up(at: Vector3, toward: Vector3) -> void:
	main.state.clock.hour = 9.0
	main.state.car_health = main.state.build.durability()
	main.state.fuel = main.state.build.tank()
	await _close_dialogs()
	main.world.watch = at
	main.world.finish_loading()
	await _park_at(main.car.settled(Transform3D(Basis.IDENTITY, at)).origin, atan2(-toward.x, -toward.z))
	main.state.trail.reset(Footing.flat(main.car.transform))
	main.car.tow.arrange()
	main.battle.clear()
	_tall = 0.0
	_tilt = 0.0
	_gap = 0.0
	_off = 0.0


func _measure() -> void:
	main.battle.clear()
	var blocks: Array = [[main.car.transform, main.car.outline_box()]]
	if main.car.tow.is_hitched():
		blocks.append_array(main.car.tow.blocks(true))
	for block: Array in blocks:
		var pose: Transform3D = block[0]
		var box: AABB = block[1]
		_tilt = maxf(_tilt, Footing.tilt(pose))
		for x: float in [-0.32, 0.32]:
			for z: float in [-0.32, 0.32]:
				var foot := pose * Vector3(box.size.x * x, 0, box.get_center().z + box.size.z * z)
				_gap = maxf(_gap, absf(foot.y - main.world.height(foot)))
	_tall = maxf(_tall, main.car.position.y)
	_off = maxf(_off, absf(main.car.position.z - Grade.ROAD))


func _report(name: String) -> void:
	_check(_tall > Grade.CLIMB[1].y - 0.5, "%s：翻过山口，最高 %.1f 米" % [name, _tall])
	_check(_tilt > 6.0 and _tilt < 16.0, "%s：车身跟着坡歪，最多 %.0f 度" % [name, _tilt])
	_check(_gap < 0.4, "%s：轮子贴着地，最多差 %.2f 米" % [name, _gap])


func _test_by_hand() -> void:
	for east: bool in [true, false]:
		var toward := Vector3.RIGHT if east else Vector3.LEFT
		var name := "手开往%s" % ("东" if east else "西")
		await _line_up(Vector3(60 if east else 302, 0, Grade.ROAD), toward)
		await _menu("drive")
		var health := main.state.car_health
		var slowest := INF
		var from := clock
		_hold_pedal("gas", true)
		while clock - from < 60.0 and (main.car.position.x < 302.0 if east else main.car.position.x > 60.0):
			await _frame()
			_measure()
			if clock - from > 5.0:
				slowest = minf(slowest, main.driver.speed)
		_hold_pedal("gas", false)
		_check(clock - from < 60.0, "%s：%d 秒开完" % [name, clock - from])
		_check(slowest > 3.0 and main.state.car_health == health, "%s：爬坡不停不掉血，最慢每秒 %.1f 米" % [name, slowest])
		_report(name)
		await _tap(main.hud.button("park"))


func _test_camp_on_top() -> void:
	await _line_up(_TOP, Vector3.RIGHT)
	main.state.build.levels["fence"] = 1
	main.state.build.camp.put_usual("fence")
	main.car.rebuild(main.state.build)
	main._toggle_camp()
	_check(main.car.position.y > 11.0 and main.car.camp.is_out(), "山口顶上是平的，展得开营地")
	main.car.camp.stow()


## 车停在高处也开得起自动巡航，到了会停。
func _test_cruise_from_top() -> void:
	await _line_up(_TOP, Vector3.RIGHT)
	_check(main.driver.route_problem(_EAST) == "", "山口上开得起自动巡航：%s" % main.driver.route_problem(_EAST))
	await _cruise(_EAST, "从山口往东")
	main.car.rebuild(main.state.build)
	await _line_up(_EAST, Vector3.LEFT)
	await _cruise(_TOP, "开到山口上停")


func _cruise(goal: Vector3, name: String) -> void:
	var health := main.state.car_health
	main._on_go_pressed(goal)
	_check(main.driver.is_auto(), name + "：自动巡航开起来了")
	var from := clock
	while main.flow.state == GameFlow.State.CRUISING and clock - from < 120.0:
		await _frame()
		_measure()
	await _until_ready()
	var left := Vector2(main.car.position.x - goal.x, main.car.position.z - goal.z).length()
	_check(left < 14.0, "%s：%d 秒开到，离终点 %.1f 米" % [name, clock - from, left])
	_check(main.state.car_health == health and _off < 4.0, "%s：没撞没掉血，最多偏离路中间 %.1f 米" % [name, _off])


## 挂着车厢自动开个来回，再在半坡上倒车。
func _test_convoy(wagons: int) -> void:
	var state := main.state
	state.build.body = "fire"
	state.build.levels["trailer"] = wagons
	state.build.hitched = true
	state.build._update_shell()
	main.car.rebuild(state.build)
	await _line_up(_WEST, Vector3.RIGHT)
	await _cruise(_EAST, "挂 %d 节往东" % main.car.tow.bodies.size())
	_report("挂 %d 节往东" % main.car.tow.bodies.size())
	await _line_up(_EAST, Vector3.LEFT)
	await _cruise(_WEST, "挂 %d 节往西" % main.car.tow.bodies.size())
	_report("挂 %d 节往西" % main.car.tow.bodies.size())
	await _line_up(Vector3(60, 0, Grade.ROAD), Vector3.RIGHT)
	await _menu("drive")
	var health := state.car_health
	_hold_pedal("gas", true)
	var end := clock + 30.0
	while clock < end and main.car.position.x < 112.0:
		await _frame()
		_measure()
	_hold_pedal("gas", false)
	_hold_pedal("brake", true)
	while clock < end and main.driver.speed > 0.0:
		await _frame()
	var top := main.car.position
	end = clock + 6.0
	while clock < end:
		await _frame()
		_measure()
	_hold_pedal("brake", false)
	_check(top.x - main.car.position.x > 12.0 and main.car.position.y < top.y - 2.0, "半坡上倒得下来：退了 %.1f 米，低了 %.1f 米" % [top.x - main.car.position.x, top.y - main.car.position.y])
	_check(state.car_health == health and _gap < 0.4, "倒车时轮子贴着地，最多差 %.2f 米" % _gap)
