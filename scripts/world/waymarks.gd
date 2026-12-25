class_name Waymarks
extends Staging
## 路标物：老远看得见，一眼认出到了哪种地方。红土峡谷是歪斜的电线杆和石柱，草坡和江滩是停转的风车，
## 城区和采石场是生锈的油罐，出了城的大路边还有广告牌。都拆不了，所以不占编号；挡路的只有它们的脚。
## 间距：电线杆 25 米一根，石柱一格两根，油罐一格一处，风车隔一格一座。

## 电线杆离马路中线多远，隔多远一根；路口留出多大一块不放。
const _VERGE := 8.4
const _GAP := 25.0
const _CROSSING := 20.0
const _POLE_LANDS := "XFRJ"
const _TURBINE_LANDS := "FR"
const _TANK_LANDS := "CQM"
const _BOARD_LANDS := "FXR"
## 家和主街：第一次守车前走来走去的地方，已经够满了。
const _PLAIN: Array[Vector2i] = [Vector2i(2, 5), Vector2i(2, 6)]


func _init(plan: ZonePlan) -> void:
	super(plan, 7700 + plan.index)


func settle() -> void:
	var land := WorldMap.land(_plan.index)
	var cell := WorldMap.cell(_plan.index)
	if cell in _PLAIN or Ground.raw:
		return
	var odd := (cell.x + cell.y) % 2 == 1
	if land in _BOARD_LANDS and _plan._arms != 0 and odd:
		_board_by_road()
	if land in _POLE_LANDS and WorldMap.is_paved(_plan.index):
		_pole_lines()
	if land in _TANK_LANDS and _plan._arms != 0:
		_somewhere(Vector2(15.0, 11.0), 16.0, 34.0, _tanks)
	if land in _TURBINE_LANDS and not odd:
		_somewhere(Vector2(3.0, 3.0), 24.0, 52.0, _turbine)
	if land == "X":
		for i in 2:
			_somewhere(Vector2.ONE * 15.0, 22.0, 50.0, _pillar)
	_plan._plot = Transform3D.IDENTITY


## 离马路 near 到 far 米之间找一块 size 大的平地，摆上一样。找不到就算了。
func _somewhere(size: Vector2, near: float, far: float, build: Callable) -> void:
	var cell := WorldMap.cell(_plan.index)
	# 隔壁有大山，就别站在马路和山中间挡着看。
	var view := Summits.WHERE.has(cell + Vector2i.LEFT) or Summits.WHERE.has(cell + Vector2i.RIGHT)
	for i in 260:
		var at := Vector2(_random.randf_range(-50.0, 50.0), _random.randf_range(-65.0, 65.0))
		var road := WorldMap.local_road_distance(_plan._arms, at)
		if _plan._arms != 0 and (road < near or road > far) or view and absf(at.y) < 30.0 or not _is_free(Rect2(at - size * 0.5, size)) or not _is_level(Rect2(at - size * 0.5, size)):
			continue
		_plan._plot = _seat(Rect2(at - size * 0.5, size), 0.0)
		_plan._clear.append(Rect2(at - size * 0.5, size))
		build.call()
		return


## 平的、空的，也不在屋檐底下。
func _is_free(area: Rect2) -> bool:
	return _plan.is_open(area) and not _plan.roofs.any(func(roof: ZonePlan.Roof) -> bool:
		var box := roof.pose * roof.box
		return area.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)))


## 四角的高低差得不多，大件立得稳。
func _is_level(area: Rect2) -> bool:
	var ups := _corners(area)
	return ups.max() - ups.min() < 0.7


func _corners(area: Rect2) -> Array[float]:
	var ups: Array[float] = []
	for at: Vector2 in [area.get_center(), area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
		ups.append(_plan.relief.at(at + Vector2(_plan.origin.x, _plan.origin.z)) if _plan.relief != null else 0.0)
	return ups


## 立在 area 正中，按最低的那个角落地，不会悬空。
func _seat(area: Rect2, yaw: float) -> Transform3D:
	var pose := _pose(area.get_center(), yaw)
	pose.origin.y = _corners(area).min()
	return pose


# ---- 电线杆 ----

## 顺着马路一排，南北路在东边，东西路在南边。中间有东西挡着的那根不立，电线就断在那儿。
func _pole_lines() -> void:
	var arms := _plan._arms
	if WorldMap.is_bend(arms):
		return
	for upright: bool in [true, false]:
		var ahead := WorldMap.Arm.SOUTH if upright else WorldMap.Arm.EAST
		var behind := WorldMap.Arm.NORTH if upright else WorldMap.Arm.WEST
		var through := arms == ahead | behind
		var long := WorldMap.CELL.y if upright else WorldMap.CELL.x
		var count := roundi(long / _GAP)
		var before := Vector2.INF
		for i in count:
			var along := (i + 0.5) * long / count - long * 0.5
			var at := Vector2(_VERGE, along) if upright else Vector2(along, _VERGE)
			var wanted := arms & (ahead if along > 0.0 else behind) != 0 and (through or absf(along) > _CROSSING)
			if not wanted or not _is_free(Rect2(at - Vector2.ONE * 0.5, Vector2.ONE)):
				before = Vector2.INF
				continue
			_plan._plot = _seat(Rect2(at, Vector2.ZERO), 0.0 if upright else 90.0)
			_pole(_random.randf_range(-4.0, 4.0))
			if before != Vector2.INF:
				_wires(at.distance_to(before))
			before = at


## 一根电线杆，两道横担，歪 tilt 度。脚边挡住一小块。
func _pole(tilt: float) -> void:
	var turn := Vector3(0, 0, tilt)
	_part(Vector3(0, 3.7, 0), Vector3(0.24, 7.6, 0.24), _S.DARK_WOOD, _S.SLAB, turn)
	_part(Vector3(0, 6.7, 0), Vector3(2.3, 0.15, 0.17), _S.DARK_WOOD, _S.SLAB, turn)
	_part(Vector3(0, 6.0, 0), Vector3(1.6, 0.13, 0.15), _S.DARK_WOOD, _S.SLAB, turn)
	_wall(Vector3(0, 1.2, 0), Vector3(0.4, 2.4, 0.4), _S.DARK_WOOD, false)


## 接到后面那根的两根电线，中间垂下来。
func _wires(long: float) -> void:
	const PIECES := 4
	for x: float in [-1.0, 0.95]:
		for i in PIECES:
			var from := Vector3(x, 6.82 - 1.1 * sin(PI * i / PIECES), -long * i / PIECES)
			var to := Vector3(x, 6.82 - 1.1 * sin(PI * (i + 1) / PIECES), -long * (i + 1) / PIECES)
			var reach := from.distance_to(to)
			_part((from + to) * 0.5, Vector3(0.028, 0.028, reach), _S.BLACK, _S.SLAB, Vector3(rad_to_deg(asin((to.y - from.y) / reach)), 0, 0))


# ---- 大件 ----

## 停转的风车，断了半片桨。
func _turbine() -> void:
	var tall := _random.randf_range(22.0, 28.0)
	var spin := _random.randf() * TAU
	_part(Vector3(0, tall * 0.5, 0), Vector3(1.3, tall, 1.3), _S.CREAM, _S.CONE)
	_part(Vector3(0, tall, 0.3), Vector3(0.9, 0.9, 2.2), _S.RUST)
	for i in 3:
		var long := tall * (0.24 if i == 1 else 0.44)
		var turn := spin + TAU * i / 3.0
		var way := Vector3(-sin(turn), cos(turn), 0)
		_part(Vector3(0, tall, 1.6) + way * long * 0.5, Vector3(0.62, long, 0.12), _S.CREAM, _S.SLAB, Vector3(0, 0, rad_to_deg(turn)))
	_wall(Vector3(0, 1.5, 0), Vector3(1.3, 3.0, 1.3), _S.CREAM, false)


## 生锈的油罐，一个立着，一个倒了。
func _tanks() -> void:
	const STAND := Vector3(-3.6, 0, -1.0)
	_part(STAND + Vector3(0, 2.8, 0), Vector3(6.4, 5.6, 6.4), _S.RUST, _S.ROD)
	_part(STAND + Vector3(0, 5.95, 0), Vector3(6.4, 0.8, 6.4), _S.RUST.darkened(0.2), _S.CONE)
	_part(STAND + Vector3(0, 3.9, 0), Vector3(6.5, 0.7, 6.5), _S.CREAM, _S.ROD)
	for i in 6:
		_part(STAND + Vector3(0, 0.6 + i * 0.85, 3.3), Vector3(0.7, 0.07, 0.08), _S.DARK_STEEL)
	_part(Vector3(4.6, 1.5, 0.6), Vector3(3.2, 7.0, 3.2), _S.CREAM.darkened(0.15), _S.ROD, Vector3(90, 0, 0))
	# 圆的用两块方的凑，墙角不会凭空挡人。
	for size: Vector3 in [Vector3(6.2, 6.0, 3.2), Vector3(3.2, 6.0, 6.2)]:
		_wall(STAND + Vector3(0, 3.0, 0), size, _S.RUST, false)
	_wall(Vector3(4.6, 1.5, 0.6), Vector3(3.0, 3.0, 7.0), _S.CREAM, false)


## 一根石柱：七八个面，中间收一级台阶。颜色由地面材质按高度画成岩层，形状见 ZonePlan.Pillar。
func _pillar() -> void:
	var pillar := ZonePlan.Pillar.new()
	pillar.foot = _plan._plot.origin
	pillar.wide = _random.randf_range(3.6, 5.2)
	pillar.tall = pillar.wide * _random.randf_range(2.9, 3.8)
	pillar.shrink = _random.randf_range(0.6, 0.76)
	_plan.pillars.append(pillar)
	for size: Vector2 in [Vector2(2.7, 1.5), Vector2(1.5, 2.7)]:
		_wall(Vector3(0, pillar.tall * 0.5, 0), Vector3(size.x * pillar.wide, pillar.tall, size.y * pillar.wide), _S.RUST, false)


## 马路边的广告牌，正面斜着朝开过来的车。
func _board_by_road() -> void:
	for i in 80:
		var at := Vector2(_random.randf_range(-50.0, 50.0), _random.randf_range(-65.0, 65.0))
		var road := WorldMap.local_road_distance(_plan._arms, at)
		if road < 11.0 or road > 15.0 or not _is_free(Rect2(at - Vector2.ONE * 3.4, Vector2.ONE * 6.8)):
			continue
		var here := Vector2(_plan.origin.x, _plan.origin.z)
		var way := WorldMap.toward_road(at + here) - at - here
		_plan._plot = _seat(Rect2(at - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), rad_to_deg(atan2(way.x, way.y)) + (62.0 if _random.randf() < 0.5 else -62.0))
		_plan._clear.append(Rect2(at - Vector2.ONE * 3.4, Vector2.ONE * 6.8))
		_board()
		return


## 歪掉的广告牌，板子缺了两块。
func _board() -> void:
	const LEAN := Vector3(0, 0, -4)
	for x: float in [-2.6, 2.6]:
		_part(Vector3(x, 2.6, 0), Vector3(0.36, 5.2, 0.36), _S.DARK_STEEL, _S.SLAB, LEAN)
		_wall(Vector3(x, 1.2, 0), Vector3(0.4, 2.4, 0.4), _S.DARK_STEEL, false)
	for i in 5:
		for j in 2:
			if i * 2 + j in [3, 8]:
				continue
			var tone: Color = [_S.RED, _S.CREAM][j] if i % 2 == 0 else [_S.CREAM, _S.YELLOW][j]
			_part(Vector3(-3.0 + i * 1.5 + j * 0.12, 4.0 + j * 1.5, 0.2), Vector3(1.46, 1.46, 0.12), tone, _S.SLAB, LEAN)
