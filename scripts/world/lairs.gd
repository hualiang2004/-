class_name Lairs
extends RefCounted
## 首领的地盘：中间一块空地打架，周围是它留下的痕迹，老远就看得出这里不对劲。只负责往一张 ZonePlan 上放东西。
## 位置写在 WorldMap.LAIRS。痕迹都是死的，不挡路；石头、枯树、报废的车挡路，也撞得晕首领。

const _S := preload("res://scripts/art/shapes.gd")

## 中间空地的半径，还有不许别的东西长进来的半径。
const ARENA := 6.5
const _KEEP := 9.5

const _BONE := Color(0.86, 0.82, 0.70)
const _SOOT := Color(0.12, 0.10, 0.09)
const _ACID := Color(0.46, 0.62, 0.10)
const _BLEACHED := Color(0.88, 0.86, 0.74)
## 印子离地多高，刚好盖过人行道和水泥地面。
const _MARK := 0.05

var _plan: ZonePlan
var _random: RandomNumberGenerator
## 空地中心，从格子中心算起。
var _middle := Vector2.ZERO
## 这里地面的颜色，印子照着它压深。
var _soil: Color


func _init(plan: ZonePlan) -> void:
	_plan = plan
	_soil = Color(Lands.of(plan.index)["dirt"])
	# 自己掷骰子：痕迹多一道少一道，不影响这一格后面撒的树和东西的编号。
	_random = RandomNumberGenerator.new()
	_random.seed = 500 + plan.index


## 这一格里有首领的地盘就摆好。要在撒树和堆土坡之前叫。
func settle() -> void:
	for id in WorldMap.LAIRS:
		if id == "zero" or WorldMap.index_at(WorldMap.LAIRS[id]) != _plan.index:
			continue
		var off := WorldMap.LAIRS[id] - _plan.origin
		_middle = Vector2(off.x, off.z)
		_plan._clear.append(Rect2(_middle - Vector2.ONE * _KEEP, Vector2.ONE * _KEEP * 2.0))
		match id:
			"captain":
				_captain()
			"croaker":
				_croaker()
			"alpha":
				_alpha()
			"oiler":
				_oiler()
			"foreman":
				_foreman()


# ---- 狼王：山路边的废营地 ----

## 帐篷撕成了条，骨头堆在中间，石头和枯树上都是三道一组的抓痕。朝马路、西南、东南三面敞开。
func _alpha() -> void:
	_torn_tent(Vector2(-8.4, 1.6), 68.0, _S.ORANGE)
	_torn_tent(Vector2(6.6, 8.2), -28.0, _S.BLUE)
	# 灭了的火堆。
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0)
		_part(Vector3(1.6 + way.x * 0.62, 0.10, -2.0 + way.y * 0.62), Vector3(0.34, 0.24, 0.30), _S.ROCK, _S.BALL)
	_disc(Vector2(1.6, -2.0), 1.3, Color(_SOOT, 0.85))
	# 它睡觉的地方：一圈骨头。
	_ribs(Vector2(-2.6, 3.0), 35.0, 1.5)
	_ribs(Vector2(3.4, 4.2), -70.0, 1.1)
	_skull(Vector2(-0.6, 4.6), 160.0, 1.3)
	_skull(Vector2(-4.4, -1.6), 60.0, 0.9)
	_bones(Vector2(-1.0, 3.2), 3.4, 12)
	_bones(Vector2(3.0, -11.0), 3.0, 5)
	# 撞得晕它的树，三个口子之间各一丛。
	for at: Vector2 in [Vector2(-10.6, -4.6), Vector2(-12.4, 4.8), Vector2(-9.4, 8.6), Vector2(10.4, -4.8), Vector2(12.0, 1.4), Vector2(10.8, 6.0), Vector2(1.2, 11.4), Vector2(-3.4, 12.6)]:
		_tree(at)
	for spot: Array in [[Vector2(-7.4, -7.6), 200.0, 2.4], [Vector2(8.4, -8.2), 150.0, 2.0], [Vector2(9.6, 3.6), 262.0, 1.8]]:
		_clawed_rock(spot[0], spot[1], spot[2])
	_snag(Vector2(-10.2, -9.2), 20.0)
	_snag(Vector2(5.4, -10.8), 200.0)
	# 从马路上拖进来的，一路是爪印。
	_drag([Vector2(6.5, -19.6), Vector2(4.4, -15.4), Vector2(3.6, -10.4), Vector2(1.4, -6.0), Vector2(-1.2, -1.0)], 0.75)
	_paws([Vector2(10.0, -19.8), Vector2(6.6, -15.0), Vector2(5.4, -9.4), Vector2(3.0, -4.0)], 1.5)
	_paws([Vector2(-13.0, -20.6), Vector2(-7.0, -16.0), Vector2(-3.4, -9.0), Vector2(-2.0, -4.4)], 1.5)
	# 山路两头六十米外就看得到爪印，路边还有一副啃剩的骨架。
	_paws([Vector2(-55.0, -23.0), Vector2(-36.0, -27.0), Vector2(-13.0, -20.6)], 1.7)
	_paws([Vector2(36.0, -26.6), Vector2(22.0, -22.6), Vector2(10.0, -19.8)], 1.7)
	_ribs(Vector2(-31.0, -17.6), 60.0, 1.3)
	_skull(Vector2(-29.4, -16.4), 120.0, 1.1)
	_bones(Vector2(-31.0, -17.6), 2.6, 6)
	_paws([Vector2(-9.0, 15.0), Vector2(-6.4, 9.0), Vector2(-3.4, 5.6)], 1.5)
	_put("backpack", Vector2(3.6, -13.6), 50)
	_put("backpack", Vector2(-6.4, 5.4), -30)
	_put("log_pile", Vector2(-13.4, -1.0), 85)
	_put("barrel", Vector2(8.0, -0.4))


# ---- 防暴队长：派出所旁边的停车场 ----

## 最后一道防线：警车翻在地上，路障歪成一圈，地上全是盾牌砸出来的裂纹。
func _captain() -> void:
	_soil = _S.ASPHALT
	_plan._floor(Rect2(_middle - Vector2(9.4, 9.4), Vector2(18.8, 18.8)), _S.ASPHALT.lightened(0.05))
	for i in 5:
		_part(Vector3(9.0, 0.04, -7.0 + i * 3.4), Vector3(5.0, 0.02, 0.14), _S.WHITE.darkened(0.15), _S.SLAB)
	_police_car(Vector2(-5.6, -7.4), 62.0, 180.0)
	_police_car(Vector2(8.2, -5.4), 20.0, 0.0)
	_police_car(Vector2(5.0, 8.2), -78.0, 82.0)
	for i in 4:
		_barricade(Vector2(-8.8, 0.4 + i * 2.5), 90.0 + [8, -14, 5, 24][i], i == 2)
	for at: Vector2 in [Vector2(-2.6, 7.8), Vector2(0.4, 8.4), Vector2(9.0, 1.2)]:
		_sandbags(at, 0.0 if at.y > 5.0 else 90.0)
	for at: Array in [[Vector2(1.6, -1.2), 1.7], [Vector2(-3.4, 3.2), 1.2], [Vector2(4.6, 3.0), 1.0]]:
		_crater(at[0], at[1])
	for at: Array in [[Vector2(-1.4, -4.4), 30.0], [Vector2(3.4, 5.4), 110.0], [Vector2(-6.2, 4.6), 70.0]]:
		_shield(at[0], at[1])
	_drag([Vector2(-10.4, -3.0), Vector2(-6.0, -1.4), Vector2(-1.6, -1.0), Vector2(1.4, 1.6)], 0.5)
	_put("cones", Vector2(-9.6, -3.2))
	_put("cones", Vector2(-9.9, -5.6))
	_put("gun_crate", Vector2(9.4, 5.6), 90)


# ---- 鼓喉：湖边的浅滩 ----

## 酸烧白了芦苇，地上一摊摊冒绿的酸水，岸边搁着一条烂穿底的船。
func _croaker() -> void:
	for at: Array in [[Vector2(-4.4, -2.2), 1.5], [Vector2(3.8, 3.6), 1.9], [Vector2(-1.0, 6.4), 1.1], [Vector2(6.6, -3.6), 1.2], [Vector2(1.4, -6.8), 0.9]]:
		_puddle(at[0], at[1])
	for at: Array in [[Vector2(-8.6, -5.0), 26], [Vector2(-9.2, 3.8), 30], [Vector2(-4.6, 9.4), 24], [Vector2(5.8, 9.0), 20], [Vector2(2.8, -9.8), 22], [Vector2(9.4, 1.6), 14]]:
		_dead_reeds(at[0], at[1])
	for at: Array in [[Vector2(9.0, -7.6), 2.6], [Vector2(9.8, 6.4), 2.2], [Vector2(-3.6, -10.4), 1.8]]:
		_plan._rock(_middle + at[0], at[1])
	_snag(Vector2(10.6, -2.6), 70.0)
	_snag(Vector2(-1.4, 11.6), 160.0)
	_ribs(Vector2(-5.6, 1.4), 80.0, 0.9)
	_bones(Vector2(0, 0), 7.0, 9)
	# 拖着肚子从水里上来的一道道泥沟。
	_drag([Vector2(-11.0, -1.6), Vector2(-6.0, -0.6), Vector2(-1.6, 1.0), Vector2(3.4, 0.4)], 1.3)
	_drag([Vector2(3.4, 0.4), Vector2(9.0, -0.6), Vector2(15.0, 1.4), Vector2(21.0, -0.4)], 1.0)
	_put("backpack", Vector2(7.4, 4.6), 20)
	_put("tires", Vector2(-7.0, 7.6))


# ---- 火油尸：加油站后面的废车场 ----

## 车都烧成了壳，地上是一滩滩黑油和一串烧焦的脚印，还有几处没灭的火。
func _oiler() -> void:
	for at: Array in [[Vector2(-3.8, 2.6), 2.0], [Vector2(3.2, -3.4), 1.6], [Vector2(4.6, 4.8), 1.3], [Vector2(-5.0, -4.8), 1.1]]:
		_disc(at[0], at[1] * 1.3, Color(_SOOT, 0.92))
		_disc(at[0] + Vector2(at[1] * 0.7, at[1] * 0.5), at[1] * 0.85, Color(_SOOT, 0.9))
	_burnt_car("sedan", Vector2(-9.2, 5.0), 18.0)
	_burnt_car("pickup", Vector2(9.6, 6.2), -36.0)
	_burnt_car("sedan", Vector2(9.4, -5.4), 96.0)
	_burnt_car("pickup", Vector2(0.4, 11.0), 82.0)
	_burnt_car("sedan", Vector2(-8.8, -8.6), 124.0)
	# 摞起来的车壳，老远就看得见。
	_burnt_car("sedan", Vector2(9.7, 6.0), -20.0, 1.18)
	_burnt_car("sedan", Vector2(9.4, 6.4), -52.0, 2.26)
	for at: Vector2 in [Vector2(-9.4, 8.4), Vector2(10.2, -1.6), Vector2(-2.6, 9.0)]:
		_flame(at)
	_footprints([Vector2(-14.0, -10.0), Vector2(-7.4, -4.2), Vector2(-1.0, -0.6), Vector2(4.0, 1.8), Vector2(3.0, 7.4)])
	_footprints([Vector2(-20.0, -13.6), Vector2(-14.0, -10.0)])
	_put("tires", Vector2(-10.4, 0.6))
	_put("barrel", Vector2(6.6, 9.6))
	_put("barrel", Vector2(-6.0, 9.8))


# ---- 工头：烂尾工地的地基 ----

## 刚砌了一圈矮墙的地基，满地工字钢拖出来的深沟，墙头被扫塌了好几处。
func _foreman() -> void:
	var wall := _S.CONCRETE
	# 四个墙角留着，每边中间都塌出一个大口子。
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var tall := 1.5 if x * z > 0.0 else 1.0
			_wall(Vector3(x * 7.6, tall * 0.5, z * 9.6), Vector3(4.4, tall, 0.5), wall)
			_wall(Vector3(x * 9.6, tall * 0.5, z * 7.4), Vector3(0.5, tall, 4.0), wall)
			for i in 4:
				_part(Vector3(x * (6.0 + i * 1.05), tall + 0.45, z * 9.6), Vector3(0.05, 0.95, 0.05), _S.RUST, _S.ROD, Vector3(_random.randf_range(-14, 14), 0, _random.randf_range(-14, 14)))
	for i in 10:
		var way := Vector2.from_angle(TAU * i / 10.0 + 0.3) * _random.randf_range(8.6, 10.6)
		_part(Vector3(way.x, 0.16, way.y), Vector3(_random.randf_range(0.5, 1.1), 0.4, _random.randf_range(0.4, 0.8)), wall.darkened(_random.randf() * 0.2), _S.BOX, Vector3(_random.randf_range(-16, 16), _random.randf_range(0, 180), 0))
	# 承台上立着的柱子，它转身时会撞上。
	for at: Vector2 in [Vector2(-9.4, 0.0), Vector2(9.4, 1.0)]:
		_wall(Vector3(at.x, 1.7, at.y), Vector3(0.8, 3.4, 0.8), wall.darkened(0.06))
		for x: float in [-0.25, 0.25]:
			_part(Vector3(at.x + x, 3.9, at.y), Vector3(0.05, 1.1, 0.05), _S.RUST, _S.ROD, Vector3(0, 0, x * 40.0))
	_groove([Vector2(-37.0, 7.0), Vector2(-28.0, 3.6), Vector2(-20.0, 4.2), Vector2(-13.0, 4.6), Vector2(-6.0, 3.4), Vector2(0.0, 0.6), Vector2(4.4, -3.6), Vector2(1.0, -6.4), Vector2(-4.0, -4.6)])
	_girder(Vector2(-3.0, 13.0), 12.0)
	_girder(Vector2(-2.4, 13.8), 20.0)
	for at: Vector2 in [Vector2(2.6, 2.8), Vector2(-3.8, -1.4)]:
		_crater(at, 1.5)
	_put("bricks", Vector2(4.8, 11.6), 10)
	_put("rebar_pile", Vector2(12.6, -5.6), 0)
	_put("cones", Vector2(-11.6, 4.0))


# ---- 痕迹 ----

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
		line.append(Vector3(point.x + _middle.x, _MARK, point.y + _middle.y))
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


## 拖出来的一道印子，沿着几个点走，边上带几道细的。
func _drag(points: Array, wide: float) -> void:
	_keep_open(points)
	var line := _curve(points)
	_ribbon(line, wide * 1.5, _deep(0.66, 0.85))
	for hand: float in [-1.0, 1.0]:
		for i in range(1, line.size() - 4, 5):
			var piece: Array = []
			for j in 4:
				piece.append(line[i + j] + (line[i + j + 1] - line[i + j - 1]).orthogonal().normalized() * hand * wide * _random.randf_range(0.78, 0.90))
			_ribbon(piece, 0.16, _deep(0.62, 0.65))


## 工字钢犁出来的深沟，两边翻着一块块的土。
func _groove(points: Array) -> void:
	_keep_open(points)
	var line := _curve(points)
	_ribbon(line, 1.5, _deep(0.42, 0.6))
	_ribbon(line, 0.85, _deep(0.72, 0.85))
	for i in line.size() - 1:
		var way: Vector2 = (line[i + 1] - line[i]).normalized()
		for hand: float in [-1.0, 1.0]:
			var at: Vector2 = line[i] + way * _random.randf() * 0.6 + way.orthogonal() * hand * _random.randf_range(0.42, 0.58)
			_part(Vector3(at.x, 0.03, at.y), Vector3(_random.randf_range(0.22, 0.4), _random.randf_range(0.14, 0.26), _random.randf_range(0.5, 0.95)), _soil.darkened(0.1 + _random.randf() * 0.2), "rock_c", Vector3(0, rad_to_deg(atan2(way.x, way.y)) + _random.randf_range(-14, 14), 0))


## 印子上不长树、不放东西。
func _keep_open(points: Array) -> void:
	for i in points.size() - 1:
		for j in ceili(points[i].distance_to(points[i + 1]) / 2.0):
			_plan._clear.append(Rect2(_middle + points[i].move_toward(points[i + 1], j * 2.0) - Vector2.ONE * 1.1, Vector2.ONE * 2.2))


## 一串大爪印，左右交替。
func _paws(points: Array, size: float) -> void:
	var tone := _deep(0.74, 0.9)
	_steps(points, 1.15 * size, 0.24 * size, func(at: Vector2, way: Vector2) -> void:
		_stroke(at - way * 0.13 * size, at + way * 0.15 * size, 0.42 * size, tone)
		for i in 4:
			var toe := way.rotated((i - 1.5) * 0.50)
			_stroke(at + toe * 0.20 * size, at + toe * 0.44 * size, 0.16 * size, tone))


## 烧焦的脚印。
func _footprints(points: Array) -> void:
	_steps(points, 1.1, 0.26, func(at: Vector2, way: Vector2) -> void:
		_disc(at, 0.42, Color(_SOOT, 0.45))
		_stroke(at - way * 0.26, at + way * 0.28, 0.30, Color(_SOOT, 0.8)))


func _steps(points: Array, stride: float, apart: float, stamp: Callable) -> void:
	var hand := 1.0
	for i in points.size() - 1:
		var way: Vector2 = (points[i + 1] - points[i]).normalized()
		for j in floori(points[i].distance_to(points[i + 1]) / stride):
			stamp.call(points[i] + way * j * stride + way.orthogonal() * hand * apart, way)
			hand = -hand


## 三道一组的抓痕，划在一个雕好的模型上。look 是模型的姿势，pose 的原点在模型外面、Z 朝外，沿着 -Z 找到表面再贴上去。
func _claw(title: String, look: Transform3D, pose: Transform3D, size: float, tone: Color) -> void:
	for i in 3:
		var line := PackedVector3Array()
		var out := PackedVector3Array()
		for j in 9:
			var along := (j - 4.0) * 0.5
			var hit := _touch(title, look, pose * (Vector3((i - 1) * 0.21 - along * 0.07, along * 0.21, 0) * size), -pose.basis.z)
			if not hit.is_empty():
				line.append(hit[0] + hit[1] * 0.035 + Vector3(_middle.x, 0, _middle.y))
				out.append(hit[1])
		if line.size() > 1:
			_plan.marks.append(Marks.Mark.new(line, out, 0.15 * size, tone))


## 一条线碰到模型的哪一点：[位置, 朝外的方向]，没碰到是空的。
static func _touch(title: String, look: Transform3D, from: Vector3, way: Vector3) -> Array:
	var into := look.affine_inverse()
	var start := into * from
	var step := into.basis * way
	var data: Array = Sculpts._surface_arrays(title)[0]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var best: Array = []
	var nearest := INF
	for i in range(0, order.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start, step, points[order[i]], points[order[i + 1]], points[order[i + 2]])
		if hit != null and start.distance_squared_to(hit) < nearest:
			nearest = start.distance_squared_to(hit)
			var out := (points[order[i + 1]] - points[order[i]]).cross(points[order[i + 2]] - points[order[i]])
			best = [look * hit, (look.basis * (out if out.dot(step) < 0.0 else -out)).normalized()]
	return best


# ---- 摆在边上的东西 ----

func _put(prop: String, at: Vector2, yaw := 0.0) -> void:
	_plan._put(prop, _middle.x + at.x, _middle.y + at.y, yaw)


## 这里长什么树就放什么树，砍得到，也撞得晕首领。
func _tree(at: Vector2) -> void:
	_put("pine" if "pine" in Lands.of(_plan.index)["hill_trees"] else "tree", at, at.x * 47.0)


## 立着的枯树，树干上有抓痕。
func _snag(at: Vector2, yaw: float) -> void:
	var look := _pose(at, yaw)
	_model("burnt_a", look)
	_wall(Vector3(at.x, 1.5, at.y), Vector3(0.5, 3.0, 0.5), _S.WOOD, false)
	var turn := Basis(Vector3.UP, atan2(-at.x, -at.y))
	_claw("burnt_a", look, Transform3D(turn, Vector3(at.x, 1.5, at.y) + turn.z * 2.0), 0.9, Color(_S.WOOD.lightened(0.1), 0.8))


func _clawed_rock(at: Vector2, yaw: float, size: float) -> void:
	var look := _pose(at, yaw * 1.7)
	look.basis = look.basis.scaled(Vector3(size, size * 1.35, size))
	_model("rock_a", look, _S.ROCK.lightened(0.12))
	_wall(Vector3(at.x, size * 0.35, at.y), Vector3(size * 0.95, size * 0.7, size * 0.75), _S.ROCK, false)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_claw("rock_a", look, Transform3D(turn, Vector3(at.x, size * 0.42, at.y) + turn.z * 3.0), size * 0.55, Color(_S.ROCK.darkened(0.62), 0.85))


## 撕成条的帐篷：一面塌了，另一面剩几条布挂在架子上。
func _torn_tent(at: Vector2, yaw: float, tone: Color) -> void:
	var pose := _pose(at, yaw)
	for end: float in [-1.5, 1.5]:
		for side: float in [-1.0, 1.0]:
			_piece(pose, Vector3(side * 0.62, 0.92, end), Vector3(0.07, 2.2, 0.07), _S.WOOD, Basis(Vector3.BACK, side * 0.60))
	_piece(pose, Vector3(0, 1.80, 0), Vector3(0.07, 0.07, 3.3), _S.WOOD)
	for i in 5:
		var long: float = [1.95, 1.2, 1.95, 0.7, 1.6][i]
		var lean := Basis(Vector3.BACK, 0.60 + [0.0, 0.10, 0.03, 0.22, -0.04][i])
		_piece(pose, Vector3(0, 1.82, -1.3 + i * 0.65) + lean * Vector3(0, -long * 0.5, 0), Vector3(0.04, long, 0.56), tone.darkened(0.08 * (i % 3)), lean)
	_piece(pose, Vector3(-1.5, 0.10, 0.1), Vector3(1.9, 0.10, 2.9), tone.darkened(0.2), Basis(Vector3.UP, 0.2))
	_piece(pose, Vector3(-1.0, 0.22, -0.7), Vector3(1.0, 0.22, 1.2), tone.darkened(0.1), Basis(Vector3.UP, -0.4) * Basis(Vector3.BACK, 0.16))
	_piece(pose, Vector3(0.1, 0.05, 0), Vector3(1.4, 0.08, 2.7), _S.DENIM.darkened(0.3))
	_wall(Vector3(at.x, 0.7, at.y), Vector3(1.8, 1.4, 1.8), tone, false)


## 一副肋骨，趴在地上，size 是 1 时长一米半。
func _ribs(at: Vector2, yaw: float, size: float) -> void:
	var pose := _pose(at, yaw)
	pose.basis = pose.basis.scaled(Vector3.ONE * size)
	_piece(pose, Vector3(0, 0.62, 0), Vector3(0.12, 0.12, 1.7), _BONE)
	for i in 5:
		var z := -0.64 + i * 0.32
		var wide: float = [0.30, 0.40, 0.44, 0.38, 0.26][i]
		for side: float in [-1.0, 1.0]:
			_piece(pose, Vector3(side * wide * 0.55, 0.55, z), Vector3(wide * 1.15, 0.07, 0.09), _BONE, Basis(Vector3.BACK, -side * 0.35))
			_piece(pose, Vector3(side * wide * 1.06, 0.26, z), Vector3(0.07, 0.52, 0.09), _BONE.darkened(0.06), Basis(Vector3.BACK, side * 0.12))


func _skull(at: Vector2, yaw: float, size: float) -> void:
	var pose := _pose(at, yaw)
	pose.basis = pose.basis.scaled(Vector3.ONE * size)
	_piece(pose, Vector3(0, 0.17, 0), Vector3(0.30, 0.28, 0.36), _BONE, Basis.IDENTITY, _S.BALL)
	_piece(pose, Vector3(0, 0.11, 0.24), Vector3(0.17, 0.14, 0.28), _BONE)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.08, 0.20, 0.15), Vector3(0.08, 0.07, 0.06), _S.BLACK)
		_piece(pose, Vector3(side * 0.17, 0.38, -0.08), Vector3(0.05, 0.32, 0.05), _BONE.darkened(0.15), Basis(Vector3.BACK, -side * 0.6))


func _bones(at: Vector2, reach: float, count: int) -> void:
	for i in count:
		var where := at + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * reach
		var pose := _pose(where, _random.randf() * 360.0)
		var long := _random.randf_range(0.35, 0.65)
		_piece(pose, Vector3(0, 0.06, 0), Vector3(0.07, 0.07, long), _BONE)
		for end: float in [-0.5, 0.5]:
			_piece(pose, Vector3(0, 0.07, end * long), Vector3(0.14, 0.09, 0.09), _BONE)


## 警车，roll 是翻过来多少度。
func _police_car(at: Vector2, yaw: float, roll: float) -> void:
	var lift := 0.0 if roll == 0.0 else (1.42 if roll > 120.0 else 1.0)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(roll))
	var pose := Transform3D(turn, Vector3(at.x, lift, at.y))
	var body := Sculpts.part("sedan")
	_piece(pose, body[0], body[1], _S.WHITE, Basis.IDENTITY, "sedan")
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.995, 0.70, -0.05), Vector3(0.05, 0.30, 2.3), _S.BLUE)
		_piece(pose, Vector3(side * 0.30, 1.50, -0.1), Vector3(0.52, 0.14, 0.24), _S.BLUE if side < 0.0 else _S.RED)
	_wall(Vector3(at.x, 0.8, at.y), _foot(yaw, Vector3(2.0, 1.6, 4.4)), _S.WHITE, false)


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


## 斜停的车挡路的方块，取一个差不多的大小。
func _foot(yaw: float, size: Vector3) -> Vector3:
	var turn := deg_to_rad(yaw)
	var wide := absf(cos(turn)) * size.x + absf(sin(turn)) * size.z
	var long := absf(sin(turn)) * size.x + absf(cos(turn)) * size.z
	return Vector3(lerpf(size.x, wide, 0.8), size.y, lerpf(size.x, long, 0.8))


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
			_piece(pose, Vector3((i - (3 - row) * 0.5) * 0.70, 0.14 + row * 0.25, 0), Vector3(0.74, 0.28, 0.44), _S.SAND.darkened(0.06 * ((i + row) % 3)), Basis(Vector3.UP, 0.08 * (i % 2)), _S.BOX)
	_wall(Vector3(at.x, 0.4, at.y), _foot(yaw, Vector3(2.6, 0.8, 0.5)), _S.SAND, false)


## 丢在地上的防暴盾。
func _shield(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	_piece(pose, Vector3(0, 0.07, 0), Vector3(0.62, 0.06, 1.05), _S.DARK_STEEL, Basis(Vector3.BACK, 0.06))
	_piece(pose, Vector3(0, 0.11, -0.28), Vector3(0.44, 0.03, 0.26), _S.GLASS.lightened(0.25), Basis(Vector3.BACK, 0.06))
	_piece(pose, Vector3(0, 0.11, 0.14), Vector3(0.50, 0.03, 0.16), _S.WHITE, Basis(Vector3.BACK, 0.06))


## 砸出来的坑：放射的裂纹，边上翘起几块。
func _crater(at: Vector2, size: float) -> void:
	_disc(at, size * 0.95, _deep(0.5, 0.6))
	_disc(at, size * 0.55, _deep(0.72, 0.8))
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0 + _random.randf() * 0.5)
		_stroke(at + way * size * 0.4, at + way * size * _random.randf_range(1.0, 1.5), 0.17, _deep(0.72, 0.85))
		var chunk := at + way.rotated(0.4) * size * 0.68
		_part(Vector3(chunk.x, 0.08, chunk.y), Vector3(0.46, 0.14, 0.34) * size * 0.8, _S.CONCRETE.darkened(0.25), _S.BOX, Vector3(_random.randf_range(-22, 22), _random.randf_range(0, 180), 12))


## 酸水：周围一圈草烧黄了，边上溅出去几滴。
func _puddle(at: Vector2, radius: float) -> void:
	_disc(at, radius * 1.6, Color(_BLEACHED.darkened(0.42), 0.8))
	for i in 3:
		var off := Vector2.from_angle(TAU * i / 3.0 + _random.randf()) * radius
		_disc(at + off * 0.35, radius * _random.randf_range(0.65, 0.9), Color(_ACID, 0.95))
		_disc(at + off * _random.randf_range(1.3, 1.7), radius * _random.randf_range(0.14, 0.28), Color(_ACID, 0.9))
	_disc(at, radius * 0.5, Color(_ACID.lightened(0.25), 0.85))


## 烧白、折断的芦苇。
func _dead_reeds(at: Vector2, count: int) -> void:
	for i in count:
		var where := at + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * 1.7
		var tall := _random.randf_range(0.7, 1.9)
		var lean := Vector3(_random.randf_range(-24, 24), _random.randf_range(0, 180), _random.randf_range(-24, 24))
		_part(Vector3(where.x, tall * 0.46, where.y), Vector3(0.05, tall, 0.05), _BLEACHED.darkened(_random.randf() * 0.18), _S.SLAB, lean)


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


# ---- 小零件 ----

## 坐标都从空地中心算起。
func _pose(at: Vector2, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(at.x, 0, at.y))


func _part(center: Vector3, size: Vector3, tone: Color, shape: Variant = _S.SLAB, turn := Vector3.ZERO) -> void:
	_plan.details.append([center + Vector3(_middle.x, 0, _middle.y), size, tone, shape, Basis.from_euler(turn * (PI / 180.0))])


## 一件东西上的一块，跟着整件转和放大。
func _piece(pose: Transform3D, center: Vector3, size: Vector3, tone: Color, turn := Basis.IDENTITY, shape: Variant = _S.SLAB) -> void:
	var grow := pose.basis.get_scale().x
	_plan.details.append([pose * center + Vector3(_middle.x, 0, _middle.y), size * grow, tone, shape, pose.basis.orthonormalized() * turn])


func _model(title: String, pose: Transform3D, tint := Color.WHITE) -> void:
	var part := Sculpts.part(title)
	_plan.details.append([pose * part[0] + Vector3(_middle.x, 0, _middle.y), part[1] * pose.basis.get_scale(), tint, title, pose.basis.orthonormalized()])


func _wall(center: Vector3, size: Vector3, tone: Color, shown := true) -> void:
	_plan._block(center + Vector3(_middle.x, 0, _middle.y), size, tone)
	_plan.walls[-1].shown = shown
