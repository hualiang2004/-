class_name Summits
extends Staging
## 能爬上去的山和山上的东西。放在每一格最后：原来的树和矿石留在原处、只是跟着地面抬高，编号不变，旧存档还对得上。

## 哪一格有山：山顶离格子中心的 x、z，半径，高，小路怎么绕（见 _TRAILS），路口朝哪边（弧度，0 朝东，朝着马路），山顶上是什么（见 Tops）。
## 都在没有马路的格子里，挨着马路，开车老远就看得见。
const WHERE: Dictionary[Vector2i, Dictionary] = {
	Vector2i(1, 4): {"at": Vector2(4, -4), "radius": 53.0, "tall": 24.0, "trail": "zig", "facing": 0.0, "top": "lookout"},
	Vector2i(1, 1): {"at": Vector2(3, 6), "radius": 53.0, "tall": 23.0, "trail": "spiral", "facing": 0.3, "top": "hunters"},
	Vector2i(1, 3): {"at": Vector2(3, -8), "radius": 52.0, "tall": 19.0, "trail": "zag", "facing": 0.0, "top": "mill"},
	Vector2i(4, 0): {"at": Vector2(0, 10), "radius": 53.0, "tall": 22.0, "trail": "zig", "facing": PI * 0.5, "top": "chapel"},
	Vector2i(7, 1): {"at": Vector2(3, 0), "radius": 54.0, "tall": 27.0, "trail": "zig", "facing": 0.0, "top": "radar"},
	Vector2i(9, 1): {"at": Vector2(-3, 6), "radius": 54.0, "tall": 26.0, "trail": "zag", "facing": PI, "top": "cable"},
	Vector2i(4, 6): {"at": Vector2(3, 2), "radius": 53.0, "tall": 25.0, "trail": "spiral", "facing": 0.2, "top": "arch"},
	Vector2i(6, 5): {"at": Vector2(-2, -4), "radius": 53.0, "tall": 24.0, "trail": "zig", "facing": PI, "top": "dish"},
	Vector2i(8, 5): {"at": Vector2(0, -6), "radius": 53.0, "tall": 24.0, "trail": "zag", "facing": PI, "top": "battery"},
}
## 小路边上的旗子。
const _FLAG := Color(0.95, 0.48, 0.12)
## 小路拐弯的地方，从山脚到山顶：[偏离路口多少弧度, 爬到几成高]。zag 是 zig 照镜子。
const _TRAILS: Dictionary[String, Array] = {
	"zig": [Vector2(0.62, 0.0), Vector2(-0.70, 0.40), Vector2(0.62, 0.74), Vector2(-0.95, 0.94), Vector2(-1.35, 1.0)],
	"zag": [Vector2(-0.62, 0.0), Vector2(0.70, 0.40), Vector2(-0.62, 0.74), Vector2(0.95, 0.94), Vector2(1.35, 1.0)],
	"spiral": [Vector2(0.0, 0.0), Vector2(1.15, 0.27), Vector2(2.4, 0.53), Vector2(3.7, 0.78), Vector2(5.1, 1.0)],
}
const _WALL_PAINT := Color(0.86, 0.80, 0.66)
const _ROOF_PAINT := Color(0.72, 0.25, 0.16)

## 走得到的地方，见 Relief.open_from。
var _open: Dictionary[Vector2i, bool] = {}


func _init(plan: ZonePlan) -> void:
	super(plan, 4100 + plan.index)


## 这一格该有山就把山立起来，压在底下的小坡不要了。没有山返回空。
func raise() -> Peak:
	var where := WorldMap.cell(_plan.index)
	if not WHERE.has(where):
		return null
	var info := WHERE[where]
	var bends: Array[Vector2] = []
	for bend: Vector2 in _TRAILS[info["trail"]]:
		bends.append(bend + Vector2(info["facing"], 0))
	var center: Vector2 = info["at"]
	var peak := Peak.new(center + _corner(), info["radius"], info["tall"], bends)
	_plan.hills = _plan.hills.filter(func(hill: Hill) -> bool: return hill.middle.distance_to(peak.middle) > hill.reach() + peak.half.x)
	_plan.hills.append(peak)
	_plan.scenery = _plan.scenery.filter(func(thing: Array) -> bool: return _plan.mound(Vector2(thing[1].origin.x, thing[1].origin.z) + _corner()) > 0.0)
	return peak


## 高低量好以后叫：原来的东西抬高，山顶和山路上摆东西。
func settle(peak: Peak) -> void:
	_open = _plan.relief.open_from(Vector2(peak.trail[0].x, peak.trail[0].z))
	_reseat(peak)
	var top: String = WHERE[WorldMap.cell(_plan.index)]["top"]
	if top == "lookout":
		_lookout(peak)
	else:
		# 正面朝着小路上来的那一边。
		var center := peak.middle - _corner()
		var last := peak.trail[-1]
		_plan._plot = Transform3D(Basis(Vector3.UP, atan2(last.x - peak.middle.x, last.z - peak.middle.y)), Vector3(center.x, peak.tall + 0.02, center.y))
		Tops.new(_plan).build(top)
		var view := _plan._plot * Vector3(0, 0, 5.4)
		view.y = _ground(Vector2(view.x, view.z))
		_plan.lookouts.append(view)
	_trail_side(peak)
	_plan._plot = Transform3D.IDENTITY


## 格子中心在世界里的位置。
func _corner() -> Vector2:
	return Vector2(_plan.origin.x, _plan.origin.z)


## 格子坐标的一点，地面有多高。
func _ground(at: Vector2) -> float:
	return _plan.relief.at(at + _corner())


## 原来就在这一格的东西跟着地面抬高；挡在小路和山顶上的挪到旁边。
func _reseat(peak: Peak) -> void:
	var taken: Array[Rect2] = []
	for spot in _plan.spots:
		var at := _perch(peak, spot, taken)
		spot.position = Vector3(at.x, _ground(at), at.y)
		taken.append(spot.foot())
	var walls: Array[ZonePlan.Block] = []
	for block in _plan.walls:
		var at := Vector2(block.box.get_center().x, block.box.get_center().z)
		if _aside(peak, at, block.box.size.x * 0.5 + 0.6) != at:
			continue
		block.box.position.y += _ground(at)
		walls.append(block)
	_plan.walls = walls
	for thing in _plan.scenery:
		var at := _aside(peak, Vector2(thing[1].origin.x, thing[1].origin.z), 1.6)
		thing[1].origin = Vector3(at.x, _ground(at) - 0.2, at.y)
	for foe in _plan.foes:
		foe.position.y = _ground(Vector2(foe.position.x, foe.position.z))


## 离小路和山顶空地够远就是原地，不够就往外挪。
func _aside(peak: Peak, at: Vector2, room: float) -> Vector2:
	var here := at + _corner()
	var out := here - peak.middle
	if out.length() < Peak.TOP + room:
		return peak.middle + (out.normalized() if out.length() > 0.1 else Vector2.LEFT) * (Peak.TOP + room + 1.0) - _corner()
	for i in 6:
		var short := Peak.TRAIL + room - peak.beside(here).x
		if short <= 0.0:
			break
		here += out.normalized() * (short + 0.5)
	return here - _corner()


## 附近最近的一处放得稳、走得到、又没被 taken 占着的地方。树离山顶空地远一些，不挡屋子。
func _perch(peak: Peak, spot: ZonePlan.Spot, taken: Array[Rect2]) -> Vector2:
	var at := Vector2(spot.position.x, spot.position.z)
	var top := 6.0 if Lands.TREES.has(spot.prop) else 1.6
	var out := at + _corner() - peak.middle
	if out.length() < Peak.TOP + top:
		at = peak.middle - _corner() + (out.normalized() if out.length() > 0.1 else Vector2.LEFT) * (Peak.TOP + top + 0.5)
	var foot := spot.foot()
	foot.position -= Vector2(spot.position.x, spot.position.z)
	# 先找四周宽敞的，实在没有再将就。
	for i in 600:
		var here := at + Vector2.from_angle(i * 2.4) * sqrt(i % 300) * 1.1
		if absf(here.x) > 57.0 or absf(here.y) > 72.0 or not _is_steady(peak, here, 1.6, top, 2 if i < 300 else 1):
			continue
		var room := Rect2(foot.position + here, foot.size)
		if not taken.any(func(other: Rect2) -> bool: return other.intersects(room)):
			return here
	return at


## 站得稳、走得到，又不挡小路和山顶。free 是四周几格以内都得走得到，两米一格。
func _is_steady(peak: Peak, at: Vector2, room: float, top: float, free := 1) -> bool:
	var here := at + _corner()
	if not _plan.relief.area.grow(-3.0).has_point(here):
		return true
	if here.distance_to(peak.middle) < Peak.TOP + top or peak.beside(here).x < Peak.TRAIL + room:
		return false
	var slot := _plan.relief.slot(here)
	for x in range(-free, free + 1):
		for y in range(-free, free + 1):
			if not _open.has(slot + Vector2i(x, y)):
				return false
	return true


# ---- 山顶 ----

## 防火瞭望屋：四面大窗，红屋顶老远看得见，里面有床和无线电，门口架着望远镜。
func _lookout(peak: Peak) -> void:
	var top := peak.middle - _corner()
	# 屋子搭在山顶东边，半截平台悬在坡外，马路上一抬头就看得见；门朝北，对着小路上来的方向。
	_plan._plot = Transform3D(Basis(Vector3.UP, PI), Vector3(top.x + 5.0, peak.tall + 0.02, top.y + 1.0))
	const ROOM := Rect2(-3.0, -2.6, 6.0, 5.2)
	var a := ROOM.position
	var b := ROOM.end
	_plan._floor(Rect2(-4.3, -3.9, 8.6, 9.0), _S.WOOD)
	_plan._wall_line(Vector2(a.x, b.y), Vector2(b.x, b.y), [[0.4, 1.7, "window"], [2.4, 1.5, "door"], [4.2, 1.4, "window"]], _WALL_PAINT)
	_plan._wall_line(Vector2(a.x, a.y), Vector2(b.x, a.y), [[0.5, 2.2, "window"], [3.3, 2.2, "window"]], _WALL_PAINT)
	for x: float in [a.x, b.x]:
		_plan._wall_line(Vector2(x, a.y), Vector2(x, b.y), [[0.5, 1.9, "window"], [2.8, 1.9, "window"]], _WALL_PAINT)
	_plan._roof(ROOM, "gable", _WALL_PAINT, 0, _ROOF_PAINT)
	# 悬空那一头的柱子，台子的边梁和栏杆；门口那一面敞着。
	for z: float in [-3.6, 0.6, 4.8]:
		_part(Vector3(-4.1, -1.9, z), Vector3(0.26, 3.9, 0.26), _S.DARK_WOOD)
		_part(Vector3(-3.3, -0.9, z), Vector3(0.14, 2.4, 0.14), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, 45))
	for side: float in [-1.0, 1.0]:
		_part(Vector3(side * 4.3, 0.0, 0.6), Vector3(0.18, 0.30, 9.1), _S.DARK_WOOD)
		_part(Vector3(side * 4.2, 0.98, 0.6), Vector3(0.10, 0.10, 8.9), _S.WOOD)
		_wall(Vector3(side * 4.2, 0.5, 0.6), Vector3(0.14, 1.0, 8.9), _S.WOOD, false)
		for i in 6:
			_part(Vector3(side * 4.2, 0.5, -3.8 + i * 1.76), Vector3(0.10, 1.0, 0.10), _S.DARK_WOOD)
	_part(Vector3(0, 0.98, -3.8), Vector3(8.4, 0.10, 0.10), _S.WOOD)
	_wall(Vector3(0, 0.5, -3.8), Vector3(8.4, 1.0, 0.14), _S.WOOD, false)
	for i in 5:
		_part(Vector3(-2.8 + i * 1.4, 0.5, -3.8), Vector3(0.10, 1.0, 0.10), _S.DARK_WOOD)
	# 天线杆和一面褪色的旗。
	_part(Vector3(3.7, 4.2, -3.2), Vector3(0.10, 8.4, 0.10), _S.STEEL, _S.ROD)
	for i in 3:
		_part(Vector3(3.7, 5.6 + i * 0.9, -3.2), Vector3(1.5 - i * 0.35, 0.05, 0.05), _S.STEEL)
	_part(Vector3(3.05, 7.9, -3.2), Vector3(1.25, 0.72, 0.04), _S.ORANGE, _S.SLAB, Vector3(0, 0, -6))
	# 望远镜：三脚架上一根粗管子，对着东边的马路。
	var view := Vector2(-3.4, 4.3)
	for i in 3:
		var way := Vector2.from_angle(TAU * i / 3.0) * 0.26
		_part(Vector3(view.x + way.x, 0.55, view.y + way.y), Vector3(0.05, 1.14, 0.05), _S.DARK_WOOD, _S.ROD, Vector3(-way.y * 48.0, 0, way.x * 48.0))
	_part(Vector3(view.x - 0.1, 1.20, view.y), Vector3(0.17, 0.95, 0.17), _S.YELLOW, _S.ROD, Vector3(0, 0, 80))
	_part(Vector3(view.x - 0.5, 1.28, view.y), Vector3(0.22, 0.12, 0.22), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, 80))
	_wall(Vector3(view.x, 0.6, view.y), Vector3(0.5, 1.2, 0.5), _S.WOOD, false)
	_plan.lookouts.append(_plan._plot * Vector3(0, 0, 3.4))
	_put("bed", Vector2(-2.2, -1.4))
	_put("table", Vector2(2.2, -2.0))
	_put("locker", Vector2(0.4, -2.2))
	_put("gun_crate", Vector2(2.4, 1.6), -90)
	_put("log_pile", Vector2(6.6, -0.6), 80)
	_put("backpack", Vector2(3.5, 1.4), 30)


# ---- 路上 ----

## 山脚的木牌，拐弯处歇脚的长椅，沿路的矿石和松树。
func _trail_side(peak: Peak) -> void:
	_plan._plot = Transform3D.IDENTITY
	for point in peak.trail:
		_plan.trodden.append(Vector3(point.x - _plan.origin.x, point.z - _plan.origin.z, Peak.TRAIL + 0.3))
	_plan.trodden.append(Vector3(peak.middle.x - _plan.origin.x, peak.middle.y - _plan.origin.z, Peak.TOP - 1.0))
	var foot := peak.trail[0] - _plan.origin
	_stand(Vector2(foot.x + 2.4, foot.z + 2.4))
	_signpost()
	for i: int in [10, 20]:
		var bend := peak.trail[i] - _plan.origin
		var out := (Vector2(bend.x, bend.z) + _corner() - peak.middle).normalized()
		var at := Vector2(bend.x, bend.z) + out * 1.5
		_stand(at)
		_put("bench", Vector2.ZERO, rad_to_deg(atan2(out.x, out.y)))
	# 山上的矿石比山下多，爬一趟不白爬。
	var trees: Array = Lands.of(_plan.index)["hill_trees"]
	for kind: Array in [["ore", 7 if WorldMap.cell(_plan.index) == Vector2i(1, 4) else 4, 1.6], [trees[0] if not trees.is_empty() else "bush", 16, 2.4], ["bush", 8, 1.4]]:
		var left: int = kind[1]
		for attempt in 200:
			if left == 0:
				break
			var at := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(Peak.TOP + 4.0, peak.half.x - 4.0) + peak.middle - _corner()
			var room := Rect2(at - Vector2.ONE * kind[2], Vector2.ONE * kind[2] * 2.0)
			if not _is_steady(peak, at, kind[2], 6.0, 2) or _plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return spot.area().intersects(room)):
				continue
			_stand(at)
			_put(kind[0], Vector2.ZERO, _random.randf() * 360.0)
			left -= 1
	# 小路靠山下那一边隔一段插一面橙旗，雪地里、远处马路上也看得出路在哪儿。
	for i in range(2, peak.trail.size() - 3, 3):
		var at := Vector2(peak.trail[i].x, peak.trail[i].z)
		var out := (at - peak.middle).normalized()
		_stand(at + out * (Peak.TRAIL + 0.5) - _corner())
		_plan._plot.basis = Basis(Vector3.UP, atan2(out.x, out.y) + (0.3 if i % 2 == 0 else -0.35))
		_part(Vector3(0, 1.2, 0), Vector3(0.10, 2.7, 0.10), _S.DARK_WOOD)
		_part(Vector3(0.60, 2.15, 0), Vector3(1.15, 0.74, 0.06), _FLAG, _S.SLAB, Vector3(0, 0, -6))


## 接下来摆的东西都站在 at 这儿的地面上。
func _stand(at: Vector2) -> void:
	_plan._plot = Transform3D(Basis.IDENTITY, Vector3(at.x, _ground(at), at.y))


## 上山的路牌：一根比人高的木桩，两块箭头板，往山顶指。
func _signpost() -> void:
	_part(Vector3(0, 1.6, 0), Vector3(0.20, 3.2, 0.20), _S.DARK_WOOD)
	for i in 2:
		_part(Vector3(-0.45, 2.8 - i * 0.62, 0.14), Vector3(1.9 - i * 0.3, 0.46, 0.08), _S.WOOD if i > 0 else _ROOF_PAINT, _S.SLAB, Vector3(0, 35, 3 - i * 5))
	_wall(Vector3(0, 1.0, 0), Vector3(0.24, 2.0, 0.24), _S.WOOD, false)
