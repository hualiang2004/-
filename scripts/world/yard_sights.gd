class_name YardSights
extends RaiderCamps
## 占矿的营地里的摆设。矿坑的高低在 Yard，站位在 RaiderCamps.ALL 的 yard。
## 坑里分三层：坑底是钻机和头目的帐篷，两层台阶上是柴油机、笼子和弩手，坑沿是大门和斜梯口。
## 清掉以后钻机停了，塌掉的石堆搬开，露出三处铜矿、三处硫磺矿，住进来的人在坑底摆摊种菜。

const HOME := "yard_home"
## 露出来的矿：[哪一种, x, 离地多高, z]，从坑中间算。
const VEINS: Array[Array] = [["vein_copper", -7.0, 0.0, -6.9], ["vein_copper", -3.9, 0.0, -7.0], ["vein_copper", 7.6, 0.0, -7.0],
	["vein_sulfur", 4.6, 2.6, 19.3], ["vein_sulfur", 8.0, 2.6, 19.4], ["vein_sulfur", 11.4, 2.6, 19.3]]
const _ORE := Color(0.24, 0.52, 0.46) ## 铜锈的绿
const _BRIM := Color(0.86, 0.74, 0.20) ## 硫磺的黄


func settle() -> void:
	if not Yard.touches(_plan.index):
		return
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var middle := Yard.MIDDLE - here
	var pit := Rect2(Yard.pit().position - here, Yard.pit().size)
	var drive := Rect2(middle + Vector2(Yard.RAMP.x - 1.0, -48.0), Vector2(12.0, 28.0))
	# 坑里原来的丧尸赶到外头，隔开站。
	var next := 0
	for foe in _plan.foes:
		var at := Vector2(foe.position.x, foe.position.z)
		if pit.grow(6.0).has_point(at) or drive.grow(4.0).has_point(at):
			at = Vector2(-44.0 + 9.0 * (next % 3), 56.0 - 12.0 * (next / 3))
			foe.position = Vector3(at.x, _plan.relief.at(at + here), at.y)
			next += 1
	for area: Rect2 in [pit, drive]:
		_claim(area, Vector2.ZERO)
	_reground()
	_plan.details = _plan.details.filter(func(part: Array) -> bool: return not pit.has_point(Vector2(part[0].x, part[0].z)))
	if WorldMap.cell(_plan.index) != ALL["yard"]["cell"]:
		return
	for i in 9:
		_plan.trodden.append(Vector3(middle.x + (i % 3 - 1) * 15.0, middle.y + 3.0 + (i / 3 - 1) * 14.0, 11.0))
	for i in 5:
		_plan.trodden.append(Vector3(middle.x - 14.0, middle.y - 14.0 - i * 6.0, 5.0))
	var outfit := ZonePlan.Outfit.new()
	outfit.flag = HOME
	_plan.outfits.append(outfit)
	_level(0.0)
	_both(outfit)
	_dress(outfit.before, _held)
	_dress(outfit.after, _homely)
	_plan._plot = Transform3D.IDENTITY


## 接下来的东西摆在离地 up 米的那一层，坐标还是从坑中间算。
func _level(up: float, yaw := 0.0, at := Vector2.ZERO) -> void:
	var middle := Yard.MIDDLE - Vector2(_plan.origin.x, _plan.origin.z)
	_plan._plot = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(middle.x + at.x, up, middle.y + at.y))


# ---- 两套里都有的 ----

func _both(outfit: ZonePlan.Outfit) -> void:
	for side: float in [-1.0, 1.0]:
		_ruts(side)
	_gateway()
	for stair in Yard.STAIRS:
		_stair(stair)
	_props_against_walls()
	_level(0.0, 180.0, Vector2(8.6, 10.6))
	_big_tent(Vector2.ZERO)
	_level(0.0)
	_covers()
	_rig()
	_crane()
	_put("gun_crate", Vector2(10.2, 11.6), -90)
	_put("toolbox", Vector2(-16.4, 10.8), 90)
	_put("log_pile", Vector2(-15.6, 13.0), 90)
	_level(Yard.LEDGES[0])
	_small_tent(Vector2(-15.0, 18.4), 180.0, _tarp)
	_small_tent(Vector2(-11.4, 18.2), 172.0, _S.DENIM)
	_put("backpack", Vector2(-8.9, 18.6), 20)
	_level(Yard.LEDGES[1])
	_put("pallet", Vector2(6.0, 24.6), 8)
	var first := _plan.spots.size()
	_level(3.9)
	_put("camp_gate", Vector2(-14.0, -25.0), 0)
	_level(0.0)
	for drum: Vector2 in [Vector2(-5.4, -5.0), Vector2(-1.6, 12.6), Vector2(8.2, -5.6)]:
		_put("blast_drum", drum)
	_level(Yard.LEDGES[0])
	_put("blast_drum", Vector2(15.6, -13.0))
	for i in range(first, _plan.spots.size()):
		outfit.only_before.append(_plan.spots[i].id)
	first = _plan.spots.size()
	for vein in VEINS:
		_level(vein[2])
		_put(vein[0], Vector2(vein[1], vein[3]), 40.0 * _plan.spots.size())
	for i in range(first, _plan.spots.size()):
		outfit.only_after.append(_plan.spots[i].id)
	_level(0.0)


## 坡道上两道车辙，跟着坡起伏。
func _ruts(side: float) -> void:
	var line := PackedVector3Array()
	var up := PackedVector3Array()
	for i in 34:
		var z := 5.0 - i * 1.5
		line.append(_plan._plot * Vector3(-14.0 + side * 0.95, Yard.drive(z) + _MARK, z))
		up.append(Vector3.UP)
	_plan.marks.append(Marks.Mark.new(line, up, 0.46, _deep(0.40, 0.5)))


## 坡道翻过坑沿的地方是大门，两边用铁皮堵到只剩一辆车宽。门柱子上横着一根工字钢。
func _gateway() -> void:
	_level(3.9)
	_fence(Vector2(-19.4, -25.0), Vector2(-16.5, -25.0))
	_fence(Vector2(-11.5, -25.0), Vector2(-8.6, -25.0))
	for x: float in [-16.45, -11.55]:
		_part(Vector3(x, 2.3, -25.0), Vector3(0.40, 4.6, 0.40), _S.RUST.darkened(0.2), _S.BOX)
		_part(Vector3(x, 0.35, -25.0), Vector3(0.70, 0.7, 0.70), _S.CONCRETE, _S.BOX)
		_wall(Vector3(x, 2.3, -25.0), Vector3(0.5, 4.6, 0.5), _S.RUST, false)
	_part(Vector3(-14.0, 4.72, -25.0), Vector3(6.4, 0.34, 0.36), _S.RUST)
	_part(Vector3(-14.0, 5.35, -25.0), Vector3(4.6, 0.95, 0.10), _S.STEEL.darkened(0.35))
	for x: float in [-15.8, -12.2]:
		_part(Vector3(x, 5.1, -25.0), Vector3(0.10, 0.7, 0.10), _S.DARK_STEEL)
	# 坡道两边的石壁用圆木撑着。
	for i in 5:
		var z := -20.0 + i * 4.0
		for x: float in [-19.2, -8.8]:
			var high := Yard.drive(z) - 3.9
			_part(Vector3(x, high + 1.0, z), Vector3(0.30, 2.0, 0.30), _S.DARK_WOOD.darkened(0.05 * (i % 2)), _S.ROD)
	_level(0.0)


## 一段斜梯：土坡上铺着木板，外沿立着架子和扶手，像工地上搭的脚手架。
func _stair(stair: Array) -> void:
	var a := Vector3((stair[0] + stair[1]) * 0.5, stair[3], stair[2])
	var b := Vector3(a.x, stair[5], stair[4])
	var long := a.distance_to(b)
	var tilt := rad_to_deg(asin((a.y - b.y) / long)) * signf(a.z - b.z)
	var count := 13
	for i in count:
		var at := a.lerp(b, (i + 0.5) / count)
		_part(at + Vector3(_random.randf_range(-0.06, 0.06), 0.06, 0), Vector3(2.1, 0.08, long / count - 0.06), _S.WOOD.darkened(_random.randf_range(0.0, 0.22)), _S.SLAB, Vector3(-tilt, 0, 0))
	for x: float in [-1.0, 1.0]:
		_beam(a + Vector3(x, 0.02, 0), b + Vector3(x, 0.02, 0), 0.14, _S.DARK_WOOD)
	# 外沿的架子从下一层立上来，横着两道扶手。
	for i in 5:
		var at := a.lerp(b, i / 4.0) + Vector3(-1.15, 0, 0)
		_part(Vector3(at.x, (stair[5] + at.y + 1.15) * 0.5, at.z), Vector3(0.09, at.y + 1.15 - stair[5], 0.09), _S.STEEL.darkened(0.15), _S.ROD)
	for y: float in [0.55, 1.05]:
		_beam(a + Vector3(-1.15, y, 0), b + Vector3(-1.15, y, 0), 0.07, _S.STEEL.darkened(0.1))
	_beam(Vector3(a.x - 1.15, stair[5], a.z), Vector3(a.x - 1.15, a.y, b.z), 0.06, _S.RUST)


## 石壁上撑着的木板和圆木，还有几堆碎石。
func _props_against_walls() -> void:
	for wall: Array in [[0.0, -8.6, [-2.4, 10.4]], [Yard.LEDGES[0], -14.6, [-4.8, 8.0, 14.0]], [0.0, 14.6, [-8.0, -4.2, 4.0]], [Yard.LEDGES[0], 20.6, [-6.6, 0.4]]]:
		_level(wall[0])
		for x: float in wall[2]:
			var toward: float = 1.0 if wall[1] < 0.0 else -1.0
			for i in 3:
				_part(Vector3(x + (i - 1) * 0.62, 1.15, wall[1] + toward * 0.42), Vector3(0.58, 2.3 + 0.16 * (i % 2), 0.09), _S.WOOD.darkened(0.12 + 0.07 * (i % 3)), _S.SLAB, Vector3(toward * -9.0, 0, 0))
			_beam(Vector3(x, 0.1, wall[1] + toward * 1.9), Vector3(x, 1.7, wall[1] + toward * 0.62), 0.16, _S.DARK_WOOD)
	_level(0.0)
	for heap: Array in [[-17.0, 0.0, 5.6], [13.2, 0.0, -6.8], [-9.0, 2.6, -13.0], [19.4, 2.6, 15.8], [-24.6, 2.6, 4.0], [12.0, 5.2, -18.4], [25.0, 5.2, 14.0]]:
		_level(heap[1])
		for i in 9:
			var way := Vector2.from_angle(i * 2.4) * sqrt(i) * 0.42
			var size := _random.randf_range(0.35, 0.85) * (1.0 - i * 0.05)
			_part(Vector3(heap[0] + way.x, size * 0.28, heap[2] + way.y), Vector3(size * 1.2, size, size), _S.ROCK.darkened(_random.randf_range(0.0, 0.2)), ["rock_a", "rock_b", "rock_c"][i % 3], Vector3(0, i * 50.0, 0))
	_level(0.0)


## 掩体：站位前面一步远，照站位写的朝向摆。
func _covers() -> void:
	var kinds: Array[int] = [0, 1, 2, 0, 1, 2, 0, 0, 1, 0, 2]
	for i in ALL["yard"]["points"]["cover"].size():
		var spot: Array = ALL["yard"]["points"]["cover"][i]
		var face := Vector2(sin(deg_to_rad(spot[3])), cos(deg_to_rad(spot[3])))
		var at := Vector2(spot[0], spot[2]) + face * 1.15
		var sideways := absf(face.x) > 0.5
		_level(spot[1])
		if kinds[i] == 1 and sideways:
			_crates(at, 6.0 * (i % 3 - 1))
		elif kinds[i] == 2:
			_tire_wall(at, 90.0 if sideways else 0.0)
		else:
			_sandbags(at, 90.0 if sideways else 0.0)
	_level(0.0)


## 钻机：底下压着一圈碎石，钻出来一个坑。
func _rig() -> void:
	var spot: Array = ALL["yard"]["points"]["rig"][0]
	var pose := _pose(Vector2(spot[0], spot[2]), spot[3])
	_model("yard_rig", pose)
	_wall(Vector3(spot[0], 1.0, spot[2]), Vector3(3.2, 2.0, 2.0), _S.YELLOW, false)
	var hole := pose * Vector3(1.05, 0, 0)
	_disc(Vector2(hole.x, hole.z), 1.3, _deep(0.5, 0.8))
	for i in 11:
		var way := Vector2.from_angle(TAU * i / 11.0) * _random.randf_range(0.9, 1.5)
		if way.x < 0.7:
			_part(Vector3(hole.x + way.x, 0.08, hole.z + way.y), Vector3(0.40, 0.28, 0.36) * _random.randf_range(0.7, 1.3), _S.ROCK.darkened(0.08 * (i % 3)), _S.BALL)


func _crane() -> void:
	var spot: Array = ALL["yard"]["points"]["crane"][0]
	_level(spot[1])
	_model("yard_ore_crane", _pose(Vector2(spot[0], spot[2]), spot[3]))
	_wall(Vector3(spot[0], 1.0, spot[2]), Vector3(0.8, 2.0, 0.8), _S.RUST, false)
	_level(0.0)


# ---- 占着时 ----

func _held() -> void:
	# 会动的几样先按静的摆着，玩法接上机关以后从这里拿走。
	var rig: Array = ALL["yard"]["points"]["rig"][0]
	_model("yard_rig_bit", _pose(Vector2(rig[0], rig[2]), rig[3]) * Transform3D(Basis.IDENTITY, Vector3(1.05, 2.9, 0)))
	var crane: Array = ALL["yard"]["points"]["crane"][0]
	_level(crane[1])
	_model("yard_ore_bucket", _pose(Vector2(crane[0], crane[2]), crane[3]) * Transform3D(Basis.IDENTITY, Vector3(3.0, 3.35, 0)))
	_diesel("yard_diesel")
	# 柴油机的电线拉到一根根灯杆上，机器停了灯就灭。
	_wires(_S.EYE_GLOW)
	for fire: Array in [[-10.4, 0.0, 4.2], [-0.6, 0.0, -5.2], [4.8, 0.0, 8.6], [14.0, 2.6, 18.6]]:
		_level(fire[1])
		_fire_drum(Vector2(fire[0], fire[2]))
	_level(3.9)
	for x: float in [-17.6, -10.4]:
		_fire_drum(Vector2(x, -27.0))
	_hand(Transform3D(Basis(Vector3.UP, PI), Vector3(-14.0, 5.35, -25.07)), 0.86, _CLAY)
	for x: float in [-16.45, -11.55]:
		_skull(Vector2(x, -25.4), 180.0, 1.2)
	for i in 3:
		_spike(Vector2(-19.0 + i * 0.95, -25.7), 0.0)
		_spike(Vector2(-11.0 + i * 0.95, -25.7), 0.0)
	_level(Yard.LEDGES[0])
	_cage(Vector2(9.0, -12.0))
	_bones(Vector2(6.4, -10.8), 0.9, 4)
	# 坑沿上两杆黑旗，老远看得见。
	_level(Yard.LEDGES[2])
	_pole(Vector2(-5.0, -24.0), 8.4, _FLAG, true)
	_pole(Vector2(30.6, 14.0), 7.6, _FLAG, true)
	# 还没露出来的矿：塌下来的石头和油布盖着。
	for i in VEINS.size():
		var vein: Array = VEINS[i]
		_level(vein[2])
		var at := Vector2(vein[1], vein[3])
		for j in 5:
			var way := Vector2.from_angle(j * 1.9 + i) * (0.0 if j == 0 else 0.75)
			var size := 1.35 if j == 0 else _random.randf_range(0.6, 0.95)
			_part(Vector3(at.x + way.x, size * 0.32, at.y + way.y), Vector3(size * 1.25, size, size * 1.1), _S.ROCK.darkened(0.06 * (j % 3)), ["rock_a", "rock_b", "rock_c"][(i + j) % 3], Vector3(0, j * 70.0 + i * 30.0, 0))
		for j in 4:
			var way := Vector2.from_angle(j * 1.6 + 0.4) * 0.62
			_part(Vector3(at.x + way.x, 0.55, at.y + way.y), Vector3(0.22, 0.20, 0.20), _ORE if i < 3 else _BRIM, _S.BALL)
		_wall(Vector3(at.x, 0.6, at.y), Vector3(1.9, 1.2, 1.6), _S.ROCK, false)
	# 装好的矿袋码在坡道底下，等着拉走。
	_level(0.0)
	for i in 8:
		_part(Vector3(-17.1 + 0.78 * (i % 2), 0.20 + 0.34 * (i / 4), -0.6 + 0.95 * (i / 2 % 2)), Vector3(0.70, 0.40, 0.90), _S.INTERIOR.darkened(0.05 * (i % 3)), _S.BALL, Vector3(0, i * 13.0, 0))
	_wall(Vector3(-16.7, 0.4, -0.1), Vector3(1.6, 0.8, 1.9), _S.SAND, false)


func _diesel(title: String) -> void:
	var spot: Array = ALL["yard"]["points"]["diesel"][0]
	_level(spot[1])
	_model(title, _pose(Vector2(spot[0], spot[2]), spot[3]))
	_wall(Vector3(spot[0], 0.75, spot[2]), Vector3(2.0, 1.5, 1.1), _S.RUST, false)
	_part(Vector3(spot[0] - 1.9, 0.45, spot[2] + 0.2), Vector3(0.6, 0.9, 0.6), _S.RED.darkened(0.2), _S.ROD)
	_level(0.0)


## 灯杆：[x, 离地多高, z]，电线从柴油机拉过去。
func _wires(glow: Color) -> void:
	_level(0.0)
	var last := Vector3(-2.6, 4.4, 17.8)
	for lamp: Array in [[-9.0, 0.0, 13.2], [-9.4, 0.0, 1.0], [0.0, 0.0, -7.4], [10.6, 0.0, -1.6], [19.4, 2.6, 11.2]]:
		var top := Vector3(lamp[0], lamp[1] + 4.0, lamp[2])
		_part(Vector3(lamp[0], lamp[1] + 2.0, lamp[2]), Vector3(0.14, 4.0, 0.14), _S.DARK_WOOD, _S.ROD)
		_part(top + Vector3(0, -0.10, 0), Vector3(0.56, 0.22, 0.56), _S.DARK_STEEL, _S.CONE)
		_part(top + Vector3(0, -0.30, 0), Vector3(0.24, 0.26, 0.24), glow, _S.BALL)
		_wall(Vector3(lamp[0], lamp[1] + 1.4, lamp[2]), Vector3(0.24, 2.8, 0.24), _S.DARK_WOOD, false)
		var sag := (last + top) * 0.5 - Vector3(0, last.distance_to(top) * 0.07, 0)
		_beam(last, sag, 0.035, _S.BLACK)
		_beam(sag, top, 0.035, _S.BLACK)
		last = top


# ---- 住了人以后 ----

func _homely() -> void:
	_diesel("yard_diesel")
	_wires(_S.WARM_GLOW)
	_level(3.9)
	# 门板卸下来靠在石壁上，横梁上刷了房子的记号。
	for side: float in [-1.0, 1.0]:
		for i in 3:
			_part(Vector3(-14.0 + side * 4.75, 1.05, -23.6 + i * 0.74), Vector3(0.07, 1.9, 0.70), [_S.RUST, _S.STEEL.darkened(0.15), _S.RUST.darkened(0.06)][i], _S.SLAB, Vector3(0, 0, side * 8.0))
	_home_mark(Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.62), Vector3(-14.0, 5.35, -25.08)))
	for x: float in [-17.0, -11.0]:
		_lamp(Vector2(x, -26.4))
	for i in 5:
		_rag(Vector3(-16.0 + i, 4.5, -25.2), 0.8 + 0.2 * (i % 2), _CHEER if i % 3 != 2 else _S.WHITE)
	_level(Yard.LEDGES[2])
	_pole(Vector2(-5.0, -24.0), 8.4, _CHEER, false)
	_pole(Vector2(30.6, 14.0), 7.6, _CHEER, false)
	_level(0.0)
	_lights(Vector3(-9.0, 4.0, 13.2), Vector3(-9.4, 4.0, 1.0))
	_lights(Vector3(-9.0, 4.0, 13.2), Vector3(7.7, 3.2, 10.6))
	_lights(Vector3(0.0, 4.0, -7.4), Vector3(10.6, 4.0, -1.6))
	# 换铜的摊子朝着坡道。
	_stall(Vector2(-3.4, 8.4))
	for i in 6:
		_part(Vector3(-5.2 + (i % 3) * 0.42, 0.22 + 0.34 * (i / 3), 10.4), Vector3(0.40, 0.34, 0.36), _ORE.lightened(0.06 * (i % 3)), ["rock_a", "rock_b", "rock_c"][i % 3])
	# 菜畦开在向阳的那一角。
	for row in 2:
		var z := -4.4 + row * 1.5
		_part(Vector3(11.0, 0.14, z), Vector3(4.2, 0.28, 0.9), Color(0.30, 0.21, 0.15), _S.BOX)
		_part(Vector3(11.0, 0.16, z + 0.5), Vector3(4.4, 0.30, 0.10), _S.WOOD)
		for i in 6:
			_part(Vector3(9.3 + i * 0.68, 0.42, z), Vector3(0.40, 0.34, 0.40), _S.LEAF.lightened(0.05 * (i % 3)), _S.BALL)
	# 一辆装矿石的手推车，晾着的衣服。
	_part(Vector3(1.8, 0.62, -6.4), Vector3(1.7, 0.5, 1.0), _S.RUST.darkened(0.1), _S.BOX)
	for side: float in [-0.55, 0.55]:
		_part(Vector3(1.8, 0.34, -6.4 + side), Vector3(0.68, 0.10, 0.68), _S.BLACK, _S.ROD, Vector3(90, 0, 0))
	for i in 5:
		_part(Vector3(1.3 + i * 0.26, 0.95, -6.5 + 0.2 * (i % 2)), Vector3(0.42, 0.34, 0.40), _S.ROCK if i % 2 == 0 else _ORE, _S.BALL)
	_wall(Vector3(1.8, 0.5, -6.4), Vector3(1.8, 1.0, 1.2), _S.RUST, false)
	_level(Yard.LEDGES[0])
	for x: float in [6.4, 11.4]:
		_part(Vector3(x, 1.0, -12.0), Vector3(0.09, 2.0, 0.09), _S.DARK_WOOD, _S.ROD)
	_beam(Vector3(6.4, 1.95, -12.0), Vector3(11.4, 1.95, -12.0), 0.02, _S.CREAM)
	for i in 5:
		_part(Vector3(7.1 + i * 0.85, 1.6, -12.0), Vector3(0.56, 0.68, 0.03), [_S.CLOTH, _S.CREAM, _S.DENIM, _CHEER, _S.WHITE][i], _S.SLAB, Vector3(0, 0, 3 - i * 2))
	_level(0.0)
