class_name JobSites
extends RaiderCamps
## 据点派的活要用的地方：伐木站西北边的瞭望架、背包和鞋，去农场路上的路障，收费站门口打架用的油桶和轮胎。
## 只在接了那件活以后才摆出来（旗子见 Jobs.flag），平时一样都没有。规则在 Jobs，场上怎么演在 errands.gd。
## 这是玩法先搭的样子，地图可以随便重搭，SPOTS 里的站位名留着就行。永远放在每一格最后，编号不变。

## 哪一格、原点离格子中心的 x、z。
const SITES: Dictionary[String, Dictionary] = {
	"boy": {"cell": Vector2i(5, 4), "at": Vector2(-38.0, -53.0)},
	"patient": {"cell": Vector2i(5, 2), "at": Vector2(0.0, 46.0)},
	"raid": {"cell": Vector2i(5, 5), "at": Vector2(0.0, 1.0)},
}
## 站位：x、离地多高、z、脸朝哪边，写法同 RaiderCamps.ALL。
const SPOTS: Dictionary[String, Dictionary] = {
	"boy": {
		"perch": [[0.0, 3.3, 0.0, 60]],
		"foot": [[2.6, 0.0, 1.6, 60]],
		"foes": [[2.8, 0.0, 0.6, -90], [-2.6, 0.0, 1.6, 90], [0.6, 0.0, 3.0, 180], [-0.8, 0.0, -2.8, 0], [2.4, 0.0, -2.4, -45], [4.4, 0.0, 3.4, -90]],
		"pack": [[32.0, 0.0, 30.0, 0]],
		"shoe": [[18.0, 0.0, 16.0, 0]],
	},
	"block": {
		"boss": [[0.0, 0.0, 0.0, 0]],
		"guard": [[-4.2, 0.0, 1.8, 0], [2.2, 0.0, -1.0, 0]],
		"bow": [[7.6, 0.0, -0.4, 0]],
		"cover": [[-3.6, 0.0, -4.4, 0], [-3.6, 0.0, 0.8, 180], [7.6, 0.0, -0.4, 0], [-9.0, 0.0, -2.7, 0], [7.6, 0.0, 2.6, 180]],
		"flank": [[-10.0, 0.0, 6.0, 0], [11.0, 0.0, 6.0, 0], [-10.0, 0.0, -8.0, 0], [11.0, 0.0, -8.0, 0]],
		"wander": [[-34.0, 0.0, -10.0, 0], [38.0, 0.0, 12.0, 0], [-8.0, 0.0, -44.0, 0]],
	},
	"raid": {
		"boss": [[-7.0, 0.0, 0.0, 90]],
		"first": [[1.4, 0.0, -54.0, 0], [-1.6, 0.0, -56.0, 0], [2.6, 0.0, -60.0, 0]],
		"second": [[1.4, 0.0, 54.0, 180], [-1.6, 0.0, 56.0, 180], [2.6, 0.0, 60.0, 180], [-0.4, 0.0, 62.0, 180]],
		"cover": [[5.2, 0.0, -15.4, 0], [6.6, 0.0, 16.4, 180], [-6.0, 0.0, -17.4, 0], [-6.0, 0.0, 19.4, 180]],
		"flank": [[6.6, 0.0, -8.0, 0], [6.6, 0.0, 9.0, 0]],
		"door": [[-6.1, 0.0, -2.4, -90], [-6.1, 0.0, 2.4, -90], [-6.1, 0.0, 0.0, -90]],
		"wander": [[8.0, 0.0, -62.0, 0], [8.0, 0.0, 64.0, 0]],
	},
}

## 绕开路障的土路，世界坐标：路障前头七十米往东下马路，过了路口再上来，离路障一直有四十米以上。一直都在。
const TRACK: Array[Vector2] = [Vector2(360, -336), Vector2(370, -344), Vector2(384, -352), Vector2(398, -366), Vector2(407, -384), Vector2(411, -404),
	Vector2(411, -424), Vector2(403, -438), Vector2(388, -447), Vector2(366, -450)]
const TRACK_WIDE := 6.0
## 瞭望架朝马路那一面的两排树：离架子多远、从多少度种到多少度（正对马路是 0，往南是正）、隔几米一棵、什么树。
const SCREEN: Array[Array] = [[9.0, -56.0, 72.0, 2.6, "pine"], [12.2, -54.0, 74.0, 2.9, "tree"]]

## 有活时招手的人站在哪儿，脸朝马路。灯立在旁边。
static var WAVERS: Dictionary[String, Transform3D] = {
	"toll": Transform3D(Basis(Vector3.UP, PI * 0.5), RaiderCamps.points("toll", "gate")[0].origin + Vector3(1.3, 0, 8.6)),
	"stilts": MireSights.stilts("resident")[0],
}


func _init(plan: ZonePlan) -> void:
	super(plan)
	_random.seed = 8300 + plan.index


## 站位，世界坐标。来抢的人和路障的编号是 Raiders.CREWS 里的 raid、block。
static func points(id: String, kind: String) -> Array[Transform3D]:
	var site := SITES["patient" if id == "block" else id]
	var from := WorldMap.origin(WorldMap.index_of(site["cell"])) + Vector3(site["at"].x, 0, site["at"].y)
	var result: Array[Transform3D] = []
	for spot: Array in SPOTS[id][kind]:
		result.append(Transform3D(Basis(Vector3.UP, deg_to_rad(spot[3])), from + Vector3(spot[0], spot[1], spot[2])))
	return result


## 营地门口，标地点用。
static func gate(camp: String) -> Vector3:
	return RaiderCamps.points(camp, "gate")[0].origin + Vector3(1.6, 0, 6.0) if RaiderCamps.ALL.has(camp) else MireSights.stilts("boss")[0].origin


func settle() -> void:
	_track()
	for id in SITES:
		var site := SITES[id]
		if WorldMap.cell(_plan.index) != site["cell"]:
			continue
		_plan._plot = _pose(site["at"], 0.0)
		var outfit := ZonePlan.Outfit.new()
		outfit.flag = Jobs.flag(id)
		_plan.outfits.append(outfit)
		var first := _plan.spots.size()
		match id:
			"boy":
				_claim(Rect2(site["at"] - Vector2(5, 5), Vector2(10, 10)), Vector2(-20.0, -14.0))
				# 草太高会盖住地上的东西，背包和鞋那儿踩秃一小块。
				for kind: String in ["pack", "shoe"]:
					var spot: Array = SPOTS["boy"][kind][0]
					_plan.trodden.append(Vector3(site["at"].x + spot[0], site["at"].y + spot[2], 1.8))
				_screen()
				first = _plan.spots.size()
				_dress(outfit.after, _boy)
			"patient":
				_claim(Rect2(site["at"] - Vector2(12, 7), Vector2(24, 13)), Vector2(-30.0, 10.0))
				first = _plan.spots.size()
				_dress(outfit.after, _block)
			"raid":
				_dress(outfit.after, _raid)
		for i in range(first, _plan.spots.size()):
			outfit.only_after.append(_plan.spots[i].id)
		_plan._plot = Transform3D.IDENTITY


## 把架子挡起来，在马路上看不见台上的人，要走进树林里。树一直都在，那儿本来就有一棵的不再种。
func _screen() -> void:
	for row: Array in SCREEN:
		var step := rad_to_deg(row[3] / row[0])
		var turn: float = row[1]
		while turn <= row[2]:
			var at: Vector2 = Vector2.from_angle(deg_to_rad(turn)) * float(row[0])
			var here := at + Vector2(_plan._plot.origin.x, _plan._plot.origin.z)
			if not _plan.spots.any(func(spot: ZonePlan.Spot) -> bool: return Vector2(spot.position.x, spot.position.z).distance_to(here) < 1.6):
				_put(row[4], at, turn * 7.0)
			turn += step


## 土路经过这一格的一段：树和石头挪开，草踩秃，压出两道车辙。
func _track() -> void:
	var here: Array = _curve(TRACK).map(func(at: Vector2) -> Vector2: return at - Vector2(_plan.origin.x, _plan.origin.z)) \
		.filter(func(at: Vector2) -> bool: return absf(at.x) < WorldMap.CELL.x * 0.5 + 1.0 and absf(at.y) < WorldMap.CELL.y * 0.5 + 1.0)
	if here.size() < 2:
		return
	var areas: Array[Rect2] = []
	for i in range(0, here.size(), 4):
		areas.append(Rect2(here[i] - Vector2.ONE * (TRACK_WIDE * 0.5 + 0.8), Vector2.ONE * (TRACK_WIDE + 1.6)))
	# 先全部划出来，挪开的东西才不会落到路的另一段上。
	_plan._clear.append_array(areas)
	for area in areas:
		_claim(area, Vector2(-24.0, 0.0))
	for i in range(0, here.size(), 2):
		_plan.trodden.append(Vector3(here[i].x, here[i].y, TRACK_WIDE * 0.5))
	for lane: Array in [[0.0, TRACK_WIDE, _deep(0.10, 0.75)], [-1.0, 0.7, _deep(0.34, 0.8)], [1.0, 0.7, _deep(0.34, 0.8)]]:
		var line := PackedVector3Array()
		var up := PackedVector3Array()
		for i in here.size():
			var way: Vector2 = here[mini(i + 1, here.size() - 1)] - here[maxi(i - 1, 0)]
			var at: Vector2 = here[i] + way.normalized().orthogonal() * float(lane[0])
			line.append(Vector3(at.x, _plan.relief.at(at + Vector2(_plan.origin.x, _plan.origin.z)) + _MARK, at.y))
			up.append(Vector3.UP)
		_plan.marks.append(Marks.Mark.new(line, up, lane[1], lane[2]))


## 猎人搭的瞭望架，梯子断了，台上一只铁桶。背包和鞋都朝着架子的方向倒着。
func _boy() -> void:
	const UP := 3.2
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(Vector3(x * 1.5, 0, z * 1.5), Vector3(x * 1.1, UP + 1.0, z * 1.1), 0.20, _S.DARK_WOOD)
			_wall(Vector3(x * 1.45, 1.2, z * 1.45), Vector3(0.35, 2.4, 0.35), _S.DARK_WOOD, false)
	for i in 6:
		_part(Vector3(-1.2 + i * 0.48, UP, 0), Vector3(0.44, 0.10, 2.7), _S.WOOD.darkened(0.06 * (i % 3)))
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(side * 1.1, UP + 0.85, -1.1), Vector3(side * 1.1, UP + 0.85, 1.1), 0.09, _S.WOOD)
		_beam(Vector3(-1.45, 0.4, side * 1.45), Vector3(1.2, UP - 0.3, side * 1.15), 0.10, _S.WOOD)
	# 桶搁在台边，敲得到。
	_model("barrel", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.8), Vector3(0.72, UP + 0.05, 0.70)))
	for i in 3:
		_part(Vector3(1.75, 0.5 + i * 0.42, 0.0), Vector3(0.06, 0.06, 0.7), _S.WOOD, _S.SLAB, Vector3(8 * i, 0, 0))
	var pack: Array = SPOTS["boy"]["pack"][0]
	var shoe: Array = SPOTS["boy"]["shoe"][0]
	var way := rad_to_deg(atan2(-float(pack[0]), -float(pack[2])))
	var lying := _pose(Vector2(pack[0], pack[2]), way)
	_piece(lying, Vector3(0, 0.17, 0), Vector3(0.44, 0.30, 0.56), _S.ORANGE, Basis(Vector3.RIGHT, 0.12), _S.SOFT)
	_piece(lying, Vector3(0, 0.30, 0.10), Vector3(0.32, 0.10, 0.30), _S.CREAM, Basis.IDENTITY, _S.SOFT)
	for side: float in [-0.12, 0.12]:
		_piece(lying, Vector3(side, 0.06, 0.48), Vector3(0.05, 0.03, 0.44), _S.DARK_WOOD)
	# 散出来的柴，一根接一根指过去。
	for i in 4:
		_piece(lying, Vector3(0.10 * (i % 2) - 0.05, 0.05, 0.95 + i * 0.75), Vector3(0.09, 0.08, 0.62), _S.WOOD.darkened(0.05 * i), Basis(Vector3.UP, 0.10 * (i % 2)))
	var lost := _pose(Vector2(shoe[0], shoe[2]), way)
	_piece(lost, Vector3(0, 0.06, 0), Vector3(0.13, 0.10, 0.32), _S.RED, Basis.IDENTITY, _S.SOFT)
	_piece(lost, Vector3(0, 0.14, -0.08), Vector3(0.12, 0.12, 0.15), _S.RED.darkened(0.2), Basis.IDENTITY, _S.SOFT)
	_piece(lost, Vector3(0, 0.02, 0), Vector3(0.14, 0.04, 0.34), _S.WHITE)


## 横在路上的路障：西边半条路用烧过的车堵死，东边留个口子。
func _block() -> void:
	_burnt_car("sedan", Vector2(-3.7, -1.6), 84.0)
	_sandbags(Vector2(7.6, 0.9), 0.0)
	_crates(Vector2(-9.0, -1.0), 8.0)
	_fire_drum(Vector2(5.2, 1.6))
	_part(Vector3(5.2, 0.46, -2.4), Vector3(0.60, 0.92, 0.60), _S.RUST, _S.ROD)
	_wall(Vector3(5.2, 0.5, -2.4), Vector3(0.7, 1.0, 0.7), _S.RUST, false)
	_put("blast_drum", Vector2(-7.0, 1.2))
	_put("blast_drum", Vector2(6.0, -3.6))


## 守大门：住户从里头搬出来两只油桶、几摞轮胎。
func _raid() -> void:
	_tire_wall(Vector2(5.6, -14.2), 0.0)
	_tire_wall(Vector2(6.6, 15.2), 0.0)
	for z: float in [-16.2, 18.2]:
		_tire_wall(Vector2(-6.0, z), 0.0)
	# 就在门前，一只够得着两个砸门的位置；两只隔开三米多，炸了一只不会带着另一只。
	for z: float in [-1.6, 1.6]:
		_put("blast_drum", Vector2(-4.2, z))
