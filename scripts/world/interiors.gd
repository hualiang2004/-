class_name Interiors
extends Staging
## 把残楼的底层打开：楼上还是一圈外墙，底层换成真的墙、门和屋里的东西，能进去搜。
## 三种隔法（_shop、_flat、_hall）配十来种店和住家，家具按墙摆，楼大楼小都放得下；同一种家具全图共用一份模型。
## 摆在每一格最后，前面的编号不变，旧存档还对得上。

## 一样东西写成 [名字, 靠左还是靠右（-1 到 1）, 从后墙到前墙（0 到 1）, 朝向]。things 能搜能拆，每栋六到八件，装着补给的最多一件；
## floor 是地板颜色，不写是木地板。decor 只是看的，做法见 _DECOR。rooms 按隔法的顺序写：shop 是铺面、后左、后右，flat 是前左、后左、前右、后右，hall 是大间、小隔间。
const KINDS: Dictionary[String, Dictionary] = {
	"store": {"plan": "shop", "paint": Color(0.70, 0.27, 0.16), "paper": Color(0.84, 0.72, 0.52), "rooms": [
		{"things": [["cabinet", -0.86, 0.0, 0], ["table", 0.62, 0.05, 0], ["bookcase", 1.0, 0.45, -90]],
			"decor": [["counter", -0.72, 0.42, 0], ["rack", -0.95, 0.86, 90], ["rack", -0.36, 0.66, 90], ["rack", 0.30, 0.66, 90], ["rack", 0.30, 0.30, 90], ["rack_down", 0.72, 0.76, 24], ["crates", 1.0, 0.98, 0], ["crates", 0.98, 0.0, 0]]},
		{"things": [["bed", -0.55, 0.0, 0], ["wardrobe", 0.72, 0.0, 0]], "decor": [["nightstand", 0.10, 0.0, 0], ["rug", 0.2, 0.6, 0]]},
		{"things": [["sofa", -0.85, 0.30, 90], ["chair", 0.9, 0.55, -90]], "decor": [["coffee", -0.15, 0.40, 0], ["rug", 0.0, 0.4, 0]]}]},
	"diner": {"floor": Color(0.62, 0.60, 0.54), "plan": "shop", "paint": Color(0.20, 0.44, 0.46), "paper": Color(0.80, 0.80, 0.70), "rooms": [
		{"things": [["table", 0.62, 0.30, 0], ["chair", 0.62, 0.58, 180], ["trash", 1.0, 0.0, 0]],
			"decor": [["counter", -0.62, 0.30, 0], ["stools", -0.62, 0.50, 0], ["booth", -1.0, 0.98, 0], ["booth", -0.52, 0.98, 0], ["booth", 0.55, 0.98, 0], ["booth", 1.0, 0.98, 0], ["booth", 1.0, 0.52, 0], ["menu", 0.0, 0.0, 0], ["plant", -1.0, 0.0, 0]]},
		{"things": [["stove", -0.5, 0.0, 0], ["fridge", 0.7, 0.0, 0], ["sink", 0.1, 0.0, 0]], "decor": [["kitchen", -1.0, 0.65, 90]]},
		{"things": [["table", 0.95, 0.2, -90]], "decor": [["crates", -0.9, 0.05, 0], ["crates", -0.9, 0.62, 30]]}]},
	"laundry": {"floor": Color(0.56, 0.64, 0.64), "plan": "shop", "paint": Color(0.36, 0.54, 0.66), "paper": Color(0.74, 0.80, 0.80), "rooms": [
		{"things": [["washer", -1.0, 0.40, 90], ["trash", -1.0, 0.62, 90], ["bench", 0.30, 0.55, 90], ["chair", 0.95, 0.75, -90]],
			"decor": [["machines", 0.0, 0.0, 0], ["machines", -0.28, 0.42, 0], ["machines", -0.28, 0.50, 180], ["machines", 1.0, 0.36, -90], ["basket", 0.10, 0.62, 0], ["plant", 1.0, 1.0, 0], ["basket", 0.62, 0.86, 0]]},
		{"things": [["table", -0.4, 0.0, 0], ["wardrobe", 0.6, 0.0, 0]], "decor": [["rug", 0.0, 0.5, 0]]},
		{"things": [["sink", 0.95, 0.35, -90], ["trash", -0.9, 0.05, 0]], "decor": [["crates", 0.5, 0.05, 0]]}]},
	"books": {"plan": "shop", "paint": Color(0.40, 0.30, 0.44), "paper": Color(0.70, 0.60, 0.46), "rooms": [
		{"things": [["bookcase", -1.0, 0.35, 90], ["bookcase", 1.0, 0.35, -90], ["sofa", 0.42, 0.52, 180], ["table", -0.66, 0.02, 0]],
			"decor": [["books", -0.60, 0.72, 90], ["books", -0.30, 0.72, -90], ["books", 0.86, 0.94, 0], ["books", 0.0, 0.0, 0], ["rug", 0.42, 0.40, 0], ["coffee", 0.42, 0.34, 0], ["plant", 1.0, 0.0, 0]]},
		{"things": [["bookcase", 0.3, 0.0, 0], ["chair", -0.4, 0.45, 40]], "decor": [["books", -1.0, 0.6, 90]]},
		{"things": [["wardrobe", 0.85, 0.0, 0]], "decor": [["crates", -0.9, 0.1, 0], ["coffee", 0.2, 0.55, 0]]}]},
	"barber": {"floor": Color(0.44, 0.40, 0.42), "plan": "shop", "paint": Color(0.62, 0.20, 0.22), "paper": Color(0.86, 0.80, 0.70), "rooms": [
		{"things": [["sink", -1.0, 0.18, 90], ["bench", 1.0, 0.62, -90], ["trash", 0.92, 0.05, 0]],
			"decor": [["mirror", -1.0, 0.42, 90], ["mirror", -1.0, 0.68, 90], ["mirror", -1.0, 0.94, 90], ["stool", -0.52, 0.42, 0], ["stool", -0.52, 0.68, 0], ["stool", -0.52, 0.94, 0], ["counter", 0.22, 0.42, 0], ["coffee", 0.62, 0.72, 90], ["plant", 1.0, 1.0, 0], ["plant", 0.0, 0.0, 0]]},
		{"things": [["bed", -0.7, 0.0, 0], ["fridge", 0.7, 0.0, 0]], "decor": [["rug", 0.2, 0.55, 0]]},
		{"things": [["bookcase", 0.9, 0.5, -90], ["bench", -0.9, 0.45, 90]], "decor": [["coffee", -0.1, 0.5, 0]]}]},
	"home": {"plan": "flat", "paint": Color(0.52, 0.44, 0.30), "paper": Color(0.82, 0.74, 0.58), "rooms": [
		{"things": [["sofa", -1.0, 0.42, 90], ["chair", 0.92, 0.20, -90]], "decor": [["rug", 0.0, 0.45, 0], ["coffee", -0.15, 0.45, 0], ["plant", -1.0, 1.0, 0]]},
		{"things": [["bed", -0.7, 0.0, 0], ["bookcase", 0.75, 0.0, 0]], "decor": [["nightstand", 0.02, 0.0, 0], ["rug", 0.0, 0.62, 0]]},
		{"things": [["fridge", 1.0, 0.25, -90], ["stove", 1.0, 0.52, -90]], "decor": [["kitchen", 0.6, 0.0, 0], ["booth", -0.25, 0.92, 90]]},
		{"things": [["toilet", 0.75, 0.0, 0], ["sink", 0.10, 0.0, 0]], "decor": [["basket", 1.0, 0.7, 0]]}]},
	"office": {"plan": "flat", "paint": Color(0.30, 0.40, 0.56), "paper": Color(0.72, 0.74, 0.72), "rooms": [
		{"things": [["table", -0.9, 0.20, 90], ["table", -0.9, 0.82, 90]], "decor": [["plant", 0.9, 0.0, 0], ["files", 0.2, 0.0, 0]]},
		{"things": [["bookcase", 0.0, 0.0, 0], ["wardrobe", -1.0, 0.55, 90]], "decor": [["files", 0.85, 0.0, 0]]},
		{"things": [["sofa", 1.0, 0.40, -90], ["trash", 0.8, 1.0, 0]], "decor": [["coffee", 0.2, 0.40, 0], ["rug", 0.2, 0.42, 0]]},
		{"things": [["bookcase", 0.2, 0.0, 0]], "decor": [["files", 1.0, 0.4, -90], ["crates", 1.0, 0.95, 0]]}]},
	"inn": {"plan": "flat", "paint": Color(0.72, 0.46, 0.20), "paper": Color(0.76, 0.62, 0.56), "rooms": [
		{"things": [["bed", -0.9, 0.0, 0], ["wardrobe", 0.6, 0.0, 0]], "decor": [["rug", 0.1, 0.6, 0], ["nightstand", -0.25, 0.0, 0]]},
		{"things": [["bed", -0.9, 0.0, 0], ["sink", 0.75, 0.0, 0]], "decor": [["rug", 0.1, 0.6, 0], ["nightstand", -0.25, 0.0, 0]]},
		{"things": [["pumpkins", 1.0, 0.30, -90], ["chair", 0.2, 0.0, 0]], "decor": [["counter", 0.2, 0.62, 0]]},
		{"things": [["bed", 0.9, 0.0, 0]], "decor": [["rug", -0.1, 0.6, 0], ["nightstand", 0.2, 0.0, 0], ["suit", -0.7, 0.0, 0]]}]},
	"clinic": {"floor": Color(0.62, 0.68, 0.64), "plan": "flat", "paint": Color(0.80, 0.82, 0.80), "paper": Color(0.70, 0.80, 0.76), "rooms": [
		{"things": [["bench", -1.0, 0.35, 90], ["bench", -1.0, 0.92, 90]], "decor": [["plant", 0.9, 0.0, 0], ["coffee", 0.1, 0.5, 0]]},
		{"things": [["bed", -0.8, 0.0, 0], ["sink", 0.7, 0.0, 0]], "decor": [["screen", 0.05, 0.25, 90]]},
		{"things": [["wardrobe", 1.0, 0.25, -90], ["table", 0.1, 0.02, 0]], "decor": [["files", 1.0, 0.72, -90]]},
		{"things": [["bed", 0.8, 0.0, 0]], "decor": [["screen", -0.05, 0.25, 90], ["basket", -0.8, 0.0, 0]]}]},
	"garage": {"floor": Color(0.46, 0.44, 0.41), "plan": "hall", "paint": Color(0.88, 0.62, 0.16), "paper": Color(0.62, 0.60, 0.56), "rooms": [
		{"things": [["toolbox", -1.0, 0.12, 90], ["tires", -1.0, 0.34, 0], ["barrel", -0.45, 0.0, 0], ["cones", 0.95, 0.94, 0]],
			"decor": [["wreck", 0.1, 0.55, 14], ["workbench", -1.0, 0.72, 90], ["oil", 0.2, 0.62, 0]]},
		{"things": [["table", 0.5, 0.0, 0], ["chair", 0.4, 0.5, 180]], "decor": [["files", -0.8, 0.0, 0]]}]},
	"depot": {"floor": Color(0.50, 0.47, 0.42), "plan": "hall", "paint": Color(0.36, 0.42, 0.36), "paper": Color(0.60, 0.58, 0.52), "rooms": [
		{"things": [["pallet", -0.9, 0.04, 0], ["pallet", -0.15, 0.52, 8], ["potatoes", 1.0, 0.62, -90], ["trash", 1.0, 1.0, 0]],
			"decor": [["tall_rack", -1.0, 0.45, 90], ["tall_rack", -1.0, 0.86, 90], ["tall_rack", -0.50, 0.45, 90], ["tall_rack", 0.52, 0.70, 90], ["crates", 0.28, 0.42, 20], ["crates", -0.35, 0.0, 0], ["crates", 0.85, 0.94, 0]]},
		{"things": [["table", 0.6, 0.0, 0], ["bench", 1.0, 0.8, -90]], "decor": [["files", -0.8, 0.0, 0]]}]},
	"gym": {"floor": Color(0.36, 0.38, 0.40), "plan": "hall", "paint": Color(0.18, 0.36, 0.60), "paper": Color(0.66, 0.70, 0.74), "rooms": [
		{"things": [["dumbbells", -1.0, 0.22, 90], ["dumbbells", -1.0, 0.52, 90], ["bench", 0.15, 0.48, 0], ["trash", 0.95, 0.96, 0]],
			"decor": [["treadmill", -0.75, 0.90, 180], ["treadmill", -0.42, 0.90, 180], ["bag", 0.55, 0.62, 0], ["mats", -0.2, 0.25, 0]]},
		{"things": [["dumbbells", 0.2, 0.0, 0], ["sink", 0.95, 0.35, -90]], "decor": [["basket", -0.9, 0.0, 0]]}]},
}

## 哪一格打开哪几栋：[楼的左上角（格子坐标）, 正面朝哪边, 哪一种, 里面的丧尸]。
## 家和主街那两格第一次守车前就能进：每栋最多一只丧尸。药品柜和铁皮柜一栋都不放，急救包和弹药才不会太多；
## 电子件是中期才该攒够的，所以屋里只有冰箱和洗衣机，电脑桌和电视要去远处找。
const WHERE: Dictionary[Vector2i, Array] = {
	Vector2i(2, 5): [[Vector2(8, 52), -90.0, "laundry", []], [Vector2(-24, 40), 180.0, "home", ["walker"]], [Vector2(-25, 59), 90.0, "books", []]],
	Vector2i(2, 6): [[Vector2(-23, -27), 90.0, "store", ["walker"]], [Vector2(8, -70), -90.0, "diner", ["walker"]], [Vector2(8, 9), -90.0, "barber", []],
		[Vector2(-22, 33), 90.0, "garage", ["walker"]], [Vector2(-23, 54), 180.0, "inn", []], [Vector2(34, -42), 0.0, "office", ["walker"]],
		[Vector2(34, 12), 180.0, "home", []], [Vector2(-52, 14), 180.0, "depot", ["walker"]], [Vector2(-52, -40), 0.0, "home", []]],
	Vector2i(1, 5): [[Vector2(-20, -38), 0.0, "home", ["walker"]], [Vector2(-22, -9), 90.0, "office", []], [Vector2(-20, 20), 180.0, "store", ["walker"]],
		[Vector2(6, -36), 0.0, "gym", ["runner"]], [Vector2(7, 19), 180.0, "garage", []], [Vector2(34, -7), -90.0, "diner", ["walker"]],
		[Vector2(-49, -9), 90.0, "inn", ["walker"]], [Vector2(-49, 21), 90.0, "depot", ["walker", "walker"]]],
	Vector2i(3, 5): [[Vector2(-21, -36), 0.0, "books", ["walker"]], [Vector2(-21, -8), 90.0, "clinic", ["walker", "walker"]], [Vector2(-21, 20), 180.0, "home", []],
		[Vector2(7, -36), 0.0, "depot", ["runner"]], [Vector2(6, -9), -90.0, "laundry", ["walker"]], [Vector2(5, 22), 180.0, "office", []],
		[Vector2(-48, 20), 90.0, "diner", []], [Vector2(32, -8), -90.0, "home", ["walker"]]],
	Vector2i(1, 6): [[Vector2(-21, -66), 0.0, "gym", ["walker"]], [Vector2(-23, -38), 0.0, "barber", ["walker"]], [Vector2(-21, 22), 180.0, "home", []],
		[Vector2(7, -36), 0.0, "store", ["walker"]], [Vector2(5, 20), 180.0, "clinic", ["walker", "runner"]], [Vector2(33, -36), 0.0, "diner", []],
		[Vector2(33, 20), 180.0, "garage", ["walker"]], [Vector2(-48, 21), 90.0, "office", ["walker"]]],
	Vector2i(3, 6): [[Vector2(-50, -37), 0.0, "inn", ["walker"]], [Vector2(-21, -38), 0.0, "store", ["walker"]], [Vector2(6, -66), 0.0, "depot", ["walker"]],
		[Vector2(6, -9), -90.0, "books", []], [Vector2(33, -36), -90.0, "garage", ["runner"]], [Vector2(32, 20), -90.0, "home", ["walker"]]],
}

## 只是看的家具占多大，挡不挡路。
const _DECOR: Dictionary[String, Array] = {
	"counter": [Vector3(3.4, 1.05, 0.7), true], "rack": [Vector3(1.95, 1.7, 0.5), true], "rack_down": [Vector3(2.0, 0.5, 1.7), false], "crates": [Vector3(1.4, 1.2, 1.1), true],
	"nightstand": [Vector3(0.5, 0.9, 0.44), false], "rug": [Vector3(2.8, 0.03, 2.0), false], "coffee": [Vector3(1.0, 0.4, 0.6), false], "stools": [Vector3(2.8, 0.75, 0.4), false],
	"booth": [Vector3(1.2, 1.1, 2.0), true], "menu": [Vector3(2.6, 0.9, 0.05), false], "kitchen": [Vector3(2.2, 0.95, 0.62), true], "machines": [Vector3(2.7, 1.9, 0.7), true],
	"basket": [Vector3(0.6, 0.6, 0.5), false], "books": [Vector3(1.9, 1.5, 0.7), true], "plant": [Vector3(0.7, 1.4, 0.7), false], "mirror": [Vector3(1.0, 2.1, 0.3), false],
	"stool": [Vector3(0.7, 1.1, 0.7), true], "files": [Vector3(1.1, 1.4, 0.55), true], "suit": [Vector3(0.9, 0.7, 0.5), false], "screen": [Vector3(1.8, 1.8, 0.2), true],
	"wreck": [Vector3(2.0, 1.5, 4.3), true], "workbench": [Vector3(2.4, 2.0, 0.8), true], "oil": [Vector3(1.6, 0.02, 1.4), false], "tall_rack": [Vector3(2.6, 2.6, 0.9), true],
	"treadmill": [Vector3(0.8, 1.3, 1.8), true], "bag": [Vector3(0.5, 2.8, 0.5), true], "mats": [Vector3(3.0, 0.05, 2.0), false],
}

const _TALL := ZonePlan.WALL_HEIGHT
const _WALL := 0.12
const _PANEL := Color(0.46, 0.30, 0.18)
const _BOXES: Array[Color] = [Color(0.70, 0.52, 0.32), Color(0.62, 0.45, 0.28), Color(0.76, 0.58, 0.38)]

var _half: float
var _long: float
var _paper: Color
var _sign: Color
var _ground: Color


func _init(plan: ZonePlan) -> void:
	super(plan, 5200 + plan.index)


func settle() -> void:
	for info: Array in WHERE.get(WorldMap.cell(_plan.index), []):
		for facade in _plan.facades:
			if Vector2(facade.box.position.x, facade.box.position.z).distance_to(info[0]) < 1.0:
				_open(facade, info)
	_plan._plot = Transform3D.IDENTITY


func _open(facade: ZonePlan.Facade, info: Array) -> void:
	var box := facade.box
	# 整栋楼挡路的那一块抬到二楼。
	for block in _plan.walls:
		if not block.shown and block.box.is_equal_approx(box):
			block.box = AABB(box.position + Vector3.UP * _TALL, box.size - Vector3.UP * _TALL)
	facade.box = AABB(box.position + Vector3.UP * _TALL, box.size - Vector3.UP * _TALL)
	facade.shops = false
	# 地块的正面朝 +Z，原点在门槛中间。
	var turn := Basis(Vector3.UP, deg_to_rad(info[1]))
	var middle := box.get_center() * Vector3(1, 0, 1)
	var flat := (turn.inverse() * box.size).abs()
	_plan._plot = Transform3D(turn, middle + turn * Vector3(0, 0, flat.z * 0.5))
	_half = flat.x * 0.5
	_long = flat.z
	var kind := KINDS[info[2]]
	_paper = kind["paper"]
	_sign = kind["paint"]
	_ground = kind.get("floor", _S.WOOD)
	_shopfront(kind["plan"] != "flat", facade.color)
	# 屋里的零碎另外收着，走近了才画。
	var kept := _plan.details.size()
	var rooms: Array[Rect2] = call("_" + kind["plan"], facade.color.lightened(0.10))
	for i in rooms.size():
		_furnish(rooms[i], kind["rooms"][i])
		_litter(rooms[i])
	_panelling()
	var inside := ZonePlan.Inside.new()
	inside.parts = _plan.details.slice(kept)
	_plan.details.resize(kept)
	_plan.insides.append(inside)
	for i in info[3].size():
		var foe := ZonePlan.Foe.new()
		foe.kind = info[3][i]
		foe.position = _plan._plot * Vector3(0.35 * (1 - i * 2), 0, -2.6 - i * 2.2)
		_plan.foes.append(foe)


# ---- 三种隔法，返回每间屋子的范围 ----

## 前面一间铺子，后面两间，各有一扇门。
func _shop(wall: Color) -> Array[Rect2]:
	var back := -_long * 0.54
	_shell(wall, 0.0)
	_plan._wall_line(Vector2(-_half, back), Vector2(_half, back), [[_half * 0.62, 1.5, "door"], [_half * 1.5, 1.5, "door"]], _paper)
	_plan._wall_line(Vector2(-0.6, -_long), Vector2(-0.6, back), [], _paper)
	return [_room(-_half, back, _half, 0.0), _room(-_half, -_long, -0.6, back), _room(-0.6, -_long, _half, back)]


## 中间一条走廊通到后门，两边各两间。
func _flat(wall: Color) -> Array[Rect2]:
	const LANE := 1.0
	var middle := -_long * 0.5
	_shell(wall, -0.95)
	for side: float in [-1.0, 1.0]:
		_plan._wall_line(Vector2(side * LANE, -_long), Vector2(side * LANE, 0), [[_long * 0.5 - 2.6, 1.5, "door"], [_long * 0.5 + 1.1, 1.5, "door"]], _paper)
		_plan._wall_line(Vector2(minf(side * LANE, side * _half), middle), Vector2(maxf(side * LANE, side * _half), middle), [], _paper)
	return [_room(-_half, middle, -LANE, 0.0), _room(-_half, -_long, -LANE, middle), _room(LANE, middle, _half, 0.0), _room(LANE, -_long, _half, middle)]


## 一大间，后面角上隔出一小间。
func _hall(wall: Color) -> Array[Rect2]:
	var x := _half * 0.22
	var z := -_long * 0.62
	_shell(wall, -_half * 0.45)
	_plan._wall_line(Vector2(x, z), Vector2(_half, z), [[0.6, 1.5, "door"]], _paper)
	_plan._wall_line(Vector2(x, -_long), Vector2(x, z), [], _paper)
	return [Rect2(-_half + _WALL, -_long + _WALL, _half * 2.0 - _WALL * 2.0, _long - _WALL * 2.0), _room(x, -_long, _half, z)]


## 墙中线围出来的一间，去掉墙的厚度。
func _room(left: float, back: float, right: float, front: float) -> Rect2:
	return Rect2(left, back, right - left, front - back).grow(-_WALL)


## 四面墙、地板和天花板。后墙从 gap 往右留一个豁口，免得被堵在里面。
func _shell(wall: Color, gap: float) -> void:
	var area := Rect2(-_half, -_long, _half * 2.0, _long)
	_plan._floor(area, _ground)
	_plan._wall_line(Vector2(-_half, 0), Vector2(_half, 0), [[0.9, _half - 2.7, "window"], [_half - 0.9, 1.8, "door"], [_half + 1.8, _half - 2.7, "window"]], wall)
	_plan._wall_line(Vector2(-_half, -_long), Vector2(_half, -_long), [[_half + gap, 2.0, "gap"]], wall)
	for side: float in [-1.0, 1.0]:
		_plan._wall_line(Vector2(side * _half, -_long), Vector2(side * _half, 0), [[_long * 0.2, 1.6, "window"], [_long * 0.68, 1.8, "window"]], wall)
	_plan._dress_walls(area, wall, [[_half - 0.9, 1.8, "door"]], [[_half + gap, 2.0, "gap"]], _TALL)
	var sides: Array = [[_long * 0.2, 1.6, "window"], [_long * 0.68, 1.8, "window"]]
	Scrap.shell(_plan, area, _TALL, [[[0.9, _half - 2.7, "window"], [_half - 0.9, 1.8, "door"], [_half + 1.8, _half - 2.7, "window"]], [[_half + gap, 2.0, "gap"]], sides, sides])
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.closed = true
	roof.near = true
	ZonePlan._ceiling(roof.parts, area.get_center(), area.size, _TALL, wall, "flat", 1)
	roof.parts.append([Vector3(0, _TALL + 0.06, -_long * 0.5), Vector3(area.size.x, 0.12, area.size.y), _S.CONCRETE, _S.SLAB])
	roof.box = AABB(Vector3(area.position.x, _TALL - 0.1, area.position.y), Vector3(area.size.x, 0.4, area.size.y))
	_plan.roofs.append(roof)


# ---- 摆家具 ----

func _furnish(room: Rect2, info: Dictionary) -> void:
	for item: Array in info["things"]:
		var before := _plan.spots.size()
		_put(item[0], _spot_in(room, Props.bounds(item[0]), item), item[3])
		if _plan.spots.size() > before:
			_plan.spots[-1].indoor = true
	for item: Array in info["decor"]:
		var size: Vector3 = _DECOR[item[0]][0]
		var at := _spot_in(room, AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size), item)
		call("_draw_" + item[0], _pose(at, item[3]))
		if _DECOR[item[0]][1]:
			var turned := _pose(at, item[3]) * AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)
			_wall(turned.get_center(), turned.size, _S.WOOD, false)


## 一件东西在屋里站哪儿：贴着墙留一点缝，不穿出去。
func _spot_in(room: Rect2, bounds: AABB, item: Array) -> Vector2:
	var box := Transform3D(Basis(Vector3.UP, deg_to_rad(item[3])), Vector3.ZERO) * bounds
	var low := room.position + Vector2(0.10 - box.position.x, 0.10 - box.position.z)
	var high := room.end - Vector2(0.10 + box.end.x, 0.10 + box.end.z)
	return Vector2(lerpf(low.x, high.x, item[1] * 0.5 + 0.5), lerpf(low.y, high.y, item[2]))


# ---- 门面和墙 ----

## 门口的台阶、半开的门板和一盏还亮着的灯，老远就看得出这栋能进。铺子另有招牌，住家只有一块小雨棚。
func _shopfront(shop: bool, paint: Color) -> void:
	_part(Vector3(0, _TALL + 0.02, 0.16), Vector3(_half * 2.0 + 0.3, 0.26, 0.42), paint.lightened(0.25))
	if shop:
		_part(Vector3(0, 3.36, 0.24), Vector3(5.4, 0.72, 0.14), _sign)
		for i in 4:
			_part(Vector3(-1.5 + i * 1.0, 3.36, 0.33), Vector3(0.56, 0.34 - 0.06 * (i % 2), 0.03), _S.CREAM if _sign.get_luminance() < 0.6 else _S.RED)
	else:
		_part(Vector3(0, 2.62, 0.66), Vector3(2.6, 0.10, 1.4), _sign, _S.SLAB, Vector3(12, 0, 0))
		for x: float in [-1.15, 1.15]:
			_part(Vector3(x, 2.40, 0.5), Vector3(0.07, 0.07, 1.0), _S.DARK_STEEL, _S.SLAB, Vector3(-38, 0, 0))
	_part(Vector3(0, 0.05, 0.6), Vector3(2.6, 0.10, 1.0), _S.CONCRETE)
	_part(Vector3(1.25, 2.05, 0.26), Vector3(0.18, 0.30, 0.18), _S.WARM_GLOW)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(side * (_half - 0.2), _TALL * 0.5, 0.08), Vector3(0.42, _TALL, 0.34), paint.darkened(0.12))
	_part(Vector3(-1.24 if shop else -0.86, 1.04, -0.62), Vector3(0.07, 2.0, 0.95), _S.WOOD, _S.SLAB, Vector3(0, -24 if shop else -4, 0))


## 外墙里面钉一圈木墙裙，和外面的水泥分开，屋里暖一些。
func _panelling() -> void:
	const TALL := 0.86
	var strips: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		strips.append([Vector3(side * (_half - 0.15), TALL * 0.5, -_long * 0.5), Vector3(0.05, TALL, _long - 0.3)])
		strips.append([Vector3(side * (_half + 0.9) * 0.5, TALL * 0.5, -0.15), Vector3(_half - 1.1, TALL, 0.05)])
	for strip in strips:
		_part(strip[0], strip[1], _PANEL)
		_part(strip[0] + Vector3.UP * TALL * 0.5, strip[1] * Vector3(1, 0, 1) + Vector3(0.05, 0.06, 0.05), _PANEL.lightened(0.18))


## 每间屋子都有的：歪着的吊灯、墙上的旧海报、散了一地的纸，墙角钻进来的藤。
func _litter(room: Rect2) -> void:
	var middle := room.get_center()
	_part(Vector3(middle.x, _TALL - 0.25, middle.y), Vector3(0.03, 0.5, 0.03), _S.BLACK)
	_part(Vector3(middle.x, _TALL - 0.56, middle.y), Vector3(0.50, 0.20, 0.50), _sign.darkened(0.1), _S.CONE)
	for i in 2 + int(room.get_area() / 24.0):
		var at := room.position + Vector2(_random.randf_range(0.08, 0.92), _random.randf_range(0.08, 0.92)) * room.size
		_part(Vector3(at.x, 0.045, at.y), Vector3(0.30, 0.012, 0.22), _S.CREAM, _S.SLAB, Vector3(0, _random.randf() * 180.0, 0))
	for i in 1 + _random.randi() % 2:
		var tone: Color = [Color(0.24, 0.42, 0.46), Color(0.80, 0.36, 0.20), Color(0.88, 0.72, 0.30), Color(0.46, 0.34, 0.50)][_random.randi() % 4]
		# 挂在后墙中间，两边是门。
		var x := middle.x + (i - 0.5) * 1.1 + _random.randf_range(-0.2, 0.2)
		_part(Vector3(x, 2.0, room.position.y + 0.02), Vector3(0.7, 0.9, 0.02), tone, _S.SLAB, Vector3(0, 0, _random.randf_range(-6, 6)))
		_part(Vector3(x, 1.9, room.position.y + 0.035), Vector3(0.5, 0.36, 0.02), _S.CREAM)
	if _random.randf() < 0.6:
		var corner := Vector2(room.position.x + 0.25, room.end.y - 0.25) if _random.randf() < 0.5 else Vector2(room.end.x - 0.25, room.end.y - 0.25)
		for i in 3:
			_part(Vector3(corner.x, 0.2 + i * 0.42, corner.y), Vector3(0.5, 0.55, 0.45) * _random.randf_range(0.7, 1.1), _S.LEAF, _S.BALL)


# ---- 只是看的家具 ----

## 空货架：四根立柱三层板，板上只剩几个空盒子。
func _draw_rack(pose: Transform3D) -> void:
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.22, 0.22]:
			_piece(pose, Vector3(x, 0.85, z), Vector3(0.05, 1.7, 0.05), _S.DARK_STEEL)
	for j in 3:
		_piece(pose, Vector3(0, 0.25 + j * 0.62, 0), Vector3(1.95, 0.05, 0.5), _S.STEEL)
		for i in 2:
			if _random.randf() < 0.6:
				_piece(pose, Vector3(_random.randf_range(-0.7, 0.7), 0.39 + j * 0.62, 0), Vector3(0.34, 0.22, 0.28), [_S.WOOD, _S.RED, _S.CREAM][(i + j) % 3], Basis(Vector3.UP, _random.randf_range(-0.6, 0.6)))


## 倒在地上的货架。
func _draw_rack_down(pose: Transform3D) -> void:
	var lying := pose * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.28, 0.8))
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.22, 0.22]:
			_piece(lying, Vector3(x, 0.85, z), Vector3(0.05, 1.7, 0.05), _S.DARK_STEEL)
	for j in 3:
		_piece(lying, Vector3(0, 0.25 + j * 0.62, 0), Vector3(1.95, 0.05, 0.5), _S.STEEL)


## 仓库的高货架，上面压着木箱。
func _draw_tall_rack(pose: Transform3D) -> void:
	for x: float in [-1.25, 1.25]:
		for z: float in [-0.4, 0.4]:
			_piece(pose, Vector3(x, 1.3, z), Vector3(0.08, 2.6, 0.08), _S.BLUE)
	for j in 3:
		for z: float in [-0.4, 0.4]:
			_piece(pose, Vector3(0, 0.3 + j * 0.95, z), Vector3(2.5, 0.12, 0.07), _S.ORANGE)
		for i in 3:
			if _random.randf() < 0.66:
				var tall := _random.randf_range(0.4, 0.66)
				_piece(pose, Vector3(-0.8 + i * 0.8, 0.36 + j * 0.95 + tall * 0.5, 0), Vector3(0.66, tall, 0.62), _BOXES[(i + j) % 3], Basis(Vector3.UP, _random.randf_range(-0.2, 0.2)))


## 柜台，台上一台撬开的收银机。
func _draw_counter(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.50, 0), Vector3(3.3, 1.0, 0.62), _PANEL)
	_piece(pose, Vector3(0, 1.03, 0), Vector3(3.4, 0.07, 0.74), _S.WOOD)
	for i in 4:
		_piece(pose, Vector3(-1.2 + i * 0.8, 0.52, 0.32), Vector3(0.66, 0.74, 0.03), _sign.darkened(0.15))
	_piece(pose, Vector3(1.0, 1.20, 0), Vector3(0.46, 0.28, 0.40), _S.DARK_STEEL)
	_piece(pose, Vector3(1.0, 1.13, 0.3), Vector3(0.40, 0.10, 0.34), _S.STEEL)


func _draw_stools(pose: Transform3D) -> void:
	for i in 4:
		var x := -1.2 + i * 0.8
		_piece(pose, Vector3(x, 0.36, 0), Vector3(0.08, 0.72, 0.08), _S.STEEL, Basis.IDENTITY, _S.ROD)
		_piece(pose, Vector3(x, 0.74, 0), Vector3(0.40, 0.10, 0.40), _S.RED, Basis.IDENTITY, _S.ROD)


func _draw_stool(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.22, 0), Vector3(0.12, 0.44, 0.12), _S.STEEL, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(0, 0.03, 0), Vector3(0.56, 0.06, 0.56), _S.STEEL, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(0, 0.50, 0), Vector3(0.62, 0.16, 0.60), _S.RED.darkened(0.2))
	_piece(pose, Vector3(0.28, 0.86, 0), Vector3(0.12, 0.72, 0.56), _S.RED.darkened(0.2))


func _draw_mirror(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 1.55, -0.12), Vector3(0.92, 1.0, 0.04), _S.WOOD)
	_piece(pose, Vector3(0, 1.55, -0.09), Vector3(0.80, 0.88, 0.03), _S.GLASS.lightened(0.35))
	_piece(pose, Vector3(0, 0.95, 0), Vector3(1.0, 0.07, 0.30), _S.WHITE)
	_piece(pose, Vector3(0.3, 1.07, 0), Vector3(0.10, 0.20, 0.10), _S.BLUE, Basis.IDENTITY, _S.ROD)


## 卡座：一张桌子两条长沙发。
func _draw_booth(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.74, 0), Vector3(1.1, 0.07, 0.66), _S.CREAM)
	_piece(pose, Vector3(0, 0.37, 0), Vector3(0.12, 0.72, 0.12), _S.STEEL)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(0, 0.24, side * 0.72), Vector3(1.15, 0.46, 0.44), _sign, Basis.IDENTITY, _S.BOX)
		_piece(pose, Vector3(0, 0.72, side * 0.92), Vector3(1.15, 0.66, 0.14), _sign.darkened(0.12))
	_piece(pose, Vector3(0.3, 0.82, 0.1), Vector3(0.12, 0.12, 0.12), _S.RED, Basis.IDENTITY, _S.ROD)


func _draw_menu(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 2.1, 0), Vector3(2.6, 0.8, 0.04), _S.BLACK.lightened(0.08))
	for i in 6:
		_piece(pose, Vector3(-0.8 + (i % 2) * 1.2, 2.34 - (i / 2) * 0.22, 0.03), Vector3(0.9, 0.06, 0.02), _S.CREAM)


func _draw_kitchen(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.43, 0), Vector3(2.1, 0.86, 0.56), _S.TILE)
	_piece(pose, Vector3(0, 0.89, 0), Vector3(2.2, 0.07, 0.62), _S.CREAM)
	for i in 3:
		_piece(pose, Vector3(-0.7 + i * 0.7, 0.46, 0.29), Vector3(0.62, 0.70, 0.03), _S.TILE.lightened(0.15))
	_piece(pose, Vector3(0, 1.85, -0.14), Vector3(2.1, 0.62, 0.30), _S.TILE)
	_piece(pose, Vector3(-0.5, 1.02, 0), Vector3(0.36, 0.20, 0.36), _S.STEEL, Basis.IDENTITY, _S.ROD)


## 投币洗衣机，叠成两层，有一台的门掉了。
func _draw_machines(pose: Transform3D) -> void:
	for i in 3:
		for j in 2:
			var at := Vector3(-0.9 + i * 0.9, 0.47 + j * 0.95, 0)
			_piece(pose, at, Vector3(0.84, 0.90, 0.66), _S.WHITE.darkened(0.06 * ((i + j) % 2)), Basis.IDENTITY, _S.BOX)
			_piece(pose, at + Vector3(0, -0.02, 0.33), Vector3(0.52, 0.06, 0.52), _S.GLASS if (i + j) % 3 != 1 else _S.BLACK, Basis(Vector3.RIGHT, PI * 0.5), _S.ROD)
			_piece(pose, at + Vector3(0, 0.36, 0.34), Vector3(0.7, 0.10, 0.03), _S.BLUE)


func _draw_basket(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.22, 0), Vector3(0.58, 0.40, 0.42), _S.WATER)
	_piece(pose, Vector3(0.04, 0.46, 0), Vector3(0.50, 0.18, 0.36), _S.CREAM, Basis(Vector3.UP, 0.3), _S.SOFT)


## 摊开堆着的旧书，靠着一截矮书架。
func _draw_books(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.70, -0.12), Vector3(1.8, 1.4, 0.06), _S.DARK_WOOD)
	for j in 4:
		_piece(pose, Vector3(0, 0.05 + j * 0.44, 0.06), Vector3(1.8, 0.05, 0.40), _S.WOOD)
		if j == 3:
			break
		for i in 6:
			if _random.randf() < 0.72:
				var tall := _random.randf_range(0.24, 0.36)
				_piece(pose, Vector3(-0.72 + i * 0.28, 0.08 + j * 0.44 + tall * 0.5, 0.05), Vector3(0.22, tall, 0.28), [_S.RED, _S.BLUE, _S.YELLOW, _S.LEAF, _S.PURPLE][(i * 2 + j) % 5].darkened(0.15))
	for x: float in [-0.9, 0.9]:
		_piece(pose, Vector3(x, 0.70, 0.05), Vector3(0.06, 1.4, 0.44), _S.WOOD)


func _draw_plant(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.46), _S.BRICK, Basis.IDENTITY, _S.ROD)
	for i in 5:
		var way := Vector2.from_angle(TAU * i / 5.0) * 0.22
		_piece(pose, Vector3(way.x, 0.66 + 0.14 * (i % 3), way.y), Vector3(0.42, 0.52, 0.42), _S.LEAF.darkened(0.08 * (i % 2)), Basis.IDENTITY, _S.BALL)


func _draw_nightstand(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.27, 0), Vector3(0.5, 0.54, 0.44), _S.WOOD)
	_piece(pose, Vector3(0, 0.70, 0), Vector3(0.26, 0.32, 0.26), _S.WARM_GLOW, Basis.IDENTITY, _S.CONE)


func _draw_rug(pose: Transform3D) -> void:
	var tone: Color = [Color(0.26, 0.38, 0.44), Color(0.62, 0.40, 0.20), Color(0.52, 0.24, 0.22), Color(0.34, 0.40, 0.26)][_random.randi() % 4]
	_piece(pose, Vector3(0, 0.040, 0), Vector3(2.7, 0.02, 1.9), tone)
	_piece(pose, Vector3(0, 0.050, 0), Vector3(2.3, 0.02, 1.5), tone.lightened(0.14))


func _draw_coffee(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.36, 0), Vector3(1.0, 0.06, 0.6), _S.DARK_WOOD)
	for i in 4:
		_piece(pose, Vector3(-0.4 + (i % 2) * 0.8, 0.17, -0.22 + (i / 2) * 0.44), Vector3(0.05, 0.34, 0.05), _S.DARK_WOOD)
	for i in 3:
		_piece(pose, Vector3(-0.3 + i * 0.26, 0.50, 0.05 * (i % 2)), Vector3(0.09, 0.24, 0.09), [_S.LEAF, _S.RUST, _S.GLASS][i], Basis.IDENTITY, _S.ROD)


func _draw_files(pose: Transform3D) -> void:
	for i in 2:
		_piece(pose, Vector3(-0.27 + i * 0.54, 0.68, 0), Vector3(0.52, 1.36, 0.50), _S.STEEL.darkened(0.12 * i), Basis.IDENTITY, _S.BOX)
		for j in 3:
			_piece(pose, Vector3(-0.27 + i * 0.54, 0.26 + j * 0.43, 0.25 + (0.14 if i == 1 and j == 2 else 0.0)), Vector3(0.44, 0.36, 0.04), _S.STEEL.lightened(0.1))


func _draw_suit(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.24, 0), Vector3(0.80, 0.48, 0.30), _S.RUST, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 0.51, 0), Vector3(0.24, 0.05, 0.05), _S.BLACK)


## 病床边的布帘。
func _draw_screen(pose: Transform3D) -> void:
	for i in 3:
		_piece(pose, Vector3(-0.58 + i * 0.58, 1.0, 0.05 * (i % 2)), Vector3(0.58, 1.5, 0.03), _S.TILE.lightened(0.2))
	for x: float in [-0.88, 0.88]:
		_piece(pose, Vector3(x, 0.9, 0), Vector3(0.05, 1.8, 0.05), _S.STEEL)


func _draw_crates(pose: Transform3D) -> void:
	for i in 3:
		var tall := _random.randf_range(0.44, 0.60)
		var at: Vector3 = [Vector3(-0.34, 0, 0), Vector3(0.36, 0, 0.08), Vector3(-0.10, 0.56, 0.02)][i]
		_piece(pose, at + Vector3(0, tall * 0.5, 0), Vector3(0.64, tall, 0.56), _BOXES[i], Basis(Vector3.UP, _random.randf_range(-0.3, 0.3)))


## 拆了一半的车，前盖掀着，一只轮子没了，拿砖头垫着。
func _draw_wreck(pose: Transform3D) -> void:
	var part := Sculpts.part("sedan_far")
	var up := pose * Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0, 0.10, 0))
	_piece(up, part[0], part[1], [Color(0.70, 0.42, 0.30), Color(0.44, 0.56, 0.60), Color(0.66, 0.62, 0.46)][_random.randi() % 3], Basis.IDENTITY, "sedan_far")
	_piece(pose, Vector3(-0.75, 0.16, -1.3), Vector3(0.44, 0.32, 0.44), _S.BRICK)
	_piece(pose, Vector3(1.0, 0.16, 1.9), Vector3(0.62, 0.20, 0.62), _S.BLACK, Basis.IDENTITY, _S.ROD)


## 工作台，背板上挂着扳手。
func _draw_workbench(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.90, 0), Vector3(2.4, 0.10, 0.78), _S.WOOD)
	for x: float in [-1.1, 1.1]:
		_piece(pose, Vector3(x, 0.44, 0), Vector3(0.12, 0.88, 0.70), _S.DARK_WOOD)
	_piece(pose, Vector3(0, 1.62, -0.36), Vector3(2.3, 0.90, 0.04), _S.TILE.darkened(0.2))
	for i in 6:
		_piece(pose, Vector3(-0.9 + i * 0.36, 1.62, -0.32), Vector3(0.07, 0.34 + 0.08 * (i % 3), 0.03), _S.STEEL, Basis(Vector3.BACK, 0.12 * (i % 3 - 1)))
	_piece(pose, Vector3(0.7, 1.06, 0.1), Vector3(0.30, 0.24, 0.30), _S.BLUE)
	_piece(pose, Vector3(-0.5, 1.02, 0.05), Vector3(0.46, 0.16, 0.26), _S.RED)


func _draw_oil(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.036, 0), Vector3(1.6, 0.012, 1.3), _S.BLACK.lightened(0.05), Basis.IDENTITY, _S.ROD)


func _draw_treadmill(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 0.12, 0), Vector3(0.74, 0.20, 1.7), _S.DARK_STEEL)
	_piece(pose, Vector3(0, 0.23, 0), Vector3(0.52, 0.03, 1.6), _S.BLACK)
	for x: float in [-0.34, 0.34]:
		_piece(pose, Vector3(x, 0.72, -0.72), Vector3(0.07, 1.1, 0.07), _S.STEEL)
	_piece(pose, Vector3(0, 1.24, -0.72), Vector3(0.78, 0.26, 0.10), _S.DARK_STEEL, Basis(Vector3.RIGHT, -0.4))


func _draw_bag(pose: Transform3D) -> void:
	_piece(pose, Vector3(0, 2.5, 0), Vector3(0.04, 1.0, 0.04), _S.STEEL)
	_piece(pose, Vector3(0, 1.35, 0), Vector3(0.44, 1.3, 0.44), _S.RED, Basis.IDENTITY, _S.ROD)


func _draw_mats(pose: Transform3D) -> void:
	for i in 6:
		_piece(pose, Vector3(-1.0 + (i % 3) * 1.0, 0.045, -0.5 + (i / 3) * 1.0), Vector3(0.98, 0.03, 0.98), _S.BLUE if (i + i / 3) % 2 else _S.RED.darkened(0.1))
