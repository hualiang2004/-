class_name Steppe
extends Staging
## 干草荒原：出城往北那片开阔地，参照 Zeverland 的样子。整片地自己起伏，不是平地上加几个土包；
## 一条宽窄不一的土路弯弯绕绕串起几栋木屋；干草一片一片地长，中间露出大块沙地；大树三五棵一丛。
## 高低、土路、草密不密都只看世界坐标，相邻两格接得上，地面材质和草丛也从这里问，颜色对得上。

## 自己起伏的两格。旁边有马路和营地的 (2,4) 只换地貌，还是平的。
const ROLLING: Array[Vector2i] = [Vector2i(3, 3), Vector2i(3, 4)]
## 地面材质那张图盖住多大地方，世界坐标，一米一个像素。
const COVER := Rect2(-60, -375, 240, 300)

const _SPACE := Rect2(60, -375, 120, 300)
## 四周多宽以内慢慢落回平地。
const _RIM := 30.0
const _WHITE := Color(0.88, 0.86, 0.80)
const _BLUE := Color(0.50, 0.59, 0.65)
const _CREAM := Color(0.80, 0.72, 0.58)
const _ROOF := Color(0.42, 0.31, 0.22)
const _POST := Color(0.44, 0.34, 0.25)

## 大的坡：[中心, 半径, 多高]，都是缓而长的。
const _MOUNDS: Array[Array] = [
	[Vector2(118, -212), 50.0, 5.6], [Vector2(130, -322), 46.0, 5.0], [Vector2(92, -272), 34.0, 2.8], [Vector2(104, -118), 36.0, 2.2]]
## 木屋：[中心, 朝向的角度, 外墙, 山墙, 哪一种布置]。0 度朝南，墙是正方块，只能朝四个正方向。
const HOUSES: Array[Array] = [
	[Vector2(122, -214), -90.0, _BLUE, _WHITE, 0], [Vector2(132, -324), 0.0, _CREAM, _CREAM, 1], [Vector2(98, -120), 180.0, _WHITE, _CREAM, 2]]
## 屋子周围多大一圈是平的，再往外多远接回坡面。
const _PAD := 8.5
const _SKIRT := 20.0
## 土路：一串点，z 是这里有几米宽。
const TRACKS: Array[Array] = [
	[Vector3(5, -160, 4.4), Vector3(34, -161, 4.0), Vector3(62, -157, 3.6), Vector3(84, -168, 4.6), Vector3(97, -188, 3.4), Vector3(103, -208, 3.8),
		Vector3(96, -232, 4.8), Vector3(101, -256, 3.4), Vector3(118, -276, 3.8), Vector3(122, -300, 4.4), Vector3(108, -330, 3.4), Vector3(84, -344, 3.0), Vector3(62, -346, 2.4)],
	[Vector3(84, -168, 3.4), Vector3(108, -160, 3.4), Vector3(132, -168, 3.0), Vector3(148, -160, 3.2), Vector3(161, -157, 2.6)],
	[Vector3(102, -220, 3.0), Vector3(107, -216, 3.4), Vector3(113, -214, 5.0)],
	[Vector3(122, -300, 3.0), Vector3(126, -308, 3.4), Vector3(132, -314, 5.0)],
	[Vector3(84, -168, 3.0), Vector3(86, -148, 2.8), Vector3(97, -131, 5.0)]]
## 大树丛：[中心, 几棵]。留开沙地和屋子前面的视野。
const _GROVES: Array[Array] = [
	[Vector2(112, -186), 4], [Vector2(142, -196), 3], [Vector2(150, -226), 4], [Vector2(82, -210), 3], [Vector2(76, -246), 4], [Vector2(120, -250), 3],
	[Vector2(146, -264), 5], [Vector2(92, -302), 4], [Vector2(152, -300), 3], [Vector2(118, -344), 4], [Vector2(80, -366), 3], [Vector2(160, -350), 3],
	[Vector2(136, -142), 5], [Vector2(154, -178), 3], [Vector2(70, -128), 3], [Vector2(118, -102), 4], [Vector2(158, -108), 4], [Vector2(72, -182), 2]]

static var _broad: FastNoiseLite
static var _patch: FastNoiseLite
## 磨圆了的土路，每条是 [外框, 一串点]。
static var _tracks: Array[Array] = []

## 已经摆了东西的地方，世界坐标：x、z 和半径。
var _taken: Array[Vector3] = []


func _init(plan: ZonePlan) -> void:
	super(plan, 8800 + plan.index)
	warm_up()


## 在主线程里先准备好，别的线程只读。
static func warm_up() -> void:
	if not _tracks.is_empty():
		return
	_broad = FastNoiseLite.new()
	_broad.seed = 58
	_broad.frequency = 0.013
	_broad.fractal_octaves = 2
	_broad.fractal_gain = 0.35
	_patch = FastNoiseLite.new()
	_patch.seed = 19
	_patch.frequency = 0.021
	_patch.fractal_octaves = 3
	_patch.fractal_gain = 0.45
	var tracks: Array[Array] = []
	for line in TRACKS:
		var points := PackedVector3Array()
		for i in line.size() - 1:
			for j in 5:
				points.append((line[i] as Vector3).cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, line.size() - 1)], j / 5.0))
		points.append(line[-1])
		var box := Rect2(points[0].x, points[0].y, 0, 0)
		for point in points:
			box = box.expand(Vector2(point.x, point.y))
		tracks.append([box.grow(9.0), points])
	_tracks = tracks


static func rolls(index: int) -> bool:
	return WorldMap.cell(index) in ROLLING


# ---- 地面 ----

## 世界坐标的一点有多高。
static func lift(at: Vector2) -> float:
	var up := _open_lift(at)
	if up <= 0.0:
		return 0.0
	for house in HOUSES:
		var away := at.distance_to(house[0])
		if away < _SKIRT:
			up = lerpf(_open_lift(house[0]), up, smoothstep(_PAD, _SKIRT, away))
	return up


## 没给屋子垫平以前的高低。
static func _open_lift(at: Vector2) -> float:
	var edge := minf(minf(at.x - _SPACE.position.x, _SPACE.end.x - at.x), minf(at.y - _SPACE.position.y, _SPACE.end.y - at.y))
	# 到湖边也落回平地，露出水面。
	edge = minf(edge, -Water.depth(at) - 1.0)
	if edge <= 0.0:
		return 0.0
	var up := 1.5 + _broad.get_noise_2dv(at) * 2.6
	for mound in _MOUNDS:
		up += float(mound[2]) * smoothstep(1.0, 0.0, at.distance_to(mound[0]) / float(mound[1]))
	return maxf(0.03, (up + _broad.get_noise_2dv(at * 5.0) * 0.28) * smoothstep(0.0, _RIM, edge))


## 是不是土路，1 是路中间，路边毛毛的。
static func track(at: Vector2) -> float:
	return smoothstep(0.5, -0.6, _off_track(at) + _patch.get_noise_2dv(at * 9.0) * 1.1)


## 离土路的边多远，路上是负的，远过七八米就不细算了。
static func _off_track(at: Vector2) -> float:
	var best := 20.0
	for track in _tracks:
		if not (track[0] as Rect2).has_point(at):
			continue
		var line: PackedVector3Array = track[1]
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var from := Vector2(a.x, a.y)
			var way := Vector2(b.x, b.y) - from
			var t := clampf((at - from).dot(way) / way.length_squared(), 0.0, 1.0)
			best = minf(best, at.distance_to(from + way * t) - lerpf(a.z, b.z, t) * 0.5)
	return best


## 这一点地上是什么，0 到 1：r 土路，g 干草有多密，b 裸沙。
static func cover(at: Vector2) -> Color:
	var bend := Vector2(_patch.get_noise_2dv(at * 0.8 + Vector2(900, 0)), _patch.get_noise_2dv(at * 0.8 - Vector2(0, 900))) * 3.0
	var off := _off_track(at + bend)
	var path := smoothstep(0.5, -0.6, off + _patch.get_noise_2dv(at * 9.0) * 1.1)
	var lush := _patch.get_noise_2dv(at) * 1.7 + 0.46
	for house in HOUSES:
		lush -= smoothstep(12.0, 5.0, at.distance_to(house[0])) * 0.9
	var grass := smoothstep(0.24, 0.86, lush) * smoothstep(0.2, 4.5, off)
	return Color(path, grass, smoothstep(0.34, -0.10, lush) * (1.0 - path))


static func cover_image() -> Image:
	var image := Image.create(int(COVER.size.x), int(COVER.size.y), false, Image.FORMAT_RGB8)
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, cover(COVER.position + Vector2(x + 0.5, y + 0.5)))
	return image


## 整片起伏的地当成一座铺满全格的坡，画坡面、踩地和寻路都照旧。
class Swell:
	extends Hill

	func _init(index: int) -> void:
		var space := WorldMap.area(index)
		super(space.get_center(), space.size * 0.5, 0.0, 8.0)
		eased = true

	func reach() -> float:
		return half.length()

	func lift(at: Vector2) -> float:
		return Steppe.lift(at)

	func worn(at: Vector2) -> float:
		return Steppe.track(at)


# ---- 摆东西 ----

func fill() -> void:
	_plan.hills.append(Swell.new(_plan.index))
	_plan.relief = Relief.new(WorldMap.area(_plan.index), Steppe.lift)
	for house in HOUSES:
		if _owns(house[0]):
			_taken.append(Vector3(house[0].x, house[0].y, 9.0))
			_stand(house[0], house[1])
			_house(house[2], house[3], house[4])
	for grove in _GROVES:
		if _owns(grove[0]):
			_grove(grove[0], grove[1])
	_strew("tree", 7, 2.4, 0.25, 0.8)
	_strew("bush", 34, 0.9, 0.05, 0.75)
	_strew("branches", 7, 0.9, 0.0, 1.0)
	_strew("stones", 7, 0.8, 0.0, 0.5)
	_strew("ore", 3, 1.2, 0.0, 0.5)
	_strew("backpack", 1, 0.8, 0.0, 1.0)
	_rocks(9)
	_tumble(12)
	for i in 4:
		var at := _spot(3.0, 0.0, 1.0)
		if at != Vector2.INF:
			var foe := ZonePlan.Foe.new()
			foe.kind = "walker" if i < 3 else "wolf"
			foe.position = _local(at)
			_plan.foes.append(foe)
	_plan._plot = Transform3D.IDENTITY


## 土路经过的地方不长树、不放东西。旁边那格是平的，照老办法摆，先叫这个。
static func keep_track_clear(plan: ZonePlan) -> void:
	warm_up()
	for each in _tracks:
		for point: Vector3 in each[1]:
			if WorldMap.area(plan.index).has_point(Vector2(point.x, point.y)):
				var room := point.z * 0.5 + 0.6
				plan._clear.append(Rect2(point.x - plan.origin.x - room, point.y - plan.origin.z - room, room * 2.0, room * 2.0))


func _owns(at: Vector2) -> bool:
	return WorldMap.area(_plan.index).has_point(at)


## 世界坐标换成格子坐标，落在地面上。
func _local(at: Vector2) -> Vector3:
	return Vector3(at.x - _plan.origin.x, _plan.relief.at(at), at.y - _plan.origin.z)


func _stand(at: Vector2, yaw: float) -> void:
	_plan._plot = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), _local(at))


## 随便找一处空地，草密不密要在 low 到 high 之间。路上不摆，找不到返回 INF。
func _spot(room: float, low: float, high: float) -> Vector2:
	var area := WorldMap.area(_plan.index).grow(-3.0)
	for i in 60:
		var at := area.position + Vector2(_random.randf(), _random.randf()) * area.size
		var ground := Steppe.cover(at)
		if ground.g < low or ground.g > high or _off_track(at) < room + 0.8 or Water.depth(at) > -3.0 or _is_taken(at, room):
			continue
		return at
	return Vector2.INF


func _is_taken(at: Vector2, room: float) -> bool:
	return _taken.any(func(other: Vector3) -> bool: return at.distance_to(Vector2(other.x, other.y)) < other.z + room)


func _strew(prop: String, count: int, room: float, low: float, high: float) -> void:
	for i in count:
		var at := _spot(room, low, high)
		if at != Vector2.INF:
			_drop(prop, at, room)


func _drop(prop: String, at: Vector2, room: float) -> void:
	_taken.append(Vector3(at.x, at.y, room))
	_stand(at, 0.0)
	_put(prop, Vector2.ZERO, _random.randf() * 360.0)


## 三五棵大树一丛，脚边长几蓬灌木。
func _grove(middle: Vector2, count: int) -> void:
	for i in count + 3:
		var big := i < count
		for attempt in 12:
			var at := middle + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.0, 7.5 if big else 9.0)
			var room := 1.5 if big else 0.8
			if _owns(at) and _off_track(at) > room + 0.6 and Water.depth(at) < -3.0 and not _is_taken(at, room):
				_drop("tree" if big else "bush", at, room)
				break


func _rocks(count: int) -> void:
	for i in count:
		var size := _random.randf_range(0.5, 1.9)
		var at := _spot(size * 0.7, 0.0, 0.7)
		if at == Vector2.INF:
			continue
		_taken.append(Vector3(at.x, at.y, size * 0.7))
		_stand(at, _random.randi_range(0, 3) * 90.0)
		_plan._rock(Vector2.ZERO, size)


## 风吹过来的干草团，只是看的。
func _tumble(count: int) -> void:
	for i in count:
		var at := _spot(0.6, 0.0, 0.4)
		if at != Vector2.INF:
			_stand(at, _random.randf() * 360.0)
			_model("tumble" if Sculpts.has("tumble") else "bush_burnt", Transform3D(Basis.from_scale(Vector3.ONE * _random.randf_range(0.7, 1.1)), Vector3.ZERO))


# ---- 木屋 ----

## 一间带门廊的木板屋，正面朝 +Z。side 是前后墙的颜色，gable 是两头山墙的颜色。
func _house(side: Color, gable: Color, kind: int) -> void:
	const AREA := Rect2(-5.0, -4.2, 10.0, 7.2)
	const TALL := ZonePlan.WALL_HEIGHT
	var a := AREA.position
	var b := AREA.end
	_plan._floor(AREA, _S.WOOD.darkened(0.12))
	_plan._wall_line(Vector2(a.x, b.y), Vector2(b.x, b.y), [[1.2, 1.5, "window"], [4.2, 1.6, "door"], [7.2, 1.5, "window"]], side)
	_plan._wall_line(a, Vector2(b.x, a.y), [[1.6, 1.4, "window"], [6.6, 1.6, "door"]], side)
	_plan._wall_line(a, Vector2(a.x, b.y), [[2.8, 1.5, "window"]], gable)
	_plan._wall_line(Vector2(b.x, a.y), b, [[2.8, 1.5, "window"]], gable)
	_roof(AREA, gable, TALL)
	_porch(AREA, TALL)
	# 屋脚一圈石头，坡面有点不平也看不到缝。
	for x: float in [a.x, b.x]:
		_part(Vector3(x, -0.05, AREA.get_center().y), Vector3(0.44, 0.44, AREA.size.y + 0.4), _S.ROCK.darkened(0.1))
	for spot: Array in [
			[["bed", -3.6, -2.9, 0], ["cabinet", 1.0, -3.7, 0], ["table", -0.4, -0.4, 0], ["chair", -0.4, 0.8, 180], ["sofa", 4.1, -0.6, -90], ["trash", 6.4, 1.4, 0], ["barrel", -6.2, -2.0, 0]],
			[["bed", 3.8, -2.9, 0], ["wardrobe", -3.6, -3.6, 0], ["table", 0.4, -0.6, 0], ["chair", 1.8, -0.6, -90], ["trash", 3.9, 2.0, 0], ["farm_tools", -6.4, 0.6, 90], ["potatoes", 6.4, -1.0, 0]],
			[["sofa", -4.1, 0.2, 90], ["bookcase", -3.4, -3.8, 0], ["table", 1.2, -1.0, 0], ["chair", 1.2, 0.2, 180], ["cabinet", 4.3, -2.6, -90], ["trash", -1.2, -3.6, 0], ["tires", 6.6, -2.4, 0]]][kind]:
		_put(spot[0], Vector2(spot[1], spot[2]), spot[3])


## 人字顶，比城里的陡，屋檐挑出去一截。
func _roof(area: Rect2, wall: Color, base: float) -> void:
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.ceiling = base
	roof.closed = true
	var parts := roof.parts
	var center := area.get_center()
	var half := area.size.y * 0.5 + 0.12
	var rise := half * 0.78
	var angle := atan2(rise, half)
	var long := Vector2(half, rise).length() + 0.62
	for hand: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, angle * hand)
		var down := turn * Vector3(0, 0, hand)
		var ridge := Vector3(center.x, base + rise + 0.22, center.y)
		parts.append([ridge + down * long * 0.5, Vector3(area.size.x + 1.0, 0.13, long), _ROOF, _S.SLAB, turn])
		# 一排排叠着的木瓦，每排深浅不同，缺了几块。
		for i in 7:
			parts.append([ridge + down * long * (i + 0.62) / 7.0 + turn * Vector3(0, 0.085, 0), Vector3(area.size.x + 1.04, 0.05, long / 7.0 - 0.10), _ROOF.lightened(0.05 * (i % 3)), _S.SLAB, turn])
		for end: float in [-1.0, 1.0]:
			parts.append([ridge + down * long * 0.5 + Vector3(end * (area.size.x * 0.5 + 0.48), -0.12, 0), Vector3(0.10, 0.34, long), _WHITE.darkened(0.08), _S.SLAB, turn])
	for end: float in [-1.0, 1.0]:
		for i in 14:
			var wide := (half * 2.0) * (1.0 - i / 14.0)
			parts.append([Vector3(center.x + end * area.size.x * 0.5, base + rise * (i + 0.5) / 14.0, center.y), Vector3(0.24, rise / 14.0 + 0.01, wide), wall, _S.SLAB])
		# 阁楼的小窗。
		parts.append([Vector3(center.x + end * (area.size.x * 0.5 + 0.10), base + rise * 0.36, center.y), Vector3(0.10, 0.86, 0.80), _S.GLASS.darkened(0.3), _S.SLAB])
		for z: float in [-0.46, 0.46]:
			parts.append([Vector3(center.x + end * (area.size.x * 0.5 + 0.13), base + rise * 0.36, center.y + z), Vector3(0.10, 1.02, 0.10), _WHITE, _S.SLAB])
	for i in 4:
		parts.append([Vector3(center.x + area.size.x * ((i + 0.5) / 4.0 - 0.5), base - 0.07, center.y), Vector3(0.16, 0.16, area.size.y), _S.DARK_WOOD, _S.SLAB])
	parts.append([Vector3(center.x + area.size.x * 0.30, base + rise + 0.15, center.y - half * 0.45), Vector3(0.7, 1.7, 0.7), _S.BRICK, _S.SLAB])
	roof.box = AABB(Vector3(area.position.x, base - 0.1, area.position.y), Vector3(area.size.x, rise + 0.6, area.size.y))
	_plan.roofs.append(roof)


## 门前的廊檐：木台子，几根柱子撑着一片斜顶，栏杆断了一截。
func _porch(area: Rect2, tall: float) -> void:
	const DEEP := 2.3
	var front := area.end.y
	var wide := area.size.x + 0.6
	_part(Vector3(0, 0.07, front + DEEP * 0.5 + 0.12), Vector3(wide, 0.14, DEEP), _S.WOOD.darkened(0.2))
	for i in 5:
		_part(Vector3(0, 0.15, front + 0.35 + i * 0.44), Vector3(wide, 0.03, 0.38), _S.WOOD.darkened(0.06 * (i % 3)))
	for i in 4:
		var x := (i / 3.0 - 0.5) * (wide - 0.3)
		_part(Vector3(x, 1.25, front + DEEP - 0.05), Vector3(0.17, 2.5, 0.17), _POST, _S.BOX)
		_wall(Vector3(x, 1.0, front + DEEP - 0.05), Vector3(0.17, 2.0, 0.17), _POST, false)
	_part(Vector3(0, 2.46, front + DEEP - 0.05), Vector3(wide, 0.20, 0.18), _POST.darkened(0.1), _S.BOX)
	_part(Vector3(0, tall - 0.24, front + DEEP * 0.5 + 0.1), Vector3(wide + 0.5, 0.11, DEEP + 0.7), _ROOF.darkened(0.08), _S.SLAB, Vector3(9.5, 0, 0))
	for side: float in [-1.0, 1.0]:
		var middle := side * wide * 0.36
		_part(Vector3(middle, 0.95, front + DEEP - 0.05), Vector3(wide * 0.24, 0.08, 0.08), _POST)
		_part(Vector3(middle, 0.55, front + DEEP - 0.05), Vector3(wide * 0.24, 0.06, 0.06), _POST, _S.SLAB, Vector3(0, 0, 5.0 if side > 0.0 else 0.0))
