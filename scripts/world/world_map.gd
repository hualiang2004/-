class_name WorldMap
extends RefCounted
## 整张大地图：中间一块 10 列 8 行的格子，西边接着毒雾沼泽，每格 120 × 150 米，修车铺在世界原点。
## 哪一格是什么地方、马路怎么走都写在这里。不碰画面，格子里具体摆什么见 ZonePlan。
## 一开始那 80 格的编号永远不变，后来加的地方从 80 号往后排，旧存档才对得上。

const COLUMNS := 10
const ROWS := 8
## 后来加的地方：占哪几格，编号照着次序往后接。只能往最后加。
const ANNEXES: Array[Rect2i] = [Rect2i(-3, 2, 3, 6)]
const _ANNEX_LANDS: Array[Array] = [["WWW", "WWW", "WWW", "WWW", "WWW", "WWW"]]
## 所有格子放进一个大方框，左上角是哪一格、一共几列几行。框里有的地方是空的，外面是山。
const LOW := Vector2i(-3, 0)
const SPREAD := Vector2i(13, 8)
const CELL := Vector2(120.0, 150.0)
const HOME := Vector2i(2, 5)
const ROAD_HALF := 5.0
## 转弯处弯道的半径。
const BEND := 26.0

## 六个有名字的地方在哪一格，顺序和 ZonePlan.ZONES 一致。
const ZONE_CELLS: Array[Vector2i] = [
	Vector2i(2, 6), Vector2i(2, 3), Vector2i(7, 5), Vector2i(8, 1), Vector2i(5, 6), Vector2i(2, 0)]

## 每一格是哪种地形，字母见 Lands。北边在上。
const _LANDS: Array[String] = [
	"NNNNDDMSSS",
	"NNNBDDMSSS",
	"NNBBBLMSSS",
	"NFFJLLMMMM",
	"NFJJLLQQQQ",
	"NCCCFXXQQQ",
	"NCCCXXXXQQ",
	"RRRRRXXXXX",
]

## 马路经过的格子，挨着的两格之间有路相连。
const _ROADS: Array[Array] = [
	[Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7),
		Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7), Vector2i(5, 6), Vector2i(5, 5), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4),
		Vector2i(8, 4), Vector2i(8, 3), Vector2i(8, 2), Vector2i(8, 1), Vector2i(8, 0)],
	[Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6), Vector2i(7, 7), Vector2i(6, 7), Vector2i(5, 7)],
	[Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4)],
	# 城里的横街，还有北边林子里的山路。
	[Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(3, 7)],
	[Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(5, 2)],
	# 沼泽里绕一圈，往北那条以后通到水库，现在到头是塌方。
	[Vector2i(-1, 6), Vector2i(-2, 6), Vector2i(-3, 6), Vector2i(-3, 5), Vector2i(-3, 4), Vector2i(-2, 4), Vector2i(-1, 4), Vector2i(-1, 5), Vector2i(-1, 6)],
	[Vector2i(-1, 4), Vector2i(-1, 3), Vector2i(-1, 2)],
]
## 后来才从老地方穿过去的路：那几格照没有这条路来摆，东西的编号不变，最后再把路上的挪开，见 ZonePlan。
const _LATE_ROADS: Array[Array] = [[Vector2i(1, 6), Vector2i(0, 6), Vector2i(-1, 6)]]
## 没铺柏油的几格。
const _DIRT_ROADS: Array[Vector2i] = [Vector2i(0, 6),
	Vector2i(-1, 6), Vector2i(-2, 6), Vector2i(-3, 6), Vector2i(-3, 5), Vector2i(-3, 4), Vector2i(-2, 4), Vector2i(-1, 4), Vector2i(-1, 5), Vector2i(-1, 3), Vector2i(-1, 2),
	Vector2i(2, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1)]

## 山脊：开车翻不过去，只有隧道那一格留了口子。每条是连起来的格子中心。
const _RIDGE: Array[Vector2i] = [
	Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3)]
const TUNNEL := Vector2i(8, 3)

## 地图改过几版。物件编号或者房子位置变了就加一，旧存档里拆过什么会清掉，车和人挪到安全的地方。
const EDITION := 4

## 任务地点和家里各处的世界坐标，test_world 会核对它们和平面图一致。
const LANDMARKS: Dictionary[String, Vector3] = {
	"doctor_box": Vector3(-409.8, 0, 246.8),
	"ship_filter": Vector3(-606.6, 0, 260.8),
	"plan_tesla": Vector3(734.0, 0, -640.0),
	"synth": Vector3(739.6, 0, -620.0),
	"lin": Vector3(14.0, 0, -338.2),
	"tunnel": Vector3(720.0, 0, -291.0),
	"bay": Vector3(16.0, 0, 6.0),
	"bench": Vector3(19.6, 0, -11.6),
	"fire": Vector3(8.4, 0, -9.6),
	"straw": Vector3(19.2, 0, -3.8),
	"furnace": Vector3(8.6, 0, -3.0),
	"forge": Vector3(8.6, 0, -0.8),
	"door": Vector3(10.4, 0, -6.4),
	"piles": Vector3(20.4, 0, 6.0),
	"grinder": Vector3(15.2, 0, -11.6),
	"scrap": Vector3(25.0, 0, 5.4),
	"radio": Vector3(20.6, 0, -5.6),
	"city_exit": Vector3(0, 0, -74.0),
	"camp_field": Vector3(-15.0, 0, -190.0),
	"plan_fire": Vector3(616.4, 0, -19.6),
	"filter": Vector3(620.4, 0, 40.0),
	"can": Vector3(582.4, 0, -38.4),
	"sample": Vector3(18.8, 0, 129.2),
	"engine": Vector3(1.6, 0, 96.0),
	"battery": Vector3(-1.6, 0, 104.0),
	"plan_van": Vector3(379.2, 0, 108.8),
	"xiaoman": Vector3(382.7, 0, 108.6),
	"cooler": Vector3(-22.3, 0, -281.0),
	"roof_kit": Vector3(-20.8, 0, -257.0),
	"old_trailer": Vector3(-12.5, 0, -264.0),
	"wreck_fire": Vector3(620.5, 0, 2.0),
	"big_gen": Vector3(620.5, 0, 20.0),
	"cooler_pad": Vector3(733.5, 0, -609.2),
	"gen_pad": Vector3(739.5, 0, -609.2),
	"blast_plate": Vector3(703.6, 0, -565.0),
	"logger": Vector3(385.6, 0, -161.48),
	"logger_trunk": Vector3(385.6, 0, -160.8),
}

## 六个首领守在哪里，中间那块空地的中心。怎么摆见 Lairs；零号没有地盘，最后一夜从研究所南边的路上过来。
const LAIRS: Dictionary[String, Vector3] = {
	"captain": Vector3(17.0, 0, 212.0),
	"croaker": Vector3(315.0, 0, -322.0),
	"alpha": Vector3(141.0, 0, -575.0),
	"oiler": Vector3(400.0, 0, 110.0),
	"foreman": Vector3(642.0, 0, -16.0),
	"zero": Vector3(720.0, 0, -542.0),
}

enum Arm { NORTH = 1, EAST = 2, SOUTH = 4, WEST = 8 }

const WAYS: Dictionary[int, Vector2i] = {
	Arm.NORTH: Vector2i(0, -1), Arm.EAST: Vector2i(1, 0), Arm.SOUTH: Vector2i(0, 1), Arm.WEST: Vector2i(-1, 0)}

static var _arms: PackedInt32Array
static var _first_arms: PackedInt32Array
static var _slots: PackedInt32Array
static var _blocks: Array[Rect2] = []


static func count() -> int:
	return COLUMNS * ROWS + ANNEXES.reduce(func(sum: int, annex: Rect2i) -> int: return sum + annex.get_area(), 0)


## 没有这一格就取最近的。
static func index_of(at: Vector2i) -> int:
	if _slots.is_empty():
		_number()
	var local := (at - LOW).clamp(Vector2i.ZERO, SPREAD - Vector2i.ONE)
	return _slots[local.y * SPREAD.x + local.x]


static func cell(index: int) -> Vector2i:
	if index < COLUMNS * ROWS:
		return Vector2i(index % COLUMNS, index / COLUMNS)
	index -= COLUMNS * ROWS
	for annex in ANNEXES:
		if index < annex.get_area():
			return annex.position + Vector2i(index % annex.size.x, index / annex.size.x)
		index -= annex.get_area()
	return HOME


static func has_cell(at: Vector2i) -> bool:
	return Rect2i(0, 0, COLUMNS, ROWS).has_point(at) or ANNEXES.any(func(annex: Rect2i) -> bool: return annex.has_point(at))


## 大方框里每个位置是几号格子，空的地方填最近的一格。
static func _number() -> void:
	var found := PackedInt32Array()
	for y in SPREAD.y:
		for x in SPREAD.x:
			var best := 0
			var nearest := INF
			for index in count():
				var away := Vector2(cell(index) - LOW - Vector2i(x, y)).length()
				if away < nearest:
					nearest = away
					best = index
			found.append(best)
	_slots = found


## 格子中心的世界坐标。
static func origin(index: int) -> Vector3:
	var at := cell(index) - HOME
	return Vector3(at.x * CELL.x, 0, at.y * CELL.y)


static func area(index: int) -> Rect2:
	var middle := origin(index)
	return Rect2(Vector2(middle.x, middle.z) - CELL * 0.5, CELL)


## 装得下整张地图的方框。西北角有一块在地图外面，出没出界要问 beyond。
static func bounds() -> Rect2:
	return Rect2((Vector2(LOW - HOME) - Vector2.ONE * 0.5) * CELL, Vector2(SPREAD) * CELL)


## 地图由哪几块方方正正的地拼成，世界坐标。
static func blocks() -> Array[Rect2]:
	if _blocks.is_empty():
		var found: Array[Rect2] = [Rect2((-Vector2(HOME) - Vector2.ONE * 0.5) * CELL, Vector2(COLUMNS, ROWS) * CELL)]
		for annex in ANNEXES:
			found.append(Rect2((Vector2(annex.position - HOME) - Vector2.ONE * 0.5) * CELL, Vector2(annex.size) * CELL))
		_blocks = found
	return _blocks


## 离地图的边多远，在地图里面是 0。
static func beyond(at: Vector2) -> float:
	var best := INF
	for block in blocks():
		best = minf(best, at.distance_to(at.clamp(block.position, block.end)))
	return best


## 世界坐标落在哪一格，出了地图取最近的。
static func index_at(at: Vector3) -> int:
	var inside := Vector2i(floori(at.x / CELL.x + 0.5), floori(at.z / CELL.y + 0.5)) + HOME
	return index_of(inside)


## 六个大地方之一，不是的话返回 -1。
static func zone_of(index: int) -> int:
	return ZONE_CELLS.find(cell(index))


static func zone_index(zone: int) -> int:
	return index_of(ZONE_CELLS[zone])


static func home_index() -> int:
	return index_of(HOME)


## 这一格是哪种地形，见 Lands.ALL。
static func land(index: int) -> String:
	var at := cell(index)
	if index < COLUMNS * ROWS:
		return _LANDS[at.y][at.x]
	for i in ANNEXES.size():
		if ANNEXES[i].has_point(at):
			return _ANNEX_LANDS[i][at.y - ANNEXES[i].position.y][at.x - ANNEXES[i].position.x]
	return "N"


## 天色、声音和丧尸种类按 ZonePlan.ZONES 里的哪一种。
static func biome(index: int) -> int:
	return Lands.of(index)["biome"]


static func is_paved(index: int) -> bool:
	return not cell(index) in _DIRT_ROADS


## 这一格的名字：大地方有自己的名字，野外按地貌叫。
static func title(index: int) -> String:
	if index == home_index():
		return "家"
	if cell(index) == TUNNEL:
		return "采石岭隧道"
	var zone := zone_of(index)
	return ZonePlan.ZONES[zone]["name"] if zone >= 0 else Lands.of(index)["name"]


# ---- 马路 ----

## 这一格的路往哪几个方向通，Arm 按位相加，没有路是 0。
static func arms(index: int) -> int:
	if _arms.is_empty():
		_first_arms = _join(_ROADS)
		_arms = _join(_ROADS + _LATE_ROADS)
	return _arms[index]


## 不算后来穿过去的路。
static func first_arms(index: int) -> int:
	arms(index)
	return _first_arms[index] if index < COLUMNS * ROWS else _arms[index]


static func _join(roads: Array[Array]) -> PackedInt32Array:
	var found := PackedInt32Array()
	found.resize(count())
	for road in roads:
		for i in road.size() - 1:
			var step: Vector2i = road[i + 1] - road[i]
			for arm: int in WAYS:
				if WAYS[arm] == step:
					found[index_of(road[i])] |= arm
				elif WAYS[arm] == -step:
					found[index_of(road[i + 1])] |= arm
	return found


## 是不是转弯的一格：正好两个方向，而且不在一条直线上。
static func is_bend(arm_bits: int) -> bool:
	return arm_bits in [Arm.NORTH | Arm.EAST, Arm.EAST | Arm.SOUTH, Arm.SOUTH | Arm.WEST, Arm.WEST | Arm.NORTH]


## 离最近的路中线多远。只看自己这一格。
static func road_distance(at: Vector3) -> float:
	var index := index_at(at)
	var middle := origin(index)
	return local_road_distance(arms(index), Vector2(at.x - middle.x, at.z - middle.z))


## 着色器 ground.gdshader 里有一份一样的算法。
static func local_road_distance(bits: int, at: Vector2) -> float:
	if bits == 0:
		return INF
	if is_bend(bits):
		var turn := Vector2(1.0 if bits & Arm.EAST else -1.0, 1.0 if bits & Arm.SOUTH else -1.0)
		var local := at * turn
		if local.x < BEND and local.y < BEND:
			return absf(local.distance_to(Vector2(BEND, BEND)) - BEND)
		return minf(absf(local.x) if local.y >= BEND else INF, absf(local.y) if local.x >= BEND else INF)
	var best := INF
	for arm: int in WAYS:
		if bits & arm:
			var way := Vector2(WAYS[arm])
			best = minf(best, (at - way * maxf(0.0, at.dot(way))).length())
	return best


## 沿着路从一处开到另一处要经过的点，弯道已经磨圆。起点和终点先接到最近的路上。
static func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := _nearest_road_cell(from)
	var goal := _nearest_road_cell(to)
	var cells := _road_cells(start, goal)
	var points := PackedVector3Array()
	points.append(nearest_on_road(from, start))
	for i in cells.size():
		if i > 0:
			var border := (origin(cells[i - 1]) + origin(cells[i])) * 0.5
			_append_leg(points, cells[i - 1], border)
	_append_leg(points, goal, nearest_on_road(to, goal))
	return points


## 从最后一个点沿着这一格的路走到 target，中间经过格子中心时按弯道走。
static func _append_leg(points: PackedVector3Array, index: int, target: Vector3) -> void:
	var middle := origin(index)
	var from := points[-1] - middle
	var to := target - middle
	var straight := absf(from.x) < 1.0 and absf(to.x) < 1.0 or absf(from.z) < 1.0 and absf(to.z) < 1.0
	if not straight:
		if is_bend(arms(index)):
			var bits := arms(index)
			var turn := Vector3(1.0 if bits & Arm.EAST else -1.0, 0, 1.0 if bits & Arm.SOUTH else -1.0)
			var center := turn * BEND
			var a := _bend_angle(from, turn)
			var b := _bend_angle(to, turn)
			var steps := maxi(1, ceili(absf(b - a) * BEND / 4.0))
			for i in steps + 1:
				var angle := lerpf(a, b, float(i) / steps)
				points.append(middle + center - Vector3(cos(angle) * turn.x, 0, sin(angle) * turn.z) * BEND)
		else:
			# 路口：离中心几米时就开始拐。
			var before := from.limit_length(minf(from.length(), 9.0))
			var after := to.limit_length(minf(to.length(), 9.0))
			for i in 7:
				var t := i / 6.0
				points.append(middle + before * (1.0 - t) * (1.0 - t) + after * t * t)
	points.append(target)


## 弯道上的一点对应圆弧的多少度：0 是南北向那一头，90 度是东西向那一头。
static func _bend_angle(at: Vector3, turn: Vector3) -> float:
	var local := Vector2(at.x * turn.x, at.z * turn.z)
	if local.y >= BEND:
		return 0.0
	if local.x >= BEND:
		return PI * 0.5
	return clampf(atan2(BEND - local.y, BEND - local.x), 0.0, PI * 0.5)


## 路上离 at 最近的一点。
static func nearest_on_road(at: Vector3, index: int) -> Vector3:
	var middle := origin(index)
	var bits := arms(index)
	var local := Vector2(at.x - middle.x, at.z - middle.z).clamp(-CELL * 0.5, CELL * 0.5)
	if is_bend(bits):
		var turn := Vector2(1.0 if bits & Arm.EAST else -1.0, 1.0 if bits & Arm.SOUTH else -1.0)
		var folded := local * turn
		if folded.x < BEND and folded.y < BEND:
			var center := Vector2(BEND, BEND)
			folded = center + (folded - center).normalized() * BEND
		elif folded.y >= BEND and (folded.x < folded.y or folded.x < BEND):
			folded.x = 0.0
		else:
			folded.y = 0.0
		var there := folded * turn
		return middle + Vector3(there.x, 0, there.y)
	var best := Vector2.ZERO
	var nearest := INF
	for arm: int in WAYS:
		if bits & arm:
			var way := Vector2(WAYS[arm])
			var spot := way * maxf(0.0, local.dot(way))
			if spot.distance_to(local) < nearest:
				nearest = spot.distance_to(local)
				best = spot
	return middle + Vector3(best.x, 0, best.y)


## 离这儿最近的一段马路，自己这一格没有路就往最近有路的那一格看。坐标是世界坐标的 x、z。
static func toward_road(at: Vector2) -> Vector2:
	var here := Vector3(at.x, 0, at.y)
	var road := index_at(here)
	if arms(road) == 0:
		road = _nearest_road_cell(here)
	var spot := nearest_on_road(here, road)
	return Vector2(spot.x, spot.z)


static func _nearest_road_cell(at: Vector3) -> int:
	var here := index_at(at)
	if arms(here) != 0:
		return here
	var best := home_index()
	var nearest := INF
	for i in count():
		if arms(i) != 0:
			var away := nearest_on_road(at, i).distance_to(at)
			if away < nearest:
				nearest = away
				best = i
	return best


## 广度优先，经过的格子最少。
static func _road_cells(start: int, goal: int) -> Array[int]:
	var came: Dictionary[int, int] = {start: start}
	var line: Array[int] = [start]
	while not line.is_empty() and not came.has(goal):
		var here: int = line.pop_front()
		for arm: int in WAYS:
			if arms(here) & arm:
				var next := index_of(cell(here) + WAYS[arm])
				if not came.has(next):
					came[next] = here
					line.append(next)
	var cells: Array[int] = [goal]
	while cells[0] != start:
		cells.push_front(came[cells[0]])
	return cells


## 从一处到另一处的路要不要穿过隧道。
static func crosses_tunnel(points: PackedVector3Array) -> bool:
	return crosses(points, TUNNEL)


## 这条路要不要经过这一格的正中间。
static func crosses(points: PackedVector3Array, at: Vector2i) -> bool:
	var gate := origin(index_of(at))
	for i in points.size() - 1:
		if Geometry3D.get_closest_point_to_segment(gate, points[i], points[i + 1]).distance_to(gate) < 3.0:
			return true
	return false


# ---- 山脊 ----

## 这一格里的山脊往哪几个方向延伸，没有是 0。
static func ridge(index: int) -> int:
	var at := _RIDGE.find(cell(index))
	if at < 0:
		return 0
	var bits := 0
	for other: int in [at - 1, at + 1]:
		var step := Vector2i.ZERO
		if other >= 0 and other < _RIDGE.size():
			step = _RIDGE[other] - _RIDGE[at]
		else:
			# 两头一直通到地图边上。
			step = _RIDGE[at] - _RIDGE[at + 1 if other < 0 else at - 1]
		for arm: int in WAYS:
			if WAYS[arm] == step:
				bits |= arm
	return bits
