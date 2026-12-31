class_name Grade
extends Staging
## 马路上下坡：把一段路连同两边的地一起抬起来，变成山口。现在只有一小段样板，在城北往东、去湖边的路上。
## 每一格先照平的摆好，最后才整片抬高，所以物件编号不变，旧存档对得上。全图地面的底图也按没抬的画。
## 坡最陡十来度，顶上一段是平的，停得住车、展得开营地。

## 东西走的那条路：路中线的 z，沿路每一处多高 [x, 高]。两处之间匀着爬，头尾各缓一截。
const ROAD := -450.0
const CLIMB: Array[Vector2] = [Vector2(62, 0), Vector2(138, 12), Vector2(176, 12), Vector2(236, 4), Vector2(264, 4), Vector2(298, 0)]
## 每一段头尾缓多长。
const _EASE := 14.0
## 路边至少平这么宽。
const _SHELF := 10.0
## 北边是山，平着伸出去一截才慢慢落回去；南边很快就落到谷里，站在路上往下看得远。
const _NORTH := Vector2(56.0, 102.0)
const _SOUTH := 38.0
## 山口南边让出一块观景台，露营地在那上头。
const _LOOKOUT := Vector2(133.0, 160.0)
const _DECK := 24.0
## 护栏立在路南，露营地那段空着：从哪儿到哪儿。
const _RAILS: Array[Vector2] = [Vector2(82, 130), Vector2(166, 230)]
const _RAIL_OUT := 8.3
const _POST := 4.0

## 没抬以前的高低。
var _before: Relief


## 世界坐标的一点抬了多少米。
static func lift(at: Vector2) -> float:
	if Ground.raw or at.x <= CLIMB[0].x or at.x >= CLIMB[-1].x or at.y <= ROAD - _NORTH.y:
		return 0.0
	var out := at.y - ROAD
	var share := 1.0
	if out < 0.0:
		share = smoothstep(_NORTH.y, _NORTH.x, -out)
	else:
		# 边弯一弯，不会一刀切。
		var shelf := _SHELF + maxf(0.0, Hill.rough(Vector2(at.x * 0.9, 40.0))) * 9.0
		shelf = lerpf(shelf, _DECK, smoothstep(0.0, 9.0, at.x - _LOOKOUT.x) * smoothstep(0.0, 9.0, _LOOKOUT.y - at.x))
		share = smoothstep(shelf + _SOUTH, shelf, out)
	return along(at.x) * share


## 路面沿路多高。
static func along(x: float) -> float:
	for i in CLIMB.size() - 1:
		var a := CLIMB[i]
		var b := CLIMB[i + 1]
		if x <= b.x:
			var far := b.x - a.x
			var gone := clampf(x - a.x, 0.0, far)
			# 先慢慢变陡，中间匀着，最后慢慢变平。
			var top := 1.0 / (far - _EASE)
			var part := gone * top - _EASE * top * 0.5
			if gone < _EASE:
				part = gone * gone * top * 0.5 / _EASE
			elif gone > far - _EASE:
				part = 1.0 - (far - gone) * (far - gone) * top * 0.5 / _EASE
			return lerpf(a.y, b.y, part)
	return 0.0


## 这一点是不是抬起来的路面，马路照样画上去。
static func carries(at: Vector2) -> bool:
	return absf(at.y - ROAD) < _SHELF and lift(at) > 0.0


static func touches(index: int) -> bool:
	return not Ground.raw and WorldMap.area(index).intersects(Rect2(CLIMB[0].x, ROAD - _NORTH.y, CLIMB[-1].x - CLIMB[0].x, _NORTH.y + _DECK + _SOUTH))


func _init(plan: ZonePlan) -> void:
	super(plan, 9100 + plan.index)


func settle() -> void:
	if not touches(_plan.index):
		return
	_before = _plan.relief
	_plan.relief = Relief.new(WorldMap.area(_plan.index), _plan.lift)
	for spot in _plan.spots:
		spot.position.y += _up(spot.position)
		if not Lands.TREES.has(spot.prop):
			spot.lean = _lean(spot)
	for block in _plan.walls + _plan.decor:
		block.box.position.y += _up(block.box.get_center())
	for part: Array in _plan.details:
		part[0].y += _up(part[0])
	for thing in _plan.scenery:
		thing[1].origin.y += _up(thing[1].origin)
	for foe in _plan.foes:
		foe.position.y += _up(foe.position)
	for roof in _plan.roofs:
		roof.pose.origin.y += _up(roof.pose.origin)
	for i in _plan.reeds.size():
		_plan.reeds[i].origin.y += _up(_plan.reeds[i].origin)
	for i in _plan.mines.size():
		_plan.mines[i].y += _up(_plan.mines[i])
	for i in _plan.lookouts.size():
		_plan.lookouts[i].y += _up(_plan.lookouts[i])
	for mark in _plan.marks:
		for i in mark.points.size():
			mark.points[i].y += _up(mark.points[i])
	_rails()


## 格子坐标的一点抬了多少。照人踩的那份高低算，东西才不悬空。
func _up(at: Vector3) -> float:
	var here := Vector2(at.x + _plan.origin.x, at.z + _plan.origin.z)
	return _plan.relief.at(here) - (_before.at(here) if _before != null else Ground.swell(here))


## 路上的废车跟着路面歪；路牌、灯杆还是直的。
func _lean(spot: ZonePlan.Spot) -> Basis:
	var at := Vector2(spot.position.x + _plan.origin.x, spot.position.z + _plan.origin.z)
	var size := Props.bounds(spot.prop).size
	if not carries(at) or size.y > maxf(size.x, size.z) * 1.6:
		return Basis.IDENTITY
	return Basis(Vector3.BACK, atan((along(at.x + 1.0) - along(at.x - 1.0)) * 0.5))


## 路南的护栏：一根根立柱，中间的波形板顺着坡走，有几截被撞歪了。两头立着警示牌。
func _rails() -> void:
	for run in _RAILS:
		for i in floori((run.y - run.x) / _POST):
			var a := run.x + i * _POST
			var middle := a + _POST * 0.5
			if absf(middle - _plan.origin.x) >= WorldMap.CELL.x * 0.5 or absf(ROAD - _plan.origin.z) > 1.0:
				continue
			var here := middle - _plan.origin.x
			var up := along(middle)
			var tilt := rad_to_deg(atan((along(a + _POST) - along(a)) / _POST))
			var bent := _random.randf() < 0.16
			var tone := Shapes.STEEL.darkened(_random.randf_range(0.0, 0.12)) if not bent else Shapes.RUST
			var long := _POST / cos(deg_to_rad(tilt)) + 0.12
			_part(Vector3(here, up + (0.62 if not bent else 0.50), _RAIL_OUT + (0.0 if not bent else 0.16)), Vector3(long, 0.30, 0.07), tone, Shapes.SLAB, Vector3(0 if not bent else 16, 0, tilt))
			_part(Vector3(here, up + (0.62 if not bent else 0.50), _RAIL_OUT - 0.05 + (0.0 if not bent else 0.16)), Vector3(long, 0.09, 0.07), tone.darkened(0.18), Shapes.SLAB, Vector3(0 if not bent else 16, 0, tilt))
			_part(Vector3(here - _POST * 0.5, along(a) + 0.38, _RAIL_OUT + 0.10), Vector3(0.12, 0.90, 0.12), Shapes.DARK_STEEL)
			_wall(Vector3(here, up + 0.35, _RAIL_OUT), Vector3(_POST, 0.9, 0.24), Shapes.STEEL, false)
