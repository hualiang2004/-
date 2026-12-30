class_name WildPlan
extends RefCounted
## 城外那些要一处处摆的地方：草坡营地、湖边、石头山脊和隧道，还有放升级大件的三个院子。只负责往一张 ZonePlan 上放东西。

const _S := preload("res://scripts/art/shapes.gd")

## 隧道净宽的一半、有多高、有多长。三层楼高的移动堡垒也要能过。
const TUNNEL_HALF := 4.9
const TUNNEL_TALL := 9.2
const _TUNNEL_LONG := 18.0
const _BOAT := Color(0.32, 0.50, 0.50)
const _RIDGE_WIDE := 23.0
const _RIDGE_TALL := 25.0

var _plan: ZonePlan
var _random: RandomNumberGenerator


func _init(plan: ZonePlan) -> void:
	_plan = plan
	_random = plan._random


# ---- 草坡营地 ----

## 出城后的第一片草坡：路西边一块平地能展开营地，旁边有松林和矿石，再远是麦田。
func meadow() -> void:
	var camp := Vector2(-15.0, -40.0)
	_plan._mark("camp_field", camp.x, camp.y)
	# 空地只留中间，四周的东西一圈圈排开。
	for at: Vector2 in [Vector2(-31, -33), Vector2(-34, -38), Vector2(-32, -44), Vector2(-36, -49), Vector2(-30, -52), Vector2(-25, -57),
			Vector2(-20, -59), Vector2(-37, -41.5), Vector2(-37.5, -34), Vector2(-28, -61), Vector2(-35, -56), Vector2(-14, -61), Vector2(-37.5, -46), Vector2(-38, -53)]:
		_plan._put("pine", at.x + _random.randf_range(-1, 1), at.y + _random.randf_range(-1, 1), at.x * 40.0)
	for at: Vector2 in [Vector2(-31, -27), Vector2(-26, -24.5), Vector2(-20, -23.5), Vector2(-33.5, -29)]:
		_plan._put("ore", at.x, at.y, at.x * 30.0)
	_plan._put("log_pile", -29.6, -47.5, 70)
	_plan._put("branches", -27.5, -30.5, 40)
	_plan._clear.append(Rect2(camp - Vector2(14, 14), Vector2(28, 28)))
	_plan._raise(Vector2(-50, -42), Vector2(9.5, 27), 0.0, 8.0)
	_plan._raise(Vector2(-35, -64.5), Vector2(19, 7.5), 0.0, 4.6)
	# 出城第一眼看到的几处大石头，路两边一高一低。
	for at: Vector3 in [Vector3(9.5, 68, 2.6), Vector3(12.6, 66.2, 1.5), Vector3(-10.5, 0, 2.2), Vector3(9.8, -8, 3.0), Vector3(12.8, -5.6, 1.7), Vector3(8.8, 40, 1.4)]:
		_plan._rock(Vector2(at.x, at.y), at.z)
	_plan._crop(Rect2(-54, 10, 40, 52))
	_plan._crop(Rect2(12, -66, 38, 40))
	_plan._crop(Rect2(15, 6, 35, 34))
	for at: Vector2 in [Vector2(-10, 4), Vector2(28, -16), Vector2(20, -20), Vector2(44, -12), Vector2(26, 50), Vector2(-24, 2)]:
		_bale(at)


## 空地西边有人伐好没拉走的木头和一溜矿石，够搭第一间小屋和炮台，只有这一份。
func camp_stock() -> void:
	for at: Vector2 in [Vector2(-26.6, -44.6), Vector2(-26.9, -42.0), Vector2(-26.4, -39.4)]:
		_plan._put("log_pile", at.x, at.y, 82.0 + at.y * 3.0)
		_plan.spots[-1].fixed = true
	for at: Vector2 in [Vector2(-26.8, -36.6), Vector2(-25.4, -34.6), Vector2(-23.4, -33.0)]:
		_plan._put("ore", at.x, at.y, at.x * 30.0)
		_plan.spots[-1].fixed = true


## 圆草捆，躺着的。
func _bale(at: Vector2) -> void:
	_model("hay_bale", at, _random.randf() * 360.0)
	_plan._solid(Vector3(at.x, 0.7, at.y), Vector3(1.4, 1.4, 1.4))


# ---- 湖边 ----

## 湖边的木屋、伸进水里的栈桥，还有一条翻过来的小船。
func lakeside() -> void:
	_plan._plot = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-8, 0, 20))
	_plan._fill_plot("cabin")
	_plan._plot = Transform3D.IDENTITY
	var foot := Vector2(-30, 32)
	while Water.depth(foot + _here()) < -1.0 and foot.x > -58.0:
		foot.x -= 1.0
	for i in 16:
		_part(Vector3(foot.x + 2.0 - i * 0.95, 0.42, foot.y), Vector3(0.86, 0.09, 2.3), _S.WOOD.darkened(0.12 * (i % 3)), _S.SLAB)
	for i in 5:
		for side: float in [-1.05, 1.05]:
			_part(Vector3(foot.x + 1.4 - i * 3.3, 0.45, foot.y + side), Vector3(0.20, 1.5, 0.20), _S.DARK_WOOD, _S.ROD)
	_boat(Vector2(foot.x + 3.0, foot.y + 6.0), 24.0, true)
	_boat(Vector2(foot.x - 7.0, foot.y - 3.6), 80.0, false)
	_plan._put("bench", foot.x + 5.5, foot.y - 1.5, -90)
	_plan._put("barrel", foot.x + 4.4, foot.y + 2.6)
	_plan._put("backpack", foot.x + 6.6, foot.y + 1.4, 40)
	_plan._put("log_pile", foot.x + 9.0, foot.y + 8.0, 70)


func _boat(at: Vector2, yaw: float, dry: bool) -> void:
	var lift := 0.42 if dry else 0.12
	var turn := Vector3(0, yaw, 180) if dry else Vector3(0, yaw, 0)
	var pose := Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3(at.x, lift, at.y))
	var parts: Array = [
		[Vector3(0, -0.04, 0), Vector3(0.9, 0.10, 3.0), _S.DARK_WOOD], [Vector3(-0.56, 0.20, 0), Vector3(0.09, 0.46, 3.1), _BOAT, _S.BOX, Vector3(0, 0, 16)],
		[Vector3(0.56, 0.20, 0), Vector3(0.09, 0.46, 3.1), _BOAT, _S.BOX, Vector3(0, 0, -16)], [Vector3(0, 0.20, 1.55), Vector3(1.15, 0.46, 0.09), _BOAT],
		[Vector3(-0.29, 0.20, -1.85), Vector3(0.09, 0.44, 0.95), _BOAT, _S.BOX, Vector3(0, -38, 0)], [Vector3(0.29, 0.20, -1.85), Vector3(0.09, 0.44, 0.95), _BOAT, _S.BOX, Vector3(0, 38, 0)],
		[Vector3(0, 0.26, 0.4), Vector3(1.1, 0.06, 0.28), _S.WOOD], [Vector3(0, 0.26, -0.7), Vector3(1.0, 0.06, 0.28), _S.WOOD]]
	_plan.details.append_array(Shapes.posed(parts, pose))
	if dry:
		_plan._solid(Vector3(at.x, 0.4, at.y), Vector3(1.6, 0.8, 3.0))


## 岸边一丛丛芦苇，只长在浅水和湿泥上。
func reeds() -> void:
	if not Water.touches(_plan.index):
		return
	var here := _here()
	for i in 5000:
		if _plan.reeds.size() >= 260:
			break
		var at := Vector2(_random.randf_range(-60, 60), _random.randf_range(-75, 75))
		var wet := Water.depth(at + here)
		if wet < -1.0 or wet > 2.4 or Mire.deck(at + here, _plan.index) > 0.0 or Hill.rough((at + here) * 1.1 + Vector2(300, 0)) < -0.04 or absf(at.y - 32.0) < 3.0 and WorldMap.cell(_plan.index) == Vector2i(5, 3):
			continue
		_plan.reeds.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.7, 1.15)), Vector3(at.x, 0, at.y)))
	for i in 26:
		var at := Vector2(_random.randf_range(-58, 58), _random.randf_range(-73, 73))
		if absf(Water.depth(at + here)) < 2.0 and _plan.is_open(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), true):
			_plan._rock(at, _random.randf_range(0.7, 2.0))


# ---- 石头山脊 ----

## 一道翻不过去的石头山脊，隧道那一格从山里穿过去。
func ridge(bits: int) -> void:
	var tunnel := _plan.index == WorldMap.index_of(WorldMap.TUNNEL)
	var here := _here()
	for arm: int in [WorldMap.Arm.NORTH, WorldMap.Arm.EAST, WorldMap.Arm.SOUTH, WorldMap.Arm.WEST]:
		if not bits & arm:
			continue
		var way := Vector2(WorldMap.WAYS[arm])
		var reach := absf(way.dot(WorldMap.CELL)) * 0.5
		var hill := _plan._raise(way * reach * 0.5, Vector2(reach * 0.5, _RIDGE_WIDE), way.angle(), _RIDGE_TALL, Hill.Kind.RIDGE)
		if tunnel:
			hill.cut = Rect2(here + Vector2(-7.9, -80), Vector2(15.8, 160))
	if tunnel:
		_tunnel()


## 隧道：水泥洞壁和顶，两头各一面挡墙，山从头顶上盖过去。
func _tunnel() -> void:
	var here := _here()
	var half := _TUNNEL_LONG * 0.5
	for x: float in [-1.0, 1.0]:
		_plan._block(Vector3(x * (TUNNEL_HALF + 1.6), TUNNEL_TALL * 0.5, 0), Vector3(3.2, TUNNEL_TALL, _TUNNEL_LONG), _S.CONCRETE.darkened(0.12))
		# 早就不亮的灯带，还有一盏应急灯。
		for i in 5:
			_part(Vector3(x * (TUNNEL_HALF - 0.05), 5.2, -7.0 + i * 3.5), Vector3(0.10, 0.24, 1.8), _S.WARM_GLOW if i == 2 else _S.WHITE, _S.SLAB)
		_part(Vector3(x * (TUNNEL_HALF - 0.04), 1.0, 0), Vector3(0.08, 0.5, _TUNNEL_LONG), _S.YELLOW.darkened(0.25), _S.SLAB)
	_plan._roof(Rect2(-TUNNEL_HALF - 1.0, -half, TUNNEL_HALF * 2.0 + 2.0, _TUNNEL_LONG), "tunnel", _S.CONCRETE.darkened(0.2), 0, _S.CONCRETE, TUNNEL_TALL)
	for end: float in [-1.0, 1.0]:
		# 挡墙比后面的山高出一点，看不到山是空的。
		var top := TUNNEL_TALL + 2.0
		for i in 13:
			for deep: float in [half - 1.0, half + 1.0, half + 3.0]:
				top = maxf(top, minf(24.0, _plan.cap_lift(here + Vector2(-9.0 + i * 1.5, end * deep)) + 0.8))
		var z := end * (half + 0.3)
		_plan._block(Vector3(0, (TUNNEL_TALL + top) * 0.5, z), Vector3(22.0, top - TUNNEL_TALL, 1.0), _S.CONCRETE)
		for x: float in [-1.0, 1.0]:
			_plan._block(Vector3(x * (TUNNEL_HALF + 3.2), TUNNEL_TALL * 0.5, z), Vector3(6.2, TUNNEL_TALL, 1.0), _S.CONCRETE)
			_part(Vector3(x * (TUNNEL_HALF + 0.3), TUNNEL_TALL * 0.5, z + end * 0.35), Vector3(0.8, TUNNEL_TALL, 0.9), _S.CONCRETE.lightened(0.1), _S.SLAB)
		_part(Vector3(0, TUNNEL_TALL + 0.45, z + end * 0.35), Vector3(TUNNEL_HALF * 2.0 + 2.2, 0.9, 0.9), _S.CONCRETE.lightened(0.1), _S.SLAB)
		_part(Vector3(0, top + 0.2, z), Vector3(22.8, 0.4, 1.6), _S.CONCRETE.lightened(0.06), _S.SLAB)
		# 墙面上一道道浇筑缝，免得一整块光秃秃的。
		for i in 6:
			_part(Vector3((i - 2.5) * 4.0, (TUNNEL_TALL + top) * 0.5 + 0.4, z + end * 0.5), Vector3(0.34, top - TUNNEL_TALL - 1.2, 0.3), _S.CONCRETE.darkened(0.12), _S.SLAB)
		for i in 7:
			_part(Vector3((i - 3) * 1.5, TUNNEL_TALL + 0.45, z + end * 0.82), Vector3(0.75, 0.6, 0.04), _S.YELLOW if i % 2 == 0 else _S.BLACK, _S.SLAB, Vector3(0, 0, 24))
	_plan.caps.append(Rect2(here + Vector2(-8, -half + 1.0), Vector2(16, _TUNNEL_LONG - 2.0)))
	_plan._mark("tunnel", 0, 9.0)
	_plan._put("blockade", -2.85, 0.3, 74)
	_plan._put("blockade", 2.75, -0.3, 96)


# ---- 升级大件 ----

## 农场西边的院子：冷却机、整套屋架、旧房车车厢。朝路两头各一个大口子，长车能一头进一头出。
func farm_yard() -> void:
	_yard(Rect2(-26, 9, 20.5, 42), _S.SAND.darkened(0.2))
	_plan._mark("cooler", -22.3, 19.0)
	_plan._mark("roof_kit", -20.8, 43.0)
	_plan._mark("old_trailer", -12.5, 36.0)
	for z: float in [28.4, 31.2, 34.0]:
		_plan._put("fence", -6.6, z, 90)
	_plan._put("barrel", -25.0, 30.0)
	_plan._put("pallet", -24.4, 33.4, 12)
	_plan._put("tires", -24.6, 48.6)
	# 老远就看得见的铁皮粮仓和抽水的风车。
	_silo(Vector2(-31.5, 22.0), 13.0)
	_silo(Vector2(-31.5, 28.6), 10.0)
	_windpump(Vector2(-30.5, 46.0))


func _silo(at: Vector2, tall: float) -> void:
	_part(Vector3(at.x, tall * 0.5, at.y), Vector3(5.6, tall, 5.6), _S.STEEL, _S.ROD)
	for i in 5:
		_part(Vector3(at.x, tall * (0.12 + i * 0.2), at.y), Vector3(5.75, 0.16, 5.75), _S.STEEL.darkened(0.25), _S.ROD)
	_part(Vector3(at.x, tall + 0.9, at.y), Vector3(6.0, 1.8, 6.0), _S.RUST, _S.CONE)
	_plan._solid(Vector3(at.x, 2.0, at.y), Vector3(4.8, 4.0, 4.8))


func _windpump(at: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_strut(Vector3(at.x + x * 1.2, 0, at.y + z * 1.2), Vector3(at.x + x * 0.2, 9.0, at.y + z * 0.2), 0.13, _S.STEEL)
	for i in 3:
		var wide := 2.0 - i * 0.6
		_part(Vector3(at.x, 1.8 + i * 2.4, at.y), Vector3(wide, 0.08, wide), _S.DARK_STEEL, _S.SLAB)
	for i in 10:
		var turn := Basis(Vector3.BACK, TAU * i / 10.0) * Basis(Vector3.UP, 0.5)
		_part(Vector3(at.x, 9.4, at.y + 0.6) + turn * Vector3(0, 1.1, 0), Vector3(0.42, 1.5, 0.04), _S.CREAM, _S.SLAB, turn)
	_part(Vector3(at.x, 9.4, at.y - 1.0), Vector3(0.05, 0.9, 1.5), _S.RED, _S.SLAB)
	_plan._solid(Vector3(at.x, 1.5, at.y), Vector3(2.6, 3.0, 2.6))


## 烂尾工地东边的院子：报废消防车和大发电机，边上立着塔吊。
func site_yard() -> void:
	_yard(Rect2(5.6, -9, 21, 38), _S.ROCK.darkened(0.12))
	_plan._mark("wreck_fire", 20.5, 2.0)
	_plan._mark("big_gen", 20.5, 20.0)
	_plan._put("cones", 7.2, 9.0)
	_plan._put("cones", 7.2, 11.4)
	_plan._put("rebar_pile", 25.0, 11.0, 0)
	_plan._put("pallet", 24.6, 26.6)
	_crane(Vector2(33.0, 11.0))


## 塔吊，全工地最高的东西。
func _crane(at: Vector2) -> void:
	const TALL := 27.0
	var paint := _S.YELLOW
	_part(Vector3(at.x, 0.5, at.y), Vector3(4.6, 1.0, 4.6), _S.CONCRETE)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.8, 0.8]:
			_part(Vector3(at.x + x, TALL * 0.5, at.y + z), Vector3(0.16, TALL, 0.16), paint, _S.SLAB)
	for i in 11:
		var low := 1.0 + i * 2.4
		var side := 0.8 if i % 2 == 0 else -0.8
		for hand: float in [-0.8, 0.8]:
			_strut(Vector3(at.x - side, low, at.y + hand), Vector3(at.x + side, low + 2.4, at.y + hand), 0.09, paint)
			_strut(Vector3(at.x + hand, low, at.y - side), Vector3(at.x + hand, low + 2.4, at.y + side), 0.09, paint)
	# 吊臂伸向院子上空。
	_part(Vector3(at.x - 1.2, TALL + 0.6, at.y + 0.6), Vector3(1.4, 1.7, 1.5), _S.CREAM)
	for z: float in [-0.5, 0.5]:
		_part(Vector3(at.x - 7.0, TALL + 1.6, at.y + z), Vector3(32.0, 0.16, 0.16), paint, _S.SLAB)
	_part(Vector3(at.x - 10.0, TALL + 2.6, at.y), Vector3(26.0, 0.14, 0.14), paint, _S.SLAB)
	for i in 12:
		var x := at.x + 2.0 - i * 2.1
		_strut(Vector3(x, TALL + 1.6, at.y), Vector3(x - 1.05, TALL + 2.6, at.y), 0.09, paint)
		_strut(Vector3(x - 1.05, TALL + 2.6, at.y), Vector3(x - 2.1, TALL + 1.6, at.y), 0.09, paint)
	_part(Vector3(at.x + 7.4, TALL + 1.0, at.y), Vector3(2.4, 1.9, 1.6), _S.CONCRETE)
	_strut(Vector3(at.x, TALL + 4.6, at.y), Vector3(at.x - 16.0, TALL + 2.6, at.y), 0.07, _S.DARK_STEEL)
	_strut(Vector3(at.x, TALL + 4.6, at.y), Vector3(at.x + 8.0, TALL + 1.8, at.y), 0.07, _S.DARK_STEEL)
	_part(Vector3(at.x, TALL + 3.1, at.y), Vector3(0.3, 3.2, 0.3), paint, _S.SLAB)
	_part(Vector3(at.x - 13.0, TALL - 4.0, at.y), Vector3(0.05, 11.0, 0.05), _S.BLACK, _S.SLAB)
	_part(Vector3(at.x - 13.0, TALL - 9.8, at.y), Vector3(0.5, 0.8, 0.3), _S.RED)
	_plan._solid(Vector3(at.x, 1.5, at.y), Vector3(4.6, 3.0, 4.6))


## 研究所：合成机楼南边的装机坪，架着龙门吊；路对面堆着防爆钢板。
func lab_yard() -> void:
	_yard(Rect2(5.6, -10.8, 22, 21.6), _S.CONCRETE.darkened(0.18))
	_plan._mark("cooler_pad", 13.5, -9.2)
	_plan._mark("gen_pad", 19.5, -9.2)
	for x: float in [10.2, 23.0]:
		for z: float in [-10.6, -7.6]:
			_part(Vector3(x, 3.7, z), Vector3(0.34, 7.4, 0.34), _S.YELLOW, _S.SLAB)
		_part(Vector3(x, 7.4, -9.1), Vector3(0.44, 0.44, 3.6), _S.YELLOW.darkened(0.1), _S.SLAB)
		_plan._solid(Vector3(x, 1.5, -10.6), Vector3(0.4, 3.0, 0.4))
		_plan._solid(Vector3(x, 1.5, -7.6), Vector3(0.4, 3.0, 0.4))
	_part(Vector3(16.6, 7.8, -9.1), Vector3(13.6, 0.56, 0.44), _S.YELLOW, _S.SLAB)
	_part(Vector3(16.5, 7.3, -9.1), Vector3(1.1, 0.6, 0.9), _S.DARK_STEEL)
	_part(Vector3(16.5, 6.3, -9.1), Vector3(0.06, 1.6, 0.06), _S.BLACK, _S.SLAB)
	for i in 5:
		_part(Vector3(8.4 + i * 4.0, 0.045, -5.8), Vector3(2.0, 0.02, 0.28), _S.YELLOW, _S.SLAB)
	_yard(Rect2(-25, 25, 19.4, 20), _S.CONCRETE.darkened(0.18))
	_plan._mark("blast_plate", -16.4, 35.0)
	_plan._put("cones", -11.0, 33.0)
	_plan._put("cones", -11.0, 37.0)
	_plan._put("gun_crate", -22.6, 28.4, 90)


## 一片能停大车的平地，里面不长东西。
func _yard(area: Rect2, tone: Color) -> void:
	_plan._floor(area, tone)
	_plan._clear.append(area.grow(0.6))


# ---- 小零件 ----

func _here() -> Vector2:
	return Vector2(_plan.origin.x, _plan.origin.z)


## 斜着的一根杆子。
func _strut(from: Vector3, to: Vector3, thick: float, tone: Color) -> void:
	var way := to - from
	var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	_plan.details.append([(from + to) * 0.5, Vector3(thick, thick, way.length()), tone, _S.SLAB, Basis.looking_at(way, up)])


func _model(title: String, at: Vector2, yaw := 0.0) -> void:
	var part := Sculpts.part(title)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_plan.details.append([turn * part[0] + Vector3(at.x, 0, at.y), part[1], part[2], part[3], turn])


func _part(center: Vector3, size: Vector3, color: Color, shape := _S.BOX, turn: Variant = Vector3.ZERO) -> void:
	var basis: Basis = turn if turn is Basis else Basis.from_euler(turn * (PI / 180.0))
	_plan.details.append([center, size, color, shape, basis])
