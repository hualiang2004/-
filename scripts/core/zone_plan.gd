class_name ZonePlan
extends RefCounted
## 一个区域的平面图：路边两排地块，每块放一间屋子或一片院子。
## 由种子生成，同一个区域每次都一样，所以拆掉的东西能按编号记住。不碰画面。

const _S := preload("res://scripts/game/shapes.gd")

const HALF_X := 54.0
const HALF_Z := 72.0
const ROAD_HALF := 5.0
## 停车的地方，不放任何东西。
const PARKING := Rect2(-7, -13, 14, 26)

const _PLOT_ROWS := 7
const _PLOT_STEP := 20.0
const _COLUMNS: Array[float] = [7.0, 31.0]
const _WALL := 0.24

const ZONES: Array[Dictionary] = [
	{"name": "废弃小镇", "note": "民居、商店和诊所，家具家电多", "seed": 11,
		"ground": _S.SAND, "sky": Color(0.55, 0.62, 0.66), "fog": Color(0.80, 0.70, 0.55),
		"near": ["shop", "house", "home", "clinic", "house", "gym", "home",
			"house", "park", "shop", "cars", "home", "house", "park"],
		"far": ["home", "cars", "house", "park", "home", "house", "cars", "house"],
		"street": ["sedan", "trash", "stop_sign", "lamp_post", "hydrant", "vending", "cones", "mailbox", "pickup",
			"bench", "dumpster", "suitcase", "tires"],
		"hidden": {"wardrobe": "bear", "bookcase": "record", "vending": "arcade"},
		"foes": {"walker": 12, "runner": 3, "fat": 1}},
	{"name": "绿谷农场", "note": "种着粮食，能补食物，有幸存者营地", "seed": 23,
		"ground": _S.GRASS, "sky": Color(0.50, 0.66, 0.74), "fog": Color(0.80, 0.80, 0.66),
		"near": ["field", "camp", "greenhouse", "field", "barn", "greenhouse", "field",
			"barn", "field", "home", "greenhouse", "field", "yard", "field"],
		"far": ["field", "trees", "yard", "field", "trees", "field", "barn", "trees"],
		"street": ["fence", "tree", "bush", "potatoes", "tires", "pickup", "barrel", "scarecrow", "suitcase"],
		"hidden": {"scarecrow": "cactus", "farm_tools": "bear"},
		"foes": {"walker": 9, "runner": 3, "worker": 2}},
	{"name": "烂尾工地", "note": "钢铁、零件、工具和发电机多", "seed": 37,
		"ground": _S.GRAVEL, "sky": Color(0.50, 0.54, 0.58), "fog": Color(0.66, 0.64, 0.60),
		"near": ["frame", "stock", "shed", "frame", "stock", "filter", "cars",
			"stock", "mechanic", "frame", "shed", "stock", "frame", "stock"],
		"far": ["frame", "stock", "cars", "frame", "stock", "frame", "shed", "stock"],
		"street": ["cones", "barrel", "bricks", "rebar_pile", "pickup", "tires", "pallet", "trash", "generator"],
		"hidden": {"toolbox": "neon", "locker": "globe"},
		"foes": {"worker": 13, "runner": 3, "fat": 2}},
	{"name": "生物研究所", "note": "疫苗合成机在这里，丧尸最多", "seed": 53,
		"ground": _S.SOIL, "sky": Color(0.42, 0.50, 0.58), "fog": Color(0.55, 0.62, 0.62),
		"near": ["lab", "server", "synth", "lab", "clinic", "server", "lab",
			"cars", "lab", "server", "lab", "clinic", "park", "lab"],
		"far": ["server", "lab", "cars", "lab", "park", "lab", "server", "lab"],
		"street": ["sedan", "lamp_post", "cones", "dumpster", "generator", "gun_crate", "barrel", "bench", "vending"],
		"hidden": {"server": "globe", "gun_crate": "neon"},
		"foes": {"walker": 7, "worker": 5, "runner": 6, "fat": 3}},
]


## 一件能拆的东西。
class Spot:
	var id: int
	var prop: String
	var position: Vector3
	var yaw: float ## 角度
	var loot_seed: int
	var hidden := "" ## 藏在里面的装饰

	## 俯视占地，转了角度就取外框。
	func area() -> Rect2:
		var box := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), position) * Props.bounds(prop)
		return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


class Block:
	var box: AABB
	var color: Color
	var cone := false ## 帐篷是圆锥形的


class Foe:
	var kind: String
	var position: Vector3


var index: int
var spots: Array[Spot] = []
## 挡路的墙。
var walls: Array[Block] = []
## 不挡路的地板、田垄、招牌。
var decor: Array[Block] = []
var foes: Array[Foe] = []
## 任务地点。
var landmarks: Dictionary[String, Vector3] = {}

var _random := RandomNumberGenerator.new()
var _plot := Transform3D.IDENTITY


func _init(zone: int) -> void:
	index = zone
	var info := ZONES[zone]
	_random.seed = info["seed"]
	for column in _COLUMNS.size():
		var kinds: Array = info["near"] if column == 0 else info["far"]
		var next := 0
		for side: float in [1.0, -1.0]:
			for row in _PLOT_ROWS:
				# 远处那一排隔一块空一块，留出视野和空地。
				if column == 1 and row % 2 == (0 if side > 0.0 else 1):
					continue
				if next >= kinds.size():
					break
				var z := (row - (_PLOT_ROWS - 1) * 0.5) * _PLOT_STEP
				_plot = Transform3D(Basis(Vector3.UP, -PI * 0.5 * side), Vector3(side * _COLUMNS[column], 0, z))
				_fill_plot(kinds[next])
				next += 1
	_plot = Transform3D.IDENTITY
	_fill_street(info["street"])
	_hide_treasures(info["hidden"])
	_place_foes(info["foes"])


func is_open(area: Rect2) -> bool:
	if PARKING.intersects(area):
		return false
	for wall in walls:
		if area.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z)):
			return false
	return not spots.any(func(spot: Spot) -> bool: return spot.area().intersects(area))


# ---- 地块：正面朝 +Z（马路），往 -Z 深入 18 米，左右各 9 米 ----

func _fill_plot(kind: String) -> void:
	match kind:
		"house":
			_house(_S.PLASTER, _S.WOOD)
			_put("bed", -5.4, -12.4)
			_put("wardrobe", -2.6, -13.3)
			_put("toilet", 5.9, -13.0)
			_put("sink", 4.4, -13.3)
			_put("bathtub", 5.2, -10.6, 180)
			_put("sofa", -4.6, -7.9, 180)
			_put("tv", -4.6, -4.2, 0)
			_put("bookcase", -0.6, -8.6)
			_put("fan", -6.3, -5.2)
			_put("trash", 8.2, -2.6)
		"home":
			_house(_S.BRICK, _S.TILE)
			_put("fridge", 6.2, -9.0, -90)
			_put("stove", 6.2, -7.4, -90)
			_put("cabinet", 6.3, -5.6, -90)
			_put("table", 3.0, -6.6)
			_put("chair", 3.0, -5.5, 180)
			_put("washer", 5.8, -13.1)
			_put("toilet", 3.6, -13.1)
			_put("bed", -5.4, -12.4)
			_put("desk", -2.4, -13.2)
			_put("dumbbells" if _random.randf() < 0.4 else "sofa", -5.6, -6.0, 90)
		"shop":
			_ruin(Rect2(-8, -14, 16, 11), _S.CONCRETE, _S.TILE, [[-1.6, 3.2, "door"], [-6.4, 3.6, "window"], [2.8, 3.6, "window"]])
			_sign(Vector3(0, 2.7, -2.86), Vector3(6, 0.8, 0.14), _S.ORANGE)
			for i in 3:
				_put("shelf", -5.0 + i * 3.4, -8.0, 90)
				if i != 1:
					_put("shelf", -5.0 + i * 3.4, -11.4, 90)
			_put("cabinet", 5.6, -5.0, 180)
			_put("fridge", 7.2, -10.0, -90)
			_put("vending", -7.2, -5.0, 90)
		"clinic":
			_ruin(Rect2(-8, -15, 16, 12), _S.WHITE, _S.TILE, [[-1.4, 2.8, "door"], [-6.0, 3.0, "window"], [3.0, 3.0, "window"]])
			_sign(Vector3(0, 2.7, -2.86), Vector3(2.4, 0.5, 0.14), _S.RED)
			_sign(Vector3(0, 2.7, -2.84), Vector3(0.5, 1.5, 0.14), _S.RED)
			_wall_line(Vector2(-8, -9), Vector2(8, -9), [[5.0, 2.0, "door"]], _S.WHITE)
			_put("medcab", -6.6, -5.0, 90)
			_put("medcab", -6.4, -10.4, 90)
			_put("lab_bench", 4.2, -13.6)
			_put("bed", 6.0, -6.4)
			_put("sink", 1.0, -14.2)
			_put("locker", -3.0, -14.2)
			_put("desk", 3.0, -4.6, 180)
			_mark("sample", -0.8, -11.8)
		"gym":
			_ruin(Rect2(-8, -14, 16, 11), _S.BLUE, _S.ASPHALT, [[-1.6, 3.2, "door"], [3.0, 3.4, "window"]])
			_put("dumbbells", -5.6, -6.0, 90)
			_put("dumbbells", -5.6, -9.0, 90)
			_put("locker", 5.6, -13.2)
			_put("locker", 4.4, -13.2)
			_put("fan", 0, -12.6)
			_put("bench", 2.0, -8.0, 90)
			_put("tv", 6.6, -7.0, -90)
		"park":
			_floor(Rect2(-8, -16, 16, 13), _S.GRASS)
			for at: Vector2 in [Vector2(-6, -13), Vector2(5, -14), Vector2(6, -6)]:
				_put("tree", at.x, at.y)
			_put("bench", -2, -6, 0)
			_put("bench", 3, -9, 90)
			_put("trash", -4, -5)
			_put("bush", 0, -13)
			_put("bush", -6.4, -7)
			_put("suitcase", 1.2, -6.4, 30)
		"cars":
			_floor(Rect2(-8, -16, 16, 14), _S.ASPHALT)
			_put("sedan", -5.4, -9, 4)
			_put("pickup", -0.6, -9.4, 180)
			_put("sedan", 5.0, -8.6, 172)
			_put("tires", 2.2, -14)
			_put("barrel", 3.4, -14.4)
			_put("lamp_post", -7.4, -14.6)
		"camp":
			_floor(Rect2(-8.5, -17, 17, 15), _S.SOIL)
			for x: float in [-7.2, -4.8, 4.8, 7.2]:
				_put("fence", x, -2.4)
			_tent(Vector2(-5, -11), _S.CREAM)
			_tent(Vector2(5, -12), _S.ORANGE)
			_put("potatoes", -2.2, -14)
			_put("potatoes", -1.0, -14.2)
			_put("bench", 0, -10.5)
			_put("barrel", 6.4, -6)
			_decor_box(Vector3(0, 0.12, -8), Vector3(0.9, 0.24, 0.9), _S.DARK_WOOD)
			_decor_box(Vector3(0, 0.40, -8), Vector3(0.4, 0.5, 0.4), _S.FIRE_GLOW)
			_mark("lin", 1.8, -7.0)
		"field":
			_floor(Rect2(-8.6, -17, 17.2, 14), _S.SOIL)
			var crop: String = ["tomatoes", "pumpkins"][_random.randi_range(0, 1)]
			for i in 5:
				var z := -5.0 - i * 2.4
				_decor_box(Vector3(0, 0.08, z), Vector3(16, 0.16, 1.0), _S.DARK_WOOD)
				for j in 3:
					if _random.randf() < 0.62:
						_put(crop, -6.0 + j * 6.0 + _random.randf_range(-1.6, 1.6), z)
			_put("scarecrow", 0, -8.6, _random.randf_range(-30, 30))
			_put("fence", -6, -2.6)
			_put("fence", 6, -2.6)
		"greenhouse":
			_floor(Rect2(-6, -16, 12, 13), _S.SOIL)
			for i in 5:
				var z := -3.4 - i * 3.0
				for x: float in [-5.8, 5.8]:
					_block(Vector3(x, 1.1, z), Vector3(0.14, 2.2, 0.14), _S.WHITE)
				_decor_box(Vector3(0, 2.75, z), Vector3(5.0, 0.12, 0.12), _S.WHITE)
				for x: float in [-4.2, 4.2]:
					_decor_box(Vector3(x, 2.45, z), Vector3(3.3, 0.12, 0.12), _S.WHITE)
			for x: float in [-5.8, 5.8]:
				_block(Vector3(x, 0.4, -9.4), Vector3(0.10, 0.8, 12.0), _S.WATER)
			for i in 4:
				for x: float in [-3.4, 3.4]:
					_put("tomatoes" if i % 2 == 0 else "pumpkins", x, -5.0 - i * 2.8)
			_put("farm_tools", 0, -15)
			_put("potatoes", 1.8, -14.6)
		"barn":
			_ruin(Rect2(-7, -15, 14, 12), _S.RED, _S.DARK_WOOD, [[-2.4, 4.8, "door"]])
			_put("tractor", 3.6, -9.0, 200)
			_put("farm_tools", -5.0, -14)
			_put("pallet", -5.4, -10.6)
			_put("barrel", -6.0, -5.0)
			_put("generator", -4.8, -7.4, 90)
			_put("potatoes", 0.5, -14)
		"yard":
			_put("tractor", -3, -10, 30)
			_put("pickup", 4, -9, 160)
			_put("tires", 0.6, -14)
			_put("barrel", 6.6, -14)
			_put("fence", -6, -3)
			_put("tree", 7.4, -5)
			_put("farm_tools", -6.6, -15)
		"trees":
			for i in 6:
				_put("tree", _random.randf_range(-8, 8), -3.0 - i * 2.4)
			_put("bush", 0, -6)
			_put("bush", -4, -12)
		"frame":
			_floor(Rect2(-8, -16, 16, 13), _S.CONCRETE)
			for x: float in [-7.4, 0.0, 7.4]:
				for z: float in [-4.0, -9.6, -15.4]:
					_block(Vector3(x, 1.6, z), Vector3(0.6, 3.2, 0.6), _S.CONCRETE)
			_block(Vector3(-3.7, 0.55, -15.4), Vector3(6.8, 1.1, 0.3), _S.BRICK)
			_block(Vector3(7.4, 0.8, -12.5), Vector3(0.3, 1.6, 5.2), _S.BRICK)
			for z: float in [-4.0, -9.6, -15.4]:
				_decor_box(Vector3(0, 3.35, z), Vector3(15.4, 0.4, 0.5), _S.CONCRETE)
			_put("rebar_pile", -4.2, -6.4, 90)
			_put("bricks", 3.6, -5.6)
			_put("mixer", 4.0, -12.4, 180)
			_put("pallet", -3.6, -11.8)
			_put("cones", 0, -6.2)
		"stock":
			_put("rebar_pile", -5.4, -8, 0)
			_put("rebar_pile", -3.6, -8, 0)
			_put("bricks", 0, -6)
			_put("bricks", 1.8, -6.2)
			_put("pallet", 5.0, -7)
			_put("pallet", 5.2, -10)
			_put("barrel", -6, -13)
			_put("barrel", -5, -13.4)
			_put("generator", 1.0, -13)
			_put("mixer", -1.6, -12.4, 150)
		"shed":
			_ruin(Rect2(-6, -13, 12, 9), _S.STEEL, _S.DARK_STEEL, [[-1.4, 2.8, "door"], [2.6, 2.4, "window"]])
			_put("toolbox", -4.4, -12.4)
			_put("toolbox", 1.6, -12.4)
			_put("locker", 5.2, -10.6, -90)
			_put("desk", -4.8, -6.4, 90)
			_put("gun_crate", 3.6, -8.0, -90)
			_put("generator", 7.6, -8, 90)
		"mechanic":
			_floor(Rect2(-8, -16, 16, 13), _S.ASPHALT)
			_ruin(Rect2(-7, -15, 14, 8), _S.YELLOW, _S.CONCRETE, [[-3.0, 6.0, "door"]])
			_put("sedan", 4.4, -11, 180)
			_put("toolbox", -5.6, -14.4)
			_put("tires", -3.4, -14.2)
			_put("tires", -6.2, -9.4)
			_put("cones", -5.4, -4.6)
			_put("cones", 5.4, -4.6)
			_mark("can", -1.6, -10.6)
		"filter":
			_ruin(Rect2(-8, -16, 16, 13), _S.CAR_BODY, _S.CONCRETE, [[-1.6, 3.2, "door"], [4.0, 2.4, "window"]])
			_sign(Vector3(0, 2.6, -2.86), Vector3(5.0, 0.6, 0.14), _S.BLUE)
			for x: float in [-6.0, 6.0]:
				_block(Vector3(x, 1.1, -13.8), Vector3(2.2, 2.2, 2.2), _S.BLUE)
			_put("locker", -7.2, -8, 90)
			_put("barrel", 7.0, -9.6)
			_put("generator", 5.4, -5.2, 180)
			_put("server", -5.0, -4.2, 180)
			_mark("filter", 0, -13.4)
		"lab":
			_ruin(Rect2(-8, -15, 16, 12), _S.WHITE, _S.TILE, [[-1.4, 2.8, "door"], [-6.4, 3.4, "window"], [3.0, 3.4, "window"]])
			_put("lab_bench", -5.0, -6.4)
			_put("lab_bench", -5.0, -9.6)
			_put("lab_bench", 5.0, -6.4)
			_put("medcab", 7.0, -12.0, -90)
			_put("server", -6.8, -14.0)
			_put("desk", 3.0, -14.2)
			_put("sink", 0.4, -14.4)
			_put("locker", -3.4, -14.4)
		"server":
			_ruin(Rect2(-7, -14, 14, 10), _S.DARK_STEEL, _S.ASPHALT, [[-1.4, 2.8, "door"]])
			for i in 3:
				_put("server", -5.0 + i * 1.4, -9.0)
				_put("server", 2.0 + i * 1.4, -9.0)
			_put("generator", -4.8, -13, 0)
			_put("gun_crate", 4.8, -12.6)
			_put("fan", 0, -12.8)
		"synth":
			_ruin(Rect2(-8.5, -17, 17, 14), _S.WHITE, _S.TILE, [[-2.4, 4.8, "door"], [-7.0, 3.0, "window"], [4.0, 3.0, "window"]])
			_sign(Vector3(0, 2.7, -2.86), Vector3(7, 0.7, 0.14), _S.BLUE)
			_put("lab_bench", -5.6, -7)
			_put("lab_bench", 5.6, -7)
			_put("medcab", -7.6, -11, 90)
			_put("medcab", 7.6, -11, -90)
			_put("server", -6.8, -16)
			_put("server", 6.8, -16)
			_mark("synth", 0, -12.6)


func _house(wall: Color, inside: Color) -> void:
	_ruin(Rect2(-7, -14, 14, 11), wall, inside, [[-0.9, 1.8, "door"], [-5.6, 2.2, "window"], [2.8, 2.4, "window"]])
	_wall_line(Vector2(-7, -9.4), Vector2(7, -9.4), [[2.6, 1.6, "door"], [8.8, 1.4, "door"]], wall)
	_wall_line(Vector2(1.0, -14), Vector2(1.0, -9.4), [], wall)


## 没有屋顶的房间，正面墙可以开门窗，背面留一个豁口，免得被堵在里面。
func _ruin(area: Rect2, wall: Color, inside: Color, front: Array) -> void:
	_floor(area, inside)
	var a := area.position
	var b := area.end
	var shifted: Array = []
	for opening: Array in front:
		shifted.append([opening[0] - a.x, opening[1], opening[2]])
	_wall_line(Vector2(a.x, b.y), Vector2(b.x, b.y), shifted, wall)
	_wall_line(Vector2(a.x, a.y), Vector2(b.x, a.y), [[area.size.x * 0.5 - 0.2, 2.0, "gap"]], wall)
	_wall_line(Vector2(a.x, a.y), Vector2(a.x, b.y), [[area.size.y * 0.55, 1.8, "window"]], wall)
	_wall_line(Vector2(b.x, a.y), Vector2(b.x, b.y), [[area.size.y * 0.3, 1.8, "window"]], wall)


## 一段墙。openings 是 [离起点多远, 多宽, door / window / gap]，要按顺序写。
func _wall_line(from: Vector2, to: Vector2, openings: Array, color: Color) -> void:
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var cursor := 0.0
	var ordered := openings.duplicate()
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for opening: Array in ordered:
		_wall_part(from, direction, cursor, opening[0], color, 0.0)
		if opening[2] == "window":
			_wall_part(from, direction, opening[0], opening[0] + opening[1], color, 0.9)
		elif opening[2] == "gap":
			_wall_part(from, direction, opening[0], opening[0] + 0.5, color, 0.7)
		cursor = opening[0] + opening[1]
	_wall_part(from, direction, cursor, length, color, 0.0)


## height 为 0 时用随机高度，看起来是塌过的。
func _wall_part(from: Vector2, direction: Vector2, start: float, end: float, color: Color, height: float) -> void:
	if end - start < 0.05:
		return
	var tall := height if height > 0.0 else 2.3 - _random.randf_range(0.0, 0.5)
	var middle := from + direction * (start + end) * 0.5
	var size := direction.abs() * (end - start) + Vector2.ONE * _WALL
	_block(Vector3(middle.x, tall * 0.5, middle.y), Vector3(size.x, tall, size.y), color)


func _tent(at: Vector2, color: Color) -> void:
	_decor_box(Vector3(at.x, 1.3, at.y), Vector3(4.0, 2.6, 4.0), color)
	decor[-1].cone = true
	_decor_box(Vector3(at.x, 0.7, at.y + 1.35), Vector3(0.8, 1.4, 0.5), _S.BLACK)
	_decor_box(Vector3(at.x, 2.75, at.y), Vector3(0.08, 0.7, 0.08), _S.WOOD)
	_block(Vector3(at.x, 0.7, at.y - 0.2), Vector3(2.6, 1.4, 2.6), color)


func _floor(area: Rect2, color: Color) -> void:
	var center := area.get_center()
	_decor_box(Vector3(center.x, 0.015, center.y), Vector3(area.size.x, 0.03, area.size.y), color)


func _sign(center: Vector3, size: Vector3, color: Color) -> void:
	_decor_box(center, size, color)


func _block(center: Vector3, size: Vector3, color: Color) -> void:
	walls.append(_make_block(center, size, color))


func _decor_box(center: Vector3, size: Vector3, color: Color) -> void:
	decor.append(_make_block(center, size, color))


func _make_block(center: Vector3, size: Vector3, color: Color) -> Block:
	var block := Block.new()
	block.box = _plot * AABB(center - size * 0.5, size)
	block.color = color
	return block


func _mark(landmark: String, x: float, z: float) -> void:
	if not landmarks.has(landmark):
		landmarks[landmark] = _plot * Vector3(x, 0, z)


func _put(prop: String, x: float, z: float, yaw := 0.0) -> void:
	var spot := Spot.new()
	spot.id = spots.size()
	spot.prop = prop
	spot.position = _plot * Vector3(x, 0, z)
	spot.yaw = yaw + rad_to_deg(_plot.basis.get_euler().y)
	spot.loot_seed = hash([ZONES[index]["seed"], spot.id])
	# 任务地点周围留空。
	for landmark in landmarks:
		if spot.area().grow(0.8).has_point(Vector2(landmarks[landmark].x, landmarks[landmark].z)):
			return
	spots.append(spot)


# ---- 街道、藏品、丧尸 ----

func _fill_street(kinds: Array) -> void:
	for i in 34:
		var prop: String = kinds[i % kinds.size()]
		for attempt in 12:
			var on_road := prop in ["sedan", "pickup", "cones"]
			var side := -1.0 if _random.randf() < 0.5 else 1.0
			var x := side * (_random.randf_range(1.5, 3.8) if on_road else _random.randf_range(5.4, 6.6))
			if not on_road and _random.randf() < 0.35:
				x = side * _random.randf_range(27.0, 29.5)
			var before := spots.size()
			var z := _random.randf_range(-HALF_Z + 5, HALF_Z - 5)
			var yaw := _random.randf_range(-35, 35) if on_road else -90.0 * side
			var probe := Spot.new()
			probe.prop = prop
			probe.position = Vector3(x, 0, z)
			probe.yaw = yaw
			if is_open(probe.area().grow(0.9)):
				_put(prop, x, z, yaw)
			if spots.size() > before:
				break


## 每件装饰藏在离车较远的同类物件里。
func _hide_treasures(hidden: Dictionary) -> void:
	for prop: String in hidden:
		var candidates := spots.filter(func(spot: Spot) -> bool: return spot.prop == prop)
		if not candidates.is_empty():
			candidates[_random.randi_range(0, candidates.size() - 1)].hidden = hidden[prop]


func _place_foes(counts: Dictionary) -> void:
	for kind: String in counts:
		for i: int in counts[kind]:
			for attempt in 40:
				var at := Vector2(_random.randf_range(-48, 48), _random.randf_range(-HALF_Z + 6, HALF_Z - 6))
				var safe: bool = at.length() > 22.0 and is_open(Rect2(at - Vector2.ONE * 0.6, Vector2.ONE * 1.2))
				# 幸存者营地附近没有丧尸。
				if landmarks.has("lin") and at.distance_to(Vector2(landmarks["lin"].x, landmarks["lin"].z)) < 22.0:
					safe = false
				if safe:
					var foe := Foe.new()
					foe.kind = kind
					foe.position = Vector3(at.x, 0, at.y)
					foes.append(foe)
					break
