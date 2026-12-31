class_name LateRoad
extends Staging
## 后来才从老地方穿过去的路，见 WorldMap._LATE_ROADS。这几格照没有路的样子摆完，再把路上的东西挪到路边，编号都不变，
## 旧存档里拆过什么还对得上。压在路上的土坡铲平。

## 路中线两边多宽要清干净。
const _CLEAR := 7.4
## 进沼泽的路上横着三棵大树，要电锯。
const GATE := Vector2i(0, 6)


func _init(plan: ZonePlan) -> void:
	super(plan, 5300 + plan.index)


func settle() -> void:
	var arms := WorldMap.arms(_plan.index)
	if arms == _plan._arms:
		return
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var off := func(at: Vector2) -> float: return WorldMap.local_road_distance(arms, at)
	var before := _plan.relief
	_plan.hills = _plan.hills.filter(func(hill: Hill) -> bool:
		for i in 40:
			var at := hill.middle + Vector2.from_angle(i * 2.4) * sqrt(i / 40.0) * hill.reach()
			if hill.lift(at) > 0.0 and off.call(at - here) < _CLEAR + 1.0:
				return false
		return true)
	if before != null:
		_plan.relief = Relief.new(WorldMap.area(_plan.index), _plan.lift)
	var low := func(at: Vector3) -> float: return 0.0 if before == null else _plan.relief.at(Vector2(at.x, at.z) + here) - before.at(Vector2(at.x, at.z) + here)
	var blocked := func(at: Vector3, room: float) -> bool: return off.call(Vector2(at.x, at.z)) < _CLEAR + room
	for spot in _plan.spots:
		var room := minf(3.0, maxf(spot.area().size.x, spot.area().size.y) * 0.5)
		if blocked.call(spot.position, room - 1.5):
			# 往离得近的那边推到路外面，顺着路错开一点。
			for step in 30:
				var at := Vector2(spot.position.x, spot.position.z)
				var way := _away(at, arms, spot.id)
				at += way * (0.5 + step * 0.05)
				spot.position = Vector3(at.x, 0, at.y)
				if not blocked.call(spot.position, room) and _plan.spots.all(func(other: ZonePlan.Spot) -> bool: return other == spot or not other.foot().intersects(spot.foot())):
					break
			spot.position.y = before.at(Vector2(spot.position.x, spot.position.z) + here) if before != null else 0.0
		spot.position.y += low.call(spot.position)
	_plan.walls = _plan.walls.filter(func(wall: ZonePlan.Block) -> bool: return not blocked.call(wall.box.get_center(), 0.0))
	for wall in _plan.walls:
		wall.box.position.y += low.call(wall.box.get_center())
	_plan.decor = _plan.decor.filter(func(block: ZonePlan.Block) -> bool: return not blocked.call(block.box.get_center(), 0.0))
	_plan.details = _plan.details.filter(func(part: Array) -> bool: return not blocked.call(part[0], 0.0) and low.call(part[0]) > -0.4)
	_plan.scenery = _plan.scenery.filter(func(thing: Array) -> bool: return not blocked.call(thing[1].origin, 1.0) and low.call(thing[1].origin) > -0.4)
	_plan.crops = _plan.crops.filter(func(crop: Rect2) -> bool: return not blocked.call(Vector3(crop.get_center().x, 0, crop.get_center().y), crop.size.y * 0.5))
	for foe in _plan.foes:
		foe.position.y += low.call(foe.position)
	_plan._arms = arms
	if WorldMap.cell(_plan.index) == GATE:
		_gate()


## 从路中间往外的方向。正好在路中间的，按编号分到两边。
func _away(at: Vector2, arms: int, lot: int) -> Vector2:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var on := WorldMap.nearest_on_road(Vector3(at.x + here.x, 0, at.y + here.y), _plan.index)
	var way := at + here - Vector2(on.x, on.z)
	return way.normalized() if way.length() > 0.3 else Vector2(0, 1 if lot % 2 else -1)


## 暴雨冲倒的三棵大树，横在路上；两边是翻起来的树根和石头，车绕不过去。
func _gate() -> void:
	for log_: Array in [[Vector2(-3.6, 0.6), 84.0], [Vector2(0.4, -0.8), 96.0], [Vector2(4.4, 0.4), 87.0]]:
		_put("fallen_trunk", log_[0], log_[1])
		_plan.spots[-1].position.y = 0.0
	for side: float in [-1.0, 1.0]:
		var foot := Vector2(0.4, side * 9.4)
		_part(Vector3(foot.x, 1.3, foot.y), Vector3(3.4, 3.0, 1.0), Color(0.30, 0.23, 0.16), _S.BALL, Vector3(side * 14, 0, 0))
		for i in 9:
			var way := Vector2.from_angle(TAU * i / 9.0)
			_part(Vector3(foot.x + way.x * 1.7, 1.3 + way.y * 1.5, foot.y + side * 0.3), Vector3(0.22, 1.7, 0.22), Color(0.34, 0.26, 0.18), _S.CONE, Vector3(side * 20, 0, rad_to_deg(-atan2(way.x, way.y))))
		_wall(Vector3(foot.x, 1.3, foot.y), Vector3(4.6, 2.6, 1.6), _S.WOOD, false)
		for i in 5:
			_plan._plot = Transform3D.IDENTITY
			_plan._rock(Vector2(-3.4 + i * 1.7 + 0.5 * side, side * (12.4 + 1.9 * i)), 2.4 + 0.5 * (i % 2))
