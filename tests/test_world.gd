extends "res://tests/test_case.gd"
## 大地图：每一格都走得通、马路都连着、任务地点到得了。只测规则，不加载画面。归地图专员。


func run() -> void:
	_test_roads()
	_test_world_is_playable()
	_test_convoy()
	_test_lairs()
	_test_sights()
	_test_summits()
	_test_hills()
	_test_ground()
	_test_mines()
	_test_lumber()
	_test_camps()
	_test_yard()
	_test_timber()
	_test_job_sites()
	_test_track()
	_test_mire()
	_test_interiors()


## 整张地图：东西不重叠，任务地点和绝大多数东西都走得到。
func _test_world_is_playable() -> void:
	var marks: Dictionary[String, Vector3] = {}
	var spots := 0
	var crowded := 0.0
	var mire := _wade_mire()
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var name := "%s（%d）" % [WorldMap.title(index), index]
		var overlaps: Array[String] = []
		var stuck: Array[String] = []
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(index)
		plan.obstruct(patch)
		for i in plan.spots.size():
			var spot := plan.spots[i]
			if not Props.ALL[spot.prop].get("walk", false):
				patch.block(spot.foot(), 1)
			for j in range(i + 1, plan.spots.size()):
				if plan.spots[j].foot().grow(-0.05).intersects(spot.foot()) and not "bush" in [spot.prop, plan.spots[j].prop]:
					overlaps.append("%s 和 %s %s" % [spot.prop, plan.spots[j].prop, spot.position])
		grid.add_patch(index, patch)
		# 山脊把一格分成两半，另一半从隔壁走过来。
		var starts: Array[Vector3] = [plan.origin + Vector3(3, 0, 0)]
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := grid.nearest_free(plan.origin + Vector3(corner.x * 56, 0, corner.y * 70))
			starts.append(Vector3(at.x, 0, at.y) * WalkGrid.CELL)
		for spot in plan.spots:
			if _waded(mire, spot.foot().grow(World.REACH * 0.7)):
				continue
			if not starts.any(func(from: Vector3) -> bool:
				var path := grid.path(from, spot.position)
				return not path.is_empty() and path[-1].distance_to(path[-1].clamp(spot.foot().position, spot.foot().end)) <= World.REACH):
				stuck.append("%s %s" % [spot.prop, spot.position])
		if not overlaps.is_empty():
			_check(false, "%s的东西叠在一起：%s" % [name, overlaps])
		if stuck.size() > plan.spots.size() * 0.02:
			_check(false, "%s有东西走不到：%s" % [name, stuck.slice(0, 5)])
		if plan.zone >= 0:
			_check(plan.spots.size() > 100 and plan.foes.size() > 8, "%s够热闹（%d 件，%d 只）" % [name, plan.spots.size(), plan.foes.size()])
		for landmark in plan.landmarks:
			marks[landmark] = plan.landmarks[landmark]
			var at := Vector2(plan.landmarks[landmark].x, plan.landmarks[landmark].z)
			var foot := Rect2(at, Vector2.ZERO)
			if ZonePlan.BIG.has(landmark):
				# 大件自己挡路，走到边上就算到了。
				foot = ZonePlan.big_area(landmark, plan.landmarks[landmark])
				patch.block(foot, 1)
			_check(starts.any(func(from: Vector3) -> bool:
				var path := grid.path(from, plan.landmarks[landmark])
				return path.size() > 0 and path[-1].distance_to(path[-1].clamp(foot.position, foot.end)) < 1.8), "%s的任务地点走得到：%s" % [name, landmark])
		spots += plan.spots.size()
		crowded = maxf(crowded, plan.spots.size())
	print("整张地图 %d 件东西，最挤的一格 %d 件" % [spots, crowded])
	_check(true, "整张地图走得通")
	var drifted := WorldMap.LANDMARKS.keys().filter(func(id: String) -> bool: return not marks.has(id) or marks[id].distance_to(WorldMap.LANDMARKS[id]) > 0.3)
	_check(drifted.is_empty(), "地图上的任务标记和实际位置一致：%s" % [drifted.map(func(id: String) -> String: return "%s %s" % [id, marks.get(id)])])
	for step in Quests.STEPS:
		_check(not step.has("at") or WorldMap.LANDMARKS.has(step["at"]), "认得出任务地点 " + str(step.get("at")))
	var town := WorldMap.zone_index(0)
	_check(ZonePlan.new(town).spots[50].position == ZonePlan.new(town).spots[50].position, "同一个地方每次都一样")


## 每条路都接得上，沿路开到任何一处都不会离开马路，路上没有东西挡着。
func _test_roads() -> void:
	var paved := range(WorldMap.count()).filter(func(index: int) -> bool: return WorldMap.arms(index) != 0)
	var broken: Array[String] = []
	for index: int in paved:
		for arm: int in WorldMap.WAYS:
			var next: Vector2i = WorldMap.cell(index) + WorldMap.WAYS[arm]
			if WorldMap.arms(index) & arm and WorldMap.has_cell(next) and not WorldMap.arms(WorldMap.index_of(next)) & _back(arm):
				broken.append("%d 断头" % index)
	for index: int in paved:
		var route := WorldMap.route(WorldMap.LANDMARKS["bay"], WorldMap.origin(index))
		if route.is_empty() or route[-1].distance_to(WorldMap.origin(index)) > 30.0:
			broken.append("到不了 %d" % index)
		for i in route.size() - 1:
			for part in 4:
				var at := route[i].lerp(route[i + 1], part / 4.0)
				if WorldMap.road_distance(at) > 2.8:
					broken.append("%d 开到路外 %s" % [index, at])
	_check(paved.size() > 20 and broken.is_empty(), "%d 格马路都连着，沿路能开到：%s" % [paved.size(), broken.slice(0, 4)])
	var littered: Array[String] = []
	for index: int in paved:
		for spot in ZonePlan.new(index).spots:
			if spot.prop != "blockade" and not Props.TRUNKS.has(spot.prop) and WorldMap.road_distance(spot.position) < 1.0:
				littered.append("%d %s" % [index, spot.prop])
	# 进沼泽的路口故意横着三棵大树，电锯锯开才过得去。
	_check(littered.filter(func(what: String) -> bool: return what.ends_with("fallen_trunk")).size() == 3, "进沼泽的路上横着三棵大树")
	littered.assign(littered.filter(func(what: String) -> bool: return not what.ends_with("fallen_trunk")))
	_check(littered.is_empty(), "马路中线上没有东西挡着：%s" % [littered.slice(0, 5)])


## 最大的车挂两节车厢，能开进放大件的院子、停到每样大件旁边再开出来，也能穿过隧道。
func _test_convoy() -> void:
	# 每条路线：哪一格、拐弯半径、沿途的点（从格子中心算）、要停到谁旁边。
	var trips: Array[Array] = [
		[Vector2i(2, 3), 6.5, [Vector2(0, 72), Vector2(0, 47.4), Vector2(-16.6, 47.4), Vector2(-16.6, 17), Vector2(0, 17), Vector2(0, -30)], ["roof_kit", "old_trailer", "cooler"]],
		[Vector2i(7, 5), 6.5, [Vector2(0, 60), Vector2(0, 25.4), Vector2(14, 25.4), Vector2(14, -4.6), Vector2(0, -4.6), Vector2(0, -40)], ["big_gen", "wreck_fire"]],
		[Vector2i(8, 1), 5.4, [Vector2(0, 45), Vector2(0, 7.4), Vector2(19.6, 7.4), Vector2(19.6, -3.6), Vector2(0, -3.6), Vector2(0, 40)], ["cooler_pad", "gen_pad"]],
		[Vector2i(8, 1), 5.4, [Vector2(0, -10), Vector2(0, 28.8), Vector2(-20.6, 28.8), Vector2(-20.6, 41.4), Vector2(0, 41.4), Vector2(0, 72)], ["blast_plate"]],
		[Vector2i(8, 3), 6.0, [Vector2(0, 60), Vector2(0, -60)], []],
	]
	for trip in trips:
		var index := WorldMap.index_of(trip[0])
		var plan := ZonePlan.new(index)
		var here := Vector2(plan.origin.x, plan.origin.z)
		var solid: Array[Rect2] = []
		for wall in plan.walls:
			if wall.box.position.y < 6.0:
				solid.append(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z))
		for spot in plan.spots:
			if spot.prop != "blockade" and not Props.ALL[spot.prop].get("walk", false):
				solid.append(spot.foot())
		for bank in plan.banks(true) + Water.banks(index):
			solid.append(Rect2(bank.position.x, bank.position.z, bank.size.x, bank.size.z))
		for id in plan.landmarks:
			if ZonePlan.BIG.has(id):
				solid.append(ZonePlan.big_area(id, plan.landmarks[id]))
		var way := _smooth(trip[2], trip[1])
		var hits: Dictionary[String, bool] = {}
		var closest: Dictionary[String, float] = {}
		for i in range(80, way.size()):
			# 车头和两节车厢各是一段弦，前后隔着车钩。点和点相隔四分之一米。
			for part: Array in [[0, 37, 3.2], [40, 56, 2.7], [59, 75, 2.7]]:
				var front := way[i - part[0]] + here
				var back := way[i - part[1]] + here
				var box := Rect2(0, -part[2] * 0.5, front.distance_to(back), part[2])
				var pose := Transform2D((back - front).angle(), front)
				var around := pose * box
				for block in solid:
					if block.intersects(around) and _overlaps(pose, box, block):
						hits["%s" % [block.get_center() - here]] = true
			for id: String in trip[3]:
				var foot := ZonePlan.big_area(id, plan.landmarks[id])
				closest[id] = minf(closest.get(id, INF), (way[i] + here).distance_to((way[i] + here).clamp(foot.position, foot.end)))
		_check(hits.is_empty(), "挂着两节车厢能开过%s，撞到 %s" % [WorldMap.title(index), hits.keys().slice(0, 5)])
		for id in closest:
			_check(closest[id] < 7.0, "长车能停到%s旁边，差 %.1f 米" % [id, closest[id]])


## 路边的小景点：每种野外地形两三处，从马路走得到每一样东西，给的料不多，前期路过的地方没有。
func _test_sights() -> void:
	var lands: Dictionary[String, int] = {}
	var crates := 0
	for cell in Sights.WHERE:
		var index := WorldMap.index_of(cell)
		_check(WorldMap.land(index) != "C" and cell != Vector2i(2, 4), "%s 第一次守车前不会路过小景点" % cell)
		var plan := ZonePlan.new(index)
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(index)
		for wall in plan.walls:
			patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
		for spot in plan.spots:
			if not Props.ALL[spot.prop].get("walk", false):
				patch.block(spot.foot(), 1)
		for bank in plan.banks() + Water.banks(index):
			patch.block(Rect2(bank.position.x, bank.position.z, bank.size.x, bank.size.z), 1)
		grid.add_patch(index, patch)
		for site: Array in Sights.WHERE[cell]:
			lands[WorldMap.land(index)] = lands.get(WorldMap.land(index), 0) + 1
			var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(site[3])), plan.origin + Vector3(site[1], 0, site[2]))
			pose.origin.y = plan.height(pose.origin)
			var box := pose * AABB(Vector3(-Sights.SIZE.x * 0.5, 0, -Sights.SIZE.y * 0.5), Vector3(Sights.SIZE.x, 1, Sights.SIZE.y))
			var here := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return box.has_point(spot.position + Vector3.UP * 0.5))
			var stuff := 0
			var full := 0
			var stuck: Array[String] = []
			for spot: ZonePlan.Spot in here:
				for count: int in Props.ALL[spot.prop]["cost"].values():
					stuff += count
				full += 1 if Props.ALL[spot.prop].has("holds") else 0
				crates += 1 if spot.prop == "gun_crate" else 0
				var way := grid.path(WorldMap.nearest_on_road(pose.origin, index), spot.position)
				if way.is_empty() or way[-1].distance_to(Vector2(spot.position.x, spot.position.z)) > 2.4:
					stuck.append(spot.prop)
			_check(here.size() >= 2 and here.size() <= 4 and full == 1 and stuff >= 7 and stuff <= 22, "%s%d 有 %d 样东西、%d 份料，%d 样装着补给" % [site[0], site[4], here.size(), stuff, full])
			_check(stuck.is_empty(), "%s%d 从马路走得到每样东西，够不着 %s" % [site[0], site[4], stuck])
	_check(lands.size() == 10 and lands.values().min() >= 2 and lands.values().max() <= 3, "十种野外地形各有两三处：%s" % lands)
	_check(crates <= 4, "小景点里一共 %d 个军用箱" % crates)


## 首领的地盘：中间空得开、三个方向走得进去、离马路不远不近，边上有撞得晕它的东西。
func _test_lairs() -> void:
	for id in WorldMap.LAIRS:
		var at := WorldMap.LAIRS[id]
		if id == "zero":
			_check(WorldMap.road_distance(at) < 3.0, "零号从马路上过来")
			continue
		var plan := ZonePlan.new(WorldMap.index_at(at))
		var road := WorldMap.road_distance(at)
		_check(road > 15.0 and road < 60.0, "%s离马路 %.0f 米" % [id, road])
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(plan.index)
		var solid: Array[Rect2] = []
		for wall in plan.walls:
			if wall.box.position.y < 1.5:
				solid.append(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z))
		for spot in plan.spots:
			if not Props.ALL[spot.prop].get("walk", false):
				solid.append(spot.foot())
		for bank in plan.banks(true) + Water.banks(plan.index):
			solid.append(Rect2(bank.position.x, bank.position.z, bank.size.x, bank.size.z))
		var middle := Vector2(at.x, at.z)
		var closest := INF
		var bumps := 0
		for block in solid:
			patch.block(block, 1)
			var away := middle.distance_to(middle.clamp(block.position, block.end))
			closest = minf(closest, away)
			bumps += 1 if away < 14.0 else 0
		_check(closest >= 6.0, "%s中间空得开，最近的东西 %.1f 米" % [id, closest])
		_check(bumps >= 5, "%s边上有 %d 样东西能撞" % [id, bumps])
		if id == "alpha":
			var trees := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return Props.TRUNKS.has(spot.prop) and spot.position.distance_to(at) < 25.0)
			_check(trees.size() >= 8, "狼王边上有 %d 棵树" % trees.size())
		grid.add_patch(plan.index, patch)
		# 从十二米外走进来，绕路不超过四米就算这一边敞着。敞开的方向按八个数。
		var open := 0
		for i in 8:
			var from := grid.nearest_free(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 12.5)
			var way := grid.path(Vector3(from.x, 0, from.y) * WalkGrid.CELL, at)
			var long := 0.0
			for j in way.size() - 1:
				long += way[j].distance_to(way[j + 1])
			open += 1 if way.size() > 1 and way[-1].distance_to(middle) < 1.5 and long < 16.5 else 0
		_check(open >= 3, "%s有 %d 个方向走得进去" % [id, open])


## 把折线的拐角磨圆，每四分之一米一个点。
static func _smooth(corners: Array, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array([corners[0]])
	var add := func(to: Vector2) -> void:
		var from := points[-1]
		for i in range(1, maxi(1, roundi(from.distance_to(to) / 0.25)) + 1):
			points.append(from.lerp(to, float(i) / maxi(1, roundi(from.distance_to(to) / 0.25))))
	for i in range(1, corners.size() - 1):
		var into: Vector2 = (corners[i] - corners[i - 1]).normalized()
		var out: Vector2 = (corners[i + 1] - corners[i]).normalized()
		add.call(corners[i] - into * radius)
		var middle: Vector2 = corners[i] - into * radius + out * radius
		var steps := ceili(radius * PI * 0.5 / 0.25)
		for j in range(1, steps + 1):
			points.append(middle + (-out * cos(PI * 0.5 * j / steps) + into * sin(PI * 0.5 * j / steps)) * radius)
	add.call(corners[-1])
	return points


## 斜着的长方形和一块正的地方有没有叠上，按半米一个点查。
static func _overlaps(pose: Transform2D, box: Rect2, block: Rect2) -> bool:
	for x in ceili(box.size.x / 0.5) + 1:
		for y in ceili(box.size.y / 0.5) + 1:
			if block.has_point(pose * (box.position + Vector2(minf(x * 0.5, box.size.x), minf(y * 0.5, box.size.y)))):
				return true
	return false


static func _back(arm: int) -> int:
	for other: int in WorldMap.WAYS:
		if WorldMap.WAYS[other] == -WorldMap.WAYS[arm]:
			return other
	return 0


## 一格的走路格子，东西也算挡路。
## 整片沼泽从马路上出发，蹚浅水、走栈道能到哪儿。栈道跨着好几格，一格一格地看不出来，所以连成一片来走。半米一格。
var _mire: Dictionary[Vector2i, bool] = {}

func _wade_mire() -> Dictionary[Vector2i, bool]:
	if not _mire.is_empty():
		return _mire
	var solid: Dictionary[int, WalkGrid.Patch] = {}
	for index in WorldMap.count():
		if WorldMap.land(index) == Water.BOG:
			var plan := ZonePlan.new(index)
			solid[index] = WalkGrid.Patch.new(index)
			plan.obstruct(solid[index])
			for spot in plan.spots:
				if not Props.ALL[spot.prop].get("walk", false):
					solid[index].block(spot.foot(), 1)
	var edge: Array[Vector2i] = [Vector2i(-720, 300)]
	_mire[edge[0]] = true
	while not edge.is_empty():
		var at: Vector2i = edge.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + way
			if _mire.has(next):
				continue
			var index := WorldMap.index_at(Vector3(next.x + 0.5, 0, next.y + 0.5) * WalkGrid.CELL)
			if solid.has(index) and solid[index].region.has_point(next) and solid[index].blocked.get(next, 0) <= 0:
				_mire[next] = true
				edge.append(next)
	return _mire


func _waded(reached: Dictionary[Vector2i, bool], area: Rect2) -> bool:
	for x in range(floori(area.position.x / WalkGrid.CELL), ceili(area.end.x / WalkGrid.CELL)):
		for y in range(floori(area.position.y / WalkGrid.CELL), ceili(area.end.y / WalkGrid.CELL)):
			if reached.has(Vector2i(x, y)):
				return true
	return false


func _grid_of(plan: ZonePlan) -> WalkGrid:
	var grid := WalkGrid.new()
	var patch := WalkGrid.Patch.new(plan.index)
	plan.obstruct(patch)
	for spot in plan.spots:
		if not Props.ALL[spot.prop].get("walk", false):
			patch.block(spot.foot(), 1)
	grid.add_patch(plan.index, patch)
	return grid


## 能爬的山：小路不陡，从山脚走得到山顶，山上的东西贴着地面，也都够得着。
func _test_summits() -> void:
	for cell: Vector2i in Summits.WHERE:
		var plan := ZonePlan.new(WorldMap.index_of(cell))
		var name := "%s 的山" % cell
		var peak: Peak = plan.hills.filter(func(hill: Hill) -> bool: return hill is Peak)[0]
		var steepest := 0.0
		for i in peak.trail.size() - 1:
			var a := peak.trail[i]
			var b := peak.trail[i + 1]
			steepest = maxf(steepest, rad_to_deg(atan2(absf(b.y - a.y), Vector2(b.x - a.x, b.z - a.z).length())))
		_check(steepest < 32.0, "%s小路最陡 %.0f 度" % [name, steepest])
		var grid := _grid_of(plan)
		var foot := grid.way_out(peak.trail[0])
		var top := plan.lookouts[0]
		var path := grid.path(foot, top)
		_check(not path.is_empty() and path[-1].distance_to(Vector2(top.x, top.z)) < 1.0, "%s从山脚走得到山顶" % name)
		_check(plan.height(top) > 15.0 and absf(plan.height(top) - top.y) < 0.2, "%s山顶高 %.1f 米" % [name, plan.height(top)])
		var climb := 0.0
		for i in path.size() - 1:
			var rise := absf(plan.height(Vector3(path[i + 1].x, 0, path[i + 1].y)) - plan.height(Vector3(path[i].x, 0, path[i].y)))
			climb = maxf(climb, rad_to_deg(atan2(rise, path[i].distance_to(path[i + 1]))))
		_check(climb < Relief.STEEP + 6.0, "%s走的路最陡 %.0f 度" % [name, climb])
		for spot in plan.spots:
			_check(absf(spot.position.y - plan.height(spot.position)) < 0.35, "%s的 %s 站在地面上" % [name, spot.prop])
			var walk := grid.path(foot, spot.position)
			_check(not walk.is_empty() and walk[-1].distance_to(walk[-1].clamp(spot.foot().position, spot.foot().end)) <= World.REACH, "%s的 %s %s 够得着" % [name, spot.prop, spot.position])


## 普通的坡：除了挡路的山脊，每一座都从马路或者隔壁走得到坡顶；石柱脚不悬空，不堵马路。
func _test_hills() -> void:
	var climbed := 0
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var name := "%s %s" % [WorldMap.cell(index), WorldMap.title(index)]
		var grid := _grid_of(plan)
		# 没有路的格子从四边进来，中间可能是湖，也可能隔着山脊。
		var ways := [WorldMap.nearest_on_road(plan.origin, index)] if plan._arms != 0 else [Vector3(-58, 0, 0), Vector3(58, 0, 0), Vector3(0, 0, -73), Vector3(0, 0, 73)].map(func(edge: Vector3) -> Vector3: return plan.origin + edge)
		for hill in plan.hills:
			if hill.kind == Hill.Kind.RIDGE or hill is Peak or hill is Mire.Pad:
				continue
			var top := Vector3(hill.middle.x, 0, hill.middle.y)
			_check(ways.any(func(start: Vector3) -> bool:
				var path := grid.path(grid.way_out(start), grid.way_out(top))
				return not path.is_empty() and path[-1].distance_to(hill.middle) < 3.0) or _waded(_mire, Rect2(hill.middle, Vector2.ZERO).grow(1.5)), "%s的坡 %s 走得到顶" % [name, hill.middle])
			climbed += 1
		for pillar in plan.pillars:
			_check(pillar.foot.y <= plan.height(pillar.foot) + 0.01 and pillar.foot.y > plan.height(pillar.foot) - 0.8 and WorldMap.road_distance(pillar.foot) > 15.0, "%s的石柱立在地上，离马路远" % name)
	_check(climbed > 180, "能爬的坡有 %d 座" % climbed)


## 底图和平面图对得上：马路是平的，房子没有被起伏的地埋住。平面图改了没重画底图，这里会报。
func _test_ground() -> void:
	var sunk: Array[String] = []
	var rolling := 0
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var low := 0.0
		# 矿坑和木料堆的地是另外整的，不照底图的起伏。
		if Yard.touches(index) or Timber.touches(index):
			continue
		for block in plan.decor + plan.walls.filter(func(wall: ZonePlan.Block) -> bool: return wall.shape != Shapes.BALL):
			var at := Vector2(block.box.get_center().x, block.box.get_center().z)
			if plan.mound(at) <= 0.0:
				low = maxf(low, Ground.swell(at) - maxf(0.0, block.box.end.y - 0.2) if block.box.position.y > -0.5 else 0.0)
		if low > 0.05:
			sunk.append("%s 埋了 %.1f 米" % [WorldMap.cell(index), low])
		var area := WorldMap.area(index)
		for i in 400:
			var at := area.position + Vector2(i % 20 + 0.5, i / 20 + 0.5) / 20.0 * area.size
			rolling += 1 if Ground.swell(at) > 0.5 else 0
			if WorldMap.arms(index) != 0 and WorldMap.road_distance(Vector3(at.x, 0, at.y)) < 10.0:
				_check(Ground.swell(at) <= 0.0, "%s 的马路边是平的" % at)
	_check(sunk.is_empty(), "房子都露在地面上：%s" % [sunk])
	_check(rolling > 80 * 400 * 0.25, "有起伏的地占了 %d%%" % (rolling * 100 / 32000))


## 矿点：该多的地方多，矿石贴着地面、走过去够得着，开局两处离马路近、周围没有丧尸，要铁镐的只在远处。
func _test_mines() -> void:
	var total := 0
	var counts: Dictionary[String, int] = {}
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var cell := WorldMap.cell(index)
		var land := WorldMap.land(index)
		var name := "%s %s的矿点" % [cell, WorldMap.title(index)]
		total += plan.mines.size()
		if land in ["M", "Q", "X"]:
			_check(plan.mines.size() == 3, "%s有 %d 片" % [name, plan.mines.size()])
		elif Summits.WHERE.has(cell):
			_check(plan.mines.size() >= 2, "%s山脚下有 %d 片" % [name, plan.mines.size()])
		# 营地清掉才露出来的另外算，见 _test_yard。
		var veins := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return spot.prop.begins_with("vein_") and not plan.outfits.any(func(outfit: ZonePlan.Outfit) -> bool: return spot.id in outfit.only_after))
		var grid := _grid_of(plan)
		# 从马路或者隔壁几格走过来，山脊两边各有各的来路。
		var ways: Array = [Vector3(-58, 0, 0), Vector3(58, 0, 0), Vector3(0, 0, -73), Vector3(0, 0, 73)].map(func(edge: Vector3) -> Vector3: return plan.origin + edge)
		if plan._arms != 0:
			ways.append(WorldMap.nearest_on_road(plan.origin, index))
		for mine in plan.mines:
			var here := veins.filter(func(spot: ZonePlan.Spot) -> bool: return spot.position.distance_to(mine) < 4.5)
			_check(here.size() >= 3, "%s %s 有 %d 块矿石" % [name, mine, here.size()])
			_check(WorldMap.road_distance(mine) > WorldMap.ROAD_HALF + 5.0, "%s %s 不挡马路" % [name, mine])
		for spot: ZonePlan.Spot in veins:
			counts[spot.prop] = counts.get(spot.prop, 0) + 1
			_check(plan.mines.any(func(mine: Vector3) -> bool: return mine.distance_to(spot.position) < 4.5), "%s %s 的矿石在矿点里" % [name, spot.position])
			_check(absf(spot.position.y - plan.height(spot.position)) < 0.05, "%s %s 的矿石站在地上" % [name, spot.position])
			_check(cell.x >= 4 or spot.prop in ["vein_stone", "vein_iron"], "%s离家近，不放 %s" % [name, spot.prop])
			_check(not plan.spots.any(func(other: ZonePlan.Spot) -> bool: return other != spot and (other.position.distance_to(spot.position) < 1.5 if other in veins else other.foot().intersects(spot.foot()))), "%s %s 的矿石不和别的东西叠在一起" % [name, spot.position])
			_check(ways.any(func(start: Vector3) -> bool:
				var walk := grid.path(grid.way_out(start), spot.position)
				return not walk.is_empty() and walk[-1].distance_to(walk[-1].clamp(spot.foot().position, spot.foot().end)) <= World.REACH), "%s %s 的矿石够得着" % [name, spot.position])
		if cell in [Vector2i(2, 5), Vector2i(2, 4)]:
			_check(plan.mines.size() == 1 and WorldMap.road_distance(plan.mines[0]) < 32.0, "%s离马路近" % name)
			_check(veins.any(func(spot: ZonePlan.Spot) -> bool: return spot.prop == "vein_stone"), "%s有石头" % name)
			for foe in plan.foes:
				_check(foe.position.distance_to(plan.mines[0]) > 14.0, "%s旁边没有丧尸" % name)
	_check(total > 110 and counts.size() == 4, "全图 %d 片矿点：%s" % [total, counts])


## 大山的伐木站：离首领远，从马路走得到他跟前，周围有树可砍，东西都站在平地上。
func _test_lumber() -> void:
	var plan := ZonePlan.new(WorldMap.index_of(Lumber.WHERE))
	var man := plan.landmarks["logger"]
	for boss in WorldMap.LAIRS:
		_check(WorldMap.LAIRS[boss].distance_to(man) > 60.0, "伐木站离%s的地盘 %.0f 米" % [boss, WorldMap.LAIRS[boss].distance_to(man)])
	_check(WorldMap.road_distance(man) < 16.0, "伐木站就在路边")
	_check(plan.landmarks["logger_trunk"].distance_to(man) < 1.2, "树干压在他腿上")
	var trees := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return Lands.TREES.has(spot.prop) and spot.prop != "bush" and spot.position.distance_to(man) < 40.0)
	_check(trees.size() >= 8, "40 米内有 %d 棵树" % trees.size())
	for corner: Vector3 in [Vector3(-11, 0, -6), Vector3(9.5, 0, -3), Vector3(11, 0, 6), Vector3(-11, 0, 6), Vector3.ZERO]:
		_check(plan.height(plan.origin + Vector3(24, 0, -14) + corner) < 0.35, "伐木站的地是平的：%s %.2f" % [corner, plan.height(plan.origin + Vector3(24, 0, -14) + corner)])
	for foe in plan.foes:
		_check(foe.position.distance_to(man) > 14.0, "伐木站里没有丧尸")
	var grid := _grid_of(plan)
	var trunk := ZonePlan.big_area("logger_trunk", plan.landmarks["logger_trunk"])
	for side: Vector3 in [Vector3(0, 0, 2.4), Vector3(0, 0, -1.6)]:
		var path := grid.path(WorldMap.nearest_on_road(man, plan.index), man + side)
		_check(not trunk.has_point(Vector2(man.x + side.x, man.z + side.z)) and not path.is_empty() and path[-1].distance_to(Vector2(man.x, man.z + side.z)) < 0.8, "从马路走得到大山%s面" % ("前" if side.z > 0.0 else "后"))


## 接了据点的活才摆出来的。
func _is_for_job(plan: ZonePlan, id: int) -> bool:
	return plan.outfits.any(func(outfit: ZonePlan.Outfit) -> bool: return id in outfit.only_after)


## 绕开路障的土路：六米宽里没有树和石头，离路障够远，坡也不陡。
func _test_track() -> void:
	var line: Array = Staging._curve(JobSites.TRACK)
	var block := JobSites.points("block", "boss")[0].origin
	var plans: Array = [Vector2i(5, 3), Vector2i(5, 2)].map(func(cell: Vector2i) -> ZonePlan: return ZonePlan.new(WorldMap.index_of(cell)))
	var last := 0.0
	for i in line.size():
		var at: Vector2 = line[i]
		var here := Vector3(at.x, 0, at.y)
		_check(here.distance_to(block) > 40.0, "土路 %s 离路障 %.0f 米" % [at, here.distance_to(block)])
		var high := 0.0
		for plan: ZonePlan in plans:
			if WorldMap.index_at(here) == plan.index:
				high = plan.height(here)
			if WorldMap.local_road_distance(plan._arms, at - Vector2(plan.origin.x, plan.origin.z)) < 8.0:
				continue
			_check(not plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return spot.area().grow(JobSites.TRACK_WIDE * 0.5 - 0.3).has_point(at)), "土路 %s 上没有东西" % at)
			_check(not plan.walls.any(func(wall: ZonePlan.Block) -> bool: return Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z).grow(2.6).has_point(at)), "土路 %s 上没有石头" % at)
		_check(i == 0 or absf(high - last) < 0.45, "土路 %s 不陡：%.2f" % [at, high - last])
		last = high


## 派活用的地方：平时不摆，摆出来以后每个站位都站得下，从马路走得到。
func _test_job_sites() -> void:
	for id in JobSites.SITES:
		var plan := ZonePlan.new(WorldMap.index_of(JobSites.SITES[id]["cell"]))
		var mine := plan.outfits.filter(func(outfit: ZonePlan.Outfit) -> bool: return outfit.flag == Jobs.flag(id))
		_check(mine.size() == 1, "%s有一套摆设" % id)
		var crew := "block" if id == "patient" else id
		var middle: Vector3 = JobSites.points(crew, "perch" if id == "boy" else "boss")[0].origin
		for boss in WorldMap.LAIRS:
			_check(WorldMap.LAIRS[boss].distance_to(middle) > 60.0, "%s离%s的地盘 %.0f 米" % [id, boss, WorldMap.LAIRS[boss].distance_to(middle)])
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(plan.index)
		plan.obstruct(patch)
		for spot in plan.spots:
			var gone := plan.outfits.any(func(outfit: ZonePlan.Outfit) -> bool: return spot.id in outfit.only_before or outfit != mine[0] and spot.id in outfit.only_after)
			if not Props.ALL[spot.prop].get("walk", false) and not gone:
				patch.block(spot.foot(), 1)
		for outfit in plan.outfits:
			var dress: ZonePlan.Dress = outfit.after if outfit == mine[0] or not outfit.flag.begins_with("job_") else outfit.before
			for wall in dress.walls:
				patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
		grid.add_patch(plan.index, patch)
		for kind: String in JobSites.SPOTS[crew]:
			for pose in JobSites.points(crew, kind):
				var at := pose.origin
				if at.y > 1.0 or kind in ["wander", "pack", "shoe"] or crew == "raid" and kind == "boss" or WorldMap.index_at(at) != plan.index:
					continue
				var path := grid.path(WorldMap.nearest_on_road(at, plan.index), at)
				_check(grid.is_free(at) and (path.is_empty() or path[-1].distance_to(Vector2(at.x, at.z)) < 0.9), "%s的 %s 站得下、走得到 %s" % [id, kind, at])


## 掠夺者的营地：离首领远，每个站位都空着、互相走得通，两套摆设都一样；东边半条路一直空着，车过得去。
func _test_camps() -> void:
	for id in RaiderCamps.ALL:
		var camp := RaiderCamps.ALL[id]
		var plan := ZonePlan.new(WorldMap.index_of(camp["cell"]))
		var middle := RaiderCamps.points(id, "boss")[0].origin
		for boss in WorldMap.LAIRS:
			_check(WorldMap.LAIRS[boss].distance_to(middle) > 100.0, "%s离%s的地盘 %.0f 米" % [id, boss, WorldMap.LAIRS[boss].distance_to(middle)])
		var gate := RaiderCamps.points(id, "gate")[0].origin
		_check(RaiderCamps.points(id, "cover").size() >= 8, "%s有 %d 个掩体" % [id, RaiderCamps.points(id, "cover").size()])
		_check(plan.outfits[0].only_before.size() == {"toll": 5, "yard": 5, "timber": 11}[id], "%s的大门、油桶和机关都摆下了" % id)
		for dress: ZonePlan.Dress in [plan.outfits[0].before, plan.outfits[0].after]:
			var home: bool = dress == plan.outfits[0].after
			var name: String = "%s%s" % [id, "（据点）" if home else ""]
			var grid := WalkGrid.new()
			var patch := WalkGrid.Patch.new(plan.index)
			plan.obstruct(patch)
			for spot in plan.spots:
				if not Props.ALL[spot.prop].get("walk", false) and not (home and spot.id in plan.outfits[0].only_before) and not (_is_for_job(plan, spot.id) and not (home and spot.id in plan.outfits[0].only_after)):
					patch.block(spot.foot(), 1)
			for wall in dress.walls:
				patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
			grid.add_patch(plan.index, patch)
			var hole := RaiderCamps.points(id, "gap")[1].origin
			for kind: String in ["guard", "boss", "bow", "cover", "flank", "gap", "loot", "fee", "wander", "rope"].filter(func(kind: String) -> bool: return camp["points"].has(kind)) if not home else ["resident", "loot", "gate"]:
				for pose in RaiderCamps.points(id, kind):
					var at := pose.origin
					# 收费站的棚顶上不去，矿坑的台阶上得去。
					if id == "toll" and at.y > 1.0:
						continue
					_check(grid.is_free(at), "%s的 %s 站得下 (%.1f, %.1f)" % [name, kind, at.x - plan.origin.x, at.z - plan.origin.z])
					var path := grid.path(at, hole)
					_check(not path.is_empty() and path[-1].distance_to(Vector2(hole.x, hole.z)) < 0.8, "%s的 %s 走得到另一条进路 (%.1f, %.1f)" % [name, kind, at.x - plan.origin.x, at.z - plan.origin.z])
			for z in range(-40, 41, 2) if id == "toll" else []:
				for x: float in [-1.6, 0.0, 1.6]:
					_check(grid.is_free(Vector3(gate.x + 7.0 + x, 0, gate.z + z)), "%s前面的路让得开车 (%.1f, %d)" % [name, x, z])


## 占矿的营地：站位的高低和地面对得上，坡道车下得去，台阶只能从坡道和斜梯上，清掉以后六处矿才露出来。
func _test_yard() -> void:
	var plan := ZonePlan.new(WorldMap.index_of(RaiderCamps.ALL["yard"]["cell"]))
	_check_heights("yard", plan)
	var steep := 0.0
	for x: float in [-1.5, 0.0, 1.5]:
		for z in range(-46, 6):
			var at := Vector3(Yard.MIDDLE.x + (Yard.RAMP.x + Yard.RAMP.y) * 0.5 + x, 0, Yard.MIDDLE.y + z)
			var there := ZonePlan.new(WorldMap.index_at(at)) if z == -46 or z == -36 else null
			var ground := there if there != null else plan
			if WorldMap.index_at(at) == ground.index:
				steep = maxf(steep, rad_to_deg(atan(absf(ground.height(at + Vector3(0, 0, 0.5)) - ground.height(at - Vector3(0, 0, 0.5))))))
	_check(steep > 5.0 and steep < 16.0, "坡道最陡 %.0f 度，车下得去" % steep)
	var floor := Yard.MIDDLE + Vector2(0, 5)
	var open := plan.relief.open_from(floor)
	for at: Vector2 in [Vector2(-24, 0), Vector2(6, -12), Vector2(17, -4), Vector2(0, 18), Vector2(-28, 0), Vector2(12, -19), Vector2(25, 4), Vector2(0, 24), Vector2(0, 32)]:
		_check(open.has(plan.relief.slot(Yard.MIDDLE + at)), "从坑底走得到台阶上的 %s" % at)
	for step: Array in [[Vector2(-10, 13), Vector2(-10, 18)], [Vector2(0, 18), Vector2(0, 24)], [Vector2(8, -6), Vector2(8, -12)], [Vector2(0, 24), Vector2(0, 32)]]:
		var tall := plan.relief.at(Yard.MIDDLE + step[1]) - plan.relief.at(Yard.MIDDLE + step[0])
		_check(tall > 2.5 and tall < 2.7, "台阶一级高 %.1f 米" % tall)
	var veins: Dictionary[String, int] = {}
	for id in plan.outfits[0].only_after:
		var spot := plan.spot(id)
		veins[spot.prop] = veins.get(spot.prop, 0) + 1
		_check(absf(spot.position.y - plan.height(spot.position)) < 0.05, "露出来的 %s 站在地上" % spot.prop)
		_check(not plan.outfits[0].after.walls.any(func(wall: ZonePlan.Block) -> bool: return Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z).intersects(spot.foot())), "露出来的 %s 没被挡住" % spot.prop)
	_check(veins == {"vein_copper": 3, "vein_sulfur": 3}, "清掉以后露出三处铜、三处硫磺：%s" % veins)


func _check_heights(id: String, plan: ZonePlan) -> void:
	for kind: String in RaiderCamps.ALL[id]["points"]:
		if kind != "wander":
			for pose in RaiderCamps.points(id, kind):
				_check(absf(pose.origin.y - plan.height(pose.origin)) < 0.12, "%s的 %s 站在地上：%.1f，地面 %.1f" % [id, kind, pose.origin.y, plan.height(pose.origin)])


## 木料堆：站在马路上看不见藏着的七个人，站在坡顶看得见；三道滚木的线上没有东西挡着，中间一道挨着火堆；后山走得上去。
func _test_timber() -> void:
	var plan := ZonePlan.new(WorldMap.index_of(RaiderCamps.ALL["timber"]["cell"]))
	_check_heights("timber", plan)
	var walls := plan.walls + plan.outfits[0].before.walls
	var middle := Vector3(Timber.MIDDLE.x, 0, Timber.MIDDLE.y)
	var hidden: Array[Transform3D] = []
	for kind: String in ["guard", "bow", "boss"]:
		hidden.append_array(RaiderCamps.points("timber", kind))
	_check(hidden.size() == 7, "藏着 %d 个人" % hidden.size())
	for man in hidden:
		var seen := 0
		for x in range(-24, 25, 4):
			var eye := middle + Vector3(x, 1.6, -19.0)
			if not walls.any(func(wall: ZonePlan.Block) -> bool: return wall.box.intersects_segment(eye, man.origin + Vector3.UP * 1.5) != null):
				seen += 1
		_check(seen <= 3, "马路上 13 处里有 %d 处看得见 %s 的人" % [seen, man.origin - middle])
		var top := 0
		for rope: Transform3D in RaiderCamps.points("timber", "flank").slice(0, 2) + RaiderCamps.points("timber", "cover").slice(7):
			var eye := rope.origin + Vector3(0, 1.6, -2.0)
			if not walls.any(func(wall: ZonePlan.Block) -> bool: return wall.box.intersects_segment(eye, man.origin + Vector3.UP * 1.3) != null):
				top += 1
		_check(top >= 2, "坡顶 4 处里有 %d 处看得见 %s 的人的后背" % [top, man.origin - middle])
	for i in 3:
		var from := RaiderCamps.points("timber", "roll")[i].origin
		var to := RaiderCamps.points("timber", "stop")[i].origin
		var lane := Rect2(from.x - 2.3, 5.0 + middle.z, 4.6, 21.0)
		for wall in walls:
			_check(not lane.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z)) or wall.box.position.y > 5.0, "第 %d 道滚木让 %s 挡住了" % [i + 1, wall.box])
		for spot in plan.spots:
			_check(not lane.intersects(spot.area()), "第 %d 道滚木让 %s 挡住了" % [i + 1, spot.prop])
		_check(from.y - to.y > 5.5, "滚木从 %.1f 米高的地方下来" % (from.y - to.y))
		_check(hidden.any(func(man: Transform3D) -> bool: return absf(man.origin.x - from.x) < 3.6 and man.origin.z > middle.z + 5.0), "第 %d 道滚木压得到藏着的人" % (i + 1))
	var fire := RaiderCamps.points("timber", "fire")[0].origin
	_check(absf(RaiderCamps.points("timber", "roll")[1].origin.x - fire.x) < 2.0, "中间那道滚木经过火堆")
	var open := plan.relief.open_from(Timber.MIDDLE)
	for at: Vector2 in [Vector2(0, 30), Vector2(-13, 31), Vector2(-32, 14), Vector2(-17, 44)]:
		_check(open.has(plan.relief.slot(Timber.MIDDLE + at)), "后山 %s 走得到" % at)


## 沼泽：老格子的编号不变，毒雾伤不到马路上的车，栈道和木台上站得住人，寨子里的站位都走得到。
func _test_mire() -> void:
	for index in WorldMap.count():
		var there := WorldMap.cell(index)
		if WorldMap.index_of(there) != index or WorldMap.index_at(WorldMap.origin(index)) != index or index < 80 and there != Vector2i(index % 10, index / 10):
			_check(false, "第 %d 格的编号对不上 %s" % [index, there])
	_check(WorldMap.count() == 98 and WorldMap.EDITION == 4, "地图扩了 18 格，旧存档照样能用")
	var thick := 0.0
	var clear := 0.0
	for index in WorldMap.count():
		if WorldMap.land(index) != Water.BOG:
			continue
		var at := WorldMap.origin(index)
		for x in range(-59, 60, 3):
			for z in range(-74, 75, 3):
				if WorldMap.road_distance(at + Vector3(x, 0, z)) < 6.0:
					var here := Vector2(at.x + x, at.z + z)
					thick = maxf(thick, Mire.poison(here))
					if Mire.DRIFTS.all(func(drift: Vector3) -> bool: return here.distance_to(Vector2(drift.x, drift.y)) > drift.z + 7.0):
						clear = maxf(clear, Mire.poison(here))
	_check(thick > 0.5 and thick <= Mire.DRIFT and clear < 0.5, "马路上两个路口的毒雾最浓 %.2f，别处 %.2f" % [thick, clear])
	_check(Mire.poison(Vector2(-560, -420)) > 0.95 and Mire.poison(Vector2(-406, 116)) < 0.05, "巢穴里毒雾最浓，采药人的船屋没有")
	var plans: Dictionary[int, ZonePlan] = {}
	for kind in MireSights.STILTS:
		for pose in MireSights.stilts(kind):
			var at := pose.origin
			var index := WorldMap.index_at(at)
			if not plans.has(index):
				plans[index] = ZonePlan.new(index)
			_check(at.y > 2.0 or absf(plans[index].height(at) - at.y) < 0.25, "寨子的 %s 脚底是实的 %s，台面 %.2f" % [kind, at, plans[index].height(at)])
			_check(at.y > 2.0 or kind in ["cage", "gas"] or _waded(_wade_mire(), Rect2(at.x, at.z, 0.01, 0.01)), "寨子的 %s 走得到 %s" % [kind, at])
	# 两套摆设里都从正门走得到，毒气桶离掩体两到四米。
	var camp := plans[WorldMap.index_of(Vector2i(-2, 5))]
	_check(camp.outfits.size() == 1 and camp.outfits[0].flag == MireSights.HOME and camp.outfits[0].only_before.size() == 6, "寨子有两套摆设，三只油桶、三只毒气桶清掉就没了")
	for dress: ZonePlan.Dress in [camp.outfits[0].before, camp.outfits[0].after]:
		var home: bool = dress == camp.outfits[0].after
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(camp.index)
		camp.obstruct(patch)
		for spot in camp.spots:
			if not Props.ALL[spot.prop].get("walk", false) and not (home and spot.id in camp.outfits[0].only_before):
				patch.block(spot.foot(), 1)
		for wall in dress.walls:
			patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
		grid.add_patch(camp.index, patch)
		var gate := MireSights.stilts("gate")[0].origin
		for kind: String in ["guard", "boss", "bow", "cover", "flank", "gap", "loot", "asleep", "gas", "herd"] if not home else ["resident", "loot", "gap"]:
			for pose in MireSights.stilts(kind):
				var at := pose.origin
				if at.y > 2.0:
					continue
				var path := grid.path(gate, at)
				_check((grid.is_free(at) or kind == "gas") and not path.is_empty() and path[-1].distance_to(Vector2(at.x, at.z)) < (1.6 if kind == "gas" else 0.8), "寨子%s的 %s 从正门走得到 %s" % ["（据点）" if home else "", kind, at])
	for gas in MireSights.stilts("gas"):
		var near: float = MireSights.stilts("cover").map(func(pose: Transform3D) -> float: return pose.origin.distance_to(gas.origin)).min()
		_check(near >= 2.0 and near <= 4.0, "毒气桶 %s 离掩体 %.1f 米" % [gas.origin, near])
	# 巢穴：正中四米见方是空的，菌囊围成一圈，走得到，四周站得下人。
	var lair := MireSights.nest("boss")[0].origin
	var nest := ZonePlan.new(WorldMap.index_at(lair))
	_check(nest.walls.all(func(wall: ZonePlan.Block) -> bool: return not wall.box.intersects(AABB(lair + Vector3(-2, 0, -2), Vector3(4, 4, 4)))), "巢穴正中放得下首领")
	for sac in MireSights.nest("sacs"):
		var far := sac.origin.distance_to(lair)
		_check(far >= 9.0 and far <= 11.0 and _waded(_wade_mire(), Rect2(sac.origin.x, sac.origin.z, 0.01, 0.01)), "菌囊 %s 离首领 %.1f 米，走得到" % [sac.origin, far])
		_check(nest.walls.all(func(wall: ZonePlan.Block) -> bool: return not wall.box.intersects(AABB(sac.origin + Vector3(-1, 0, -1), Vector3(2, 2, 2)))), "菌囊 %s 那儿是空的" % sac.origin)
	Mire.nest_clear = true
	_check(Mire.poison(Vector2(lair.x, lair.z)) < 0.05 and Mire.poison(Vector2(-394, 266)) > 0.95, "首领打赢以后巢穴的雾散了，别处还在")
	Mire.nest_clear = false
	for walk in Mire.walks:
		for i in walk.size() - 1:
			var middle := walk[i].lerp(walk[i + 1], 0.5)
			_check(_waded(_wade_mire(), Rect2(middle, Vector2.ONE * 0.01)), "栈道走得到 %s" % middle)


## 打开了底层的楼：门口进得去，屋里每一样都够得着，丧尸不多。
func _test_interiors() -> void:
	for cell: Vector2i in Interiors.WHERE:
		var plan := ZonePlan.new(WorldMap.index_of(cell))
		var grid := _grid_of(plan)
		for info: Array in Interiors.WHERE[cell]:
			var name := "%s %s 那栋楼" % [cell, info[0]]
			var corner: Vector2 = info[0] + Vector2(plan.origin.x, plan.origin.z)
			var facade: ZonePlan.Facade = plan.facades.filter(func(one: ZonePlan.Facade) -> bool: return Vector2(one.box.position.x, one.box.position.z).distance_to(corner) < 1.0)[0]
			_check(is_equal_approx(facade.box.position.y, ZonePlan.WALL_HEIGHT), "%s的底层空出来了" % name)
			var room := Rect2(Vector2(facade.box.position.x, facade.box.position.z), Vector2(facade.box.size.x, facade.box.size.z))
			var inside := plan.spots.filter(func(spot: ZonePlan.Spot) -> bool: return room.has_point(Vector2(spot.position.x, spot.position.z)))
			_check(inside.size() >= 6 and inside.size() <= 8, "%s有 %d 样东西能搜" % [name, inside.size()])
			_check(inside.filter(func(spot: ZonePlan.Spot) -> bool: return Props.ALL[spot.prop].has("holds")).size() <= 1, "%s最多一只有补给的柜子" % name)
			for spot: ZonePlan.Spot in inside:
				var path := grid.path(plan.origin + Vector3(3, 0, 0), spot.position)
				_check(not path.is_empty() and path[-1].distance_to(path[-1].clamp(spot.foot().position, spot.foot().end)) <= World.REACH, "%s里的 %s 够得着" % [name, spot.prop])
			_check(info[3].size() <= 2, "%s里的丧尸不超过两只" % name)
