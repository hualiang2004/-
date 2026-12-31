class_name CarWash
extends Nests
## 洗车房：三间连着的洗车棚，大门朝马路，里面全黑。隔墙上砸开的豁口左右错开，站在门口看不见巢穴。
## 坐标从门槛中间算，+Z 朝门外（东），+X 朝北，往里是 -Z。

const _HALF := 4.8
const _BAY := 9.0
const _TALL := 3.6
const _TIN := 1.35 ## 拱顶比墙高多少
const DOOR := Vector2(1.8, 2.5)
## 隔墙上的豁口，从哪儿到哪儿。
const _HOLES: Array[Vector2] = [Vector2(-3.7, -1.6), Vector2(1.5, 3.6)]
const _WALL_TONE := Color(0.56, 0.53, 0.47)
const _BAND := Color(0.24, 0.38, 0.38)
const _STRIPE := Color(0.58, 0.29, 0.19)
const _TILED := Color(0.50, 0.56, 0.52)
const _GRIME := Color(0.21, 0.20, 0.17)
## 屋顶的铁皮：锈成差不多的深褐，偶尔一张新一点。
static var _TINS: Array[Color] = [_S.RUST.darkened(0.32), _S.RUST.darkened(0.42), _S.STEEL.darkened(0.48), _S.RUST.darkened(0.36), _S.RUST.darkened(0.50), _S.RUST.darkened(0.28), _S.STEEL.darkened(0.55)]
const _BRISTLES: Array[Color] = [Color(0.16, 0.29, 0.44), Color(0.55, 0.20, 0.15)]
## 从门里爬出去的几条菌脉，都从门口写起。
const _OUTSIDE: Array[Array] = [
	[Vector2(0.4, 0.6), Vector2(1.8, 4.6), Vector2(6.0, 8.0), Vector2(17.0, 8.2), Vector2(30.0, 9.0), Vector2(43.0, 7.6)],
	[Vector2(-0.3, 0.6), Vector2(0.4, 9.0), Vector2(-2.0, 20.0), Vector2(3.0, 31.0), Vector2(0.0, 42.0)],
	[Vector2(-0.5, 0.6), Vector2(-3.0, 5.0), Vector2(-9.0, 8.0), Vector2(-19.0, 8.4)]]
## 从墙脚的裂缝里爬出去的。
const _CRACKS: Array[Array] = [
	[Vector2(5.0, -20.0), Vector2(8.2, -24.0), Vector2(10.0, -33.0), Vector2(18.0, -43.0)],
	[Vector2(-5.0, -24.0), Vector2(-8.0, -29.0), Vector2(-10.0, -38.0), Vector2(-7.0, -45.0)]]
const _INSIDE: Array[Array] = [
	[Vector2(-0.2, -25.0), Vector2(1.4, -21.4), Vector2(2.5, -18.0), Vector2(1.4, -15.6), Vector2(-1.4, -12.2), Vector2(-2.6, -9.0), Vector2(-1.8, -5.0), Vector2(0.0, 0.2)],
	[Vector2(-1.4, -25.2), Vector2(-3.4, -22.0), Vector2(-4.2, -18.8)],
	[Vector2(0.8, -25.2), Vector2(3.0, -23.0), Vector2(4.2, -19.4)]]


func settle() -> void:
	var info := ALL["wash"]
	if WorldMap.cell(_plan.index) != info["cell"]:
		return
	const SPACE := Rect2(-41.0, 46.0, 39.0, 27.0)
	_claim(SPACE, Vector2(46.0, 0.0))
	_sweep(SPACE)
	for bare: Vector3 in [Vector3(-7, 54, 7), Vector3(-6, 62, 5), Vector3(-14, 66, 8), Vector3(-22, 66, 8), Vector3(-6, 48, 4)]:
		_plan.trodden.append(bare)
	_plan._plot = _pose(info["at"], info["yaw"])
	_shell()
	for i in 3:
		_arch(-_BAY * (i + 0.5), i)
	_front()
	_forecourt()
	_lot()
	for line in _OUTSIDE:
		_stain(line, 1.5)
	for line in _CRACKS:
		_stain(line, 1.2)
	# 屋里的零碎走近才画。
	var kept := _plan.details.size()
	_floor_inside()
	_washing_line(-7.4, 2.75)
	_washing_line(-21.6, 2.8)
	_wet_sign(Vector2(-1.7, -1.7), 25.0)
	_wet_sign(Vector2(0.3, -9.9), 140.0, true)
	_first()
	_second()
	_third()
	var inside := ZonePlan.Inside.new()
	inside.parts = _plan.details.slice(kept)
	_plan.details.resize(kept)
	_plan.insides.append(inside)
	for item: Array in [["toolbox", Vector2(-4.2, -4.3), 90], ["barrel", Vector2(4.1, -16.9), 0], ["cabinet", Vector2(4.25, -21.0), -90]]:
		var before := _plan.spots.size()
		_put(item[0], item[1], item[2])
		if _plan.spots.size() > before:
			_plan.spots[-1].indoor = true
	_outfits("wash", _growth, _overgrown)
	_plan._plot = Transform3D.IDENTITY


# ---- 房子 ----

func _shell() -> void:
	_plan._floor(Rect2(-_HALF, -_BAY * 3.0, _HALF * 2.0, _BAY * 3.0), _S.CONCRETE.darkened(0.35))
	for side: float in [-1.0, 1.0]:
		_side(side)
	_slab(Vector2(-_HALF, -_BAY * 3.0), Vector2(_HALF, -_BAY * 3.0))
	_slab(Vector2(-_HALF, 0), Vector2(-DOOR.x * 0.5, 0))
	_slab(Vector2(DOOR.x * 0.5, 0), Vector2(_HALF, 0))
	_part(Vector3(0, (DOOR.y + _TALL) * 0.5, 0), Vector3(DOOR.x, _TALL - DOOR.y, 0.28), _WALL_TONE)
	for i in 2:
		var z := -_BAY * (i + 1)
		var hole := _HOLES[i]
		_slab(Vector2(-_HALF, z), Vector2(hole.x, z))
		_slab(Vector2(hole.y, z), Vector2(_HALF, z))
		_part(Vector3((hole.x + hole.y) * 0.5, 2.95, z), Vector3(hole.y - hole.x, 1.3, 0.28), _WALL_TONE)
		# 砸开的边：参差的砖头、翘出来的钢筋、墙脚一堆渣。
		for edge: float in [hole.x, hole.y]:
			var out := 1.0 if edge == hole.x else -1.0
			for j in 6:
				_part(Vector3(edge + out * _random.randf_range(-0.02, 0.10), 0.22 + j * 0.42, z), Vector3(_random.randf_range(0.18, 0.40), 0.36, 0.34), [_S.PALE_BRICK, _WALL_TONE.darkened(0.2)][j % 2], _S.SLAB, Vector3(0, 0, _random.randf_range(-9, 9)))
			_beam(Vector3(edge, 1.9, z), Vector3(edge + out * 0.36, 1.72, z + 0.2), 0.035, _S.RUST)
		for j in 9:
			var at := Vector3((hole.x if j % 2 == 0 else hole.y) + _random.randf_range(-0.25, 0.25), 0.08, z + _random.randf_range(-0.8, 0.8))
			_part(at, Vector3(0.30, 0.16, 0.22) * _random.randf_range(0.6, 1.2), _S.PALE_BRICK.darkened(0.15 * (j % 2)), _S.SLAB, Vector3(0, _random.randf() * 180.0, _random.randf_range(-12, 12)))


## 一截墙。外面一道褪了色的蓝绿漆加一条橙线，里面贴到一人高的瓷砖由 _tiles 贴。
func _slab(from: Vector2, to: Vector2) -> void:
	var long := from.distance_to(to)
	var middle := (from + to) * 0.5
	var along := absf(to.x - from.x) > absf(to.y - from.y)
	_wall(Vector3(middle.x, _TALL * 0.5, middle.y), Vector3(long, _TALL, 0.28) if along else Vector3(0.28, _TALL, long), _WALL_TONE)
	_plan.walls[-1].shape = _S.SLAB # 倒了角的边在黑屋里会亮成一道线


## 长的那两面墙：高窗、壁柱、漆，墙根返潮发黑。
func _side(side: float) -> void:
	var x := side * _HALF
	_slab(Vector2(x, -_BAY * 3.0), Vector2(x, 0))
	var out := side * 0.17
	_part(Vector3(x + out, 0.62, -_BAY * 1.5), Vector3(0.05, 1.0, _BAY * 3.0 - 0.3), _BAND.darkened(0.12))
	_part(Vector3(x + out, 1.24, -_BAY * 1.5), Vector3(0.06, 0.20, _BAY * 3.0 - 0.3), _STRIPE)
	_part(Vector3(x + out, 0.12, -_BAY * 1.5), Vector3(0.08, 0.26, _BAY * 3.0), _GRIME)
	for i in 4:
		_part(Vector3(x + side * 0.20, _TALL * 0.5, -_BAY * i), Vector3(0.24, _TALL + 0.1, 0.46), _S.CONCRETE.darkened(0.12))
	for i in 3:
		var z := -_BAY * (i + 0.5)
		# 高处一排玻璃砖，里外都糊着黑。
		for face: float in [0.15, -0.15]:
			_part(Vector3(x + side * face, 2.72, z), Vector3(0.06, 0.92, 5.4), _S.DARK_STEEL)
			for j in 9:
				for k in 2:
					if (j * 5 + k * 3 + i) % 7 != 0:
						_part(Vector3(x + side * (face + signf(face) * 0.03), 2.51 + k * 0.42, z - 2.36 + j * 0.59), Vector3(0.05, 0.38, 0.54), _S.GLASS.darkened(0.25 + 0.12 * ((j + k) % 3)))
		# 漆一块块掉了，锈水从窗台往下淌。
		for j in 5:
			var at := z + _random.randf_range(-4.0, 4.0)
			_part(Vector3(x + side * 0.205, _random.randf_range(0.4, 1.0), at), Vector3(0.02, _random.randf_range(0.2, 0.6), _random.randf_range(0.3, 1.1)), _WALL_TONE.darkened(0.12), _S.SLAB)
			var fall := _random.randf_range(0.5, 1.2)
			_part(Vector3(x + side * 0.155, 2.24 - fall * 0.5, z - 2.4 + j * 1.2), Vector3(0.02, fall, _random.randf_range(0.06, 0.18)), _S.RUST.darkened(0.2))


## 一间一个波纹铁的拱顶。人走进去时留着当天花板。
func _arch(z: float, which: int) -> void:
	const PANELS := 7
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.closed = true
	roof.dark = true
	roof.ceiling = _TALL
	roof.box = AABB(Vector3(-_HALF - 0.1, _TALL - 0.1, z - _BAY * 0.5), Vector3(_HALF * 2.0 + 0.2, _TIN + 0.3, _BAY))
	var wide := _HALF * 2.0 + 0.9
	var half := _BAY * 0.5
	for i in PANELS:
		var a := PI * i / PANELS
		var b := PI * (i + 1) / PANELS
		var from := Vector2(-cos(a) * half, sin(a) * _TIN)
		var to := Vector2(-cos(b) * half, sin(b) * _TIN)
		var turn := Basis(Vector3.RIGHT, -atan2(to.y - from.y, to.x - from.x))
		var at := Vector3(0, _TALL + (from.y + to.y) * 0.5, z + (from.x + to.x) * 0.5)
		for j in 6:
			var sheet := Vector3((j - 2.5) * wide / 6.0, 0.03 * ((i + j) % 2), 0)
			var tone: Color = _TINS[(i * 5 + j * 3 + which * 2) % _TINS.size()]
			roof.parts.append([at + sheet, Vector3(wide / 6.0 + 0.05, 0.06, from.distance_to(to) + 0.10), tone, _S.SLAB, turn])
		if i > 0:
			roof.parts.append([Vector3(0, _TALL + from.y - 0.10, z + from.x), Vector3(_HALF * 2.0, 0.12, 0.12), _S.DARK_STEEL, _S.SLAB])
	# 两头的月牙墙，一层层收上去。
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var y := (i + 0.5) / 5.0
			roof.parts.append([Vector3(side * _HALF, _TALL + y * _TIN, z), Vector3(0.24, _TIN / 5.0 + 0.02, sqrt(1.0 - y * y) * _BAY - 0.1), _WALL_TONE.darkened(0.06 * (i % 2)), _S.SLAB])
	for x: float in [-2.4, 2.4]:
		roof.parts.append([Vector3(x, _TALL - 0.06, z), Vector3(0.10, 0.12, _BAY - 0.3), _S.DARK_STEEL, _S.SLAB])
	# 顶上歪着的排风帽。
	roof.parts.append([Vector3(-2.2 + which * 1.7, _TALL + _TIN + 0.35, z), Vector3(0.7, 0.8, 0.7), _S.STEEL.darkened(0.3), _S.ROD, Basis(Vector3.BACK, 0.12)])
	roof.parts.append([Vector3(-2.25 + which * 1.7, _TALL + _TIN + 0.85, z), Vector3(1.0, 0.34, 1.0), _S.RUST.darkened(0.1), _S.CONE, Basis(Vector3.BACK, 0.12)])
	_plan.roofs.append(roof)


## 朝马路的正面：高出屋顶的女儿墙，上面一辆满身泡泡的小汽车；卷帘门落了一半，剩一扇能推的铁门。
func _front() -> void:
	_part(Vector3(0, 4.55, 0.05), Vector3(10.2, 2.0, 0.24), _BAND)
	_part(Vector3(0, 5.62, 0.05), Vector3(10.5, 0.16, 0.42), _S.STEEL.darkened(0.2))
	_part(Vector3(0, 3.62, 0.12), Vector3(10.3, 0.22, 0.44), _STRIPE)
	_part(Vector3(0, 3.92, 0.18), Vector3(10.2, 0.10, 0.06), _S.WHITE.darkened(0.15))
	for i in 12:
		var fall := _random.randf_range(0.3, 1.3)
		_part(Vector3(-4.8 + i * 0.87 + _random.randf_range(-0.2, 0.2), 5.5 - fall * 0.5, 0.185), Vector3(_random.randf_range(0.06, 0.26), fall, 0.02), [_S.RUST, _GRIME][i % 2])
	_little_car(Vector3(0.2, 4.1, 0.24), 1.0)
	for side: float in [-1.0, 1.0]:
		# 大拱门两边的柱子和落下来的卷帘。
		_part(Vector3(side * 2.75, 1.75, 0.22), Vector3(0.44, 3.5, 0.30), _STRIPE.darkened(0.08))
		for i in 9:
			_part(Vector3(side * 1.72, 0.30 + i * 0.36, 0.19 + 0.02 * (i % 2)), Vector3(1.62, 0.33, 0.07), _S.STEEL.darkened(0.30 + 0.05 * (i * 3 % 4)), _S.SLAB, Vector3(0, 0, _random.randf_range(-0.8, 0.8)))
		_part(Vector3(side * 3.85, 0.62, 0.17), Vector3(1.8, 1.0, 0.05), _BAND.darkened(0.15))
		_part(Vector3(side * 3.85, 1.24, 0.18), Vector3(1.8, 0.20, 0.05), _STRIPE)
	_part(Vector3(0, 2.85, 0.24), Vector3(5.1, 0.55, 0.36), _S.STEEL.darkened(0.42))
	# 有人从外面把门封过：交叉的木板断在两边，门框上一圈抓痕。
	for plank: Array in [[Vector3(1.55, 1.75, 0.30), 1.5, 14], [Vector3(-1.65, 1.35, 0.30), 1.3, -20], [Vector3(-1.6, 0.75, 0.30), 1.4, 9], [Vector3(1.6, 0.6, 0.30), 1.1, -7]]:
		_part(plank[0], Vector3(plank[1], 0.24, 0.06), _S.WOOD.darkened(0.2), _S.SLAB, Vector3(0, 0, plank[2]))
	for x: float in [-1.0, 1.0]:
		_part(Vector3(x * (DOOR.x * 0.5 + 0.06), DOOR.y * 0.5, 0.05), Vector3(0.14, DOOR.y, 0.42), _S.DARK_STEEL)
	# 门轨横在门顶上，铁门平时推在北边。
	_part(Vector3(0.95, DOOR.y + 0.10, 0.36), Vector3(4.0, 0.10, 0.10), _S.DARK_STEEL)
	_door(Vector3(DOOR.x + 0.12, 0, 0.42))
	# 两只限高的黄黑杆。
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_part(Vector3(side * 3.35, 0.22 + i * 0.34, 1.5), Vector3(0.20, 0.34, 0.20), [_S.YELLOW.darkened(0.15), _S.BLACK][i % 2], _S.ROD)
		_wall(Vector3(side * 3.35, 0.7, 1.5), Vector3(0.24, 1.4, 0.24), _S.STEEL, false)


## 推拉铁门的样子，底边中间在 at。现在静着摆，玩法接上能推的门以后从 _front 里拿走，关上时在站位表的 door。
func _door(at: Vector3) -> void:
	_part(at + Vector3(0, DOOR.y * 0.5, 0), Vector3(DOOR.x + 0.1, DOOR.y - 0.08, 0.07), _S.RUST.darkened(0.12))
	for y: float in [0.14, DOOR.y * 0.5, DOOR.y - 0.14]:
		_part(at + Vector3(0, y, 0.05), Vector3(DOOR.x + 0.12, 0.13, 0.06), _S.DARK_STEEL)
	for side: float in [-1.0, 1.0]:
		_part(at + Vector3(side * 0.88, DOOR.y * 0.5, 0.05), Vector3(0.12, DOOR.y - 0.08, 0.06), _S.DARK_STEEL)
	_part(at + Vector3(-0.62, 1.12, 0.12), Vector3(0.06, 0.46, 0.06), _S.STEEL, _S.ROD)
	for i in 3:
		_part(at + Vector3(0.1 + i * 0.16, 1.70 - i * 0.05, 0.045), Vector3(0.05, 0.7, 0.02), _S.STEEL.lightened(0.1), _S.SLAB, Vector3(0, 0, 12))


## 招牌上的小汽车，鼻子朝北，边上飘着泡泡。
func _little_car(at: Vector3, size: float) -> void:
	var tone := _S.CREAM.darkened(0.06)
	_part(at + Vector3(0, 0.42, 0) * size, Vector3(2.9, 0.50, 0.10) * size, tone)
	_part(at + Vector3(-0.15, 0.82, 0) * size, Vector3(1.55, 0.44, 0.10) * size, tone)
	for x: float in [-0.52, 0.24]:
		_part(at + Vector3(x, 0.80, 0.05) * size, Vector3(0.56, 0.28, 0.06) * size, _BAND.darkened(0.4))
	for x: float in [-0.92, 0.92]:
		_part(at + Vector3(x, 0.18, 0.04) * size, Vector3(0.58, 0.14, 0.58) * size, _S.BLACK, _S.ROD, Vector3(90, 0, 0))
		_part(at + Vector3(x, 0.18, 0.10) * size, Vector3(0.26, 0.10, 0.26) * size, _S.STEEL, _S.ROD, Vector3(90, 0, 0))
	for bubble: Vector3 in [Vector3(-1.9, 1.05, 0.34), Vector3(-1.5, 1.25, 0.20), Vector3(1.75, 1.0, 0.42), Vector3(1.25, 1.22, 0.24), Vector3(2.2, 0.62, 0.22), Vector3(-2.2, 0.50, 0.26), Vector3(0.75, 1.32, 0.16)]:
		_part(at + Vector3(bubble.x, bubble.y, 0) * size, Vector3(bubble.z, 0.08, bubble.z) * size, _S.WHITE.darkened(0.05), _S.ROD, Vector3(90, 0, 0))


# ---- 门外 ----

func _forecourt() -> void:
	# 裂开的水泥地坪，从门口铺到路边。
	for i in 4:
		for j in 2:
			var tone := _S.CONCRETE.darkened(0.10 + 0.05 * ((i * 3 + j) % 3))
			_part(Vector3(-4.6 + i * 3.1, 0.03, 2.2 + j * 3.9), Vector3(3.0, 0.05, 3.8), tone, _S.SLAB, Vector3(_random.randf_range(-0.4, 0.4), _random.randf_range(-0.8, 0.8), _random.randf_range(-0.4, 0.4)))
	_part(Vector3(0, 0.035, 0.2), Vector3(9.6, 0.05, 0.9), _S.CONCRETE.darkened(0.2))
	_disc(Vector2(0.2, 3.4), 1.8, Color(_SOOT, 0.55))
	# 立在路边的高招牌，隔着几条街看得见。
	for x: float in [-0.7, 0.7]:
		_part(Vector3(8.2 + x, 4.2, 6.6), Vector3(0.24, 8.4, 0.24), _S.RUST.darkened(0.15), _S.ROD)
	_wall(Vector3(8.2, 1.6, 6.6), Vector3(1.7, 3.2, 0.4), _S.RUST, false)
	for face: float in [0.0, 180.0]:
		var kept := _plan._plot
		_plan._plot = kept * Transform3D(Basis(Vector3.UP, deg_to_rad(90.0 + face)), Vector3(8.2, 6.6, 6.6))
		_part(Vector3(0, 0.55, 0.10), Vector3(3.8, 2.3, 0.18), _BAND)
		_part(Vector3(0, 0.55, 0.08), Vector3(4.1, 2.6, 0.10), _S.CREAM.darkened(0.15))
		_little_car(Vector3(0.1, 0.0, 0.24), 0.78)
		_part(Vector3(0, -1.15, 0.10), Vector3(3.0, 0.66, 0.14), _STRIPE)
		for i in 5:
			_part(Vector3(-1.1 + i * 0.55, -1.15, 0.19), Vector3(0.34, 0.30, 0.03), _S.CREAM.darkened(0.1) if i != 2 else _GRIME)
		_plan._plot = kept
	# 两台投币吸尘机，软管拖在地上。
	for x: float in [-5.6, -7.4]:
		_part(Vector3(x, 0.8, 2.0), Vector3(0.62, 1.6, 0.62), _STRIPE.darkened(0.1), _S.ROD)
		_part(Vector3(x, 1.68, 2.0), Vector3(0.74, 0.24, 0.74), _S.STEEL.darkened(0.2), _S.ROD)
		_part(Vector3(x, 1.86, 2.0), Vector3(0.5, 0.3, 0.5), _S.STEEL.darkened(0.3), _S.BALL)
		_part(Vector3(x, 1.0, 2.33), Vector3(0.30, 0.42, 0.05), _S.CREAM)
		_wall(Vector3(x, 0.9, 2.0), Vector3(0.6, 1.8, 0.6), _S.RUST, false)
		var hose := _curve([Vector2(x + 0.3, 2.2), Vector2(x + 0.9, 3.0), Vector2(x + 0.2, 4.0), Vector2(x + 1.0, 4.8)])
		for i in hose.size() - 1:
			_beam(Vector3(hose[i].x, 0.10, hose[i].y), Vector3(hose[i + 1].x, 0.10, hose[i + 1].y), 0.09, _S.BLACK)
	_burnt_car("sedan", Vector2(5.9, 3.2), 62.0)
	for at: Vector2 in [Vector2(3.4, 5.6), Vector2(-3.2, 7.0)]:
		_bones(at, 0.9, 4)
	_skull(Vector2(2.6, 4.6), 30.0, 1.0)


## 南边一块空地，打掉巢穴以后停车扎营的地方。
func _lot() -> void:
	const SPACE := Rect2(-19.0, -15.0, 12.4, 18.0)
	for i in 4:
		for j in 5:
			_part(Vector3(SPACE.position.x + 1.55 + i * 3.1, 0.02, SPACE.position.y + 1.8 + j * 3.6), Vector3(3.02, 0.04, 3.52), _S.ASPHALT.lightened(0.05 + 0.03 * ((i + j * 2) % 3)), _S.SLAB, Vector3(0, _random.randf_range(-0.5, 0.5), 0))
	for i in 4:
		_part(Vector3(SPACE.position.x + 0.8 + i * 3.6, 0.05, -10.6), Vector3(0.14, 0.02, 6.6), _S.WHITE.darkened(0.2))
	# 挡车石和一只歪了的灯杆。
	for i in 3:
		_part(Vector3(SPACE.position.x + 2.6 + i * 3.6, 0.12, -14.3), Vector3(1.9, 0.22, 0.30), _S.CONCRETE)
	_part(Vector3(-6.4, 2.6, -13.6), Vector3(0.16, 5.2, 0.16), _S.STEEL.darkened(0.25), _S.ROD, Vector3(0, 0, 6))
	_part(Vector3(-6.9, 5.2, -13.6), Vector3(0.9, 0.14, 0.34), _S.STEEL.darkened(0.3))
	_wall(Vector3(-6.4, 2.0, -13.6), Vector3(0.3, 4.0, 0.3), _S.STEEL, false)


# ---- 屋里 ----

func _floor_inside() -> void:
	# 中间一道带铁箅子的排水沟，两边是车轮走的铁轨。
	for i in 3:
		var z := -_BAY * (i + 0.5)
		_part(Vector3(0, 0.04, z), Vector3(0.44, 0.02, _BAY - 0.4), _S.BLACK)
		for j in 14:
			_part(Vector3(0, 0.055, z - 4.0 + j * 0.61), Vector3(0.44, 0.02, 0.10), _S.RUST.darkened(0.3))
		_part(Vector3(1.15, 0.06, z), Vector3(0.12, 0.08, _BAY - 0.4), _S.STEEL.darkened(0.35))
		# 墙上贴到一人高的瓷砖，掉了好些；里外墙角返黑。
		for side: float in [-1.0, 1.0]:
			var x := side * (_HALF - 0.17)
			for j in 6:
				_part(Vector3(x, 0.98, z - 3.65 + j * 1.46), Vector3(0.05, 1.86, 1.42), _TILED.darkened(0.06 * ((j + i) % 3)))
				for k in 2:
					if _random.randf() < 0.6:
						_part(Vector3(x - side * 0.02, _random.randf_range(0.3, 1.7), z - 3.65 + j * 1.46 + _random.randf_range(-0.5, 0.5)), Vector3(0.05, _random.randf_range(0.15, 0.5), _random.randf_range(0.2, 0.6)), _GRIME)
			_part(Vector3(x, 1.96, z), Vector3(0.07, 0.10, _BAY - 0.3), _STRIPE.darkened(0.15))
			_part(Vector3(x - side * 0.02, 0.10, z), Vector3(0.06, 0.24, _BAY - 0.3), _GRIME)
		# 一摊摊反光的黑水。
		for j in 3:
			var at := Vector2(_random.randf_range(-3.6, 3.6), z + _random.randf_range(-3.4, 3.4))
			_part(Vector3(at.x, 0.045, at.y), Vector3(_random.randf_range(0.9, 2.2), 0.015, _random.randf_range(0.7, 1.6)), _S.WATER.darkened(0.6), _S.ROD, Vector3(0, _random.randf() * 180.0, 0))
		# 顶上走的水管，歪下来一根喷杆。
		for x: float in [-4.3, 4.3]:
			_beam(Vector3(x, 3.3, z - 4.3), Vector3(x, 3.3, z + 4.3), 0.10, _S.RUST.darkened(0.1))


## 第一间：冲水。一辆洗到一半的车，盖着干了的泡沫和灰，人没再回来。
func _first() -> void:
	_model("sedan", _pose(Vector2(2.5, -4.6), 4.0), Color(0.60, 0.58, 0.52))
	_wall(Vector3(2.5, 0.75, -4.6), Vector3(2.2, 1.5, 4.7), _S.STEEL, false)
	for i in 60:
		# 几堆泡沫，车顶、前盖、后盖上都有。
		var pile: Vector3 = [Vector3(2.2, 1.40, -4.3), Vector3(2.9, 1.40, -4.9), Vector3(2.7, 0.98, -2.9), Vector3(2.1, 0.96, -6.3)][i % 4]
		var way := Vector2.from_angle(_random.randf() * TAU) * 0.42 * sqrt(_random.randf())
		var size := 0.55 if i < 8 else lerpf(0.06, 0.24, pow(_random.randf(), 2.5))
		_part(pile + Vector3(way.x, 0.0 if i < 8 else 0.05, way.y), Vector3(size, 0.12 if i < 8 else size * 0.8, size), Color(0.84, 0.86, 0.84).darkened(0.05 * (i % 3)), _S.BALL)
	# 车门外一只水桶、一块海绵、一只鞋。
	_part(Vector3(0.95, 0.22, -3.0), Vector3(0.40, 0.44, 0.40), _S.YELLOW.darkened(0.25), _S.ROD)
	_part(Vector3(0.80, 0.10, -3.6), Vector3(0.32, 0.14, 0.20), _STRIPE, _S.BOX, Vector3(0, 30, 0))
	# 龙门喷架。
	for x: float in [-4.35, 4.35]:
		_part(Vector3(x, 1.7, -2.0), Vector3(0.14, 3.4, 0.14), _S.STEEL.darkened(0.2), _S.ROD)
	_part(Vector3(0, 3.3, -2.0), Vector3(8.8, 0.14, 0.14), _S.STEEL.darkened(0.2))
	for i in 7:
		_part(Vector3(-3.6 + i * 1.2, 3.12, -2.0), Vector3(0.10, 0.26, 0.10), _S.DARK_STEEL, _S.CONE, Vector3(180, 0, 0))
	# 墙边挂着高压水枪，架上几只空清洁剂瓶。
	_part(Vector3(-4.5, 1.55, -4.6), Vector3(0.12, 0.10, 1.8), _S.WOOD)
	for i in 6:
		_part(Vector3(-4.48, 1.74, -5.3 + i * 0.28), Vector3(0.14, 0.28 - 0.05 * (i % 2), 0.14), [_S.BLUE, _S.YELLOW, _S.WHITE][i % 3].darkened(0.2), _S.ROD)


## 第二间：刷车。两根立着的大滚刷、一根掉在地上的横刷，手电一照全是影子。
func _second() -> void:
	var z := -13.4
	for x: float in [-3.7, 0.4]:
		_brush(Vector3(x, 1.55, z), 2.7, 0.62, Basis.IDENTITY, 0 if x < 0.0 else 1)
		_wall(Vector3(x, 1.5, z), Vector3(1.1, 3.0, 1.1), _S.BLUE, false)
	for x: float in [-4.4, 4.4]:
		_part(Vector3(x, 1.7, z), Vector3(0.24, 3.4, 0.34), _S.YELLOW.darkened(0.35))
	_part(Vector3(0, 3.28, z), Vector3(9.0, 0.24, 0.40), _S.YELLOW.darkened(0.35))
	for x: float in [-3.7, 0.4]:
		_part(Vector3(x, 3.05, z), Vector3(0.50, 0.34, 0.50), _S.DARK_STEEL, _S.ROD)
	_brush(Vector3(2.4, 0.62, -11.5), 2.8, 0.60, Basis(Vector3.UP, 0.32) * Basis(Vector3.BACK, PI * 0.5), 0)
	_wall(Vector3(2.4, 0.6, -11.5), Vector3(2.8, 1.2, 1.4), _S.BLUE, false)
	# 顶上垂下来的擦车布条，一多半还挂着。
	for row in 2:
		var line := -10.4 - row * 5.6
		_part(Vector3(0, 3.35, line), Vector3(8.8, 0.10, 0.10), _S.DARK_STEEL)
		for i in 15:
			var x := -4.1 + i * 0.58
			if _random.randf() < 0.25 or (row == 0 and x < -1.2 and i % 2 == 0):
				continue
			var long := _random.randf_range(0.7, 1.15)
			_part(Vector3(x, 3.32 - long * 0.5, line), Vector3(0.34, long, 0.05), _BRISTLES[(i + row) % 2].darkened(0.25), _S.SLAB, Vector3(_random.randf_range(-6, 6), 0, _random.randf_range(-4, 4)))


## 一根滚刷：铁芯外面一圈圈扁毛刷，磨秃了。
func _brush(at: Vector3, long: float, reach: float, turn: Basis, tone: int) -> void:
	var pose := Transform3D(turn, at)
	_piece(pose, Vector3.ZERO, Vector3(0.24, long + 0.3, 0.24), _S.STEEL.darkened(0.3), Basis.IDENTITY, _S.ROD)
	var rings := int(long / 0.17)
	for i in rings:
		var y := (i + 0.5) / rings * long - long * 0.5
		var wide := reach * 2.0 * _random.randf_range(0.76, 1.06)
		_piece(pose, Vector3(0, y, 0), Vector3(wide, 0.20, wide), _BRISTLES[(i / 5 + tone) % 2].darkened(0.10 * (i % 2)), Basis(Vector3.UP, i * 0.5) * Basis(Vector3.RIGHT, _random.randf_range(-0.16, 0.16)), _S.ROD)


## 最里面一间：吹干和锅炉。桶倒了一地，巢穴长在后墙上。
func _third() -> void:
	for x: float in [-2.6, 2.6]:
		_part(Vector3(x, 3.0, -20.2), Vector3(1.0, 0.9, 1.3), _STRIPE.darkened(0.25), _S.BOX, Vector3(18, 0, 0))
		_part(Vector3(x, 2.62, -19.9), Vector3(0.8, 0.30, 0.36), _S.BLACK, _S.SLAB, Vector3(18, 0, 0))
	_part(Vector3(0, 3.42, -20.2), Vector3(9.0, 0.16, 0.24), _S.DARK_STEEL)
	# 角上的药水桶和一只锈穿的锅炉。
	for i in 4:
		var at: Vector2 = [Vector2(4.1, -18.9), Vector2(3.4, -18.7), Vector2(4.2, -19.6), Vector2(-4.2, -18.7)][i]
		_part(Vector3(at.x, 0.45, at.y), Vector3(0.58, 0.90, 0.58), [_S.BLUE, _S.WHITE, _S.YELLOW, _S.BLUE][i].darkened(0.35), _S.ROD)
		_wall(Vector3(at.x, 0.45, at.y), Vector3(0.56, 0.9, 0.56), _S.BLUE, false)
	_part(Vector3(4.0, 1.1, -26.0), Vector3(1.2, 2.2, 1.2), _S.RUST.darkened(0.25), _S.ROD)
	_part(Vector3(4.0, 2.3, -26.0), Vector3(1.0, 0.5, 1.0), _S.RUST.darkened(0.3), _S.BALL)
	_beam(Vector3(4.0, 2.4, -26.0), Vector3(4.0, 3.6, -26.0), 0.22, _S.RUST.darkened(0.3))
	_wall(Vector3(4.0, 1.2, -26.0), Vector3(1.1, 2.4, 1.1), _S.RUST, false)
	# 倒了的蜡桶，黄蜡淌了一地又干了。
	_part(Vector3(-2.2, 0.30, -19.4), Vector3(0.58, 0.90, 0.58), _S.YELLOW.darkened(0.3), _S.ROD, Vector3(90, 35, 0))
	_part(Vector3(-1.5, 0.045, -19.9), Vector3(1.7, 0.03, 1.2), _S.YELLOW.darkened(0.45), _S.ROD, Vector3(0, 40, 0))
	_bones(Vector2(-1.2, -23.6), 1.5, 8)
	_skull(Vector2(1.9, -24.4), -20.0, 1.0)


# ---- 泡沫、水管和擦车的家伙 ----

## 一滩泡沫：底下几片压扁的连成一片，上面挤着大大小小的泡；巢穴死了就塌成薄薄一层脏印子。
func _foam(at: Vector2, reach: float, many: int) -> void:
	const WHITE := Color(0.93, 0.95, 0.94)
	for i in 5:
		var way := Vector2.from_angle(i * 1.257 + _random.randf_range(-0.4, 0.4)) * reach * (0.0 if i == 0 else _random.randf_range(0.42, 0.62))
		var wide := reach * _random.randf_range(0.95, 1.35)
		_part(Vector3(at.x + way.x, 0.03, at.y + way.y), Vector3(wide, 0.03 if _dead else _random.randf_range(0.13, 0.22), wide * _random.randf_range(0.7, 0.95)), WHITE.darkened(0.45 if _dead else 0.10 + 0.03 * (i % 2)), _S.BALL, Vector3(0, _random.randf() * 180.0, 0))
	if _dead:
		return
	for i in many:
		# 小泡多，大泡没几颗，中间堆得高。
		var far := sqrt(_random.randf())
		var way := Vector2.from_angle(_random.randf() * TAU) * reach * 0.85 * far
		var size := lerpf(0.05, 0.27, pow(_random.randf(), 3.5))
		_part(Vector3(at.x + way.x, 0.07 + 0.13 * (1.0 - far) + size * 0.1, at.y + way.y), Vector3(size, size * 0.85, size), WHITE.darkened(0.06 * (i % 3)), _S.BALL)


## 高压水管从顶上的管子垂下来，拖到睡着的那只脚边，断口还在冒泡。
func _hose(from: Vector3, to: Vector2) -> void:
	var foot := Vector2(from.x, from.z).lerp(to, 0.35)
	var last := from
	for i in range(1, 9):
		var t := i / 8.0
		var flat := Vector2(from.x, from.z).lerp(foot, t * t)
		var next := Vector3(flat.x, lerpf(from.y, 0.06, 1.0 - pow(1.0 - t, 1.6)), flat.y)
		_beam(last, next, 0.07, _S.BLACK)
		last = next
	var side := (to - foot).orthogonal().normalized() * 0.28
	var line := _curve([foot, foot.lerp(to, 0.35) + side, foot.lerp(to, 0.7) - side, to])
	for i in line.size() - 1:
		_beam(Vector3(line[i].x, 0.06, line[i].y), Vector3(line[i + 1].x, 0.06, line[i + 1].y), 0.07, _S.BLACK)
	for i in 3:
		_part(from + Vector3(0, -0.04 + i * 0.04, 0), Vector3(0.18, 0.05, 0.18), _S.YELLOW.darkened(0.2), _S.ROD)


## 每一种丧尸脚边的东西。它们走了、死了，东西还扔在那儿。
func _leavings() -> void:
	for kind: String in ["doze", "huddle"]:
		for spot: Array in ALL["wash"]["points"][kind]:
			var at := Vector2(spot[0], spot[1])
			var in_way := Vector2.from_angle(deg_to_rad(90.0 - spot[2]))
			match spot[3]:
				"washer":
					_foam(at + in_way * 0.35, 0.85, 44)
					_hose(Vector3(signf(at.x) * 4.3, 3.25, at.y + 0.9), at)
				"scrubber":
					# 掉下来的毛条，红一根蓝一根。
					for i in 14:
						var where := at + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.2, 0.95)
						_part(Vector3(where.x, 0.05, where.y), Vector3(0.07, 0.04, _random.randf_range(0.35, 0.8)), _BRISTLES[i % 2], _S.SLAB, Vector3(0, _random.randf() * 180.0, 0))
					_foam(at, 0.6, 16)
				"wiper":
					# 湿抹布和刮水板。
					for i in 4:
						var where := at + Vector2.from_angle(i * 1.7) * _random.randf_range(0.4, 0.8)
						_part(Vector3(where.x, 0.06, where.y), Vector3(0.46, 0.05, 0.34), [_S.YELLOW, _S.CREAM, _STRIPE][i % 3].darkened(0.25), _S.BALL, Vector3(0, _random.randf() * 180.0, 0))
					var board := _pose(at + in_way * 0.75, _random.randf() * 360.0)
					_piece(board, Vector3(0, 0.07, 0), Vector3(0.62, 0.05, 0.07), _S.BLACK)
					_piece(board, Vector3(0, 0.07, 0.32), Vector3(0.05, 0.05, 0.62), _S.STEEL)
					_foam(at, 0.55, 14)
	# 门口往外淌的一溜，老远先看见泡沫。
	for spill: Vector3 in [Vector3(-0.5, -1.2, 0.9), Vector3(0.5, 1.4, 0.8), Vector3(1.6, 3.2, 0.7), Vector3(-0.6, 5.0, 0.5), Vector3(2.4, -2.9, 1.0), Vector3(1.2, -6.4, 0.8), Vector3(0.0, -10.4, 0.9), Vector3(0.6, -24.6, 1.0)]:
		_foam(Vector2(spill.x, spill.y), spill.z, 36)


## 横在两面墙之间的绳子，晾着擦车布，滴着水。一头高一头低。
func _washing_line(z: float, high: float) -> void:
	_beam(Vector3(-4.6, high, z), Vector3(4.6, high + 0.2, z), 0.025, _S.CREAM)
	for i in 9:
		var x := -3.9 + i * 0.95 + _random.randf_range(-0.15, 0.15)
		if absf(x) < 0.7 or i % 4 == 2:
			continue
		var long := _random.randf_range(0.45, 0.8)
		_part(Vector3(x, high + 0.1 - long * 0.5, z), Vector3(0.52, long, 0.03), [_S.YELLOW, _S.CREAM, _STRIPE, _BAND][i % 4].darkened(0.2), _S.SLAB, Vector3(0, 0, _random.randf_range(-5, 5)))


## 小心地滑的黄牌子。
func _wet_sign(at: Vector2, yaw: float, fallen := false) -> void:
	var pose := _pose(at, yaw)
	if fallen:
		pose = pose.translated(Vector3(0, 0.06, 0)) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		var lean := Basis(Vector3.RIGHT, -side * 0.24)
		_piece(pose, Vector3(0, 0.36, side * 0.10), Vector3(0.36, 0.74, 0.03), _S.YELLOW, lean)
		_piece(pose, Vector3(0, 0.40, side * 0.125), Vector3(0.05, 0.28, 0.03), _S.BLACK, lean)
		_piece(pose, Vector3(0, 0.20, side * 0.165), Vector3(0.05, 0.05, 0.03), _S.BLACK, lean)


# ---- 菌：活的一副，死的一副 ----

func _growth() -> void:
	# 巢穴和心先静着摆，玩法换成会跳的 Hive 以后从这里拿走。
	var at := _pose(Vector2(-0.4, -26.84), -90.0)
	_model("yard_nest_b" if _dead else "yard_nest", at)
	if not _dead:
		_model("yard_nest_heart", at.translated_local(Hive.HEART))
	_leavings()
	for line in _INSIDE:
		_vein(line, 1.25, 0.8)
	for line in _OUTSIDE:
		_vein(line, 1.35, 0.42)
	for line in _CRACKS:
		_vein(line, 1.0, 0.42)
	# 越往里糊得越满。
	var inner := _HALF - 0.17
	for spot: Array in [
			[Vector3(-inner, 1.3, -23.6), 0, 1.25, true], [Vector3(inner, 1.6, -23.0), 180, 1.15, true], [Vector3(-inner, 2.2, -19.8), 0, 0.9, true], [Vector3(2.9, 2.0, -26.83), -90, 1.0, true],
			[Vector3(-3.2, 1.2, -26.83), -90, 1.05, true], [Vector3(-1.6, 1.3, -18.17), 90, 0.9, true], [Vector3(0.6, 2.7, -18.17), 90, 0.8, false],
			[Vector3(-inner, 1.5, -13.0), 0, 0.85, true], [Vector3(inner, 1.2, -15.8), 180, 0.9, true], [Vector3(-0.9, 1.4, -17.83), -90, 0.9, true], [Vector3(4.2, 2.0, -17.83), -90, 0.8, false],
			[Vector3(-inner, 0.9, -7.6), 0, 0.8, false], [Vector3(0.6, 1.2, -8.83), -90, 0.8, true], [Vector3(-3.9, 2.6, -8.83), -90, 0.7, false],
			[Vector3(-_HALF - 0.2, 1.3, -24.0), 180, 1.1, true], [Vector3(-_HALF - 0.2, 0.9, -19.6), 180, 0.9, false], [Vector3(_HALF + 0.2, 1.1, -20.4), 0, 1.1, true], [Vector3(_HALF + 0.2, 2.0, -25.0), 0, 0.9, false],
			[Vector3(-1.75, 0.8, 0.26), -90, 0.62, true], [Vector3(2.95, 0.6, 0.40), -90, 0.55, false]]:
		_crust(spot[0], spot[1], spot[2], spot[3])


# ---- 过了两天 ----

## 裂缝里钻出来的草和小黄花，菌脉旁边长得最旺。
func _overgrown() -> void:
	for line: Array in _OUTSIDE + _CRACKS:
		var way := _curve(line)
		for i in range(0, way.size(), 2):
			_tuft(way[i] + Vector2(_random.randf_range(-1.1, 1.1), _random.randf_range(-1.1, 1.1)), i % 6 == 0)
	for i in 26:
		_tuft(Vector2(_random.randf_range(-6.2, 6.4), _random.randf_range(0.9, 8.6)), i % 4 == 0)
	for i in 22:
		_tuft(Vector2(_random.randf_range(-19.0, -6.4), [_random.randf_range(-15.2, -13.6), _random.randf_range(1.6, 3.4)][i % 2]), i % 3 == 0)
	# 墙根和门口爬上来的藤。
	for vine: Vector3 in [Vector3(-4.4, 0, 0.34), Vector3(4.5, 0, 0.34), Vector3(-5.1, 0, -6.0), Vector3(-5.1, 0, -15.0), Vector3(5.1, 0, -9.0)]:
		for i in 7:
			_part(vine + Vector3(_random.randf_range(-0.35, 0.35), 0.25 + i * 0.42, _random.randf_range(-0.1, 0.1)), Vector3(0.62, 0.5, 0.40) * _random.randf_range(0.6, 1.1), _S.LEAF.darkened(0.06 * (i % 3)), _S.BALL)


func _tuft(at: Vector2, flower: bool) -> void:
	var tone := _S.LEAF.lightened(_random.randf_range(0.0, 0.16))
	for i in 5:
		var lean := Vector2.from_angle(TAU * i / 5.0 + _random.randf()) * 0.10
		var tall := _random.randf_range(0.26, 0.52)
		_part(Vector3(at.x + lean.x, tall * 0.5, at.y + lean.y), Vector3(0.09, tall, 0.09), tone, _S.CONE, Vector3(lean.y * 160.0, 0, -lean.x * 160.0))
	if flower:
		for i in 2:
			_part(Vector3(at.x + i * 0.16 - 0.08, 0.48 + i * 0.08, at.y), Vector3(0.13, 0.09, 0.13), [_S.YELLOW, _S.WHITE][i], _S.BALL)
