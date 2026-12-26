class_name Mines
extends Staging
## 矿点：靠着山脚的一小片矿石，后面立着几块露头的大石，走在路上就认得出。采石岭、采石场、红土峡谷和大山脚下多，
## 别处每格一片，家后面和出城第一片草坡各有一片，早早就能学会用镐子。
## 原先东一块西一块散在地上的矿石先挪过来用，编号不变，全图的矿也没多出多少；不够的再补新的，放在每一格最后。

## 每种地形一格几片，没写的一片，城区没有。
const _RICH: Dictionary[String, int] = {"M": 3, "Q": 3, "X": 3, "D": 2, "S": 2, "C": 0}
## 每种地形出什么矿，一片片轮着来。铜和硫磺要铁镐，只在远处；硫磺一块约 20 发弹药，全图只留四片。
const _KINDS: Dictionary[String, Array] = {
	"M": ["vein_iron", "vein_stone", "vein_iron", "vein_copper"], "Q": ["vein_stone", "vein_iron", "vein_iron"],
	"X": ["vein_iron", "vein_iron", "vein_iron", "vein_stone", "vein_iron", "vein_copper", "vein_iron", "vein_sulfur", "vein_iron", "vein_stone", "vein_iron", "vein_copper"],
	"S": ["vein_iron", "vein_copper", "vein_iron"],
	"D": ["vein_iron", "vein_sulfur", "vein_iron", "vein_stone", "vein_iron", "vein_stone"], "": ["vein_iron", "vein_stone", "vein_iron"]}
## 一片至少几块矿石。
const _LEAST := 3
const _MOST := 4
## 矿石前面要空出多大一块，半边长。
const _ROOM := 3.2
## 两片之间至少隔多远，离马路中线最近多远。
const _APART := 20.0
const _VERGE := 11.5
## 开局的两处指定在哪一带：离格子中心的 x、z。出什么也指定，一块块轮着来。
const _NEAR: Dictionary[Vector2i, Vector2] = {Vector2i(2, 5): Vector2(21, -27), Vector2i(2, 4): Vector2(-22, -14)}
const _FIRST: Dictionary[Vector2i, Array] = {Vector2i(2, 5): ["vein_stone"], Vector2i(2, 4): ["vein_iron", "vein_stone"]}

var _here: Vector2
var _open: Dictionary[Vector2i, bool]


func _init(plan: ZonePlan) -> void:
	super(plan, 9100 + plan.index)
	_here = Vector2(plan.origin.x, plan.origin.z)


func settle() -> void:
	var cell := WorldMap.cell(_plan.index)
	var count: int = 1 if _NEAR.has(cell) else _RICH.get(WorldMap.land(_plan.index), 1)
	if Summits.WHERE.has(cell):
		count = maxi(count, 2)
	if count == 0 or _plan.relief == null or Ground.raw:
		return
	_open = _plan.relief.open_from(_here + Slopes.new(_plan)._way_in())
	# 散着的先收起来，腾出它们占的地方。找不到矿点的原样放回去。
	var loose := _plan.loose_ore
	var homes: Array[Vector3] = []
	for spot in loose:
		homes.append(spot.position)
		spot.position.y = -1000.0
		spot.position.x += 10000.0
	var sites: Array[Transform3D] = []
	for i in count:
		var site := _find(sites)
		if site != Transform3D.IDENTITY:
			sites.append(site)
			_plan._plot = site
			_outcrop()
	var used := 0
	for i in sites.size():
		_plan._plot = sites[i]
		var share := clampi(ceili(float(loose.size() - used) / (sites.size() - i)), _LEAST, _MOST)
		var kinds: Array = _FIRST.get(cell, [_kind(i)])
		var places := _places(share)
		for j in places.size():
			var at := _plan._plot * Vector3(places[j].x, 0, places[j].y)
			at.y = _ground(Vector2(at.x, at.z))
			if used < loose.size():
				loose[used].prop = kinds[j % kinds.size()]
				loose[used].position = at
				loose[used].yaw = _yaw()
				used += 1
			else:
				_put(kinds[j % kinds.size()], places[j])
				_plan.spots[-1].yaw = _yaw()
				_plan.spots[-1].position = at
		_plan.mines.append(sites[i].origin)
	for i in range(used, loose.size()):
		loose[i].position = homes[i]
	_plan._plot = Transform3D.IDENTITY


## 这一格的第 i 片是什么矿。
func _kind(i: int) -> String:
	var cell := WorldMap.cell(_plan.index)
	var kinds: Array = _KINDS.get(WorldMap.land(_plan.index), _KINDS[""])
	return kinds[(cell.x * 3 + cell.y * 5 + i) % kinds.size()]


## 四个正方向里随便一个，再歪一点：斜着放占的外框大，会和旁边那块挤在一起。
func _yaw() -> float:
	return _random.randi() % 4 * 90.0 + _random.randf_range(-5.0, 5.0)


## 找一处摆矿的地方，正面背着山。先看指定的和朝着马路的山脚，都不行就随便找块空地。
func _find(taken: Array[Transform3D]) -> Transform3D:
	var best := Transform3D.IDENTITY
	var least := INF
	var near: Vector2 = _NEAR.get(WorldMap.cell(_plan.index), Vector2.INF)
	for hill in _plan.hills:
		for i in 40:
			var way := Vector2.from_angle(TAU * (i + _random.randf()) / 40.0)
			var at := _foot_of(hill, way) + way * (_ROOM + 0.6)
			var road := WorldMap.local_road_distance(_plan._arms, at) if _plan._arms != 0 else 40.0
			# 离马路近的好，走在路上看得见；背对马路的差一些。
			var turned := way.angle_to(WorldMap.toward_road(at + _here) - at - _here) ** 2 * 6.0
			var cost := absf(road - 24.0) + turned + _random.randf() * 12.0
			if near != Vector2.INF:
				cost = at.distance_to(near) + turned
			if cost < least and _fits(at, way, taken):
				least = cost
				best = _site(at, way)
	if best != Transform3D.IDENTITY and near == Vector2.INF:
		return best
	# 没有山脚的地方，挑一处背后地势高一些的。
	for i in 240:
		var at := Vector2(_random.randf_range(-50, 50), _random.randf_range(-64, 64))
		var way := (WorldMap.toward_road(at + _here) - at - _here).normalized()
		var cost := (_ground(at) - _ground(at - way * 7.0)) * 8.0 + (at.distance_to(near) if near != Vector2.INF else 0.0) + _random.randf() * 4.0
		if cost < least and _fits(at, way, taken):
			least = cost
			best = _site(at, way)
	return best


## 从山顶朝 way 走，走到平地的那一点。
func _foot_of(hill: Hill, way: Vector2) -> Vector2:
	var far := hill.reach() + 2.0
	while far > 1.0 and hill.lift(hill.middle + way * (far - 0.5)) <= 0.0:
		far -= 0.5
	return hill.middle + way * far - _here


func _site(at: Vector2, way: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), Vector3(at.x, _ground(at), at.y))


func _fits(at: Vector2, way: Vector2, taken: Array[Transform3D]) -> bool:
	var area := Rect2(at - Vector2.ONE * _ROOM, Vector2.ONE * _ROOM * 2.0)
	var back := at - way * 2.6
	if absf(at.x) > 55.0 or absf(at.y) > 70.0 or _plan._arms != 0 and WorldMap.local_road_distance(_plan._arms, back) < _VERGE \
			or _plan._arms != 0 and WorldMap.local_road_distance(_plan._arms, at) < _VERGE:
		return false
	if taken.any(func(site: Transform3D) -> bool: return Vector2(site.origin.x, site.origin.z).distance_to(at) < _APART):
		return false
	# 矿石前面走得到、够平、没有别的东西。
	for step: Vector2 in [Vector2.ZERO, way * 2.4, way.orthogonal() * 2.2, way.orthogonal() * -2.2]:
		if not _open.has(_plan.relief.slot(at + step + _here)) or absf(_ground(at + step) - _ground(at)) > 0.8 or _plan.worn(at + step + _here) > 0.0:
			return false
	var whole := area.merge(Rect2(back - Vector2.ONE * 2.2, Vector2.ONE * 4.4))
	if _plan.zone >= 0 and ZonePlan.PARKING.intersects(whole) or _plan._clear.any(func(kept: Rect2) -> bool: return kept.intersects(whole)) \
			or Water.depth(at + _here) > -5.0 \
			or _plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return spot.area().intersects(whole)) \
			or _plan.walls.any(func(wall: ZonePlan.Block) -> bool: return whole.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z))):
		return false
	# 山脊不在 relief 里，挨着的两段山脊中间别钻进去。
	for hill in _plan.hills:
		if hill.kind == Hill.Kind.RIDGE and [at, at + way * 2.4, at + way * 6.0, at + way.orthogonal() * 3.6, at - way.orthogonal() * 3.6].any(func(point: Vector2) -> bool: return hill.lift(point + _here) > 0.0):
			return false
	var calm := 14.0 if _NEAR.has(WorldMap.cell(_plan.index)) else 6.0
	if _plan.foes.any(func(foe: ZonePlan.Foe) -> bool: return Vector2(foe.position.x, foe.position.z).distance_to(at) < calm):
		return false
	if _plan.landmarks.values().any(func(mark: Vector3) -> bool: return Vector2(mark.x, mark.z).distance_to(at) < 8.0):
		return false
	return not _plan.roofs.any(func(roof: ZonePlan.Roof) -> bool:
		var box := roof.pose * roof.box
		return whole.grow(1.0).intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)))


## 格子坐标的一点，地面有多高。
func _ground(at: Vector2) -> float:
	return _plan.relief.at(at + _here)


## 背后露头的大石，一高两矮，脚边一圈碎石子，不长草。
func _outcrop() -> void:
	var tone := _S.ROCK if _plan.biome != 4 else _S.RUST.lerp(_S.SAND, 0.45)
	for stone: Array in [[Vector2(0.2, -2.7), 3.3, 2.7], [Vector2(-2.3, -2.2), 2.1, 1.5], [Vector2(2.4, -2.3), 1.8, 1.2]]:
		var at: Vector2 = stone[0]
		var wide: float = stone[1] * _random.randf_range(0.9, 1.15)
		var tall: float = stone[2] * _random.randf_range(0.9, 1.2)
		_wall(Vector3(at.x, tall * 0.34, at.y), Vector3(wide, tall, wide * 0.85), tone.darkened(_random.randf_range(0.0, 0.14)))
		_plan.walls[-1].shape = _S.BALL
	for i in 14:
		var out := Vector2.from_angle(_random.randf() * PI) * _random.randf_range(0.6, 2.8)
		var at := _plan._plot * Vector3(out.x, 0, out.y - 0.6)
		var size := _random.randf_range(0.14, 0.34)
		at.y = _ground(Vector2(at.x, at.z)) + size * 0.2
		_part(_plan._plot.affine_inverse() * at, Vector3(size, size * 0.7, size), tone.darkened(_random.randf() * 0.2), "rock_c", Vector3(0, i * 67.0, 0))
	_plan.trodden.append(Vector3(_plan._plot.origin.x, _plan._plot.origin.z, _ROOM))
	_plan._clear.append(Rect2(_plan._plot.origin.x - _ROOM, _plan._plot.origin.z - _ROOM, _ROOM * 2.0, _ROOM * 2.0))


## 矿石挨着大石摆成一弯，中间让得出人。
func _places(count: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in count:
		var along := (i - (count - 1) * 0.5) * (2.5 if count < 4 else 2.2)
		result.append(Vector2(along, -0.25 + absf(along) * 0.3 + _random.randf_range(-0.12, 0.12)))
	return result
