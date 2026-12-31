class_name ZonePlan
extends RefCounted
## 大地图上一格的平面图。有名字的地方是路边两排地块，每块放一间屋子或一片院子；
## 其余是野地，零星有几处人家。由种子生成，每次都一样，所以拆掉的东西能按编号记住。不碰画面。
## 坐标全是世界坐标。

const _S := preload("res://scripts/art/shapes.gd")

const HALF_X := 54.0
const HALF_Z := 72.0
const ROAD_HALF := WorldMap.ROAD_HALF
## 门框和窗框。
const _FRAME := Color(0.66, 0.60, 0.50)
## 大地方的正中间留一块空地好停车。
const PARKING := Rect2(-7, -13, 14, 26)
## 物件编号是格子编号乘这个数，再加上格子里的第几件。
const ID_STEP := 1000

const _PLOT_ROWS := 7
const _PLOT_STEP := 20.0
const _COLUMNS: Array[float] = [7.0, 31.0]
const _WALL := 0.24
## 墙有多高，门和窗的上沿在哪里。
const WALL_HEIGHT := 3.0
## 晒褪了色的谷仓红，在 Shapes._BOARDS 里登记成木板。
const _BARN_RED := Color(0.42, 0.17, 0.13)
const _BARN_HEIGHT := 3.6
## 健身房褪了色的蓝木板，同样登记过。
const _GYM_BLUE := Color(0.50, 0.59, 0.65)
## 土坡高过这么多就走不上去；挡路的方块一条多宽。
const _STEP := 0.3
const _BANK := 1.5
const _DOOR_TOP := 2.1
const _WINDOW_TOP := 2.0
const _FLOOR := 2.5 ## 楼上每层多高

## 家：地块坐标里屋子占的地方、门有多宽、车库里停车的位置。
const SHOP := Rect2(-12.6, -14.2, 10.2, 10.8)
const DOOR_WIDE := 1.6
const BAY := Vector2(6.0, -9.0)

## danger 几颗星    rich 多出什么    skyline 天边的影子    wild 荒郊野外：地块少，到处散着树和石头，狼多
const ZONES: Array[Dictionary] = [
	{"name": "主街", "note": "超市、诊所和派出所还能进，街上停满了车", "seed": 11, "danger": 1, "rich": "家具、家电、布料", "skyline": "city",
		"ground": _S.SAND, "sky": Color(0.30, 0.50, 0.76), "fog": Color(0.70, 0.79, 0.83),
		"street": ["trash", "stop_sign", "lamp_post", "hydrant", "vending", "cones", "mailbox",
			"bench", "dumpster", "suitcase", "tires"],
		"hidden": {"locker": "bear", "bookcase": "record", "vending": "arcade"},
		"foes": {"walker": 12, "runner": 3, "screamer": 1, "bomber": 1, "fat": 1}},
	{"name": "绿谷农场", "note": "种着粮食，能补食物，有幸存者营地", "seed": 23, "danger": 2, "rich": "食物、木头", "skyline": "hills",
		"ground": _S.GRASS, "sky": Color(0.27, 0.52, 0.80), "fog": Color(0.70, 0.80, 0.80),
		"near": ["field", "camp", "greenhouse", "field", "", "yard", "field",
			"barn", "field", "trees", "", "", "", "field"],
		"far": ["field", "trees", "", "field", "", "", "", ""],
		"street": ["fence", "tree", "bush", "potatoes", "tires", "pickup", "barrel", "scarecrow", "suitcase"],
		"hidden": {"scarecrow": "cactus", "farm_tools": "bear"},
		"foes": {"walker": 8, "runner": 3, "worker": 2, "wolf": 3, "spitter": 2}},
	{"name": "烂尾工地", "note": "钢铁、零件、工具和发电机多", "seed": 37, "danger": 3, "rich": "钢铁、零件", "skyline": "city",
		"ground": _S.GRAVEL, "sky": Color(0.36, 0.50, 0.68), "fog": Color(0.75, 0.80, 0.81),
		"near": ["frame", "stock", "shed", "", "", "filter", "cars",
			"stock", "mechanic", "stock", "", "frame", "stock", ""],
		"far": ["stock", "", "", "stock", "", "stock", "", ""],
		"street": ["cones", "barrel", "bricks", "rebar_pile", "pickup", "tires", "pallet", "trash", "generator"],
		"hidden": {"toolbox": "neon", "locker": "globe"},
		"foes": {"worker": 12, "runner": 3, "fat": 2, "bomber": 3, "spitter": 2}},
	{"name": "生物研究所", "note": "疫苗合成机在这里，丧尸最多", "seed": 53, "danger": 5, "rich": "电子件、武器", "skyline": "city",
		"ground": _S.SOIL, "sky": Color(0.32, 0.46, 0.60), "fog": Color(0.62, 0.73, 0.73),
		"near": ["", "server", "synth", "", "lab", "", "cars",
			"cars", "lab", "park", "", "", "", ""],
		"far": ["", "park", "", "", "park", "", "", ""],
		"street": ["sedan", "lamp_post", "cones", "dumpster", "generator", "gun_crate", "barrel", "bench", "vending"],
		"hidden": {"server": "globe", "gun_crate": "neon"},
		"foes": {"walker": 5, "worker": 4, "runner": 5, "riot": 5, "spitter": 3, "screamer": 2, "fat": 3}},
	{"name": "荒野公路", "note": "没什么人家，加油站和汽车旅馆孤零零立在路边", "seed": 71, "danger": 2, "rich": "燃油、弹药、矿石", "skyline": "mesa", "wild": true,
		"ground": Color(0.58, 0.49, 0.35), "sky": Color(0.24, 0.48, 0.78), "fog": Color(0.85, 0.80, 0.73),
		"near": ["", "station", "", "rocks", "motel", "", "wreck",
			"rocks", "", "plane", "", "campsite", "", ""],
		"far": ["", "rocks", "", "wreck", "rocks", "", "", "rocks"],
		"street": ["pickup", "tires", "sedan", "barrel", "stop_sign", "suitcase", "cones", "trash"],
		"scatter": {"bush": 26, "tree": 8, "ore": 9, "backpack": 5, "barrel": 5, "tires": 4, "suitcase": 4}, "rocks": 26,
		"hidden": {"backpack": "cactus", "vending": "neon"},
		"foes": {"walker": 5, "runner": 4, "wolf": 7, "bomber": 2, "spitter": 2, "riot": 1}},
	{"name": "黑松山林", "note": "密林里藏着猎人小屋和哨塔，狼群出没", "seed": 89, "danger": 4, "rich": "大量木头、弹药", "skyline": "mountains", "wild": true,
		"ground": Color(0.35, 0.36, 0.21), "sky": Color(0.28, 0.50, 0.74), "fog": Color(0.66, 0.78, 0.78), "road": _S.SOIL,
		"near": ["cabin", "", "campsite", "", "tower", "", "",
			"", "lumber", "", "", "", "rocks", "campsite"],
		"far": ["", "", "", "rocks", "", "", "", ""],
		"street": ["log_pile", "bush", "fence", "pickup", "backpack", "barrel"],
		"scatter": {"pine": 95, "bush": 26, "log_pile": 7, "ore": 6, "backpack": 7}, "rocks": 20,
		"hidden": {"backpack": "globe", "bookcase": "record"},
		"foes": {"walker": 5, "wolf": 12, "runner": 3, "spitter": 3, "screamer": 2, "fat": 2, "brute": 1}},
]


## 大地方里房前屋后长的树，都能砍。
const _ZONE_GREENS: Array[Dictionary] = [
	{"tree": 14, "bush": 14, "branches": 6, "stones": 6}, {"tree": 18, "bush": 12, "branches": 6, "stones": 6},
	{"tree": 8, "bush": 8, "branches": 4, "stones": 12}, {"pine": 26, "bush": 12, "branches": 4, "stones": 6},
	{"branches": 5, "stones": 8}, {"branches": 9, "stones": 6}]

## 野外路边会有的东西。
const _ROADSIDE: Array[String] = ["tires", "sedan", "trash", "stop_sign", "barrel", "cones", "pickup", "suitcase", "lamp_post"]

## 野地里的小地方：[种类, 离格子中心的 x、z, 正面朝向的角度]。0 度正面朝南，90 度朝东。
const SITES: Dictionary[Vector2i, Array] = {
	Vector2i(2, 2): [["cabin", -7.0, 24.0, 90.0]],
	Vector2i(2, 1): [["campsite", -7.0, -30.0, 90.0]],
	Vector2i(4, 1): [["tower", -12.0, -7.0, 0.0]],
	Vector2i(4, 7): [["wreck", -20.0, -7.0, 0.0]],
	Vector2i(5, 5): [["campsite", -7.0, -30.0, 90.0], ["rocks", 7.0, 20.0, -90.0]],
	Vector2i(5, 4): [["wreck", 7.0, 28.0, -90.0]],
	Vector2i(6, 4): [["stock", -26.0, -7.0, 0.0], ["cars", 22.0, 7.0, 180.0]],
	Vector2i(8, 4): [["stock", -30.0, 7.0, 180.0]],
	Vector2i(8, 2): [["cars", -7.0, 30.0, 90.0]],
	Vector2i(7, 6): [["stock", 7.0, 20.0, -90.0]],
	Vector2i(6, 7): [["wreck", 10.0, 7.0, 180.0]],
	Vector2i(3, 2): [["campsite", 26.0, 7.0, 180.0]],
	Vector2i(4, 2): [["yard", -16.0, 7.0, 180.0]],
	Vector2i(0, 3): [["field", 22.0, 0.0, 0.0]],
	Vector2i(4, 5): [["plane", 0.0, 0.0, 0.0]],
	Vector2i(3, 4): [["field", 4.0, 0.0, 0.0]],
	Vector2i(6, 6): [["plane", 0.0, 10.0, 180.0]],
	Vector2i(9, 2): [["wreck", 0.0, 0.0, 90.0]],
	Vector2i(9, 6): [["wreck", 0.0, 0.0, 0.0], ["campsite", -24.0, -20.0, 0.0]],
}

## 升级车要用的大件，还有它们装上去的地方：占地多大、朝哪边（0 度车头朝北）、用哪个模型、拿走以后换成什么。
const BIG: Dictionary[String, Dictionary] = {
	"cooler": {"model": "cooler", "size": Vector3(2.2, 2.3, 1.8), "yaw": 90.0},
	"roof_kit": {"model": "roof_kit", "size": Vector3(4.2, 2.3, 2.0), "yaw": 90.0},
	"old_trailer": {"model": "old_trailer", "size": Vector3(2.7, 2.8, 4.8), "yaw": 0.0},
	"wreck_fire": {"model": "wreck_fire", "size": Vector3(3.5, 3.2, 8.6), "yaw": 0.0, "after": "wreck_fire_bare"},
	"big_gen": {"model": "big_gen", "size": Vector3(1.9, 2.3, 3.3), "yaw": 90.0},
	"blast_plate": {"model": "blast_plate", "size": Vector3(3.1, 2.1, 1.4), "yaw": 90.0},
	"cooler_pad": {"size": Vector3(2.6, 0.2, 2.2), "yaw": 180.0, "after": "cooler"},
	"gen_pad": {"size": Vector3(2.6, 0.2, 3.4), "yaw": 0.0, "after": "big_gen"},
	# 压住大山的树干。拿电锯锯开后断成两截，样子写在 World.LANDMARKS 里。
	"logger_trunk": {"size": Vector3(5.0, 0.9, 0.6), "yaw": 0.0, "after": ""},
}

## 一件能拆的东西。
class Spot:
	var id: int
	var prop: String
	var position: Vector3
	var yaw: float ## 角度
	var lean := Basis.IDENTITY ## 停在坡路上的跟着路面歪，见 Grade
	var loot_seed: int
	var hidden := "" ## 藏在里面的装饰
	var fixed := false ## 造第一辆车要用的，拆了不会再长出来
	var indoor := false ## 在打开了底层的楼里，走近才画

	## 俯视占地，转了角度就取外框。
	func area() -> Rect2:
		var box := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), position) * Props.bounds(prop)
		return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)

	## 真正挡路的那一块：树冠底下能走。
	func foot() -> Rect2:
		if not Props.TRUNKS.has(prop):
			return area()
		var half: float = Props.TRUNKS[prop]
		return Rect2(position.x - half, position.z - half, half * 2.0, half * 2.0)


class Block:
	var box: AABB
	var color: Color
	var shape := _S.BOX ## 帐篷是圆锥形的，石头是圆的
	var shown := true ## 不画出来的，外形在 details 或 facades 里


## 屋顶和楼上，单独一个模型：从外面挡住镜头时藏起来，人走进去时留着当天花板。
class Roof:
	var pose: Transform3D
	## 地块自己的坐标。
	var box: AABB
	var parts: Array = []
	## 天花板离地多高。
	var ceiling := WALL_HEIGHT
	## 四面有墙，是间屋子；加油棚、哨塔、没砌墙的楼不算。
	var closed := false
	## 里面没有光，要开手电。
	var dark := false
	## 上面还压着楼，从外面看不到，走近才画。
	var near := false

	## 世界坐标的一点在不在这个顶底下。
	func covers(at: Vector3) -> bool:
		var local := pose.affine_inverse() * at
		return local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z and local.y < ceiling

	## 从屋里一点朝水平方向 way 走多远会碰到墙边，inset 是离墙留多少。
	func room_behind(at: Vector3, way: Vector3, inset: float) -> float:
		var into := pose.affine_inverse()
		var from := into * at
		var step := into.basis * way
		var space := box.grow(-inset)
		var reach := INF
		for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
			if absf(step[axis]) > 0.001:
				var wall := space.end[axis] if step[axis] > 0.0 else space.position[axis]
				reach = minf(reach, (wall - from[axis]) / step[axis])
		return maxf(0.0, reach)


## 一面面画着窗户的方块楼。
class Facade:
	var box: AABB
	var color: Color
	var seed_value: float
	var shops := false ## 底层是铺面
	var broken := false ## 楼顶塌了


## 一栋打开了底层的楼里那些只是看的东西，走近才画。写法和 details 一样。
class Inside:
	var parts: Array = []


## 一根红岩石柱，只挡路，上不去。
class Pillar:
	var foot: Vector3
	var wide: float
	var tall: float
	## 顶上缩到几成。
	var shrink: float

	## 三个点一面，地面材质自己算朝向。
	func faces() -> PackedVector3Array:
		const SPOKES := 11
		var random := RandomNumberGenerator.new()
		random.seed = hash(foot)
		var swing := PackedVector2Array()
		for i in SPOKES:
			swing.append(Vector2.from_angle(TAU * (i + random.randf_range(-0.28, 0.28)) / SPOKES) * wide * random.randf_range(0.74, 1.14))
		var rings: Array[PackedVector3Array] = []
		# [多高, 多宽]：下面是碎石坡，上面直壁，收一级再直上去。
		for step: Vector2 in [Vector2(0, 1.6), Vector2(0.22, 1.08), Vector2(0.60, 0.98), Vector2(0.64, 0.82), Vector2(0.97, shrink), Vector2(1.0, shrink * 0.9)]:
			var ring := PackedVector3Array()
			for way in swing:
				ring.append(foot + Vector3(way.x * step.y, step.x * tall - 0.1, way.y * step.y))
			rings.append(ring)
		var result := PackedVector3Array()
		for k in rings.size() - 1:
			for i in SPOKES:
				var j := (i + 1) % SPOKES
				result.append_array([rings[k][i], rings[k + 1][i], rings[k][j], rings[k][j], rings[k + 1][i], rings[k + 1][j]])
		for i in range(1, SPOKES - 1):
			result.append_array([rings[-1][0], rings[-1][i + 1], rings[-1][i]])
		return result


## 一套摆设：只管样子和挡路，能拆的东西照旧在 spots 里。
class Dress:
	var details: Array = []
	var walls: Array[Block] = []


## 同一块地方的两套摆设，flag 那件事办成了就从 before 换成 after。
class Outfit:
	var flag := ""
	var before := Dress.new()
	var after := Dress.new()
	## 换过去以后就没有了的东西，编号。
	var only_before: Array[int] = []
	## 换过去以后才有的东西，编号。
	var only_after: Array[int] = []


class Foe:
	var kind: String
	var position: Vector3


var index: int
## 是六个大地方里的哪一个，野外是 -1。
var zone := -1
var biome := 0
## 格子中心的世界坐标。
var origin := Vector3.ZERO
var spots: Array[Spot] = []
## 挡路的墙。
var walls: Array[Block] = []
## 不挡路的地板、田垄、招牌。
var decor: Array[Block] = []
var roofs: Array[Roof] = []
## 不挡路的细节，写法和 Shapes 的部分一样。
var details: Array = []
## 进不去的楼的外墙，画法见 Facades。
var facades: Array[Facade] = []
var insides: Array[Inside] = []
## 土坡，还有长在石壁上、够不着的树：[物件名, 姿势]。山脊挡路，其余的都能走上去。
var hills: Array[Hill] = []
## 红岩石柱，摆法见 Waymarks。
var pillars: Array[Pillar] = []
var scenery: Array[Array] = []
## 走得上去的坡有多高低，一座都没有时是空的。
var relief: Relief
## 麦田，走得进去。
var crops: Array[Rect2] = []
## 地上的爪印、焦斑、拖痕，画法见 marks.gd。
var marks: Array[Marks.Mark] = []
## 踩秃了不长草的地方：圆心的 x、z 和半径。
var trodden: Array[Vector3] = []
## 岸边的芦苇丛，走得过去。
var reeds: Array[Transform3D] = []
## 隧道顶上那块山，世界坐标的范围。
var caps: Array[Rect2] = []
var foes: Array[Foe] = []
## 高处的瞭望点，世界坐标。走到跟前就看清了附近几格。
var lookouts: Array[Vector3] = []
## 矿点，见 Mines。世界坐标。
var mines: Array[Vector3] = []
## 随便撒在地上的矿石，Mines 会把它们归到矿点里。
var loose_ore: Array[Spot] = []
## 任务地点。
var landmarks: Dictionary[String, Vector3] = {}
## 会换样子的地方，见 RaiderCamps。
var outfits: Array[Outfit] = []

var _random := RandomNumberGenerator.new()
var _plot := Transform3D.IDENTITY
var _seed := 0
var _arms := 0
## 正在砌的墙有多高。
var _tall := WALL_HEIGHT
## 要空出来的地方，土坡、树和丧尸都不往里放。
var _clear: Array[Rect2] = []


func _init(cell_index: int) -> void:
	index = cell_index
	zone = WorldMap.zone_of(index)
	biome = WorldMap.biome(index)
	origin = WorldMap.origin(index)
	# 后来才穿过这一格的路先不算，摆完再把路上的东西挪开。
	_arms = WorldMap.first_arms(index)
	_seed = ZONES[zone]["seed"] if zone >= 0 else 500 + index
	_random.seed = _seed
	if zone == 0:
		CityPlan.new(self).main_street()
		_finish_zone(ZONES[0])
	elif zone >= 0:
		_fill_zone(ZONES[zone])
	else:
		_fill_wild()
	Scrap.towers(self)
	_shift()


func _fill_zone(info: Dictionary) -> void:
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
	_finish_zone(info)


## 房子以外的：街边的东西、树、藏着的装饰、丧尸。
func _finish_zone(info: Dictionary) -> void:
	match zone:
		1:
			WildPlan.new(self).farm_yard()
		2:
			WildPlan.new(self).site_yard()
		3:
			WildPlan.new(self).lab_yard()
	Lairs.new(self).settle()
	if zone != 0:
		_raise_hills(Lands.of(index))
	_fill_street(info["street"], 34)
	_scatter(info.get("scatter", {}), info.get("rocks", 0))
	_scatter(_ZONE_GREENS[zone], 0)
	_hide_treasures(info["hidden"])
	_place_foes(info["foes"])
	Sights.new(self).settle()
	Interiors.new(self).settle()
	Slopes.new(self).settle()
	Waymarks.new(self).settle()
	Mines.new(self).settle()


func _fill_wild() -> void:
	if Steppe.rolls(index):
		Steppe.new(self).fill()
		return
	var info := Lands.of(index)
	if WorldMap.land(index) == "J":
		Steppe.keep_track_clear(self)
	var ridge := WorldMap.ridge(index)
	if ridge != 0:
		WildPlan.new(self).ridge(ridge)
	if index == WorldMap.home_index():
		CityPlan.new(self).home()
	elif WorldMap.land(index) == "C":
		CityPlan.new(self).back_blocks()
	for site: Array in SITES.get(WorldMap.cell(index), []):
		_plot = Transform3D(Basis(Vector3.UP, deg_to_rad(site[3])), Vector3(site[1], 0, site[2]))
		_fill_plot(site[0])
	_plot = Transform3D.IDENTITY
	match WorldMap.cell(index):
		Vector2i(2, 4):
			WildPlan.new(self).meadow()
		Vector2i(5, 3):
			WildPlan.new(self).lakeside()
	Lairs.new(self).settle()
	if WorldMap.land(index) == Water.BOG:
		MireSights.new(self).settle()
	_raise_hills(info)
	WildPlan.new(self).reeds()
	if _arms != 0:
		_fill_street(_ROADSIDE, 4 if index == WorldMap.home_index() else 11)
	if index != WorldMap.home_index():
		_scatter(info["scatter"], info["rocks"])
		_place_foes(info["foes"])
	else:
		_place_foes({"walker": 3})
	# 放在最后，前面那些东西的编号就不会变，旧存档里拆过的还对得上。
	if WorldMap.cell(index) == Vector2i(2, 4):
		WildPlan.new(self).camp_stock()
	Sights.new(self).settle()
	Interiors.new(self).settle()
	Slopes.new(self).settle()
	Waymarks.new(self).settle()
	Mines.new(self).settle()
	Lumber.new(self).settle()
	RaiderCamps.new(self).settle()
	LateRoad.new(self).settle()
	JobSites.new(self).settle()
	Grade.new(self).settle()
	YardSights.new(self).settle()
	TimberSights.new(self).settle()
	RoadSites.new(self).settle()
	CarWash.new(self).settle()


## 摆好以后整个搬到世界里的位置。
func _shift() -> void:
	var move := Transform3D(Basis.IDENTITY, origin)
	for spot in spots:
		spot.position += origin
	for i in mines.size():
		mines[i] += origin
	for block in walls + decor:
		block.box.position += origin
	for part: Array in details:
		part[0] += origin
	for outfit in outfits:
		for dress: Dress in [outfit.before, outfit.after]:
			for part: Array in dress.details:
				part[0] += origin
			for block in dress.walls:
				block.box.position += origin
	for inside in insides:
		for part: Array in inside.parts:
			part[0] += origin
	for facade in facades:
		facade.box.position += origin
	for thing in scenery:
		thing[1].origin += origin
	for i in reeds.size():
		reeds[i].origin += origin
	for mark in marks:
		mark.points = move * mark.points
	for i in crops.size():
		crops[i].position += Vector2(origin.x, origin.z)
	for i in trodden.size():
		trodden[i] += Vector3(origin.x, origin.z, 0)
	for roof in roofs:
		roof.pose = move * roof.pose
	for foe in foes:
		foe.position += origin
	# 雾里躲着的，坐标本来就是世界的，放最后，前面的编号不变。
	for lurker: Array in Mire.LURKERS:
		var at := Vector3(lurker[1], 0, lurker[2])
		if WorldMap.index_at(at) == index:
			var foe := Foe.new()
			foe.kind = lurker[0]
			foe.position = at
			foes.append(foe)
	for pillar in pillars:
		pillar.foot += origin
	for i in lookouts.size():
		lookouts[i] += origin
	for id in landmarks:
		landmarks[id] += origin


## 按编号找一件东西。
func spot(id: int) -> Spot:
	return spots[id % ID_STEP]


## 世界坐标的一点有多高：坡叠在平地的起伏上，再叠上抬起来的马路。
func lift(at: Vector2) -> float:
	return Timber.shape(at, Yard.shape(at, mound(at) + Ground.swell(at) + Grade.lift(at)))


## 看得见的地面有多高。木台和栈道是摆上去的木头，底下还是水和泥。
func seen_lift(at: Vector2) -> float:
	var best := 0.0
	for hill in hills:
		if not hill is Mire.Pad:
			best = maxf(best, hill.lift(at))
	# 营地里踩秃的平地薄薄铺一层，不然露出来的是底下大地上的草。
	return maxf(Timber.shape(at, Yard.shape(at, best + Ground.swell(at) + Grade.lift(at))), 0.02 if Yard.dug(at) or Timber.worn(at) > 0.0 else 0.0)


## 只算坡，平地的起伏不算，坡外面是 0。
func mound(at: Vector2) -> float:
	var best := 0.0
	for hill in hills:
		best = maxf(best, hill.lift(at))
	return best


## 人和丧尸脚下的地面有多高。山脊不算，那儿站不了人。
func height(at: Vector3) -> float:
	return relief.at(Vector2(at.x, at.z)) if relief != null else 0.0


## 世界坐标的一点是不是山上走出来的小路，1 是路中间。
func worn(at: Vector2) -> float:
	var best := 0.0
	for hill in hills:
		best = maxf(best, hill.worn(at))
	return best


## 地面网格的顶点色。红 0 是踩出来的小路，绿 0 是能画上马路的坡，蓝 0 是挖出来的坑，坑壁照实际多陡露石头。
func tint(at: Vector2) -> Color:
	return Color(1.0 - maxf(worn(at), maxf(Yard.worn(at), Timber.worn(at))), 0.0 if Grade.carries(at) else 1.0, 0.0 if Yard.dug(at) else 1.0)


## 不管山上挖没挖洞，原来该有多高。隧道顶上用。
func cap_lift(at: Vector2) -> float:
	var best := 0.0
	for hill in hills:
		var cut := hill.cut
		hill.cut = Rect2()
		best = maxf(best, hill.lift(at))
		hill.cut = cut
	return best


## 墙、陡坡和水把丧尸走路的格子挡住。
func obstruct(patch: WalkGrid.Patch) -> void:
	for wall in walls:
		# 架在头顶上的不挡路。
		if wall.box.position.y - height(wall.box.get_center()) < 1.5:
			patch.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
	for bank in banks() + Water.banks(index):
		patch.block(Rect2(bank.position.x, bank.position.z, bank.size.x, bank.size.z), 1)
	if relief != null:
		for cliff in relief.cliffs():
			patch.block(cliff, 1)


## 山脊挡路的地方，一条条的方块，世界坐标。all 为真时所有的坡都算，车开不上去。
func banks(all := false) -> Array[AABB]:
	var result: Array[AABB] = []
	for hill in hills:
		if hill.kind != Hill.Kind.RIDGE and not all:
			continue
		var space := Rect2(hill.middle - Vector2.ONE * hill.reach(), Vector2.ONE * hill.reach() * 2.0).intersection(WorldMap.area(index))
		var from := space.position
		var wide := ceili(space.size.x / _BANK)
		for row in ceili(space.size.y / _BANK):
			var start := -1
			var top := 0.0
			for column in wide + 1:
				var up := hill.lift(from + Vector2(column + 0.5, row + 0.5) * _BANK) if column < wide else 0.0
				if up > _STEP:
					if start < 0:
						start = column
						top = 0.0
					top = maxf(top, up)
				elif start >= 0:
					# 一行里可能断开，隧道就是从中间穿过去的。
					result.append(AABB(Vector3(from.x + start * _BANK, -0.5, from.y + row * _BANK), Vector3((column - start) * _BANK, top + 0.5, _BANK)))
					start = -1
	return result


## shore 是真的时候，水边也算空地。
func is_open(area: Rect2, shore := false) -> bool:
	if zone >= 0 and PARKING.intersects(area):
		return false
	if _clear.any(func(kept: Rect2) -> bool: return kept.intersects(area)):
		return false
	var here := Vector2(origin.x, origin.z)
	for at: Vector2 in [area.get_center(), area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
		if mound(at + here) > 0.0 or not shore and Water.depth(at + here) > (1.8 if WorldMap.land(index) == Water.BOG else -2.0):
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
			_roof(Rect2(-8, -14, 16, 11), "flat", _S.PLASTER, 1 + spots.size() % 2)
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
			_roof(Rect2(-8, -15, 16, 12), "flat", _S.WHITE, 1)
			_sign(Vector3(0, 3.1, -2.86), Vector3(2.4, 0.5, 0.14), _S.RED)
			_sign(Vector3(0, 3.1, -2.84), Vector3(0.5, 1.5, 0.14), _S.RED)
			_wall_line(Vector2(-8, -9), Vector2(8, -9), [[5.0, 2.0, "door"]], _S.WHITE)
			_put("medcab", -6.6, -5.0, 90)
			_put("medcab", -6.4, -10.4, 90)
			_put("lab_bench", 4.2, -13.6)
			_put("bed", 6.0, -6.4)
			_put("sink", 1.0, -14.2)
			_put("locker", -3.0, -14.2)
			_put("desk", 3.0, -4.6, 180)
			if zone == 0:
				_mark("sample", -0.8, -11.8)
		"police":
			_ruin(Rect2(-8, -15, 16, 12), _S.CONCRETE, _S.TILE, [[-1.5, 3.0, "door"], [-6.4, 3.2, "window"], [3.2, 3.2, "window"]])
			_roof(Rect2(-8, -15, 16, 12), "flat", _S.CONCRETE, 1)
			_sign(Vector3(0, 2.8, -2.86), Vector3(6.4, 0.8, 0.14), _S.BLUE)
			_wall_line(Vector2(-8, -9.6), Vector2(3.4, -9.6), [[7.4, 1.8, "door"]], _S.CONCRETE)
			# 后面两间拘留室，铁栏杆。
			for i in 9:
				_decor_box(Vector3(3.6 + i * 0.5, 1.3, -9.6), Vector3(0.07, 2.6, 0.07), _S.DARK_STEEL)
			_solid(Vector3(5.6, 1.3, -9.6), Vector3(4.4, 2.6, 0.12))
			_put("desk", -3.6, -5.4, 180)
			_put("desk", 3.6, -5.6, 180)
			_put("bookcase", -7.6, -6.6, 90)
			_put("locker", -7.6, -11.4, 90)
			_put("locker", -7.6, -12.6, 90)
			_put("gun_crate", -4.6, -14.2)
			_put("gun_crate", -2.4, -14.2)
			_put("bench", 6.6, -13.6, -90)
			_put("vending", 7.3, -7.4, -90)
			_put("trash", 2.2, -14.2)
		"gym":
			_ruin(Rect2(-8, -14, 16, 11), _GYM_BLUE, _S.ASPHALT, [[-1.6, 3.2, "door"], [3.0, 3.4, "window"]])
			_roof(Rect2(-8, -14, 16, 11), "broken", _GYM_BLUE)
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
			_tall = _BARN_HEIGHT
			_ruin(Rect2(-7, -15, 14, 12), _BARN_RED, _S.DARK_WOOD, [[-2.4, 4.8, "door"]])
			_tall = WALL_HEIGHT
			_roof(Rect2(-7, -15, 14, 12), "gable", _BARN_RED, 0, _S.DARK_STEEL, _BARN_HEIGHT)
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
			_roof(Rect2(-7.7, -15.7, 15.4, 12), "broken", _S.CONCRETE, 0, _S.CONCRETE, 3.5)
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
			_roof(Rect2(-6, -13, 12, 9), "flat", _S.STEEL)
			if zone >= 0:
				_mark("plan_fire", 0.4, -9.4)
			_put("toolbox", -4.4, -12.4)
			_put("toolbox", 1.6, -12.4)
			_put("locker", 5.2, -10.6, -90)
			_put("desk", -4.8, -6.4, 90)
			_put("gun_crate", 3.6, -8.0, -90)
			_put("generator", 7.6, -8, 90)
		"mechanic":
			_floor(Rect2(-8, -16, 16, 13), _S.ASPHALT)
			_ruin(Rect2(-7, -15, 14, 8), _S.YELLOW, _S.CONCRETE, [[-3.0, 6.0, "door"]])
			_roof(Rect2(-7, -15, 14, 8), "flat", _S.YELLOW)
			_put("sedan", 4.4, -11, 180)
			_put("toolbox", -5.6, -14.4)
			_put("tires", -3.4, -14.2)
			_put("tires", -6.2, -9.4)
			_put("cones", -5.4, -4.6)
			_put("cones", 5.4, -4.6)
			_mark("can", -1.6, -10.6)
		"filter":
			_ruin(Rect2(-8, -16, 16, 13), _S.CAR_BODY, _S.CONCRETE, [[-1.6, 3.2, "door"], [4.0, 2.4, "window"]])
			_roof(Rect2(-8, -16, 16, 13), "broken", _S.CAR_BODY)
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
			_roof(Rect2(-8, -15, 16, 12), "flat", _S.WHITE, 1 + spots.size() % 2)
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
			_roof(Rect2(-7, -14, 14, 10), "flat", _S.DARK_STEEL)
			if zone >= 0:
				_mark("plan_tesla", 0, -7.0)
			for i in 3:
				_put("server", -5.0 + i * 1.4, -9.0)
				_put("server", 2.0 + i * 1.4, -9.0)
			_put("generator", -4.8, -13, 0)
			_put("gun_crate", 4.8, -12.6)
			_put("fan", 0, -12.8)
		"synth":
			_ruin(Rect2(-8.5, -17, 17, 14), _S.WHITE, _S.TILE, [[-2.4, 4.8, "door"], [-7.0, 3.0, "window"], [4.0, 3.0, "window"]])
			_roof(Rect2(-8.5, -17, 17, 14), "flat", _S.WHITE, 2)
			_sign(Vector3(0, 2.7, -2.86), Vector3(7, 0.7, 0.14), _S.BLUE)
			_put("lab_bench", -5.6, -7)
			_put("lab_bench", 5.6, -7)
			_put("medcab", -7.6, -11, 90)
			_put("medcab", 7.6, -11, -90)
			_put("server", -6.8, -16)
			_put("server", 6.8, -16)
			_mark("synth", 0, -12.6)
		_:
			_fill_wild_plot(kind)


## 荒郊野外的地块。
func _fill_wild_plot(kind: String) -> void:
	match kind:
		"station":
			_floor(Rect2(-8.6, -17, 17.2, 16), _S.ASPHALT)
			_ruin(Rect2(-8, -16.5, 10, 7), _S.WHITE, _S.TILE, [[-3.4, 2.4, "door"], [-7.0, 2.4, "window"]])
			_roof(Rect2(-8, -16.5, 10, 7), "flat", _S.RED)
			# 加油棚：四根柱子撑一块大顶。
			for x: float in [-4.4, 4.4]:
				_block(Vector3(x, 1.9, -5.0), Vector3(0.4, 3.8, 0.4), _S.WHITE)
			_roof(Rect2(-6.4, -7.6, 12.8, 5.2), "canopy", _S.RED, 0, _S.WHITE, 3.8)
			_put("gas_pump", -2.2, -5.0)
			_put("gas_pump", 2.2, -5.0)
			_put("shelf", -5.8, -13.6, 90)
			_put("shelf", -3.4, -13.6, 90)
			_put("fridge", 0.8, -14.6, -90)
			_put("vending", 3.0, -10.2)
			if zone >= 0:
				_mark("plan_van", -1.2, -12.2)
				_mark("xiaoman", -1.4, -15.7)
			_put("tires", 5.6, -13.0)
			_put("barrel", 7.0, -12.0)
			_put("sedan", 6.0, -8.4, 176)
		"motel":
			_floor(Rect2(-8.8, -17, 17.6, 15), _S.ASPHALT)
			_ruin(Rect2(-8.8, -16, 17.6, 6.5), _S.PLASTER, _S.CLOTH.darkened(0.3),
				[[-7.8, 1.4, "door"], [-5.9, 1.6, "window"], [-1.9, 1.4, "door"], [0.0, 1.6, "window"], [4.0, 1.4, "door"], [5.9, 1.6, "window"]])
			_wall_line(Vector2(-3.0, -14.6), Vector2(-3.0, -9.5), [], _S.PLASTER)
			_wall_line(Vector2(2.9, -14.6), Vector2(2.9, -9.5), [], _S.PLASTER)
			_roof(Rect2(-8.8, -16, 17.6, 6.5), "gable", _S.PLASTER, 0, _S.RUST)
			_sign(Vector3(7.6, 2.4, -3.4), Vector3(0.24, 4.8, 0.24), _S.STEEL)
			# 旅馆的霓虹牌：深色底板镶一圈亮边，里面几道当文字的灯管，下面挂一块小牌。
			_sign(Vector3(7.6, 4.7, -3.4), Vector3(2.6, 1.3, 0.22), _S.DARK_STEEL)
			_sign(Vector3(7.6, 3.75, -3.4), Vector3(1.7, 0.42, 0.16), _S.CREAM)
			_sign(Vector3(7.6, 3.75, -3.4), Vector3(1.2, 0.14, 0.20), _S.RED)
			for hand: float in [-1.0, 1.0]:
				_sign(Vector3(7.6, 4.7 + hand * 0.55, -3.4), Vector3(2.4, 0.06, 0.28), _S.PINK_GLOW)
				_sign(Vector3(7.6 + hand * 1.17, 4.7, -3.4), Vector3(0.06, 1.1, 0.28), _S.PINK_GLOW)
			for i in 5:
				_sign(Vector3(6.8 + i * 0.4, 4.78, -3.4), Vector3(0.24, 0.40 - 0.1 * (i % 2), 0.28), _S.WARM_GLOW)
			_sign(Vector3(7.6, 4.36, -3.4), Vector3(1.6, 0.06, 0.28), _S.PINK_GLOW)
			for i in 3:
				_put("bed", -7.4 + i * 5.9, -14.2)
				_put("tv" if i != 1 else "wardrobe", -4.6 + i * 5.9, -14.9)
			_put("pickup", -5.0, -5.6, 178)
			_put("vending", 0.4, -8.8)
			_put("suitcase", 3.0, -7.0, 20)
		"wreck":
			_put("sedan", -5.8, -6.6, 38)
			_put("sedan", -0.4, -10.0, -64)
			_put("pickup", 5.4, -7.2, 118)
			_put("suitcase", 1.0, -5.6, 50)
			_put("suitcase", -2.2, -4.0, -20)
			_put("backpack", -1.6, -13.6)
			_put("tires", -6.6, -12.4)
			_put("gun_crate", 5.4, -13.0, 14)
			_decor_box(Vector3(-1.4, 0.012, -7.4), Vector3(6.4, 0.02, 4.4), _S.BLACK.lightened(0.12))
		"plane":
			# 一架摔成两截的小飞机。
			_block(Vector3(-2.2, 1.2, -9.0), Vector3(6.6, 2.4, 2.4), _S.WHITE)
			walls[-1].shown = false
			_block(Vector3(5.2, 0.9, -11.4), Vector3(3.6, 1.8, 1.8), _S.WHITE)
			walls[-1].shown = false
			# 机身是横着的圆筒，机头和机尾收尖，断口发黑。
			var along := _plot.basis * Basis(Vector3.BACK, PI * 0.5)
			for part: Array in [[Vector3(-1.6, 1.25, -9.0), Vector3(2.3, 4.6, 2.3), _S.WHITE, _S.ROD], [Vector3(-4.6, 1.25, -9.0), Vector3(2.3, 1.6, 2.3), _S.WHITE, _S.CONE],
					[Vector3(0.72, 1.25, -9.0), Vector3(2.0, 0.1, 2.0), _S.BLACK, _S.ROD], [Vector3(4.4, 0.95, -11.4), Vector3(1.8, 1.8, 1.8), _S.WHITE, _S.ROD],
					[Vector3(3.48, 0.95, -11.4), Vector3(1.5, 0.1, 1.5), _S.BLACK, _S.ROD]]:
				details.append([_plot * part[0], part[1], part[2], part[3], along])
			details.append([_plot * Vector3(6.4, 1.05, -11.4), Vector3(1.8, 2.2, 1.8), _S.WHITE, _S.CONE, _plot.basis * Basis(Vector3.BACK, -PI * 0.5)])
			_decor_box(Vector3(-2.6, 1.3, -9.0), Vector3(1.8, 0.16, 11.0), _S.STEEL)
			_decor_box(Vector3(6.6, 2.0, -11.4), Vector3(1.0, 1.9, 0.14), _S.RED)
			_decor_box(Vector3(-3.0, 1.9, -9.0), Vector3(2.6, 0.34, 2.44), _S.BLUE)
			_decor_box(Vector3(1.6, 0.012, -10.2), Vector3(9.0, 0.02, 3.6), _S.BLACK.lightened(0.10))
			_put("gun_crate", 1.8, -6.6, 24)
			_put("suitcase", 2.6, -13.0, 70)
			_put("suitcase", -6.6, -6.2, -30)
			_put("backpack", 0.6, -13.6)
			_put("generator", 7.4, -7.4, -40)
			_put("barrel", -6.8, -13.0)
		"campsite":
			_tent(Vector2(-4.6, -10.4), _S.BLUE)
			_tent(Vector2(4.8, -11.0), _S.ORANGE)
			_decor_box(Vector3(0, 0.10, -7.6), Vector3(1.0, 0.20, 1.0), _S.ROCK)
			_decor_box(Vector3(0, 0.26, -7.6), Vector3(0.7, 0.16, 0.2), _S.BLACK)
			_put("bench", 0, -10.2)
			_put("backpack", -2.0, -8.8, 40)
			_put("backpack", 2.4, -8.6, -30)
			_put("log_pile", 7.0, -6.2, 80)
			_put("barrel", -7.0, -6.6)
		"cabin":
			_floor(Rect2(-7, -15.5, 14, 13), _S.SOIL)
			_ruin(Rect2(-5.5, -14, 11, 8.5), _S.WOOD, _S.DARK_WOOD, [[-0.9, 1.8, "door"], [-4.4, 2.0, "window"], [2.4, 2.0, "window"]])
			_roof(Rect2(-5.5, -14, 11, 8.5), "gable", _S.WOOD, 0, _S.DARK_WOOD)
			_put("bed", -4.2, -12.4)
			_put("bookcase", -1.8, -13.4)
			_put("stove", 4.4, -12.6, -90)
			_put("table", 2.6, -9.0)
			_put("gun_crate", -4.2, -7.2, 90)
			_put("farm_tools", 6.6, -10.0, 90)
			_put("log_pile", -7.0, -9.4)
		"tower":
			# 猎人哨塔：四条腿、平台和小屋都在头顶上。
			for x: float in [-1.8, 1.8]:
				for z: float in [-11.8, -8.2]:
					_block(Vector3(x, 2.4, z), Vector3(0.3, 4.8, 0.3), _S.DARK_WOOD)
			_roof(Rect2(-2.4, -12.4, 4.8, 4.8), "hut", _S.WOOD, 0, _S.DARK_WOOD, 4.8)
			for i in 11:
				_decor_box(Vector3(0, 0.3 + i * 0.42, -8.1), Vector3(0.8, 0.07, 0.08), _S.WOOD)
			for x: float in [-0.42, 0.42]:
				_decor_box(Vector3(x, 2.4, -8.1), Vector3(0.08, 4.8, 0.08), _S.WOOD)
			_put("gun_crate", 0, -10.4)
			_put("backpack", -3.6, -7.4, 25)
			_put("log_pile", 5.0, -11.6, 30)
		"lumber":
			_floor(Rect2(-8, -16, 16, 13), _S.DARK_WOOD.lightened(0.08))
			for x: float in [-5.8, -2.6]:
				_put("log_pile", x, -6.0)
				_put("log_pile", x, -9.4)
			for x: float in [2.0, 7.0]:
				for z: float in [-13.8, -7.2]:
					_block(Vector3(x, 1.4, z), Vector3(0.26, 2.8, 0.26), _S.DARK_WOOD)
			_roof(Rect2(1.4, -14.4, 6.2, 7.8), "gable", _S.WOOD, 0, _S.STEEL, 2.8)
			_put("toolbox", 4.6, -13.4)
			_put("generator", 3.4, -9.6, 90)
			_put("pallet", -4.4, -13.4)
			_put("pickup", 0.2, -13.0, 170)
		"rocks":
			for i in 5:
				_rock(Vector2(_random.randf_range(-7, 7), -4.0 - i * 2.8), _random.randf_range(1.4, 3.4))
			_put("ore", _random.randf_range(-3, 3), -2.4)
			_put("ore", 7.6, -8.0)


func _rock(at: Vector2, size: float) -> void:
	var tall := size * _random.randf_range(0.55, 0.95)
	var color := _S.ROCK if biome != 4 else _S.RUST.lerp(_S.SAND, 0.45)
	_block(Vector3(at.x, tall * 0.36, at.y), Vector3(size, tall, size * _random.randf_range(0.7, 1.0)), color.darkened(_random.randf_range(0.0, 0.18)))
	walls[-1].shape = _S.BALL


# ---- 起伏的地形 ----

## 一片麦田，四周留着土埂。
func _crop(area: Rect2) -> void:
	crops.append(area)
	_clear.append(area.grow(1.0))


## 放一座坡，坐标从格子中心算起。
func _raise(at: Vector2, half: Vector2, turn: float, tall: float, kind := Hill.Kind.ROUND) -> Hill:
	hills.append(Hill.new(at + Vector2(origin.x, origin.z), half, turn, tall, kind))
	return hills[-1]


## 随便撒几座坡，躲开马路、房子和别的坡，坡和坡之间留得出路。
func _raise_hills(info: Dictionary) -> void:
	var want: Array = info["hills"]
	if want.is_empty():
		return
	var kind: Hill.Kind = info.get("shape", Hill.Kind.ROUND)
	var placed := hills.size()
	for attempt in 160:
		if hills.size() >= placed + int(want[0]):
			break
		var half := Vector2(_random.randf_range(want[1], want[2]), 0)
		half.y = half.x * _random.randf_range(0.55, 0.95)
		var at := Vector2(_random.randf_range(-HALF_X, HALF_X), _random.randf_range(-HALF_Z, HALF_Z))
		var room := half.x + 4.0
		if absf(at.x) + half.x > 58.0 or absf(at.y) + half.x > 73.0 or WorldMap.local_road_distance(_arms, at) < ROAD_HALF + room + 2.0:
			continue
		if not is_open(Rect2(at - Vector2.ONE * room, Vector2.ONE * room * 2.0)) \
				or hills.any(func(hill: Hill) -> bool: return hill.middle.distance_to(at + Vector2(origin.x, origin.z)) < hill.reach() + room) \
				or roofs.any(func(roof: Roof) -> bool: return Vector2((roof.pose * roof.box).get_center().x, (roof.pose * roof.box).get_center().z).distance_to(at) < room + 10.0):
			continue
		_raise(at, half, _random.randf() * TAU, _random.randf_range(want[3], want[4]) * half.x / float(want[2]) + 1.0, kind)
	# 坡上的树先记下来，最后由 Slopes 换成砍得到的。
	var trees: Array = info["hill_trees"]
	if trees.is_empty():
		return
	for hill in hills:
		for i in roundi(hill.half.x * hill.half.y / 34.0):
			var out := Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * hill.half * 0.85
			var at := hill.middle + out.rotated(hill.turn)
			var up := hill.lift(at)
			if up > 1.0:
				scenery.append([trees[_random.randi() % trees.size()],
					Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * _random.randf_range(0.8, 1.25)), Vector3(at.x - origin.x, up - 0.25, at.y - origin.z))])


## 只挡路，不画出来。
func _solid(center: Vector3, size: Vector3) -> void:
	_block(center, size, _S.BLACK)
	walls[-1].shown = false


## 散在野地里的树、石头和零碎，避开房子、马路和停车的地方。
func _scatter(counts: Dictionary, rocks: int) -> void:
	for i in rocks:
		var size := _random.randf_range(0.8, 3.2)
		var at := _open_spot(size * 0.6 + 0.4)
		if at == Vector2.INF:
			continue
		_rock(at, size)
		# 大石头脚边常有几块小的。
		if size > 1.6 and _random.randf() < 0.6:
			for j in _random.randi_range(1, 3):
				var small := size * _random.randf_range(0.22, 0.5)
				var by := at + Vector2.from_angle(_random.randf() * TAU) * (size * 0.6 + small * 0.6)
				if is_open(Rect2(by - Vector2.ONE * small * 0.5, Vector2.ONE * small)) and WorldMap.local_road_distance(_arms, by) > ROAD_HALF + 1.0 + small:
					_rock(by, small)
	for prop: String in counts:
		var reach := maxf(Props.bounds(prop).size.x, Props.bounds(prop).size.z) * (0.36 if Props.TRUNKS.has(prop) else 0.5) + 0.5
		for i: int in counts[prop]:
			var at := _open_spot(reach, Lands.TREES.has(prop))
			if at != Vector2.INF:
				_put(prop, at.x, at.y, _random.randf_range(0, 360))
				if prop == "ore" and spots[-1].prop == prop:
					loose_ore.append(spots[-1])


## 找一块空地，reach 是要空出多大。找不到返回 INF。
## clump 是真的时候往树丛里挤，留出一片片空地；一直没地方再随便找。
func _open_spot(reach: float, clump := false) -> Vector2:
	for attempt in 24 if clump else 14:
		var at := Vector2(_random.randf_range(-HALF_X, HALF_X), _random.randf_range(-HALF_Z, HALF_Z))
		if clump and attempt < 14 and Ground.grove(at + Vector2(origin.x, origin.z)) < 0.12:
			continue
		var area := Rect2(at - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
		if WorldMap.local_road_distance(_arms, at) > ROAD_HALF + 1.4 + reach * 0.7 and is_open(area) \
				and not roofs.any(func(roof: Roof) -> bool:
				var box := roof.pose * roof.box
				return area.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.2))):
			return at
	return Vector2.INF


# ---- 城区 ----

## 造第一辆车要的发动机和电瓶，在镇子北口，从修车铺过来第一眼就能看到。
func _place_first_wrecks() -> void:
	_mark("engine", 1.6, -54.0)
	_mark("battery", -1.6, -46.0)
	_put("dead_sedan", 4.4, -56.0, 24)
	spots[-1].fixed = true
	_put("dead_pickup", -4.6, -47.0, 200)
	spots[-1].fixed = true


## 平房有的加盖了一层。
func _house(wall: Color, inside: Color) -> void:
	_roof(Rect2(-7, -14, 14, 11), "gable", wall, 1 if spots.size() % 3 == 0 else 0, _S.ROOF_RED if wall == _S.PLASTER else _S.ROOF_SLATE)
	_ruin(Rect2(-7, -14, 14, 11), wall, inside, [[-0.9, 1.8, "door"], [-5.6, 2.2, "window"], [2.8, 2.4, "window"]])
	_wall_line(Vector2(-7, -9.4), Vector2(7, -9.4), [[2.6, 1.6, "door"], [8.8, 1.4, "door"]], wall)
	_wall_line(Vector2(1.0, -14), Vector2(1.0, -9.4), [], wall)


## 四面墙的房间，正面墙可以开门窗，背面留一个豁口，免得被堵在里面。屋顶另外用 _roof 盖。
## 门窗位置从地块中线算起。
func _ruin(area: Rect2, wall: Color, inside: Color, front: Array) -> void:
	wall = _S.CHALK if wall == _S.WHITE else wall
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
	_dress_walls(area, wall, shifted, [[area.size.x * 0.5 - 0.2, 2.0, "gap"]])
	Scrap.shell(self, area, _tall, [shifted, [[area.size.x * 0.5 - 0.2, 2.0, "gap"]], [[area.size.y * 0.55, 1.8, "window"]], [[area.size.y * 0.3, 1.8, "window"]]])


## 外墙脚一圈砖，四个墙角钉上木条。门和豁口的地方断开。
func _dress_walls(area: Rect2, wall: Color, front: Array, back: Array, tall := 0.0) -> void:
	const HIGH := 0.52
	const OUT := 0.07
	var top := tall if tall > 0.0 else _tall
	var brick := _S.ROCK if wall == _S.BRICK else _S.PALE_BRICK
	var a := area.position
	var b := area.end
	for side: Array in [[Vector2(a.x, b.y), Vector2.RIGHT, area.size.x, Vector2.DOWN, front], [a, Vector2.RIGHT, area.size.x, Vector2.UP, back],
			[a, Vector2.DOWN, area.size.y, Vector2.LEFT, []], [Vector2(b.x, a.y), Vector2.DOWN, area.size.y, Vector2.RIGHT, []]]:
		var way: Vector2 = side[1]
		var out: Vector2 = side[3] * (_WALL * 0.5 + OUT * 0.5)
		var cursor := -_WALL * 0.5 - OUT
		for opening: Array in side[4] + [[side[2] + _WALL * 0.5 + OUT, 0.0, "door"]]:
			if opening[2] == "window":
				continue
			var middle: Vector2 = side[0] + way * (cursor + opening[0]) * 0.5 + out
			var long: float = opening[0] - cursor
			if long > 0.05:
				var size: Vector2 = way.abs() * long + side[3].abs() * OUT
				var lip: Vector2 = way.abs() * long + side[3].abs() * (OUT + 0.06)
				details.append([_plot * Vector3(middle.x, HIGH * 0.5, middle.y), Vector3(size.x, HIGH, size.y), brick, _S.SLAB, _plot.basis])
				details.append([_plot * Vector3(middle.x, HIGH + 0.03, middle.y), Vector3(lip.x, 0.07, lip.y), _FRAME.darkened(0.2), _S.SLAB, _plot.basis])
			cursor = opening[0] + opening[1]
	for x: float in [a.x, b.x]:
		for z: float in [a.y, b.y]:
			details.append([_plot * Vector3(x, (top + HIGH) * 0.5, z), Vector3(_WALL + 0.13, top - HIGH, _WALL + 0.13), _FRAME, _S.SLAB, _plot.basis])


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
			_lintel(from, direction, opening[0], opening[0] + opening[1], color, _WINDOW_TOP)
			_frame(from, direction, opening[0], opening[0] + opening[1], 0.9, _WINDOW_TOP)
		elif opening[2] == "gap":
			_wall_part(from, direction, opening[0], opening[0] + 0.5, color, 0.7)
			_lintel(from, direction, opening[0], opening[0] + opening[1], color, _DOOR_TOP)
		else:
			_lintel(from, direction, opening[0], opening[0] + opening[1], color, _DOOR_TOP)
			_frame(from, direction, opening[0], opening[0] + opening[1], 0.0, _DOOR_TOP)
		cursor = opening[0] + opening[1]
	_wall_part(from, direction, cursor, length, color, 0.0)


## 门窗上面那一截墙，不挡路。
func _lintel(from: Vector2, direction: Vector2, start: float, end: float, color: Color, low: float) -> void:
	var middle := from + direction * (start + end) * 0.5
	var size := direction.abs() * (end - start) + Vector2.ONE * _WALL
	_decor_box(Vector3(middle.x, (low + _tall) * 0.5, middle.y), Vector3(size.x, _tall - low, size.y), color)


## 门窗四周一圈木框，比墙厚一点；窗户下面有窗台。
func _frame(from: Vector2, direction: Vector2, start: float, end: float, low: float, high: float) -> void:
	const THICK := 0.16
	var deep := _WALL + 0.14
	var add := func(along: float, up: float, wide: float, tall: float, out: float) -> void:
		var at := from + direction * along
		var size := direction.abs() * wide + direction.orthogonal().abs() * out
		details.append([_plot * Vector3(at.x, up, at.y), Vector3(size.x, tall, size.y), _FRAME, _S.SLAB, _plot.basis])
	for along: float in [start + THICK * 0.5, end - THICK * 0.5]:
		add.call(along, (low + high) * 0.5, THICK, high - low, deep)
	add.call((start + end) * 0.5, high - THICK * 0.5, end - start, THICK, deep)
	if low > 0.0:
		add.call((start + end) * 0.5, low + 0.02, end - start + 0.30, 0.12, deep + 0.22)
		# 窗棂，宽的窗多分几格。
		var panes := maxi(2, roundi((end - start) / 0.8))
		for i in range(1, panes):
			add.call(start + (end - start) * i / panes, (low + high) * 0.5, 0.07, high - low, 0.07)
		add.call((start + end) * 0.5, lerpf(low, high, 0.62), end - start, 0.06, 0.07)
	# 门窗顶上多一道挑出来的木檐。
	add.call((start + end) * 0.5, high + 0.06, end - start + 0.30, 0.14, deep + 0.12)


# ---- 屋顶 ----

## 盖屋顶。floors 是下面还有几层进不去的楼。
## kind：gable 人字顶    flat 平顶    broken 塌了几块的平顶    canopy 加油棚    hut 哨塔上的小屋
func _roof(area: Rect2, kind: String, wall: Color, floors := 0, tile := _S.RUST, base := WALL_HEIGHT) -> void:
	wall = _S.CHALK if wall == _S.WHITE else wall
	var random := RandomNumberGenerator.new()
	random.seed = hash([_seed, roofs.size()])
	var roof := Roof.new()
	roof.pose = _plot
	var parts := roof.parts
	var center := area.get_center()
	var size := area.size + Vector2.ONE * _WALL
	var y := base
	roof.ceiling = base
	# 没砌墙的楼和伐木棚的顶架得高低不一样，只有四面墙的才是屋子。
	roof.closed = kind in ["gable", "flat", "broken"] and base in [WALL_HEIGHT, _BARN_HEIGHT]
	if roof.closed:
		_ceiling(parts, center, size, base, wall, kind, floors)
	for i in floors:
		parts.append([Vector3(center.x, y + _FLOOR * 0.5, center.y), Vector3(size.x, _FLOOR, size.y), wall.darkened(0.05 * (i + 1)), _S.SLAB])
		parts.append([Vector3(center.x, y + 0.06, center.y), Vector3(size.x + 0.16, 0.16, size.y + 0.16), wall.darkened(0.3), _S.SLAB])
		_upper_windows(parts, random, center, size, y + 1.35)
		Scrap.storey(parts, center, size, y + 1.35, hash([_seed, roofs.size(), i]))
		y += _FLOOR
	match kind:
		"gable":
			_gable(parts, center, size, y, wall, tile, hash([_seed, roofs.size(), 7]))
		"hut":
			parts.append([Vector3(center.x, y, center.y), Vector3(size.x, 0.2, size.y), _S.WOOD, _S.SLAB])
			for side: float in [-1.0, 1.0]:
				parts.append([Vector3(center.x + side * size.x * 0.46, y + 0.5, center.y), Vector3(0.12, 0.9, size.y), wall, _S.SLAB])
				parts.append([Vector3(center.x, y + 0.5, center.y + side * size.y * 0.46), Vector3(size.x, 0.9, 0.12), wall, _S.SLAB])
				for other: float in [-1.0, 1.0]:
					parts.append([Vector3(center.x + side * size.x * 0.44, y + 1.2, center.y + other * size.y * 0.44), Vector3(0.16, 2.4, 0.16), tile, _S.SLAB])
			_gable(parts, center, size, y + 2.3, wall, tile)
		"tunnel":
			parts.append([Vector3(center.x, y + 0.5, center.y), Vector3(size.x, 1.0, size.y), wall, _S.SLAB])
		"canopy":
			parts.append([Vector3(center.x, y + 0.3, center.y), Vector3(size.x, 0.6, size.y), tile])
			parts.append([Vector3(center.x, y + 0.3, center.y), Vector3(size.x + 0.06, 0.24, size.y + 0.06), wall])
			for x: float in [-0.25, 0.25]:
				parts.append([Vector3(center.x + size.x * x, y - 0.03, center.y), Vector3(1.2, 0.05, 0.4), _S.WARM_GLOW, _S.SLAB])
		"broken":
			# 九宫格的楼板，塌掉几块，露出梁。
			for i in 4:
				parts.append([Vector3(center.x - size.x * 0.5 + size.x * i / 3.0, y - 0.08, center.y), Vector3(0.18, 0.20, size.y), _S.DARK_STEEL, _S.SLAB])
			for i in 9:
				if random.randf() < (0.14 if roof.closed else 0.30):
					continue
				var at := Vector2((i % 3 - 1) * size.x / 3.0, (i / 3 - 1) * size.y / 3.0) + center
				var tilt := Vector3(random.randf_range(-7, 7), 0, random.randf_range(-7, 7)) if random.randf() < 0.25 else Vector3.ZERO
				parts.append([Vector3(at.x, y + 0.08, at.y), Vector3(size.x / 3.0 - 0.04, 0.16, size.y / 3.0 - 0.04), wall.lerp(_S.CONCRETE, 0.6).darkened(random.randf_range(0, 0.15)), _S.SLAB, tilt])
		"flat":
			parts.append([Vector3(center.x, y + 0.08, center.y), Vector3(size.x + 0.2, 0.18, size.y + 0.2), _S.CONCRETE.darkened(0.25), _S.SLAB])
			for side: float in [-1.0, 1.0]:
				parts.append([Vector3(center.x + side * (size.x * 0.5), y + 0.34, center.y), Vector3(0.22, 0.42, size.y + 0.2), wall, _S.SLAB])
				parts.append([Vector3(center.x, y + 0.34, center.y + side * (size.y * 0.5)), Vector3(size.x + 0.2, 0.42, 0.22), wall, _S.SLAB])
			_roof_clutter(parts, random, center, size, y + 0.17)
			Scrap.roof_top(parts, center, size, y + 0.17, hash([_seed, roofs.size(), 8]))
	roof.box = AABB(Vector3(area.position.x, base - 0.1, area.position.y), Vector3(area.size.x, y - base + (2.6 if kind == "gable" else 1.2), area.size.y))
	roofs.append(roof)


## 屋里抬头看到的：几道梁，平房再吊一层顶。谷仓和木屋露着人字架。
static func _ceiling(parts: Array, center: Vector2, size: Vector2, y: float, wall: Color, kind: String, floors: int) -> void:
	var rustic := wall in [_S.RED, _S.WOOD]
	var beam := _S.DARK_WOOD if kind == "gable" else _S.DARK_STEEL
	if kind == "flat" or kind == "gable" and (floors > 0 or not rustic):
		parts.append([Vector3(center.x, y - 0.02, center.y), Vector3(size.x - 0.5, 0.04, size.y - 0.5), _S.CREAM.lerp(_S.PLASTER, 0.5), _S.SLAB])
	for i in 4:
		var along := size.x * ((i + 0.5) / 4.0 - 0.5)
		parts.append([Vector3(center.x + along, y - 0.07, center.y), Vector3(0.16, 0.16, size.y - 0.5), beam, _S.SLAB])
	if rustic and floors == 0:
		# 瓦片底下铺的木板，还有人字架中间的立柱。
		var rise := size.y * 0.24
		for side: float in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, atan2(rise, size.y * 0.5) * side)
			parts.append([Vector3(center.x, y + rise * 0.5 - 0.04, center.y + side * size.y * 0.25), Vector3(size.x - 0.5, 0.06, Vector2(size.y * 0.5, rise).length() - 0.1), _S.WOOD, _S.SLAB, turn])
		for i in 4:
			var along := size.x * ((i + 0.5) / 4.0 - 0.5)
			parts.append([Vector3(center.x + along, y + size.y * 0.12, center.y), Vector3(0.14, size.y * 0.24, 0.14), beam, _S.SLAB])
	elif kind != "broken":
		# 灯管早就不亮了。
		for side: float in [-0.25, 0.25]:
			parts.append([Vector3(center.x + size.x * side, y - 0.06, center.y), Vector3(1.3, 0.08, 0.24), _S.WHITE, _S.SLAB])


## 两片斜面加两头的三角墙。屋脊顺着房子的长边。
static func _gable(parts: Array, center: Vector2, size: Vector2, y: float, wall: Color, tile: Color, lot := 0) -> void:
	var rise := size.y * 0.24
	var half := size.y * 0.5
	var angle := rad_to_deg(atan2(rise, half))
	var reach := Vector2(half, rise).length() + 0.5
	var random := RandomNumberGenerator.new()
	random.seed = lot
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, deg_to_rad(angle * side))
		var down := turn * Vector3(0, 0, side)
		var ridge := Vector3(center.x, y + rise + 0.10, center.y)
		parts.append([ridge + down * reach * 0.5, Vector3(size.x + 0.7, 0.12, reach), _S.DARK_WOOD, _S.SLAB, turn])
		# 一排压着一排的瓦，每排的下沿翘起来一点，看得见厚度。
		var rows := roundi(reach / 0.62)
		var tip := Basis(Vector3.RIGHT, deg_to_rad(angle * side) - side * 0.13)
		var torn := Scrap.torn_tiles(parts, random, ridge, turn, side, size.x, reach, rows)
		for i in rows:
			for run in Scrap.runs(torn, i, size.x * 0.5 + 0.42):
				var lean := tip * Basis(Vector3.UP, random.randf_range(-0.012, 0.012)) if lot != 0 else tip
				parts.append([ridge + down * reach * (i + 0.56) / rows + turn * Vector3((run.x + run.y) * 0.5, 0.12, 0), Vector3(run.y - run.x, 0.09, reach / rows + 0.10), tile, _S.SLAB, lean])
		# 檐口：封檐板、天沟和伸出来的椽子头。
		var eave := ridge + down * (reach - 0.04)
		parts.append([eave + Vector3(0, -0.10, 0), Vector3(size.x + 0.7, 0.24, 0.07), _FRAME, _S.SLAB])
		parts.append([eave + Vector3(0, -0.04, side * 0.12), Vector3(size.x + 0.8, 0.12, 0.15), _S.STEEL, _S.SLAB])
		var rafters := roundi(size.x / 1.5)
		for i in rafters:
			parts.append([ridge + down * (reach - 0.36) + Vector3(size.x * ((i + 0.5) / rafters - 0.5), -0.15, 0), Vector3(0.12, 0.16, 0.66), _S.WOOD, _S.SLAB, turn])
		for i in 5:
			var wide := size.y * (1.0 - (i + 0.5) / 5.0)
			parts.append([Vector3(center.x + side * (size.x * 0.5 - _WALL * 0.5), y + rise * (i + 0.5) / 5.0, center.y), Vector3(_WALL, rise / 5.0 + 0.01, wide), wall, _S.SLAB])
		# 山墙两头的封檐板，盖住一级级的墙头。
		for end: float in [-1.0, 1.0]:
			parts.append([Vector3(center.x + end * (size.x * 0.5 + 0.34), y + rise - 0.03, center.y) + down * reach * 0.5, Vector3(0.10, 0.34, reach), _FRAME, _S.SLAB, turn])
	parts.append([Vector3(center.x, y + rise + 0.27, center.y), Vector3(size.x + 0.90, 0.14, 0.40), tile, _S.SLAB])
	# 山墙上的百叶气窗。
	for side: float in [-1.0, 1.0]:
		var at := Vector3(center.x + side * size.x * 0.5, y + rise * 0.42, center.y)
		parts.append([at, Vector3(0.14, 0.80, 0.80), _FRAME, _S.SLAB])
		for i in 4:
			parts.append([at + Vector3(side * 0.06, -0.24 + i * 0.16, 0), Vector3(0.08, 0.10, 0.60), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, side * -30.0)])
	# 砖烟囱，顶上一圈压顶和陶管。
	var stack := Vector3(center.x + size.x * 0.28, y + rise, center.y - half * 0.35)
	parts.append([stack + Vector3(0, 0.35, 0), Vector3(0.78, 1.7, 0.78), _S.BRICK, _S.SLAB])
	parts.append([stack + Vector3(0, 1.22, 0), Vector3(0.98, 0.16, 0.98), _S.CONCRETE, _S.SLAB])
	parts.append([stack + Vector3(0, 1.45, 0), Vector3(0.34, 0.36, 0.34), _S.ROOF_RED, _S.ROD])


## 楼上的窗户，有的钉了木板。
static func _upper_windows(parts: Array, random: RandomNumberGenerator, center: Vector2, size: Vector2, y: float) -> void:
	for side: float in [-1.0, 1.0]:
		for axis in 2:
			var length := size.x if axis == 0 else size.y
			var count := floori(length / 3.0)
			for i in count:
				var along := length * ((i + 0.5) / count - 0.5)
				var out := side * ((size.y if axis == 0 else size.x) * 0.5 + 0.02)
				var at := Vector3(center.x + along, y, center.y + out) if axis == 0 else Vector3(center.x + out, y, center.y + along)
				var wide := Vector3(1.3, 1.2, 0.08) if axis == 0 else Vector3(0.08, 1.2, 1.3)
				parts.append([at, wide, _S.GLASS, _S.SLAB])
				# 窗框、窗棂、窗台和窗檐。
				var flat := wide * Vector3(1, 0, 1)
				var way := Vector3.RIGHT if axis == 0 else Vector3.BACK
				for hand: float in [-1.0, 0.0, 1.0]:
					parts.append([at + way * hand * 0.65, wide.min(Vector3(0.14, 9, 0.14)) + (Vector3.ONE - way - Vector3.UP) * 0.12 - way * (0.07 if hand == 0.0 else 0.0), _FRAME, _S.SLAB])
				parts.append([at + Vector3(0, 0.12, 0), flat + Vector3(0, 0.07, 0) + (Vector3.ONE - way - Vector3.UP) * 0.06, _FRAME, _S.SLAB])
				parts.append([at + Vector3(0, 0.66, 0), flat + Vector3(0.24, 0.16, 0.24), _FRAME, _S.SLAB])
				parts.append([at + Vector3(0, -0.66, 0), flat + Vector3(0.28, 0.13, 0.28), _FRAME, _S.SLAB])
				if random.randf() < 0.3:
					for j in 2:
						parts.append([at + Vector3(0, -0.25 + j * 0.5, 0), flat + Vector3(0.18, 0.20, 0.18), _S.WOOD, _S.SLAB])


## 平顶上的水箱、空调外机和天线。
static func _roof_clutter(parts: Array, random: RandomNumberGenerator, center: Vector2, size: Vector2, y: float) -> void:
	for i in random.randi_range(2, 4):
		var at := Vector3(center.x + random.randf_range(-0.36, 0.36) * size.x, y, center.y + random.randf_range(-0.36, 0.36) * size.y)
		match random.randi_range(0, 2):
			0:
				parts.append([at + Vector3(0, 0.85, 0), Vector3(1.4, 1.5, 1.4), _S.WOOD, _S.ROD])
				parts.append([at + Vector3(0, 1.75, 0), Vector3(1.6, 0.5, 1.6), _S.DARK_WOOD, _S.CONE])
			1:
				parts.append([at + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 0.9), _S.STEEL])
				parts.append([at + Vector3(0, 0.82, 0), Vector3(0.7, 0.06, 0.7), _S.DARK_STEEL, _S.ROD])
			2:
				parts.append([at + Vector3(0, 1.2, 0), Vector3(0.07, 2.4, 0.07), _S.DARK_STEEL, _S.ROD])
				parts.append([at + Vector3(0, 2.0, 0), Vector3(1.1, 0.05, 0.05), _S.DARK_STEEL])


## height 为 0 时是整面墙。
func _wall_part(from: Vector2, direction: Vector2, start: float, end: float, color: Color, height: float) -> void:
	if end - start < 0.05:
		return
	var tall := height if height > 0.0 else _tall
	var middle := from + direction * (start + end) * 0.5
	var size := direction.abs() * (end - start) + Vector2.ONE * _WALL
	_block(Vector3(middle.x, tall * 0.5, middle.y), Vector3(size.x, tall, size.y), color)


func _tent(at: Vector2, color: Color) -> void:
	_decor_box(Vector3(at.x, 1.3, at.y), Vector3(4.0, 2.6, 4.0), color)
	decor[-1].shape = _S.CONE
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


## 大件俯视占的地方，世界坐标，at 是它的中心。
static func big_area(id: String, at: Vector3) -> Rect2:
	var size: Vector3 = BIG[id]["size"]
	var turned := absf(sin(deg_to_rad(BIG[id]["yaw"]))) > 0.7
	var flat := Vector2(size.z, size.x) if turned else Vector2(size.x, size.z)
	return Rect2(Vector2(at.x, at.z) - flat * 0.5, flat)


func _mark(landmark: String, x: float, z: float) -> void:
	if not landmarks.has(landmark):
		landmarks[landmark] = _plot * Vector3(x, 0, z)


func _put(prop: String, x: float, z: float, yaw := 0.0) -> void:
	var spot := Spot.new()
	spot.id = index * ID_STEP + spots.size()
	spot.prop = prop
	spot.position = _plot * Vector3(x, 0, z)
	spot.yaw = yaw + rad_to_deg(_plot.basis.get_euler().y)
	spot.loot_seed = hash([_seed, spot.id])
	# 任务地点周围留空。
	for landmark in landmarks:
		if spot.area().grow(0.8).has_point(Vector2(landmarks[landmark].x, landmarks[landmark].z)):
			return
	spots.append(spot)


# ---- 街道、藏品、丧尸 ----

func _fill_street(kinds: Array, count: int) -> void:
	for i in count:
		var prop: String = kinds[i % kinds.size()]
		for attempt in 12:
			# 车和路锥停在路边，中间留得出一条车道，自动巡航不会撞上。
			var on_road := prop in ["sedan", "pickup", "cones"]
			var side := -1.0 if _random.randf() < 0.5 else 1.0
			var out := _random.randf_range(4.4, 5.0) if on_road else _random.randf_range(5.6, 6.6)
			if zone >= 0 and not on_road and _random.randf() < 0.35:
				out = _random.randf_range(27.0, 29.5)
			var way := _pick_way()
			var along := _random.randf_range(8.0, absf(way.dot(WorldMap.CELL)) * 0.5 - 4.0)
			var at := way * along + way.orthogonal() * out * side
			var yaw := rad_to_deg(atan2(-way.x, -way.y)) + _random.randf_range(-14, 14) if on_road \
				else rad_to_deg(atan2(way.orthogonal().x * -side, way.orthogonal().y * -side))
			var probe := Spot.new()
			probe.prop = prop
			probe.position = Vector3(at.x, 0, at.y)
			probe.yaw = yaw
			# 路两边的车不面对面停，长车从中间过得去。
			if on_road and spots.any(func(other: Spot) -> bool: return other.prop in ["sedan", "pickup"] and Vector2(other.position.x, other.position.z).distance_to(at) < 14.0):
				continue
			if WorldMap.local_road_distance(_arms, at) > (4.0 if on_road else 5.2) and is_open(probe.area().grow(0.9)):
				var before := spots.size()
				_put(prop, at.x, at.y, yaw)
				if spots.size() > before:
					break


## 随便挑一个马路通的方向。
func _pick_way() -> Vector2:
	var ways: Array[Vector2] = []
	for arm in WorldMap.WAYS:
		if _arms & arm:
			ways.append(Vector2(WorldMap.WAYS[arm]))
	return ways[_random.randi_range(0, ways.size() - 1)]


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
				# 家一带要走远一点才有。
				var safe: bool = at.length() > (45.0 if index == WorldMap.home_index() else 22.0) and is_open(Rect2(at - Vector2.ONE * 0.6, Vector2.ONE * 1.2))
				# 幸存者营地附近没有丧尸。
				if landmarks.has("lin") and at.distance_to(Vector2(landmarks["lin"].x, landmarks["lin"].z)) < 22.0:
					safe = false
				if safe:
					var foe := Foe.new()
					foe.kind = kind
					foe.position = Vector3(at.x, 0, at.y)
					foes.append(foe)
					break
