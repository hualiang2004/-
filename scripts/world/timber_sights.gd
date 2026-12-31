class_name TimberSights
extends RaiderCamps
## 木料堆营地里的摆设。坡的高低在 Timber，站位在 RaiderCamps.ALL 的 timber。
## 从马路上看是一座没人的营地：火还烧着，锅里还有汤，灯还亮着。破绽都摆在明处：
## 垛子上头露着弩尖，脚印全是往垛子后面去的，乌鸦停在外头不落下来，地上有捕兽夹。
## 清掉以后锯木棚开了工，笼子拆了盖起一间木屋。

const HOME := "timber_home"
## 四堵木料垛，人躲在南面。
const PILES: Array[Vector2] = [Vector2(-16.2, 3.4), Vector2(-5.2, 6.0), Vector2(5.2, 6.0), Vector2(16.2, 3.4)]
const _PILE := Vector2(5.2, 1.5)


func settle() -> void:
	if not Timber.touches(_plan.index):
		return
	_middle = Timber.MIDDLE - Vector2(_plan.origin.x, _plan.origin.z)
	_claim(Rect2(_middle + Timber.FLOOR.position, Timber.FLOOR.size), Vector2(-46.0, 20.0))
	# 滚木经过的坡面和坡顶不长树，两边留着。
	_claim(Rect2(_middle + Vector2(-15.0, 10.0), Vector2(30.0, 24.0)), Vector2(-46.0, 40.0))
	_reground()
	_level(0.0)
	for bare: Vector3 in [Vector3(0, -2, 9), Vector3(-10, -2, 7), Vector3(10, -2, 7), Vector3(0, -11, 5)]:
		_plan.trodden.append(Vector3(_middle.x + bare.x, _middle.y + bare.y, bare.z))
	for lane in Timber.LANES:
		for i in 6:
			_plan.trodden.append(Vector3(_middle.x + lane, _middle.y + 6.0 + i * 4.0, 2.6))
	for i in Timber._TRAIL.size() - 1:
		for j in 4:
			var at := Timber._TRAIL[i].lerp(Timber._TRAIL[i + 1], j / 4.0)
			_plan.trodden.append(Vector3(_middle.x + at.x, _middle.y + at.y, 1.5))
	var outfit := ZonePlan.Outfit.new()
	outfit.flag = HOME
	_plan.outfits.append(outfit)
	_both()
	var first := _plan.spots.size()
	for drum: Vector2 in [Vector2(-15.2, -8.4), Vector2(8.0, -8.0)]:
		_put("blast_drum", drum)
	for i in range(first, _plan.spots.size()):
		outfit.only_before.append(_plan.spots[i].id)
	_dress(outfit.before, _held)
	_dress(outfit.after, _homely)
	_plan._plot = Transform3D.IDENTITY


# ---- 两套里都有的 ----

func _both() -> void:
	for pile in PILES:
		_pile(pile, _PILE.x, 4)
	_fire_pit(Vector2(0.0, -2.4))
	_shed(Vector2(-13.6, -4.4))
	_small_tent(Vector2(-5.6, -5.8), 14.0, _tarp)
	_small_tent(Vector2(10.4, -6.6), -18.0, _S.DENIM)
	_covers("timber", [0, 1, 1, 0, 0, -1, -1, 1, 0])
	_put("gun_crate", Vector2(4.0, -4.9))
	_put("toolbox", Vector2(6.4, -6.4), 20)
	_put("backpack", Vector2(-3.4, -4.2), 60)
	_put("log_pile", Vector2(-19.4, -10.6), 0)
	# 路边的木栏杆，中间敞着口。
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := side * (5.4 + i * 4.2)
			_part(Vector3(x, 0.62, -13.0), Vector3(0.24, 1.24, 0.24), _S.DARK_WOOD, _S.ROD)
			if i < 3:
				for y: float in [0.5, 0.98]:
					_beam(Vector3(x, y, -13.0), Vector3(x + side * 4.2, y + 0.05 * (i - 1), -13.0), 0.13, _S.WOOD.darkened(0.06 * i))
				_wall(Vector3(x + side * 2.1, 0.55, -13.0), Vector3(4.2, 1.1, 0.26), _S.WOOD, false)
	# 口子上两根原木门柱，横着一根，挂着一片大圆锯。
	for x: float in [-4.4, 4.4]:
		_log(Vector3(x, 2.3, -13.0), 4.6, 0.50, Vector3.ZERO)
		_wall(Vector3(x, 2.3, -13.0), Vector3(0.6, 4.6, 0.6), _S.WOOD, false)
	_log(Vector3(0, 4.55, -13.0), 10.2, 0.44, Vector3(0, 0, 90))
	for x: float in [-0.55, 0.55]:
		_part(Vector3(x, 4.05, -13.0), Vector3(0.04, 0.8, 0.04), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(0, 3.35, -13.0), Vector3(1.5, 0.07, 1.5), _S.STEEL.darkened(0.1), _S.ROD, Vector3(90, 0, 0))
	for i in 14:
		var way := Vector2.from_angle(TAU * i / 14.0) * 0.77
		_part(Vector3(way.x, 3.35 + way.y, -13.0), Vector3(0.18, 0.18, 0.06), _S.STEEL.darkened(0.2), _S.SLAB, Vector3(0, 0, rad_to_deg(TAU * i / 14.0) + 45.0))
	# 树桩，一桩上还插着斧子。
	for stump: Vector2 in [Vector2(-10.6, -9.6), Vector2(13.0, -10.8), Vector2(18.6, -6.6), Vector2(-18.4, 8.6), Vector2(19.0, 8.6)]:
		_log(Vector3(stump.x, 0.24, stump.y), 0.52, 0.78, Vector3.ZERO)
		_wall(Vector3(stump.x, 0.25, stump.y), Vector3(0.7, 0.5, 0.7), _S.WOOD, false)
	_beam(Vector3(12.86, 0.6, -10.8), Vector3(12.3, 1.35, -10.8), 0.06, _S.WOOD)
	_part(Vector3(12.90, 0.58, -10.8), Vector3(0.34, 0.20, 0.06), _S.STEEL, _S.SLAB, Vector3(0, 0, 40))
	_racks()


## 码好的原木，一头齐，一层比一层少。
func _pile(at: Vector2, long: float, rows: int) -> void:
	for row in rows:
		for i in 3 if row < 2 else 2:
			_log(Vector3(at.x + _random.randf_range(-0.12, 0.12), 0.27 + row * 0.47, at.y + (i - (1.0 if row < 2 else 0.5)) * 0.52), long, 0.54, Vector3(0, _random.randf_range(-1.0, 1.0), 90))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.92, 0.92]:
			_part(Vector3(at.x + x * long * 0.36, 1.05, at.y + z), Vector3(0.16, 2.1, 0.16), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(at.x, 1.0, at.y), Vector3(long, 2.0, _PILE.y), _S.WOOD, false)


## 锯木棚：四根柱子一面斜顶，底下一台锯台，原木锯到一半。
func _shed(at: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block_post(at + Vector2(x * 3.1, z * 2.0), 2.9)
	_tin_roof(at, Vector2(6.8, 4.6), 2.9)
	for z: float in [-0.42, 0.42]:
		_part(Vector3(at.x, 0.74, at.y + z), Vector3(4.6, 0.14, 0.14), _S.STEEL.darkened(0.25))
	for i in 4:
		_part(Vector3(at.x - 2.0 + i * 1.33, 0.35, at.y), Vector3(0.16, 0.70, 1.05), _S.DARK_WOOD)
	_log(Vector3(at.x - 1.0, 1.08, at.y), 2.4, 0.54, Vector3(0, 0, 90))
	_model("yard_saw_blade", _pose(at + Vector2(0.4, 0), 90.0).translated(Vector3(0, 1.04, 0)).scaled_local(Vector3.ONE * 2.0))
	_wall(Vector3(at.x, 0.7, at.y), Vector3(4.6, 1.4, 1.1), _S.WOOD, false)
	_part(Vector3(at.x + 2.2, 0.26, at.y + 1.3), Vector3(1.6, 0.8, 1.4), _FRESH.darkened(0.08), _S.CONE)


## 坡顶的三座架子：两根短桩挡在前面，绳子往后拴在木桩上。木头不在这里，见 _held。
func _racks() -> void:
	_level(Timber.TOP)
	for x in Timber.LANES:
		for side: float in [-1.0, 1.0]:
			_beam(Vector3(x + side * 1.7, 0.10, 29.4), Vector3(x + side * 1.7, 0.10, 26.6), 0.22, _S.DARK_WOOD)
			_part(Vector3(x + side * 1.7, 0.55, 26.7), Vector3(0.20, 1.1, 0.20), _S.DARK_WOOD, _S.ROD, Vector3(-12, 0, 0))
		_part(Vector3(x, 0.45, 31.9), Vector3(0.26, 0.9, 0.26), _S.DARK_WOOD, _S.ROD, Vector3(10, 0, 0))
	_level(0.0)


# ---- 占着时：看着没人 ----

func _held() -> void:
	# 滚木、捕兽夹先按静的摆着，玩法接上机关以后从这里拿走。
	_level(Timber.TOP)
	for x in Timber.LANES:
		_rolls(x)
	_level(0.0)
	for trap: Array in ALL["timber"]["points"]["trap"]:
		_trap(Vector2(trap[0], trap[2]), trap[3])
	# 弩尖从垛子上头露出来一点。
	for bow: Array in ALL["timber"]["points"]["bow"]:
		var pile: Vector2 = PILES.reduce(func(best: Vector2, other: Vector2) -> Vector2: return other if absf(other.x - bow[0]) < absf(best.x - bow[0]) else best)
		_part(Vector3(bow[0], 2.10, pile.y - 0.5), Vector3(0.06, 0.06, 0.7), _S.DARK_WOOD, _S.SLAB, Vector3(8, 0, 0))
		_part(Vector3(bow[0], 2.14, pile.y - 0.92), Vector3(0.12, 0.26, 0.12), _S.STEEL.lightened(0.2), _S.CONE, Vector3(-82, 0, 0))
		_part(Vector3(bow[0], 2.10, pile.y - 0.62), Vector3(0.74, 0.05, 0.06), _S.RUST)
	# 脚印：从火堆边走到垛子后面，没有一串是走回来的。
	for walk: Array in [[Vector2(-1.8, -0.4), Vector2(-2.3, 4.6), Vector2(-3.4, 7.4)], [Vector2(1.6, 0.0), Vector2(2.2, 4.8), Vector2(3.4, 7.4)], [Vector2(-3.4, -2.6), Vector2(-8.6, 2.0), Vector2(-8.2, 6.4), Vector2(-7.0, 7.4)],
			[Vector2(3.0, -2.0), Vector2(8.8, 1.8), Vector2(8.4, 6.4), Vector2(7.0, 7.4)], [Vector2(-9.0, -2.0), Vector2(-13.2, 2.0), Vector2(-13.2, 4.6), Vector2(-16.0, 5.4)], [Vector2(9.4, -3.8), Vector2(12.8, 1.0), Vector2(13.2, 4.4), Vector2(14.8, 5.4)]]:
		_footprints(walk)
	# 乌鸦停在外头的栏杆和门梁上。
	for crow: Vector3 in [Vector3(-9.2, 1.12, -13.0), Vector3(-15.4, 1.10, -13.0), Vector3(-2.6, 4.78, -13.0), Vector3(2.9, 4.78, -13.0), Vector3(11.8, 1.10, -13.0), Vector3(17.0, 1.30, -13.0)]:
		_crow(crow, _random.randf() * 360.0)
	_cage(Vector2(15.6, -4.4))
	for x: float in [-4.4, 4.4]:
		_lantern(Vector3(x, 2.5, -13.4))
	_lantern(Vector3(-11.6, 2.5, -2.3))
	# 吃到一半的饭：木墩上两只碗，地上打翻一只。
	for bowl: Vector3 in [Vector3(-2.3, 0.50, -3.2), Vector3(0.9, 0.50, -4.6), Vector3(1.9, 0.10, -1.0)]:
		_part(bowl, Vector3(0.30, 0.12, 0.30), _S.STEEL, _S.ROD)
		_part(bowl + Vector3(0, 0.05, 0), Vector3(0.22, 0.04, 0.22), _S.RUST, _S.ROD)
	_hand(Transform3D(Basis(Vector3.UP, PI), Vector3(16.2, 1.2, 2.55)), 0.7, _CLAY)


## 一垛要滚下去的木头，绳子勒着。
func _rolls(x: float) -> void:
	for row in 3:
		for i in 3 - row:
			_log(Vector3(x, 0.52 + row * 0.56, 28.0 + (i - (2 - row) * 0.5) * 0.66), 5.0, 0.64, Vector3(0, 0, 90))
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(x + side * 1.4, 1.95, 27.8), Vector3(x + side * 1.4, 0.8, 26.9), 0.05, _S.CREAM)
		_beam(Vector3(x + side * 1.4, 1.95, 28.2), Vector3(x, 0.8, 31.9), 0.05, _S.CREAM)
	_wall(Vector3(x, 0.9, 28.0), Vector3(5.0, 1.8, 2.0), _S.WOOD, false)


## 张开的捕兽夹，平放在地上，亮得看得见。
func _trap(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	_piece(pose, Vector3(0, 0.05, 0), Vector3(0.34, 0.05, 0.34), _S.RUST, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(0, 0.04, 0), Vector3(1.10, 0.05, 0.08), _S.DARK_STEEL)
	for i in 16:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 16.0) * 0.42
		_piece(pose, Vector3(way.x, 0.07, way.y), Vector3(0.18, 0.06, 0.05), _S.STEEL, Basis(Vector3.UP, -TAU * (i + 0.5) / 16.0 + PI * 0.5))
		if i % 2 == 0:
			_piece(pose, Vector3(way.x, 0.15, way.y), Vector3(0.07, 0.17, 0.07), _S.STEEL.lightened(0.25), Basis.IDENTITY, _S.CONE)


func _footprints(points: Array) -> void:
	var line := _curve(points)
	for i in range(0, line.size() - 1):
		var way: Vector2 = (line[i + 1] - line[i]).normalized()
		var at: Vector2 = line[i] + way.orthogonal() * (0.16 if i % 2 == 0 else -0.16)
		_stroke(at - way * 0.17, at + way * 0.17, 0.24, _deep(0.55, 0.85))


func _crow(at: Vector3, yaw: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	_piece(pose, Vector3(0, 0.17, 0), Vector3(0.20, 0.22, 0.40), _S.BLACK, Basis(Vector3.RIGHT, -0.5), _S.BALL)
	_piece(pose, Vector3(0, 0.34, 0.17), Vector3(0.16, 0.16, 0.18), _S.BLACK, Basis.IDENTITY, _S.BALL)
	_piece(pose, Vector3(0, 0.33, 0.30), Vector3(0.05, 0.13, 0.05), _S.DARK_STEEL, Basis(Vector3.RIGHT, PI * 0.5), _S.CONE)
	_piece(pose, Vector3(0, 0.10, -0.27), Vector3(0.12, 0.04, 0.26), _S.BLACK, Basis(Vector3.RIGHT, 0.3))


func _lantern(at: Vector3) -> void:
	_part(at, Vector3(0.22, 0.30, 0.22), _S.WARM_GLOW)
	_part(at + Vector3(0, 0.20, 0), Vector3(0.34, 0.12, 0.34), _S.DARK_STEEL, _S.CONE)
	_part(at - Vector3(0, 0.18, 0), Vector3(0.28, 0.06, 0.28), _S.DARK_STEEL, _S.ROD)


# ---- 住了人以后 ----

func _homely() -> void:
	_home_mark(Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.6), Vector3(0, 5.35, -13.1)))
	for i in 7:
		_rag(Vector3(-3.9 + i * 1.3, 4.2, -13.25), 0.7 + 0.2 * (i % 2), _CHEER if i % 3 != 2 else _S.WHITE)
	_pole(Vector2(5.8, -12.0), 7.4, _CHEER, false)
	for x: float in [-6.6, 7.6]:
		_lamp(Vector2(x, -11.4))
	_part(Vector3(0.0, 2.2, 3.9), Vector3(0.14, 4.4, 0.14), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(0.0, 1.4, 3.9), Vector3(0.24, 2.8, 0.24), _S.DARK_WOOD, false)
	for to: Vector3 in [Vector3(-10.5, 3.2, -2.4), Vector3(4.4, 4.4, -13.0), Vector3(-4.4, 4.4, -13.0), Vector3(13.0, 2.9, -1.6)]:
		_lights(Vector3(0.0, 4.3, 3.9), to)
	_level(0.0, 180.0, Vector2(10.6, 2.4))
	_stall(Vector2.ZERO)
	_level(0.0)
	_cabin(Vector2(15.6, -3.8))
	# 锯好的板子一摞摞码在锯木棚前面，等着人来拿。
	for stack: Vector2 in [Vector2(-9.0, 0.4), Vector2(-9.0, 2.0), Vector2(-11.0, 1.2)]:
		for i in 6:
			_part(Vector3(stack.x + 0.05 * (i % 3), 0.09 + i * 0.12, stack.y), Vector3(1.8 if stack.x < -10.0 else 1.9, 0.09, 1.1), _FRESH.darkened(0.05 * (i % 3)))
		_wall(Vector3(stack.x, 0.4, stack.y), Vector3(1.9, 0.8, 1.1), _S.WOOD, false)
	# 坡上种回去的小树苗，一棵一根桩。
	for i in 12:
		var at := Vector2(Timber.LANES[i % 3] + (i / 3 % 2) * 1.6 - 0.8, 13.6 + (i / 3) * 3.2)
		var up := remap(at.y, 11.0, 26.0, 0.0, Timber.TOP)
		_part(Vector3(at.x, up + 0.55, at.y), Vector3(0.05, 1.1, 0.05), _S.WOOD, _S.ROD)
		for j in 3:
			_part(Vector3(at.x + 0.1, up + 0.45 + j * 0.24, at.y), Vector3(0.62 - j * 0.16, 0.42, 0.62 - j * 0.16), _S.LEAF.lightened(0.04 * j), _S.CONE)


## 笼子拆了，拿木料堆的原木盖的小木屋，门朝火堆。
func _cabin(at: Vector2) -> void:
	for row in 6:
		var y := 0.22 + row * 0.40
		for side: float in [-1.0, 1.0]:
			_log(Vector3(at.x, y, at.y + side * 1.9), 5.0, 0.42, Vector3(0, 0, 90))
			if side > 0.0:
				_log(Vector3(at.x + 2.1, y + 0.2, at.y), 4.4, 0.42, Vector3(90, 0, 0))
			elif row < 5:
				for half: float in [-1.0, 1.0]:
					_log(Vector3(at.x - 2.1, y + 0.2, at.y + half * 1.4), 1.6, 0.42, Vector3(90, 0, 0))
	for side: float in [-1.0, 1.0]:
		for i in 6:
			_part(Vector3(at.x - 2.4 + i * 0.96, 3.15, at.y + side * 1.15), Vector3(0.94, 0.08, 2.9), [_S.RUST, _S.STEEL.darkened(0.15), _S.RUST.darkened(0.08)][(i + int(side)) % 3], _S.SLAB, Vector3(side * 28.0, 0, 0))
		_part(Vector3(at.x + side * 2.1, 2.9, at.y), Vector3(0.12, 0.9, 2.4), _S.WOOD, _S.SLAB)
	_part(Vector3(at.x + 1.3, 3.9, at.y - 0.9), Vector3(0.26, 1.3, 0.26), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(at.x - 2.34, 2.2, at.y), Vector3(0.16, 0.26, 0.26), _S.WARM_GLOW)
	_part(Vector3(at.x, 0.35, at.y - 1.0), Vector3(1.9, 0.4, 0.9), _S.DENIM, _S.BOX)
	for side: float in [-1.0, 1.0]:
		_wall(Vector3(at.x, 1.2, at.y + side * 1.9), Vector3(5.0, 2.4, 0.4), _S.WOOD, false)
		_wall(Vector3(at.x - 2.1, 1.2, at.y + side * 1.4), Vector3(0.4, 2.4, 1.6), _S.WOOD, false)
	_wall(Vector3(at.x + 2.1, 1.2, at.y), Vector3(0.4, 2.4, 4.2), _S.WOOD, false)
