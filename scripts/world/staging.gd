class_name Staging
extends RefCounted
## 摆一处场景用的零件：姿势、颜色块、雕好的模型、挡路的方块、地上的印子，还有几样到处都用得上的东西。
## 首领的地盘和路边的小景点都从这里来。坐标从 _plan._plot 算起，摆之前先把它放到场景中心。

const _S := preload("res://scripts/art/shapes.gd")

const _BONE := Color(0.86, 0.82, 0.70)
const _SOOT := Color(0.12, 0.10, 0.09)
const _FRESH := Color(0.86, 0.66, 0.40) ## 刚锯开的木头
const _TIMBER := Color(0.42, 0.287, 0.168) ## 木头色调暗三成
## 印子离地多高，刚好盖过人行道和水泥地面。
const _MARK := 0.05

var _plan: ZonePlan
## 自己掷骰子：场景里多一样少一样，不影响这一格后面撒的树和东西的编号。
var _random := RandomNumberGenerator.new()
## 这里地面的颜色，印子照着它压深。
var _soil: Color


func _init(plan: ZonePlan, dice: int) -> void:
	_plan = plan
	_soil = Color(Lands.of(plan.index)["dirt"])
	_random.seed = dice


## 这一块不许别的东西长进来。
func _keep_clear(area: Rect2) -> void:
	var box := _plan._plot * AABB(Vector3(area.position.x, 0, area.position.y), Vector3(area.size.x, 1, area.size.y))
	_plan._clear.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))


## 占着地方的树和杂物挪到这一格别处，编号照旧；石头搬走，丧尸赶到外面去。
## area 离格子中心算，away 是丧尸挪到离它中心多远的地方。
func _claim(area: Rect2, away: Vector2) -> void:
	_plan._clear.append(area)
	_plan.walls = _plan.walls.filter(func(wall: ZonePlan.Block) -> bool:
		return wall.shape != _S.BALL or not area.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z)))
	for spot in _plan.spots:
		if not spot.area().intersects(area):
			continue
		var at := Vector2.INF
		for attempt in 6:
			at = _plan._open_spot(maxf(spot.area().size.x, spot.area().size.y) * 0.5)
			if at != Vector2.INF:
				break
		if at != Vector2.INF:
			var here := at + Vector2(_plan.origin.x, _plan.origin.z)
			spot.position = Vector3(at.x, _plan.relief.at(here) if _plan.relief != null else Ground.swell(here), at.y)
	for foe in _plan.foes:
		if area.grow(8.0).has_point(Vector2(foe.position.x, foe.position.z)):
			foe.position = Vector3(area.get_center().x + away.x, foe.position.y, area.get_center().y + away.y)


## 地面的样子改了：重新量高低，已经摆好的东西跟着抬高或者放低，编号不变。照人踩的那份高低算，东西才不悬空。
func _reground() -> void:
	var before := _plan.relief
	_plan.relief = Relief.new(WorldMap.area(_plan.index), _plan.lift)
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var up := func(at: Vector3) -> float:
		var spot := Vector2(at.x, at.z) + here
		return _plan.relief.at(spot) - (before.at(spot) if before != null else Ground.swell(spot))
	for spot in _plan.spots:
		spot.position.y += up.call(spot.position)
	for block in _plan.walls + _plan.decor:
		block.box.position.y += up.call(block.box.get_center())
	for part: Array in _plan.details:
		part[0].y += up.call(part[0])
	for thing in _plan.scenery:
		thing[1].origin.y += up.call(thing[1].origin)
	for foe in _plan.foes:
		foe.position.y += up.call(foe.position)
	for roof in _plan.roofs:
		roof.pose.origin.y += up.call(roof.pose.origin)
	for i in _plan.reeds.size():
		_plan.reeds[i].origin.y += up.call(_plan.reeds[i].origin)
	for i in _plan.mines.size():
		_plan.mines[i].y += up.call(_plan.mines[i])
	for i in _plan.lookouts.size():
		_plan.lookouts[i].y += up.call(_plan.lookouts[i])
	for mark in _plan.marks:
		for i in mark.points.size():
			mark.points[i].y += up.call(mark.points[i])


# ---- 小零件 ----

func _pose(at: Vector2, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(at.x, 0, at.y))


func _part(center: Vector3, size: Vector3, tone: Color, shape: Variant = _S.SLAB, turn := Vector3.ZERO) -> void:
	_plan.details.append([_plan._plot * center, size, tone, shape, _plan._plot.basis * Basis.from_euler(turn * (PI / 180.0))])


## 一件东西上的一块，跟着整件转和放大。
func _piece(pose: Transform3D, center: Vector3, size: Vector3, tone: Color, turn := Basis.IDENTITY, shape: Variant = _S.SLAB) -> void:
	var grow := pose.basis.get_scale().x
	_plan.details.append([_plan._plot * pose * center, size * grow, tone, shape, _plan._plot.basis * pose.basis.orthonormalized() * turn])


func _model(title: String, pose: Transform3D, tint := Color.WHITE) -> void:
	var part := Sculpts.part(title)
	_plan.details.append([_plan._plot * pose * part[0], part[1] * pose.basis.get_scale(), tint, title, _plan._plot.basis * pose.basis.orthonormalized()])


func _wall(center: Vector3, size: Vector3, tone: Color, shown := true) -> void:
	_plan._block(center, size, tone)
	_plan.walls[-1].shown = shown


func _put(prop: String, at: Vector2, yaw := 0.0) -> void:
	_plan._put(prop, at.x, at.y, yaw)


## 斜停的车挡路的方块，取一个差不多的大小。
func _foot(yaw: float, size: Vector3) -> Vector3:
	var turn := deg_to_rad(yaw)
	var wide := absf(cos(turn)) * size.x + absf(sin(turn)) * size.z
	var long := absf(sin(turn)) * size.x + absf(cos(turn)) * size.z
	return Vector3(lerpf(size.x, wide, 0.8), size.y, lerpf(size.x, long, 0.8))


# ---- 地上的印子 ----

## 地面压深一些的颜色，deep 越大越深。strong 是最浓的地方盖住多少地面。
func _deep(deep: float, strong: float) -> Color:
	return Color(_soil.darkened(deep), strong)


## 一块圆的，有点扁。
func _disc(at: Vector2, radius: float, tone: Color) -> void:
	var way := Vector2.from_angle(_random.randf() * TAU) * radius * _random.randf_range(0.85, 1.1)
	_stroke(at - way, at + way, radius * 2.0, tone)


func _stroke(from: Vector2, to: Vector2, wide: float, tone: Color) -> void:
	_ribbon([from, to], wide, tone)


func _ribbon(points: Array, wide: float, tone: Color) -> void:
	var line := PackedVector3Array()
	var up := PackedVector3Array()
	for point: Vector2 in points:
		line.append(_plan._plot * Vector3(point.x, _MARK, point.y))
		up.append(Vector3.UP)
	_plan.marks.append(Marks.Mark.new(line, up, wide, tone))


## 几个点连成顺滑的弯，大约一米一个点。
static func _curve(points: Array) -> Array:
	var result: Array = []
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var steps := ceili(a.distance_to(b))
		for j in steps:
			result.append(a.cubic_interpolate(b, points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(j) / steps))
	result.append(points[-1])
	return result


# ---- 到处用得上的东西 ----

func _bones(at: Vector2, reach: float, count: int) -> void:
	for i in count:
		var where := at + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * reach
		var pose := _pose(where, _random.randf() * 360.0)
		var long := _random.randf_range(0.35, 0.65)
		_piece(pose, Vector3(0, 0.06, 0), Vector3(0.07, 0.07, long), _BONE)
		for end: float in [-0.5, 0.5]:
			_piece(pose, Vector3(0, 0.07, end * long), Vector3(0.14, 0.09, 0.09), _BONE)


func _skull(at: Vector2, yaw: float, size: float) -> void:
	var pose := _pose(at, yaw)
	pose.basis = pose.basis.scaled(Vector3.ONE * size)
	_piece(pose, Vector3(0, 0.17, 0), Vector3(0.30, 0.28, 0.36), _BONE, Basis.IDENTITY, _S.BALL)
	_piece(pose, Vector3(0, 0.11, 0.24), Vector3(0.17, 0.14, 0.28), _BONE)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.08, 0.20, 0.15), Vector3(0.08, 0.07, 0.06), _S.BLACK)
		_piece(pose, Vector3(side * 0.17, 0.38, -0.08), Vector3(0.05, 0.32, 0.05), _BONE.darkened(0.15), Basis(Vector3.BACK, -side * 0.6))


## 烧剩下的车壳，轮胎烧没了，车身塌下去一截。up 是垫了多高，垫高的不另外挡路。
func _burnt_car(title: String, at: Vector2, yaw: float, up := 0.0) -> void:
	# 烧黑了看不出细节，用远处的简版就够。
	title += "_far"
	var part := Sculpts.part(title)
	var pose := _pose(at, yaw)
	pose.origin.y = up - 0.16
	_piece(pose, part[0] * Vector3(1, 0.82, 1), part[1] * Vector3(1, 0.82, 1), Color(0.17, 0.12, 0.10), Basis.IDENTITY, title)
	# 熏黑的车窗和车顶上的锈。
	_piece(pose, Vector3(0, 0.94, -0.15), Vector3(1.62, 0.34, 2.3), _SOOT)
	for i in 3:
		_piece(pose, Vector3(_random.randf_range(-0.4, 0.4), 1.19, _random.randf_range(-0.6, 0.5)), Vector3(_random.randf_range(0.3, 0.8), 0.04, _random.randf_range(0.3, 0.9)), _S.RUST, Basis(Vector3.UP, _random.randf() * 3.0), _S.ROD)
	if up == 0.0:
		_wall(Vector3(at.x, 0.7, at.y), _foot(yaw, Vector3(2.0, 1.4, 4.5)), _S.RUST, false)


## 铁马：倒了的平躺在地上。
func _barricade(at: Vector2, yaw: float, fallen: bool) -> void:
	var pose := _pose(at, yaw)
	if fallen:
		pose.basis *= Basis(Vector3.RIGHT, PI * 0.5)
		pose.origin.y = 0.10
	for y: float in [0.35, 1.05]:
		_piece(pose, Vector3(0, y, 0), Vector3(2.2, 0.07, 0.07), _S.STEEL)
	for i in 7:
		_piece(pose, Vector3(-1.02 + i * 0.34, 0.70, 0), Vector3(0.05, 0.70, 0.05), _S.STEEL.darkened(0.1))
	_piece(pose, Vector3(0, 0.84, 0.05), Vector3(1.1, 0.30, 0.03), _S.BLUE)
	for x: float in [-0.9, 0.9]:
		_piece(pose, Vector3(x, 0.18, 0), Vector3(0.07, 0.36, 0.60), _S.DARK_STEEL)
	if not fallen:
		_wall(Vector3(at.x, 0.55, at.y), _foot(yaw, Vector3(2.2, 1.1, 0.4)), _S.STEEL, false)


func _sandbags(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for row in 3:
		for i in 4 - row:
			_piece(pose, Vector3((i - (3 - row) * 0.5) * 0.70, 0.14 + row * 0.25, 0), Vector3(0.84, 0.34, 0.54), _S.INTERIOR.darkened(0.07 * ((i + row) % 3)), Basis(Vector3.UP, 0.12 * (i % 3 - 1)), _S.BALL)
	_wall(Vector3(at.x, 0.4, at.y), _foot(yaw, Vector3(2.6, 0.8, 0.5)), _S.SAND, false)


## 还没灭的小火，老远看得见亮光。
func _flame(at: Vector2) -> void:
	_disc(at, 1.1, Color(_SOOT, 0.85))
	for i in 5:
		var off := Vector2.from_angle(TAU * i / 5.0) * 0.24
		var tall := _random.randf_range(0.5, 1.2)
		_part(Vector3(at.x + off.x, tall * 0.5, at.y + off.y), Vector3(0.26, tall, 0.26), _S.FIRE_GLOW, _S.CONE, Vector3(_random.randf_range(-9, 9), 0, _random.randf_range(-9, 9)))
	_part(Vector3(at.x, 0.22, at.y), Vector3(0.34, 0.44, 0.34), _S.WARM_GLOW, _S.CONE)


## 一根工字钢。
func _girder(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for y: float in [0.06, 0.40]:
		_piece(pose, Vector3(0, y, 0), Vector3(5.6, 0.07, 0.36), _S.RUST)
	_piece(pose, Vector3(0, 0.23, 0), Vector3(5.6, 0.30, 0.07), _S.RUST.darkened(0.2))


## 单坡的铁皮顶，前高后低：一张压一张，新旧不一，掀掉的那张用油布补着。
func _tin_roof(at: Vector2, size: Vector2, base: float) -> void:
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.ceiling = base
	roof.box = AABB(Vector3(at.x - size.x * 0.5, base - 0.1, at.y - size.y * 0.5), Vector3(size.x, 1.6, size.y))
	var lean := atan2(0.9, size.y)
	var turn := Basis(Vector3.RIGHT, -lean)
	var middle := Vector3(at.x, base + 0.55, at.y)
	var reach := size.y + 1.1
	for x: float in [-0.5, -0.17, 0.17, 0.5]:
		roof.parts.append([middle + Vector3(x * (size.x - 0.6), -0.10, 0), Vector3(0.14, 0.18, reach - 0.3), _S.DARK_WOOD, _S.SLAB, turn])
	for z: float in [-1.0, 1.0]:
		roof.parts.append([middle + turn * Vector3(0, -0.24, z * (size.y * 0.5 - 0.3)), Vector3(size.x, 0.20, 0.18), _S.DARK_WOOD, _S.SLAB, turn])
	const SHEETS := 11
	var wide := (size.x + 1.0) / SHEETS
	for i in SHEETS:
		var from := middle + Vector3((i - (SHEETS - 1) * 0.5) * wide, 0, 0)
		if i == 7:
			roof.parts.append([from + turn * Vector3(0, 0.05, 0.3), Vector3(wide * 1.5, 0.05, reach * 0.8), _S.BLUE.darkened(0.12), _S.SLAB, turn * Basis(Vector3.UP, 0.04)])
			continue
		var tone: Color = [_S.RUST, _S.STEEL.darkened(0.12), _S.RUST.darkened(0.12), _S.RUST.lightened(0.08), _S.STEEL.darkened(0.24)][i * 3 % 5]
		var sheet := turn * Basis(Vector3.UP, _random.randf_range(-0.012, 0.012))
		roof.parts.append([from + sheet * Vector3(0, 0.02 + 0.03 * (i % 2), _random.randf_range(-0.12, 0.12)), Vector3(wide + 0.08, 0.05, reach), tone, _S.SLAB, sheet])
		for rib in 3:
			roof.parts.append([from + sheet * Vector3((rib - 1) * wide * 0.33, 0.06 + 0.03 * (i % 2), 0), Vector3(0.08, 0.05, reach), tone.darkened(0.08), _S.SLAB, sheet])
	_plan.roofs.append(roof)


func _block_post(at: Vector2, tall: float) -> void:
	_part(Vector3(at.x, tall * 0.5, at.y), Vector3(0.28, tall, 0.28), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(at.x, tall * 0.5, at.y), Vector3(0.28, tall, 0.28), _S.DARK_WOOD, false)


## 从一点连到另一点的圆木。
func _beam(from: Vector3, to: Vector3, thick: float, tone: Color) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_piece(Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5), Vector3.ZERO, Vector3(thick, from.distance_to(to), thick), tone, Basis.IDENTITY, _S.ROD)


## 一根原木，两头是新茬。
func _log(at: Vector3, long: float, thick: float, turn: Vector3) -> void:
	var shade := _random.randf_range(0.86, 1.14)
	_part(at, Vector3(thick, long, thick), Color(_TIMBER.r * shade, _TIMBER.g * shade, _TIMBER.b * shade), _S.ROD, turn)
	_part(at, Vector3(thick * 0.82, long + 0.05, thick * 0.82), _FRESH, _S.ROD, turn)
