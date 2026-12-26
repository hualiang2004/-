class_name CityPlan
extends RefCounted
## 城区怎么摆：家和对面的公园、主街、周围进不去的残楼。只负责往一张 ZonePlan 上放东西。
## 能进的房子只有六栋：家、隔壁、超市、诊所、健身房、派出所，其余的楼是一整块，当背景。

const _S := preload("res://scripts/art/shapes.gd")

## 残楼的墙。
const _PAINTS: Array[Color] = [
	Color(0.70, 0.62, 0.50), Color(0.58, 0.40, 0.32), Color(0.62, 0.61, 0.57), Color(0.48, 0.56, 0.55),
	Color(0.74, 0.62, 0.42), Color(0.56, 0.50, 0.46), Color(0.66, 0.52, 0.44)]
const _HOUSE := Color(0.80, 0.74, 0.60)
const _TILES := _S.ROOF_RED
const _SHUTTER := Color(0.30, 0.47, 0.46)
const _TRIM := Color(0.70, 0.65, 0.56)
const _STOREY := 3.0

var _plan: ZonePlan
var _random: RandomNumberGenerator


func _init(plan: ZonePlan) -> void:
	_plan = plan
	_random = plan._random


# ---- 家 ----

## 开局的家：路东边一栋小平房连着车库，后院压着老车的车架，对面是社区公园。
func home() -> void:
	_plan._plot = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(7, 0, 0))
	_house()
	_garage()
	_yard()
	_plan._plot = Transform3D.IDENTITY
	_park()
	# 隔壁那家还能进，后墙塌了一段。
	_plan._plot = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(8, 0, 36))
	_plan._fill_plot("house")
	_porch(Vector2(0, -3.0), 3.0)
	_plan._plot = Transform3D.IDENTITY
	for at: Vector3 in [Vector3(27.5, 40, 0), Vector3(29.0, 43.6, 1), Vector3(31.4, 37.6, 2), Vector3(12.0, 47.6, 3), Vector3(22.0, 20.5, 4)]:
		_plan._put("rubble", at.x, at.y, at.z * 70.0)
	for at: Vector2 in [Vector2(30.6, 31.0), Vector2(-10.6, 33.0), Vector2(32.4, 22.6)]:
		_plan._put("bricks", at.x, at.y, at.x * 20.0)
	for at: Vector2 in [Vector2(-8.4, -6), Vector2(-9.6, 3), Vector2(-7.8, 10), Vector2(-22, -20), Vector2(-33, 4), Vector2(30, -16)]:
		_plan._put("branches", at.x, at.y, at.y * 20.0)
	for at: Vector2 in [Vector2(-8.6, -1.6), Vector2(-10.4, 7), Vector2(-20, 12), Vector2(-30, -14), Vector2(-24, 24), Vector2(-39, 8), Vector2(9, -19), Vector2(26, -22)]:
		_plan._put("stones", at.x, at.y, at.y * 30.0)
	for at: Vector2 in [Vector2(-4.6, 24), Vector2(4.7, 47), Vector2(-4.7, 60)]:
		_plan._put("sedan", at.x, at.y, 176 if at.x > 0.0 else 4)
	_plan._put("pickup", 4.7, -34, 183)
	# 南边街角的楼。
	_tower(Rect2(8, 52, 15, 18), 4, true, Vector2.LEFT)
	_tower(Rect2(-24, 40, 15, 16), 3, true, Vector2.RIGHT)
	_tower(Rect2(-25, 59, 16, 14), 5, true, Vector2.RIGHT)
	_tower(Rect2(-50, 38, 16, 20), 4)
	_tower(Rect2(40, 4, 14, 18), 3)
	_tower(Rect2(38, 30, 16, 20), 5)
	_tower(Rect2(36, 55, 18, 16), 4)
	_poles(Vector2(7.9, -70), Vector2(0, 1), 5, 28.0)
	# 城边上的两座小坡，像门一样夹着出城的路。
	_plan._raise(Vector2(37, -50), Vector2(17, 12), 0.2, 5.0)
	_plan._raise(Vector2(-38, -55), Vector2(16, 11), -0.3, 5.5)
	_plan._raise(Vector2(50, -24), Vector2(7, 9), 0.0, 2.6)
	for at: Vector2 in [Vector2(20, -34), Vector2(24, -40), Vector2(18, -52), Vector2(-20, -42), Vector2(-14, -50), Vector2(33, -22)]:
		_plan._put("tree", at.x, at.y, at.x * 30.0)
	# 出城的路口：撤离时留下的路障和路牌。
	_plan._mark("radio", 20.6, -5.6)
	_plan._mark("city_exit", 0, -74.0)
	_road_sign(Vector2(8.4, -46), 0.0)
	for x: float in [-6.6, 6.8]:
		_barrier(Vector2(x, -58), 8.0 * signf(x))
	_plan._put("cones", -4.6, -56)
	_plan._put("cones", 4.7, -60)
	_plan._put("suitcase", 6.4, -50, 30)
	_plan._put("suitcase", -7.6, -43, 70)


## 平房：米黄的墙，青漆的窗板，红瓦顶。只有一间，没有后门，封上前门就是安全屋。
## 北墙开一扇大窗，躺在床上就看得见远山。
func _house() -> void:
	var a := ZonePlan.SHOP.position
	var b := ZonePlan.SHOP.end
	_plan._floor(ZonePlan.SHOP, _S.WOOD)
	_plan._wall_line(Vector2(a.x, b.y), Vector2(b.x, b.y), [[1.0, 2.4, "window"], [5.4, ZonePlan.DOOR_WIDE, "door"]], _HOUSE)
	_plan._wall_line(Vector2(a.x, a.y), Vector2(b.x, a.y), [[5.0, 1.8, "window"]], _HOUSE)
	_plan._wall_line(Vector2(a.x, a.y), Vector2(a.x, b.y), [[3.4, 3.2, "window"]], _HOUSE)
	_plan._wall_line(Vector2(b.x, a.y), Vector2(b.x, b.y), [], _HOUSE)
	_plan._roof(ZonePlan.SHOP, "gable", _HOUSE, 0, _TILES)
	# 石头墙脚、转角木条、屋檐下的木板，山墙上一扇小圆窗。
	var middle := ZonePlan.SHOP.get_center()
	var size := ZonePlan.SHOP.size
	for side: float in [-1.0, 1.0]:
		_part(Vector3(middle.x + side * (size.x * 0.5 + 0.10), 0.28, middle.y), Vector3(0.14, 0.56, size.y + 0.34), _S.PALE_BRICK)
		for end: float in [-1.0, 1.0]:
			_part(Vector3(middle.x + side * (size.x * 0.5 + 0.06), 1.5, middle.y + end * (size.y * 0.5 + 0.06)), Vector3(0.26, 3.0, 0.26), _TRIM)
		_part(Vector3(middle.x + side * (size.x * 0.5 + 0.16), 4.0, middle.y), Vector3(0.10, 0.9, 0.9), _TRIM)
		_part(Vector3(middle.x + side * (size.x * 0.5 + 0.20), 4.0, middle.y), Vector3(0.08, 0.68, 0.68), _S.GLASS)
	_part(Vector3(middle.x, 0.28, a.y - 0.10), Vector3(size.x + 0.34, 0.56, 0.14), _S.PALE_BRICK)
	_part(Vector3(-10.1, 0.28, b.y + 0.10), Vector3(5.2, 0.56, 0.14), _S.PALE_BRICK)
	_part(Vector3(-4.0, 0.28, b.y + 0.10), Vector3(3.2, 0.56, 0.14), _S.PALE_BRICK)
	# 门廊：两级台阶，一片小雨棚，门边一盏灯。
	_porch(Vector2(-6.4, b.y), 2.7)
	_part(Vector3(-4.7, 1.9, b.y + 0.18), Vector3(0.16, 0.30, 0.16), _S.WARM_GLOW)
	# 窗下的花箱。
	_part(Vector3(-10.4, 0.72, b.y + 0.34), Vector3(2.2, 0.26, 0.34), _S.WOOD)
	_flowers(Vector3(-10.4, 0.92, b.y + 0.34), Vector2(2.0, 0.24), 12)
	# 青漆的窗板，一扇歪了。
	for x: float in [-11.96, -8.84]:
		_part(Vector3(x, 1.45, b.y + 0.17), Vector3(0.62, 1.24, 0.07), _SHUTTER, _S.BOX, Vector3(0, 0, 0 if x < -10.0 else 5))
	for z: float in [-11.16, -7.24]:
		_part(Vector3(a.x - 0.17, 1.45, z), Vector3(0.07, 1.24, 0.62), _SHUTTER)
	# 墙上钉的横木板，把山墙和下面分开。
	for side: float in [-1.0, 1.0]:
		_part(Vector3(middle.x + side * (size.x * 0.5 + 0.08), 3.0, middle.y), Vector3(0.16, 0.18, size.y + 0.3), _TRIM)
	# 家也熬过了末日：窗上钉着木板，墙上补着铁皮，墙脚堆着沙袋。
	Scrap.shell(_plan, ZonePlan.SHOP, 3.0, [[[1.0, 2.4, "window"], [5.4, ZonePlan.DOOR_WIDE, "door"]], [[5.0, 1.8, "window"]], [[3.4, 3.2, "window"]], []])
	Scrap.shell(_plan, Rect2(0.3, -15.4, 11.3, 11.5), 3.8, [[[0.0, 11.3, "door"]], [[0.0, 3.1, "door"]], [[0.0, 11.5, "door"]], [[4.2, 2.2, "window"]]])
	# 屋里：床脚一块地毯，墙上挂着地图和照片。
	_part(Vector3(-5.6, 0.04, -10.6), Vector3(2.8, 0.03, 2.0), Color(0.55, 0.24, 0.20), _S.SLAB)
	_part(Vector3(-5.6, 0.045, -10.6), Vector3(2.4, 0.03, 1.6), Color(0.74, 0.62, 0.44), _S.SLAB)
	_part(Vector3(-4.0, 1.7, a.y + 0.16), Vector3(1.3, 0.8, 0.04), _S.CREAM)
	_part(Vector3(-4.2, 1.72, a.y + 0.19), Vector3(0.7, 0.5, 0.02), _S.LEAF)
	_part(Vector3(-2.56, 1.7, -7.0), Vector3(0.04, 0.5, 0.4), _S.DARK_WOOD)
	_part(Vector3(-2.60, 1.7, -7.0), Vector3(0.02, 0.38, 0.28), _S.CREAM)
	# 床头柜上的收音机，还亮着灯。
	_part(Vector3(-5.6, 0.30, -13.7), Vector3(0.62, 0.60, 0.46), _S.WOOD)
	_part(Vector3(-5.6, 0.78, -13.7), Vector3(0.50, 0.34, 0.20), _S.CLOTH.lerp(_S.DARK_WOOD, 0.4), _S.ROUND)
	_part(Vector3(-5.72, 0.78, -13.59), Vector3(0.18, 0.18, 0.03), _S.DARK_STEEL, _S.ROD, Vector3(90, 0, 0))
	_part(Vector3(-5.48, 0.82, -13.59), Vector3(0.18, 0.06, 0.03), _S.WARM_GLOW)
	_part(Vector3(-5.40, 1.10, -13.74), Vector3(0.02, 0.50, 0.02), _S.STEEL, _S.ROD, Vector3(0, 0, -18))
	_plan._solid(Vector3(-5.6, 0.4, -13.7), Vector3(0.62, 0.8, 0.46))
	_plan._mark("bench", -11.6, -12.6)
	_plan._mark("fire", -9.6, -1.4)
	_plan._mark("straw", -3.8, -12.2)
	_plan._mark("furnace", -3.0, -1.6)
	_plan._mark("forge", -0.8, -1.6)
	_plan._mark("door", ZonePlan.SHOP.position.x + 5.4 + ZonePlan.DOOR_WIDE * 0.5, ZonePlan.SHOP.end.y)
	_plan._mark("grinder", -11.6, -8.2)
	_plan._put("shelf", -9.0, -13.6)
	_plan._put("wardrobe", -2.98, -9.3, -90)
	_plan._put("table", -8.2, -9.2)
	_plan._put("chair", -8.2, -8.0, 180)
	_plan._put("chair", -8.2, -10.4)
	_plan._put("fridge", -12.0, -4.1, 90)
	_plan._put("stove", -12.05, -5.4, 90)
	_plan._put("cabinet", -3.0, -5.2, -90)


## 一小丛花：一团矮矮的绿叶，上面点着花。center 是叶子的中心。
func _flowers(center: Vector3, size: Vector2, count: int) -> void:
	for i in 3:
		_part(center + Vector3(size.x * (i - 1) * 0.31, 0, 0), Vector3(size.x * 0.44, 0.36, size.y * 1.05), _S.LEAF.darkened(0.08 * (i % 2)), _S.BALL)
	for i in count:
		var at := Vector2(_random.randf_range(-0.47, 0.47) * size.x, _random.randf_range(-0.42, 0.42) * size.y)
		_part(center + Vector3(at.x, _random.randf_range(0.12, 0.24), at.y), Vector3(0.13, 0.09, 0.13), [_S.RED, _S.YELLOW, Color(0.86, 0.62, 0.74), _S.CREAM][_random.randi() % 4], _S.SLAB,
			Vector3(_random.randf_range(-20, 20), _random.randf_range(0, 90), 0))


## 台阶、门垫和雨棚，at 是门中间，墙在 -Z 一侧。
func _porch(at: Vector2, wide: float) -> void:
	_part(Vector3(at.x, 0.05, at.y + 0.75), Vector3(wide, 0.10, 1.4), _S.CONCRETE)
	_part(Vector3(at.x, 0.11, at.y + 0.55), Vector3(1.1, 0.03, 0.6), _S.CLOTH.darkened(0.3), _S.SLAB)
	_part(Vector3(at.x, 2.62, at.y + 0.72), Vector3(wide, 0.10, 1.6), _S.RUST, _S.SLAB, Vector3(14, 0, 0))
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x + side * (wide * 0.5 - 0.15), 2.25, at.y + 0.45), Vector3(0.09, 0.09, 1.0), _S.WOOD, _S.BOX, Vector3(-42, 0, 0))


## 车库：右边和后面是墙，后墙留着通后院的口，朝马路整面敞开。
func _garage() -> void:
	const TALL := 3.8
	_plan._floor(Rect2(-1.6, -15.6, 14.4, 15.2), _S.CONCRETE)
	_plan._tall = TALL
	_plan._wall_line(Vector2(11.6, -15.4), Vector2(11.6, -3.9), [[4.2, 2.2, "window"]], _HOUSE)
	_plan._wall_line(Vector2(3.4, -15.4), Vector2(11.6, -15.4), [], _HOUSE)
	_plan._tall = ZonePlan.WALL_HEIGHT
	for at: Vector2 in [Vector2(0.5, -4.1), Vector2(0.5, -15.2)]:
		_plan._block(Vector3(at.x, TALL * 0.5, at.y), Vector3(0.34, TALL, 0.34), _S.WOOD)
	_plan._roof(Rect2(0.3, -15.5, 11.5, 11.8), "gable", _HOUSE, 0, _TILES, TALL)
	# 卷起来的车库门、横梁和一排工具。
	_part(Vector3(6.0, TALL - 0.22, -3.9), Vector3(11.4, 0.42, 0.34), _TRIM)
	_part(Vector3(6.1, TALL - 0.62, -4.3), Vector3(0.44, 10.2, 0.44), _S.STEEL, _S.ROD, Vector3(0, 0, 90))
	for i in 5:
		_part(Vector3(1.2 + i * 2.4, TALL - 0.1, -9.6), Vector3(0.18, 0.24, 11.4), _S.DARK_WOOD)
	_part(Vector3(7.6, 1.95, -15.2), Vector3(3.4, 1.1, 0.06), _S.WOOD)
	for i in 6:
		_part(Vector3(6.3 + i * 0.52, 1.95 + 0.1 * (i % 2), -15.13), Vector3(0.08 + 0.05 * (i % 3), 0.62 - 0.08 * (i % 3), 0.05), [_S.STEEL, _S.RED, _S.DARK_STEEL][i % 3])
	# 地上的旧油渍和通马路的车道。
	_part(Vector3(5.4, 0.045, -8.4), Vector3(1.8, 0.012, 1.3), _S.BLACK.lightened(0.16), _S.ROD)
	_plan._floor(Rect2(1.0, -0.6, 10.0, 2.4), _S.CONCRETE)
	_plan._mark("bay", ZonePlan.BAY.x, ZonePlan.BAY.y)
	_plan._mark("piles", 6.0, -13.4)
	_plan._put("locker", 11.0, -13.6, -90)


## 前院的矮篱笆和信箱，后院的菜地、晾衣绳和废铁堆。
func _yard() -> void:
	_pickets(Vector2(-15.2, -0.6), Vector2(-11.0, -0.6))
	_pickets(Vector2(-15.2, -26.0), Vector2(-15.2, -0.6))
	_pickets(Vector2(14.4, -26.0), Vector2(14.4, -0.6))
	# 篱笆上缠着铁丝网，路口立着吓人的桩子。
	for i in 11:
		for x: float in [-15.2, 14.4]:
			_scrap("scrap_wire", Vector3(x, 0.62, -1.7 - i * 2.2), PI * 0.5, Vector3(1.1, 1, 1))
	for i in 2:
		_scrap("scrap_wire", Vector3(-14.1 + i * 2.1, 0.62, -0.6))
	for x: float in [-10.4, 13.4]:
		_scrap("scrap_totem", Vector3(x, 0, -0.5), -0.1 * signf(x))
		_plan._solid(Vector3(x, 1.2, -0.5), Vector3(0.7, 2.4, 0.7))
	for i in 2:
		_scrap("scrap_rags", Vector3(3.2 + i * 5.5, 3.3, -3.6), 0.0, Vector3(1.38, 1, 1))
	_part(Vector3(-13.6, 0.55, 0.2), Vector3(0.12, 1.1, 0.12), _S.WOOD)
	_part(Vector3(-13.6, 1.2, 0.2), Vector3(0.34, 0.30, 0.55), _S.BLUE)
	# 前院的冬青和一棵果树。
	for x: float in [-14.0, -12.9]:
		_plan._put("bush", x, -4.4, x * 40.0)
	_plan._put("tree", -14.0, -9.0, 130)
	# 走到门口的石板。
	for i in 3:
		_part(Vector3(-6.5 + 0.14 * (i % 2), 0.035, -1.2 + i * 0.85), Vector3(1.0, 0.05, 0.62), _S.ROCK)
	_plan._mark("scrap", 5.4, -18.0)
	_plan._put("scrap_pile", 5.4, -20.6)
	_plan.spots[-1].fixed = true
	# 倒下来压住车架的棚子。
	_part(Vector3(9.6, 0.55, -21.4), Vector3(3.2, 0.10, 2.4), _S.STEEL, _S.SLAB, Vector3(0, 18, 20))
	_part(Vector3(10.2, 0.25, -20.2), Vector3(0.16, 0.16, 3.4), _S.DARK_WOOD, _S.BOX, Vector3(6, 50, 0))
	_plan._solid(Vector3(9.8, 0.6, -21.4), Vector3(2.2, 1.2, 1.8))
	_plan._put("tires", 12.6, -17.2)
	_plan._put("tires", 10.8, -17.6)
	_plan._put("barrel", 0.6, -19.4)
	_plan._put("pallet", -1.4, -21.4)
	_plan._put("trash", -12.6, -1.8)
	_plan._put("suitcase", -5.2, -5.0, 40)
	# 菜地。
	for i in 3:
		_part(Vector3(-9.6, 0.10, -18.0 - i * 1.5), Vector3(6.0, 0.20, 0.9), _S.SOIL)
		for j in 6:
			if (i + j) % 4 != 0:
				_part(Vector3(-12.0 + j * 0.95, 0.30, -18.0 - i * 1.5), Vector3(0.44, 0.36, 0.44), _S.LEAF, _S.BALL)
	for i in 2:
		_plan._put("pumpkins", -11.0 + i * 3.2, -22.8)
	# 晾衣绳，床单还没收。
	for x: float in [-5.0, 0.2]:
		_part(Vector3(x, 1.05, -24.6), Vector3(0.10, 2.1, 0.10), _S.WOOD)
	_part(Vector3(-2.4, 2.02, -24.6), Vector3(5.2, 0.03, 0.03), _S.CREAM, _S.SLAB)
	for i in 3:
		_part(Vector3(-4.1 + i * 1.6, 1.42, -24.6), Vector3(1.2, 1.15, 0.03), [_S.WHITE, _S.CLOTH, _S.DENIM][i], _S.SLAB, Vector3(4, 0, 0))
	for at: Vector2 in [Vector2(-10.6, -25.2), Vector2(4.0, -25.4), Vector2(12.0, -25.0)]:
		_plan._put("fence", at.x, at.y)


## 矮矮的白木桩篱笆，走路过不去，跳得过去。
func _pickets(from: Vector2, to: Vector2) -> void:
	var long := from.distance_to(to)
	var way := (to - from) / long
	var count := roundi(long / 0.62)
	for i in count + 1:
		var at := from + way * long * i / count
		_part(Vector3(at.x, 0.45, at.y), Vector3(0.10, 0.90 if i % 4 != 0 else 1.05, 0.10), _TRIM, _S.SLAB)
	var middle := (from + to) * 0.5
	for up: float in [0.34, 0.70]:
		_part(Vector3(middle.x, up, middle.y), Vector3(absf(way.x) * long + 0.06, 0.09, absf(way.y) * long + 0.06), _TRIM.darkened(0.08), _S.SLAB)
	_plan._solid(Vector3(middle.x, 0.5, middle.y), Vector3(absf(way.x) * long + 0.12, 1.0, absf(way.y) * long + 0.12))


## 社区公园：干掉的喷泉、碎石小路、花坛、滑梯和秋千，树都能砍。
func _park() -> void:
	const FOUNTAIN := Vector2(-27, -3)
	_plan._floor(Rect2(-46, -4.2, 38.5, 2.4), _S.SAND)
	_plan._floor(Rect2(-28.2, -32, 2.4, 58), _S.SAND)
	_part(Vector3(FOUNTAIN.x, 0.02, FOUNTAIN.y), Vector3(11, 0.04, 11), _S.SAND, _S.ROD)
	_part(Vector3(FOUNTAIN.x, 0.28, FOUNTAIN.y), Vector3(5.2, 0.56, 5.2), _S.CONCRETE, _S.ROD)
	_part(Vector3(FOUNTAIN.x, 0.58, FOUNTAIN.y), Vector3(4.5, 0.03, 4.5), _S.WATER.darkened(0.45), _S.ROD)
	_part(Vector3(FOUNTAIN.x, 0.9, FOUNTAIN.y), Vector3(0.6, 1.5, 0.6), _S.CONCRETE, _S.ROD)
	_part(Vector3(FOUNTAIN.x, 1.7, FOUNTAIN.y), Vector3(2.0, 0.24, 2.0), _S.CONCRETE, _S.ROD)
	_part(Vector3(FOUNTAIN.x, 2.0, FOUNTAIN.y), Vector3(0.5, 0.5, 0.5), _S.ROCK, _S.BALL)
	_plan._solid(Vector3(FOUNTAIN.x, 0.9, FOUNTAIN.y), Vector3(4.4, 1.8, 4.4))
	for at: Vector3 in [Vector3(-27, -9.6, 0), Vector3(-27, 3.8, 180), Vector3(-33.6, -3, 90), Vector3(-19.6, -6.2, 0)]:
		_plan._put("bench", at.x + 1.8 * float(at.z != 90.0 and at.x < -25.0), at.y, at.z)
	# 四个花坛。
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := FOUNTAIN + side * Vector2(8.2, 6.6)
		_part(Vector3(at.x, 0.16, at.y), Vector3(4.6, 0.32, 1.7), _S.BRICK)
		_part(Vector3(at.x, 0.30, at.y), Vector3(4.2, 0.10, 1.3), _S.SOIL)
		_plan._solid(Vector3(at.x, 0.2, at.y), Vector3(4.6, 0.4, 1.7))
		_flowers(Vector3(at.x, 0.44, at.y), Vector2(4.0, 1.1), 26)
	_slide(Vector2(-39, 14))
	_swings(Vector2(-38, 22))
	for at: Vector2 in [Vector2(-12, 0.4), Vector2(-14, 7), Vector2(-13, -9), Vector2(-18, -13), Vector2(-17.5, 13), Vector2(-12.4, 17), Vector2(-21, 20),
			Vector2(-34, -11), Vector2(-40, -9), Vector2(-37, -18), Vector2(-22, -26), Vector2(-14, -21), Vector2(-32, -25), Vector2(-42, 3), Vector2(-33.6, 9), Vector2(-44, -20)]:
		_plan._put("tree" if int(at.x) % 4 != 0 else "pine", at.x, at.y, at.x * 40.0)
	for at: Vector2 in [Vector2(-10.6, -13), Vector2(-9.4, 13.6), Vector2(-24, 14), Vector2(-31, 16), Vector2(-41, -14), Vector2(-20, -19), Vector2(-36, -23),
			Vector2(-44.6, 9), Vector2(-16, 22), Vector2(-9.6, -24)]:
		_plan._put("bush", at.x, at.y, at.y * 50.0)
	_plan._put("trash", -17.4, -0.8)
	_plan._put("lamp_post", -21.4, 0.0, 90)
	_plan._put("lamp_post", -30.4, -20.0, 0)
	_plan._put("backpack", -37.4, 11.2, 30)


func _slide(at: Vector2) -> void:
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			_part(Vector3(at.x + x, 1.1, at.y + z), Vector3(0.10, 2.2, 0.10), _S.BLUE, _S.ROD)
		_part(Vector3(at.x + x, 1.02, at.y + 2.0), Vector3(0.07, 0.24, 3.5), _S.YELLOW, _S.BOX, Vector3(31, 0, 0))
	_part(Vector3(at.x, 1.72, at.y), Vector3(1.2, 0.08, 1.2), _S.WOOD)
	_part(Vector3(at.x, 0.92, at.y + 2.0), Vector3(0.95, 0.06, 3.5), _S.RED, _S.SLAB, Vector3(31, 0, 0))
	_part(Vector3(at.x, 2.5, at.y), Vector3(1.7, 0.7, 1.7), _S.RED, _S.CONE)
	for i in 5:
		_part(Vector3(at.x, 0.3 + i * 0.34, at.y - 0.6), Vector3(0.9, 0.06, 0.06), _S.STEEL)
	_plan._solid(Vector3(at.x, 1.1, at.y + 1.2), Vector3(1.1, 2.2, 3.6))


func _swings(at: Vector2) -> void:
	for x: float in [-2.0, 2.0]:
		for lean: float in [-1.0, 1.0]:
			_part(Vector3(at.x + x, 1.25, at.y + lean * 0.45), Vector3(0.10, 2.65, 0.10), _S.BLUE, _S.ROD, Vector3(lean * -20.0, 0, 0))
		_plan._solid(Vector3(at.x + x, 0.8, at.y), Vector3(0.3, 1.6, 1.6))
	_part(Vector3(at.x, 2.45, at.y), Vector3(0.10, 4.3, 0.10), _S.BLUE, _S.ROD, Vector3(0, 0, 90))
	for x: float in [-0.9, 0.9]:
		for side: float in [-0.22, 0.22]:
			_part(Vector3(at.x + x + side, 1.5, at.y), Vector3(0.025, 1.9, 0.025), _S.DARK_STEEL, _S.SLAB)
		_part(Vector3(at.x + x, 0.55, at.y), Vector3(0.56, 0.05, 0.26), _S.WOOD)


# ---- 主街 ----

## 主街那一格：南北一条大街，正中横着一条街。超市、诊所、健身房和派出所能进，其余是残楼。
## 派出所南边的停车场是防暴队长的地盘，见 Lairs。
func main_street() -> void:
	const PLOTS: Array[Array] = [
		[1.0, -40.0, "shop"], [1.0, -20.0, "clinic"], [1.0, 42.0, "police"], [-1.0, -40.0, "gym"], [-1.0, -61.0, "cars"], [-1.0, 20.0, "cars"]]
	for plot: Array in PLOTS:
		_plan._plot = Transform3D(Basis(Vector3.UP, -PI * 0.5 * plot[0]), Vector3(plot[0] * 7.0, 0, plot[1]))
		_plan._fill_plot(plot[2])
	_plan._plot = Transform3D.IDENTITY
	_plan._place_first_wrecks()
	_tower(Rect2(7.6, -70, 14, 18), 3, true, Vector2.LEFT)
	_tower(Rect2(7.6, 9, 16, 20), 5, true, Vector2.LEFT)
	_tower(Rect2(-23, -27, 15, 18), 4, true, Vector2.RIGHT)
	_tower(Rect2(-22, 33, 14, 17), 3, true, Vector2.RIGHT)
	_tower(Rect2(-23, 54, 15, 17), 5, true, Vector2.RIGHT)
	for row: Array in [[-68.0, 20.0], [-42.0, 18.0], [12.0, 20.0], [40.0, 24.0]]:
		_tower(Rect2(34, row[0], 17, row[1]), 3 + _random.randi() % 4)
		_tower(Rect2(-52, row[0] + 2.0, 17, row[1] - 3.0), 3 + _random.randi() % 4)
	for at: Vector3 in [Vector3(4.7, -26, 178), Vector3(-4.7, -14, 5), Vector3(4.8, 24, 172), Vector3(-4.6, 34, -6), Vector3(4.6, 50, 184), Vector3(-4.8, 64, 3), Vector3(26, 4.7, 88), Vector3(-30, -4.7, -86)]:
		_plan._put("sedan" if int(at.y) % 3 != 0 else "pickup", at.x, at.y, at.z)
	# 诊所和超市门口散落的行李，撤离时丢下的。
	for at: Vector3 in [Vector3(6.4, -21.6, 30), Vector3(6.3, -16.2, 110), Vector3(6.0, -34.6, 70), Vector3(-6.2, -36, 200)]:
		_plan._put("suitcase", at.x, at.y, at.z)
	for at: Vector2 in [Vector2(5.9, -19.4), Vector2(6.4, -29.6), Vector2(5.9, 38.0)]:
		_plan._put("cones", at.x, at.y)
	_poles(Vector2(6.6, -66), Vector2(0, 1), 2, 30.0)
	_poles(Vector2(-6.7, 14), Vector2(0, 1), 2, 30.0)
	for side: Vector2 in [Vector2(1, 1), Vector2(-1, -1)]:
		_traffic_light(side * 6.6, side)
	_bus(Vector2(-14.0, 3.2), 82.0, _S.YELLOW)
	_barrier(Vector2(-25, 0.5), 90.0)
	_barrier(Vector2(-25, -3.0), 84.0)


## 周围的几格：一块块街区，中间的小路走得通，车多半堵死了。
func back_blocks() -> void:
	const STEP := Vector2(27.0, 29.0)
	# 楼中间一条小街。
	var top := maxf(-75.0, -50.0 - _plan.origin.z)
	_plan._floor(Rect2(-3.6, top, 7.2, 75.0 - top), _S.ASPHALT.lightened(0.12))
	for column in 4:
		for row in 5:
			var at := Vector2((column - 1.5) * STEP.x, (row - 2.0) * STEP.y)
			var size := Vector2(_random.randf_range(13, 18), _random.randf_range(14, 19))
			var area := Rect2(at - size * 0.5 + Vector2(_random.randf_range(-1, 1), _random.randf_range(-1, 1)), size)
			if _plan.origin.z + area.position.y < -48.0:
				continue
			var road := WorldMap.local_road_distance(_plan._arms, at)
			if road < maxf(size.x, size.y) * 0.5 + 8.0:
				continue
			if _random.randf() < 0.78:
				_tower(area, 3 + _random.randi() % 4, _random.randf() < 0.4)
			else:
				_vacant(area)
	for prop: String in ["sedan", "dumpster", "pickup", "trash", "sedan", "tires", "suitcase", "vending"]:
		var at := _plan._open_spot(2.8)
		if at != Vector2.INF:
			_plan._put(prop, at.x, at.y, _random.randf() * 360.0)


## 塌平了的一块：满地碎砖，长出了草。
func _vacant(area: Rect2) -> void:
	var middle := area.get_center()
	for i in 7:
		var at := middle + Vector2(_random.randf_range(-0.4, 0.4), _random.randf_range(-0.4, 0.4)) * area.size
		_part(Vector3(at.x, 0.2, at.y), Vector3(_random.randf_range(1.0, 2.6), 0.24, _random.randf_range(0.8, 1.8)), _S.CONCRETE.darkened(_random.randf() * 0.2), _S.SLAB,
			Vector3(_random.randf_range(-14, 14), _random.randf_range(0, 180), _random.randf_range(-14, 14)))
	_plan._put("rubble", middle.x, middle.y, _random.randf() * 360.0)
	_plan._put("bricks", middle.x + 4.0, middle.y - 3.0, 30)
	_plan._put("tree", middle.x - 4.0, middle.y + 4.0, 80)


# ---- 楼 ----

## 一栋进不去的楼。front 是朝马路的方向，那一面多摆雨棚和招牌；没写就四面差不多。
func _tower(area: Rect2, floors: int, shops := false, front := Vector2.ZERO) -> void:
	var tall := floors * _STOREY + 0.5
	var middle := area.get_center()
	# 挨着的楼颜色和墙的做法都轮着换，免得看着像同一栋。
	var turn := _plan.facades.size() + _plan.index
	var paint := _PAINTS[turn * 3 % _PAINTS.size()].darkened(_random.randf() * 0.15)
	var facade := ZonePlan.Facade.new()
	facade.box = AABB(Vector3(area.position.x, 0, area.position.y), Vector3(area.size.x, tall, area.size.y))
	facade.color = paint
	facade.seed_value = Facades.seed_for(turn % 4, _random)
	facade.shops = shops
	_plan.facades.append(facade)
	_plan._solid(facade.box.get_center(), facade.box.size)
	_plan._clear.append(area.grow(0.6))
	if _random.randf() < 0.36:
		facade.broken = true
		_broken_top(area, tall, paint)
	else:
		_flat_top(area, tall, paint)
	_corners(area, tall - 0.1, paint)
	# 朝街的那面：雨棚、空调外机、阳台。
	var faces: Array[Vector2] = [front]
	if front == Vector2.ZERO:
		faces.assign([Vector2.LEFT, Vector2.RIGHT])
	for face in faces:
		var along := face.orthogonal().abs()
		var wide := area.size.dot(along)
		var wall := middle + face * area.size * 0.5
		var yaw := rad_to_deg(atan2(face.x, face.y))
		var tone: Color = [_S.CLOTH, _S.DENIM, _S.CREAM, Color(0.42, 0.52, 0.36)][_random.randi() % 4]
		if shops and front != Vector2.ZERO:
			for i in floori(wide / 5.4):
				if _random.randf() < 0.72:
					var at := wall + along * ((i + 0.5) / floorf(wide / 5.4) - 0.5) * wide + face * 0.8
					_awning(at, yaw, tone)
		for i in floors:
			var at := wall + along * _random.randf_range(-0.36, 0.36) * wide
			if _random.randf() < 0.5:
				var box := at + face * 0.25
				_cooler(Vector3(box.x, i * _STOREY + 3.55, box.y), yaw)
			elif i > 0 and _random.randf() < 0.55:
				var deck := at + face * 0.55
				var up := i * _STOREY + 0.55
				_balcony(Vector3(deck.x, up, deck.y), yaw)


## 雨棚：一条深一条浅的布，前面垂下一圈边，两根斜撑。
func _awning(at: Vector2, yaw: float, tone: Color) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var tilt := turn * Basis(Vector3.RIGHT, 0.36)
	var middle := Vector3(at.x, 2.50, at.y)
	var lot := absi(hash(Vector2i(at * 4.0)))
	# 三个里有一个是后来拿铁皮重搭的，布的也都缺了几条。
	if lot % 3 == 0:
		_plan.details.append(Scrap.thing("scrap_awning", _plan._plot * (middle + turn * Vector3(0, 0.2, -0.75)), _plan._plot.basis * turn, Vector3(1.35, 1, 1)))
		return
	for i in 6:
		if (lot >> (i + 3)) % 4 == 0:
			continue
		var x := -1.67 + i * 0.667
		var strip := tone if i % 2 == 0 else _S.CREAM
		_part(middle + turn * Vector3(x, 0, 0), Vector3(0.667, 0.07, 1.8), strip, _S.SLAB, tilt)
		_part(middle + turn * Vector3(x, -0.46, 0.84), Vector3(0.667, 0.30, 0.05), strip, _S.SLAB, turn)
	for x: float in [-1.9, 1.9]:
		_part(middle + turn * Vector3(x, -0.32, 0.02), Vector3(0.05, 0.05, 1.6), _S.DARK_STEEL, _S.SLAB, turn)


## 空调外机：铁架子托着，正面一个风扇。
func _cooler(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_part(at, Vector3(0.95, 0.64, 0.42), _S.CREAM.darkened(0.12), _S.SLAB, turn)
	_part(at + turn * Vector3(-0.14, 0, 0.22), Vector3(0.50, 0.05, 0.50), _S.DARK_STEEL, _S.ROD, turn * Basis(Vector3.RIGHT, PI * 0.5))
	_part(at + turn * Vector3(-0.14, 0, 0.25), Vector3(0.14, 0.04, 0.14), _S.STEEL, _S.SLAB, turn * Basis(Vector3.RIGHT, PI * 0.5))
	for x: float in [-0.34, 0.34]:
		_part(at + turn * Vector3(x, -0.36, -0.02), Vector3(0.06, 0.06, 0.52), _S.RUST, _S.SLAB, turn)


## 阳台：楼板下两道托梁，一圈铁栏杆。
func _balcony(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_part(at, Vector3(2.8, 0.16, 1.2), _S.CONCRETE, _S.SLAB, turn)
	for x: float in [-1.0, 1.0]:
		_part(at + turn * Vector3(x, -0.17, -0.12), Vector3(0.20, 0.20, 0.90), _S.CONCRETE.darkened(0.15), _S.SLAB, turn)
	_part(at + turn * Vector3(0, 0.98, 0.55), Vector3(2.8, 0.07, 0.08), _S.DARK_STEEL, _S.SLAB, turn)
	for i in 7:
		_part(at + turn * Vector3(-1.35 + i * 0.45, 0.52, 0.55), Vector3(0.04, 0.90, 0.04), _S.DARK_STEEL, _S.SLAB, turn)
	for x: float in [-1.36, 1.36]:
		_part(at + turn * Vector3(x, 0.98, 0), Vector3(0.07, 0.07, 1.14), _S.DARK_STEEL, _S.SLAB, turn)
		_part(at + turn * Vector3(x, 0.52, 0), Vector3(0.04, 0.90, 0.04), _S.DARK_STEEL, _S.SLAB, turn)
	# 栏杆上搭着一条毯子。
	_part(at + turn * Vector3(0.7, 0.70, 0.60), Vector3(0.80, 0.62, 0.04), _S.CLOTH if int(at.x) % 2 == 0 else _S.DENIM, _S.SLAB, turn)


## 墙角凸出来的壁柱，下面垫一块石头。
func _corners(area: Rect2, tall: float, paint: Color) -> void:
	for x: float in [area.position.x, area.end.x]:
		for z: float in [area.position.y, area.end.y]:
			_part(Vector3(x, tall * 0.5, z), Vector3(0.62, tall, 0.62), paint.lightened(0.18), _S.SLAB)
			_part(Vector3(x, 0.35, z), Vector3(0.80, 0.70, 0.80), _S.CONCRETE.darkened(0.12), _S.SLAB)


## 完好的平顶：挑檐、女儿墙、水箱和天线。
func _flat_top(area: Rect2, tall: float, paint: Color) -> void:
	var middle := area.get_center()
	_part(Vector3(middle.x, tall, middle.y), Vector3(area.size.x + 1.0, 0.24, area.size.y + 1.0), paint.lightened(0.30), _S.SLAB)
	_part(Vector3(middle.x, tall - 0.24, middle.y), Vector3(area.size.x + 0.5, 0.26, area.size.y + 0.5), paint.lightened(0.12), _S.SLAB)
	# 檐口底下一个个托块。
	for axis in 2:
		var count := roundi(area.size[axis] / 2.7)
		for i in count:
			for side: float in [-1.0, 1.0]:
				var at := middle
				at[axis] += ((i + 0.5) / count - 0.5) * area.size[axis]
				at[1 - axis] += side * (area.size[1 - axis] * 0.5 + 0.30)
				_part(Vector3(at.x, tall - 0.22, at.y), Vector3(0.24, 0.24, 0.24), paint.lightened(0.30), _S.SLAB)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(middle.x + side * area.size.x * 0.5, tall + 0.45, middle.y), Vector3(0.26, 0.8, area.size.y + 0.26), paint, _S.SLAB)
		_part(Vector3(middle.x, tall + 0.45, middle.y + side * area.size.y * 0.5), Vector3(area.size.x + 0.26, 0.8, 0.26), paint, _S.SLAB)
	ZonePlan._roof_clutter(_plan.details, _random, middle, area.size, tall + 0.12)
	if _random.randf() < 0.5:
		var at := middle + Vector2(_random.randf_range(-0.25, 0.25), _random.randf_range(-0.25, 0.25)) * area.size
		_part(Vector3(at.x, tall + 1.3, at.y), Vector3(3.4, 2.6, 3.0), paint.darkened(0.12), _S.SLAB)
		_part(Vector3(at.x, tall + 2.65, at.y), Vector3(3.8, 0.16, 3.4), _S.CONCRETE, _S.SLAB)


## 塌了的楼顶：剩半层墙，几根柱子，斜着的楼板和钢筋。
func _broken_top(area: Rect2, tall: float, paint: Color) -> void:
	var middle := area.get_center()
	_part(Vector3(middle.x, tall, middle.y), Vector3(area.size.x + 0.1, 0.3, area.size.y + 0.1), _S.CONCRETE.darkened(0.15), _S.SLAB)
	var lean := Vector2(-1.0 if _random.randf() < 0.5 else 1.0, -1.0 if _random.randf() < 0.5 else 1.0)
	for axis in 2:
		var count := roundi(area.size[axis] / 2.2)
		for i in count:
			var along := (float(i) + 0.5) / count - 0.5
			# 越靠近没塌的那个角，墙越高。
			for side: float in [-1.0, 1.0]:
				var keep := along * 2.0 * lean[axis] + side * lean[1 - axis]
				var up := clampf(keep * 1.1 + _random.randf_range(-0.6, 0.9), 0.0, 2.7)
				if up < 0.25:
					continue
				var at := middle
				at[axis] += along * area.size[axis]
				at[1 - axis] += side * (area.size[1 - axis] * 0.5 - 0.15)
				var size := Vector3(0.3, up, 0.3)
				size[0 if axis == 0 else 2] = area.size[axis] / count + 0.01
				_part(Vector3(at.x, tall + up * 0.5, at.y), size, paint.darkened(_random.randf() * 0.2), _S.SLAB)
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.3, 0.3]:
			var up := _random.randf_range(1.2, 3.2)
			var at := middle + Vector2(x, z) * area.size
			_part(Vector3(at.x, tall + up * 0.5, at.y), Vector3(0.45, up, 0.45), _S.CONCRETE, _S.SLAB)
			_part(Vector3(at.x, tall + up + 0.4, at.y), Vector3(0.05, 0.9, 0.05), _S.RUST, _S.SLAB, Vector3(_random.randf_range(-20, 20), 0, _random.randf_range(-20, 20)))
	var slab := middle + lean * area.size * 0.2
	_part(Vector3(slab.x, tall + 2.0, slab.y), Vector3(area.size.x * 0.5, 0.26, area.size.y * 0.5), _S.CONCRETE, _S.SLAB, Vector3(_random.randf_range(8, 18) * -lean.y, 0, _random.randf_range(8, 18) * lean.x))
	# 掉到楼脚的碎块。
	for i in 5:
		var side := Vector2.from_angle(_random.randf() * TAU)
		var at := middle + side.sign() * area.size * 0.5 * (Vector2(1, _random.randf()) if _random.randf() < 0.5 else Vector2(_random.randf(), 1)) + side.sign() * 0.6
		if WorldMap.local_road_distance(_plan._arms, at) > 6.6:
			_part(Vector3(at.x, 0.25, at.y), Vector3(_random.randf_range(0.7, 1.7), 0.4, _random.randf_range(0.6, 1.4)), _S.CONCRETE.darkened(_random.randf() * 0.2), _S.SLAB,
				Vector3(_random.randf_range(-25, 25), _random.randf_range(0, 180), _random.randf_range(-25, 25)))


# ---- 街上的摆设 ----

## 一溜电线杆，电线一截截垂下来，偶尔有一根歪了。
func _poles(from: Vector2, way: Vector2, count: int, gap: float) -> void:
	var yaw := rad_to_deg(atan2(way.x, way.y))
	for i in count:
		var at := from + way * gap * i
		var pole := Sculpts.part("pole", Color.WHITE)
		_plan.details.append([_plan._plot * (pole[0] + Vector3(at.x, 0, at.y)), pole[1], pole[2], pole[3], Basis(Vector3.UP, deg_to_rad(yaw))])
		_plan._solid(Vector3(at.x, 1.5, at.y), Vector3(0.36, 3.0, 0.36))
		_plan._clear.append(Rect2(at - Vector2.ONE * 0.8, Vector2.ONE * 1.6))
		if i == count - 1:
			continue
		for side: float in [-0.9, 0.0, 0.9]:
			var last := Vector3.INF
			for j in 7:
				var t := j / 6.0
				var spot := at + way * gap * t + way.orthogonal() * side
				var next := Vector3(spot.x, 7.1 - 4.0 * t * (1.0 - t) * 1.1, spot.y)
				if last != Vector3.INF:
					_wire(last, next)
				last = next


func _wire(from: Vector3, to: Vector3) -> void:
	var span := to - from
	_plan.details.append([(from + to) * 0.5, Vector3(0.035, 0.035, span.length()), _S.BLACK, _S.SLAB, Basis.looking_at(-span.normalized())])


func _traffic_light(at: Vector2, side: Vector2) -> void:
	_part(Vector3(at.x, 2.6, at.y), Vector3(0.18, 5.2, 0.18), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(at.x - side.x * 1.9, 5.1, at.y), Vector3(3.9, 0.12, 0.12), _S.DARK_STEEL)
	_part(Vector3(at.x - side.x * 3.5, 4.6, at.y), Vector3(0.36, 1.0, 0.30), _S.BLACK)
	for i in 3:
		_part(Vector3(at.x - side.x * 3.5, 4.92 - i * 0.31, at.y + side.y * 0.17), Vector3(0.2, 0.2, 0.04), [Color(0.34, 0.09, 0.08), Color(0.36, 0.27, 0.08), Color(0.09, 0.25, 0.13)][i])
	_plan._solid(Vector3(at.x, 1.5, at.y), Vector3(0.3, 3.0, 0.3))


## 水泥路障，刷着红白条。
func _barrier(at: Vector2, yaw: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	_part(Vector3(at.x, 0.22, at.y), Vector3(2.4, 0.44, 0.62), _S.CONCRETE, _S.BOX, Vector3(0, yaw, 0))
	_part(Vector3(at.x, 0.66, at.y), Vector3(2.4, 0.50, 0.30), _S.CONCRETE, _S.BOX, Vector3(0, yaw, 0))
	for i in 3:
		var off := turn * Vector3(-0.8 + i * 0.8, 0.68, 0)
		_part(Vector3(at.x, 0, at.y) + off, Vector3(0.34, 0.34, 0.33), _S.RED, _S.SLAB, Vector3(0, yaw, 0))
	_plan._solid(Vector3(at.x, 0.5, at.y), Vector3(2.4, 1.0, 0.7) if absf(sin(deg_to_rad(yaw))) < 0.7 else Vector3(0.7, 1.0, 2.4))


## 出城的路牌：往北去农场和山林。
func _road_sign(at: Vector2, yaw: float) -> void:
	for x: float in [-1.0, 1.0]:
		_part(Vector3(at.x + x, 1.5, at.y), Vector3(0.12, 3.0, 0.12), _S.STEEL)
	_part(Vector3(at.x, 2.5, at.y + 0.08), Vector3(3.2, 1.5, 0.08), Color(0.16, 0.36, 0.26), _S.BOX, Vector3(0, yaw, 0))
	_part(Vector3(at.x, 2.5, at.y + 0.13), Vector3(3.0, 1.3, 0.02), Color(0.19, 0.42, 0.30), _S.SLAB, Vector3(0, yaw, 0))
	# 一个往前的箭头，几道当文字的白线。
	_part(Vector3(at.x - 1.05, 2.45, at.y + 0.15), Vector3(0.12, 0.8, 0.02), _S.WHITE, _S.SLAB)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x - 1.05 + side * 0.13, 2.78, at.y + 0.15), Vector3(0.11, 0.42, 0.02), _S.WHITE, _S.SLAB, Vector3(0, 0, side * 42))
	for i in 3:
		_part(Vector3(at.x + 0.30 - 0.1 * i, 2.86 - i * 0.36, at.y + 0.15), Vector3(1.5 - 0.2 * i, 0.15, 0.02), _S.WHITE, _S.SLAB)
	_plan._solid(Vector3(at.x, 1.5, at.y), Vector3(2.4, 3.0, 0.3))


## 横在街上的公交车，撤离时抛下的。
func _bus(at: Vector2, yaw: float, tone: Color) -> void:
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(at.x, 0, at.y))
	_plan.details.append_array(Shapes.posed([Sculpts.part("bus", tone)], _plan._plot * pose))
	# 斜着停，挡路的方块按车身一段段放。
	for i in 6:
		var spot := pose * Vector3(0, 1.4, -4.3 + i * 1.72)
		_plan._solid(spot, Vector3(2.4, 2.8, 2.4))


## 地块坐标里的一件废土零碎，at 是模型的原点。
func _scrap(title: String, at: Vector3, yaw := 0.0, grow := Vector3.ONE) -> void:
	_plan.details.append(Scrap.thing(title, _plan._plot * at, _plan._plot.basis * Basis(Vector3.UP, yaw), grow))


## 地块坐标里的一个部分，只是好看。
func _part(center: Vector3, size: Vector3, color: Color, shape := _S.BOX, turn: Variant = Vector3.ZERO) -> void:
	var basis: Basis = turn if turn is Basis else Basis.from_euler(turn * (PI / 180.0))
	_plan.details.append([_plan._plot * center, size, color, shape, _plan._plot.basis * basis])
