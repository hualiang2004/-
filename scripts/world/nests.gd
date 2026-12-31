class_name Nests
extends Staging
## 丧尸巢穴的场地。站位写在这里，打法归玩法管，外形见 Hive。每处三副样子：巢穴活着、打掉以后、又过两天长出草。
## 放在每一格最后，用自己的骰子，前面那些东西的编号不变。

## 哪一格、原点离格子中心的 x、z、朝哪边（原点在门槛中间，+Z 朝门外）、打掉以后的旗子、长出草的旗子。
const ALL: Dictionary[String, Dictionary] = {
	# 洗车房，大门朝东对着马路。摆设在 CarWash。
	"wash": {"cell": Vector2i(3, 6), "at": Vector2(-12.0, 54.0), "yaw": 90.0, "quiet": "wash_quiet", "green": "wash_green",
		"points": {
			# x、z、脸朝哪边（0 朝门外，90 朝 +X，180 朝里）
			"nest": [[-0.4, -26.8, 0]],
			# 睡着的：第一间三只，第二间五只，最里面四只。doze 站着打盹，huddle 蹲在墙根。
			# 最后一项是哪一种：washer 洗车工，scrubber 滚刷人，wiper 擦车工。
			"doze": [[-3.9, -6.3, 70, "washer"], [3.8, -8.0, 200, "wiper"], [3.9, -10.2, -40, "wiper"], [2.2, -14.6, 10, "washer"], [-3.7, -20.4, 60, "washer"], [3.9, -24.4, -80, "wiper"]],
			"huddle": [[-4.1, -2.4, 90, "washer"], [4.2, -14.4, -90, "scrubber"], [-4.0, -15.0, 90, "scrubber"], [-1.3, -17.2, 0, "wiper"], [-4.1, -23.4, 90, "scrubber"], [-3.4, -25.9, 40, "washer"]],
			# 大门：门板关上时在哪儿，人在里外两边站哪儿够得着。
			"door": [[0.0, 0.0, 0]],
			"handle": [[1.3, 1.0, 180], [1.3, -1.0, 0]],
			# 慢慢走不碰着谁的路，从门口到巢穴跟前。
			"path": [[0.0, 2.0, 180], [-0.6, -2.0, 180], [-1.5, -6.0, 180], [-2.6, -9.0, 180], [-1.7, -12.2, 180], [-0.5, -14.4, 150], [1.2, -16.6, 150], [2.5, -18.0, 180], [1.6, -20.6, 200], [0.2, -23.0, 180]],
			# 倒油的地方、点火的地方。
			"pour": [[0.0, -23.6, 180]],
			"light": [[0.0, 3.6, 180]],
			# 平时在外面晃的、被引来的从哪儿来。
			"wander": [[6.0, 12.0, 0], [-10.0, 3.0, 0], [-13.0, -8.0, 0], [16.0, 14.0, 0], [-16.0, 16.0, 0], [9.0, -30.0, 0], [-9.0, -34.0, 0], [4.0, 26.0, 0]],
			"park": [[-13.0, -4.0, 0]],
		}},
}
## 心跳传多远、清静的地方有多大。
const HEARD := 25.0
const QUIET := 60.0
## 洗车房一间多深。
const ROOM := 9.0

## 已经打掉的巢穴在哪儿，World 换样子的时候记下来。
static var calm: Array[Vector3] = []

## 菌脉这会儿画活的还是死的。
var _dead := false


func _init(plan: ZonePlan) -> void:
	super(plan, 7300 + plan.index)


## 一处巢穴的原点，世界坐标，+Z 朝门外。
static func pose(id: String) -> Transform3D:
	var info := ALL[id]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(info["yaw"])), WorldMap.origin(WorldMap.index_of(info["cell"])) + Vector3(info["at"].x, 0, info["at"].y))


static func remember(flags: Dictionary[String, bool]) -> void:
	calm.clear()
	for id in ALL:
		if flags.has(ALL[id]["quiet"]):
			calm.append(points(id, "nest")[0].origin)


## 打掉的巢穴四周不再长丧尸，夜里也没有零散的摸过来。
static func is_calm(at: Vector3) -> bool:
	return calm.any(func(nest: Vector3) -> bool: return Vector2(at.x - nest.x, at.z - nest.z).length() < QUIET)


## 站位，世界坐标。返回的朝向里 +Z 是脸。
static func points(id: String, kind: String) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for spot: Array in ALL[id]["points"][kind]:
		result.append(pose(id) * Transform3D(Basis(Vector3.UP, deg_to_rad(spot[2])), Vector3(spot[0], 0, spot[1])))
	return result


## 原来摆在这块地上只管看的东西全收走，area 从格子中心算。能拆的由 _claim 挪走。
func _sweep(area: Rect2) -> void:
	var out := func(at: Vector3) -> bool: return not area.has_point(Vector2(at.x, at.z))
	_plan.details = _plan.details.filter(func(part: Array) -> bool: return out.call(part[0]))
	_plan.walls = _plan.walls.filter(func(block: ZonePlan.Block) -> bool: return out.call(block.box.get_center()))
	_plan.decor = _plan.decor.filter(func(block: ZonePlan.Block) -> bool: return out.call(block.box.get_center()))


## 跟 points 一个顺序，睡着的各是哪一种。
static func kinds(id: String, kind: String) -> Array[String]:
	var result: Array[String] = []
	for spot: Array in ALL[id]["points"][kind]:
		result.append(spot[3])
	return result


## 三副样子的开关：前两副换着穿，第三副是后来才添上的。work 画活的和死的都有的东西，按 _dead 分。
func _outfits(id: String, work: Callable, green: Callable) -> void:
	var outfit := ZonePlan.Outfit.new()
	outfit.flag = ALL[id]["quiet"]
	_plan.outfits.append(outfit)
	var dice := _random.state
	for dead: bool in [false, true]:
		# 骰子一样，菌脉才在同一个地方由黑变灰。
		_random.state = dice
		_dead = dead
		_dress(outfit.after if dead else outfit.before, work)
	var later := ZonePlan.Outfit.new()
	later.flag = ALL[id]["green"]
	_plan.outfits.append(later)
	_dress(later.after, green)


## 接下来摆的东西记到这一套里。
func _dress(into: ZonePlan.Dress, work: Callable) -> void:
	var details := _plan.details
	var walls := _plan.walls
	_plan.details = into.details
	_plan.walls = into.walls
	work.call()
	_plan.details = details
	_plan.walls = walls


# ---- 菌 ----

## 一条爬在地上的菌脉，从巢穴那头往外写。越往外越细，中间不时分岔。
func _vein(points: Array, from: float, to: float) -> void:
	var line := _curve(points)
	const STEP := 2.7
	var walked := 0.0
	var ahead := 0.0
	var many := 0
	var whole := 0.0
	for i in line.size() - 1:
		whole += line[i].distance_to(line[i + 1])
	for i in line.size() - 1:
		var long: float = line[i].distance_to(line[i + 1])
		while walked + long >= ahead and whole - ahead > 1.0:
			var at: Vector2 = line[i].lerp(line[i + 1], clampf((ahead - walked) / long, 0.0, 1.0))
			var far: Vector2 = line[mini(i + 2, line.size() - 1)]
			var way: Vector2 = far - at if far.distance_to(at) > 0.2 else line[i + 1] - line[i]
			var size := lerpf(from, to, ahead / whole)
			var last := whole - ahead < STEP * size + 1.0
			var title := "yard_vein_c" if last else ("yard_vein_b" if many % 3 == 1 else "yard_vein_a")
			# 模型沿 +X 往外爬，粗的一头在 -X。
			var turn := Transform3D(Basis(Vector3.UP, -way.angle() + _random.randf_range(-0.10, 0.10)).scaled(Vector3(1.0, 1.15, 1.0) * size), Vector3(at.x, 0.03, at.y) + Vector3(way.normalized().x, 0, way.normalized().y) * 1.35 * size)
			_model(title + ("_d" if _dead else ""), turn)
			ahead += STEP * size
			many += 1
		walked += long


## 菌脉底下的土是黑的，两副样子里都有。
func _stain(points: Array, wide: float) -> void:
	_ribbon(_curve(points), wide, Color(_SOOT, 0.40))
	_ribbon(_curve(points), wide * 0.45, Color(_SOOT, 0.45))


## 墙上的一片菌壳。out 是它从墙上往哪边鼓：0 朝 +X，90 朝里，180 朝 -X，-90 朝门外。
func _crust(at: Vector3, out: float, size: float, big := true) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(out)) * Basis(Vector3.RIGHT, _random.randf_range(-0.5, 0.5))
	_model(("yard_crust_b" if big else "yard_crust_a") + ("_d" if _dead else ""), Transform3D(turn.scaled(Vector3.ONE * size), at))
