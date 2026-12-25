class_name Slopes
extends Staging
## 把一格里的坡变成走得上去的：量出高低，东西跟着地面抬高，坡上的树换成砍得到的，最高的小坡顶上再放一样东西。
## 放在每一格最后，用自己的骰子：前面那些东西的编号不变，旧存档还对得上。大山归 Summits。

## 坡高过这么多，顶上才放东西。
const _WORTH := 4.0
## 第一次守车前路过的地方，坡顶只有景，不多给料。
const _PLAIN: Array[Vector2i] = [Vector2i(2, 5), Vector2i(2, 4)]
const _FLAG := Color(0.80, 0.30, 0.16)


func _init(plan: ZonePlan) -> void:
	super(plan, 6300 + plan.index)


func settle() -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var summits := Summits.new(_plan)
	var peak := summits.raise()
	var easy := _plan.hills.filter(func(hill: Hill) -> bool: return hill.kind != Hill.Kind.RIDGE)
	if easy.is_empty() and WorldMap.land(_plan.index) == "C":
		return
	for hill: Hill in easy:
		if not hill is Peak:
			hill.ease(WorldMap.toward_road(hill.middle))
	var measure := func() -> Relief:
		return Relief.new(WorldMap.area(_plan.index), func(at: Vector2) -> float:
			return Ground.swell(at) + easy.reduce(func(best: float, hill: Hill) -> float: return maxf(best, hill.lift(at)), 0.0))
	_plan.relief = measure.call()
	var open := _plan.relief.open_from(here + _way_in())
	# 坡道口被别的坡堵住了，就换到另一头。
	var shut := easy.filter(func(hill: Hill) -> bool: return not open.has(_plan.relief.slot(hill.middle)))
	if not shut.is_empty():
		for hill: Hill in shut:
			hill.ease(hill.middle * 2.0 - WorldMap.toward_road(hill.middle))
		_plan.relief = measure.call()
		open = _plan.relief.open_from(here + _way_in())
	if peak != null:
		summits.settle(peak)
	else:
		for spot in _plan.spots:
			spot.position.y = _ground(spot.position)
		for block in _plan.walls:
			block.box.position.y += _ground(block.box.get_center())
		for foe in _plan.foes:
			foe.position.y = _ground(foe.position)
	_plan._plot = Transform3D.IDENTITY
	_plant(open)
	if peak == null:
		_crown(easy, open)
	_plan._plot = Transform3D.IDENTITY


## 从哪儿开始数走得到的地方：格子正中，那儿有坡就换一处平地。
func _way_in() -> Vector2:
	for i in 200:
		var at := Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0
		if absf(at.x) < 56.0 and absf(at.y) < 70.0 and _plan.mound(at + Vector2(_plan.origin.x, _plan.origin.z)) <= 0.0:
			return at
	return Vector2.ZERO


## 格子坐标的一点，地面有多高。
func _ground(at: Vector3) -> float:
	return _plan.relief.at(Vector2(at.x + _plan.origin.x, at.z + _plan.origin.z))


## 四周都走得到，不挨着陡壁。
func _is_steady(at: Vector3, open: Dictionary[Vector2i, bool]) -> bool:
	var slot := _plan.relief.slot(Vector2(at.x + _plan.origin.x, at.z + _plan.origin.z))
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			if not open.has(slot + Vector2i(x, y)):
				return false
	return true


## 坡上够得着的树换成能砍的；石壁上的还是看的。挡在坡道上和坡顶上的不要了。
func _plant(open: Dictionary[Vector2i, bool]) -> void:
	var left: Array[Array] = []
	for thing in _plan.scenery:
		var at: Vector3 = thing[1].origin
		var flat := Vector2(at.x + _plan.origin.x, at.z + _plan.origin.z)
		at.y = _ground(at)
		if _plan.mound(flat) <= 0.0 or _plan.worn(flat) > 0.0:
			continue
		if at.y <= 0.0 or not _is_steady(at, open):
			if at.y > 0.0:
				thing[1].origin.y = at.y - 0.25
			left.append(thing)
			continue
		var room := Rect2(at.x - 0.9, at.z - 0.9, 1.8, 1.8)
		if _plan.hills.any(func(hill: Hill) -> bool: return hill.middle.distance_to(flat) < 4.5) \
				or _plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return spot.foot().intersects(room)):
			continue
		_plan._plot = Transform3D(Basis.IDENTITY, at)
		_put(thing[0], Vector2.ZERO, rad_to_deg(thing[1].basis.get_euler().y))
	_plan.scenery = left


# ---- 小坡顶 ----

## 一格里最高的那座坡，顶上有点东西，爬上去不白爬。
func _crown(easy: Array, open: Dictionary[Vector2i, bool]) -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var best: Hill = null
	for hill: Hill in easy:
		var top := hill.middle - here
		if hill.tall >= _WORTH and _is_steady(Vector3(top.x, 0, top.y), open) and (best == null or hill.tall > best.tall):
			best = hill
	if best == null:
		return
	var top := best.middle - here
	var road := WorldMap.toward_road(best.middle) - best.middle
	# 正面朝着马路，站在那儿往下看得见路。
	_plan._plot = Transform3D(Basis(Vector3.UP, atan2(road.x, road.y)), Vector3(top.x, _ground(Vector3(top.x, 0, top.y)) + 0.02, top.y))
	var plain := WorldMap.cell(_plan.index) in _PLAIN
	match _plan.index % 4:
		0:
			_cairn(plain)
		1:
			_bivouac(plain)
		2:
			_relay(plain)
		_:
			_seat(plain)


## 石头堆，插着一杆褪色的旗，后来的人都往上添一块。
func _cairn(plain: bool) -> void:
	for i in 9:
		var up := i / 3
		var way := Vector2.from_angle(TAU * i / 3.0 + up) * (0.42 - up * 0.13)
		_part(Vector3(way.x, 0.18 + up * 0.30, way.y), Vector3(0.62 - up * 0.10, 0.34, 0.52 - up * 0.08), _S.ROCK.darkened(0.06 * (i % 3)), _S.BALL, Vector3(0, i * 50.0, 0))
	_part(Vector3(0, 1.6, 0), Vector3(0.06, 2.6, 0.06), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(0.42, 2.6, 0), Vector3(0.80, 0.46, 0.03), _FLAG, _S.SLAB, Vector3(0, 0, -7))
	_wall(Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), _S.ROCK, false)
	if not plain:
		_put("ore", Vector2(-1.9, -0.7), 30)
		_put("ore", Vector2(1.7, 0.9), -20)


## 露营的人没再回来：一顶小帐篷，熄了的火堆。
func _bivouac(plain: bool) -> void:
	_part(Vector3(-1.2, 0.72, -0.9), Vector3(2.3, 1.44, 2.3), Color(0.76, 0.46, 0.22), _S.CONE)
	_part(Vector3(-1.2, 0.34, 0.02), Vector3(0.52, 0.68, 0.34), _S.BLACK)
	_wall(Vector3(-1.2, 0.6, -0.9), Vector3(1.6, 1.2, 1.6), _S.CREAM, false)
	for i in 6:
		var way := Vector2.from_angle(TAU * i / 6.0) * 0.46
		_part(Vector3(1.0 + way.x, 0.09, 0.9 + way.y), Vector3(0.28, 0.20, 0.24), _S.ROCK, _S.BALL)
	for i in 3:
		_part(Vector3(1.0, 0.12, 0.9), Vector3(0.10, 0.10, 0.66), _SOOT, _S.ROD, Vector3(90, i * 60.0, 0))
	if not plain:
		_put("backpack", Vector2(0.5, -0.9), 24)
		_put("branches", Vector2(2.3, -0.7), 60)


## 信号中继：一根拉着斜线的细杆子，底下一块太阳能板。
func _relay(plain: bool) -> void:
	_part(Vector3(0, 3.0, 0), Vector3(0.12, 6.0, 0.12), _S.STEEL, _S.ROD)
	for i in 3:
		_part(Vector3(0, 4.2 + i * 0.6, 0), Vector3(1.2 - i * 0.3, 0.05, 0.05), _S.STEEL)
		var way := Vector2.from_angle(TAU * i / 3.0 + 0.4)
		_part(Vector3(way.x * 0.95, 1.9, way.y * 0.95), Vector3(0.03, 4.3, 0.03), _S.DARK_STEEL, _S.SLAB, Vector3(way.y * -26.0, 0, way.x * 26.0))
	_part(Vector3(0, 5.95, 0), Vector3(0.14, 0.14, 0.14), _S.RED, _S.BALL)
	_part(Vector3(0.9, 0.62, 0.5), Vector3(1.3, 0.06, 0.8), Color(0.12, 0.20, 0.34), _S.SLAB, Vector3(34, 0, 0))
	_part(Vector3(0.9, 0.30, 0.4), Vector3(0.10, 0.6, 0.10), _S.DARK_STEEL)
	_wall(Vector3(0, 1.0, 0), Vector3(0.4, 2.0, 0.4), _S.STEEL, false)
	if not plain:
		_put("toolbox", Vector2(-1.4, -0.6), 10)


## 有人把沙发抬上来看日落，旁边还立着一把遮阳伞。
func _seat(plain: bool) -> void:
	_part(Vector3(1.7, 1.1, -0.4), Vector3(0.07, 2.2, 0.07), _S.WOOD, _S.ROD)
	_part(Vector3(1.7, 2.25, -0.4), Vector3(2.3, 0.55, 2.3), _FLAG.lightened(0.2), _S.CONE)
	_part(Vector3(1.6, 0.22, 0.4), Vector3(0.62, 0.44, 0.44), Color(0.30, 0.48, 0.56))
	_part(Vector3(1.6, 0.47, 0.4), Vector3(0.66, 0.07, 0.48), _S.CREAM)
	if plain:
		_put("bench", Vector2(0, -0.3))
	else:
		_put("sofa", Vector2(0, -0.4))
		_put("potatoes", Vector2(-1.8, 0.5), 20)
