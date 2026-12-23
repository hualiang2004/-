extends "res://tests/test_case.gd"
## 大地图：每一格都走得通、马路都连着、任务地点到得了。只测规则，不加载画面。归地图专员。


func run() -> void:
	_test_roads()
	_test_world_is_playable()


## 整张地图：东西不重叠，任务地点和绝大多数东西都走得到。
func _test_world_is_playable() -> void:
	var marks: Dictionary[String, Vector3] = {}
	var spots := 0
	var crowded := 0.0
	for index in WorldMap.count():
		var plan := ZonePlan.new(index)
		var name := "%s（%d）" % [WorldMap.title(index), index]
		var overlaps: Array[String] = []
		var stuck: Array[String] = []
		var grid := WalkGrid.new()
		var patch := WalkGrid.Patch.new(index)
		for wall in plan.walls:
			if wall.box.position.y < 1.5:
				patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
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
			_check(starts.any(func(from: Vector3) -> bool:
				var path := grid.path(from, plan.landmarks[landmark])
				return path.size() > 0 and path[-1].distance_to(at) < 1.8), "%s的任务地点走得到：%s" % [name, landmark])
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
	_check(littered.is_empty(), "马路中线上没有东西挡着：%s" % [littered.slice(0, 5)])


static func _back(arm: int) -> int:
	for other: int in WorldMap.WAYS:
		if WorldMap.WAYS[other] == -WorldMap.WAYS[arm]:
			return other
	return 0
