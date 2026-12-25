class_name Sights
extends Staging
## 城外路边的小景点：不带房子，开车老远看得见，停下来能翻几样东西。每种野外地形两三处，写在 WHERE 里。
## 每处两到四件能拆的东西，只有一件装着补给；军用箱全图最多四个，都在后期去的地方。
## 摆法学自《Cataclysm: DDA》给野外小地点定的规矩：看地形挑、离开城市、彼此隔得远。只学规矩，没有搬它的内容。

## 哪一格：[什么景点, 离格子中心的 x、z, 正面朝向的角度, 第几种摆法]。0 度朝南，90 度朝东，都朝着马路。
## 第一次守车前路过的地方（城里和草坡营地那几格）一处都不放，前期给多少料是算好的。
const WHERE: Dictionary[Vector2i, Array] = {
	# 黑松山林
	Vector2i(2, 0): [["logs", 14.5, 62.0, -90.0, 0]],
	Vector2i(2, 1): [["graves", 14.0, 56.0, -90.0, 0], ["hunter", 46.0, 13.5, 180.0, 0]],
	# 桦树林
	Vector2i(2, 2): [["beehives", 14.0, -34.0, -90.0, 0]],
	Vector2i(3, 2): [["hunter", 28.0, -13.5, 0.0, 1]],
	Vector2i(4, 2): [["truck", 16.0, -13.5, 0.0, 0]],
	# 焦林
	Vector2i(4, 1): [["burnt", -43.0, -14.0, 0.0, 0]],
	Vector2i(5, 1): [["copter", 14.0, 50.0, -90.0, 0]],
	# 芦苇湖
	Vector2i(5, 2): [["picnic", -18.0, -13.5, 0.0, 0]],
	Vector2i(5, 4): [["boats", -14.0, 10.0, 90.0, 0]],
	# 雪松高地
	Vector2i(8, 0): [["mast", -14.0, 46.0, 90.0, 0]],
	Vector2i(8, 1): [["checkpoint", 14.0, -64.0, -90.0, 0]],
	Vector2i(8, 2): [["graves", 14.0, 46.0, -90.0, 1]],
	# 麦田草坡
	Vector2i(2, 3): [["billboard", 14.5, 25.0, -90.0, 0], ["water_tower", -13.5, -10.0, 90.0, 0]],
	# 采石岭
	Vector2i(8, 3): [["crushed", 14.0, 46.0, -90.0, 0], ["mine_cart", -14.0, -46.0, 90.0, 0]],
	# 采石场
	Vector2i(6, 4): [["truck", 31.0, -13.5, 0.0, 1]],
	Vector2i(7, 4): [["mine_cart", 13.5, 18.0, -90.0, 1]],
	Vector2i(8, 4): [["crushed", -37.0, -14.0, 0.0, 1]],
	# 红土峡谷
	Vector2i(5, 5): [["pump_jack", -14.0, 57.0, 90.0, 0]],
	Vector2i(7, 6): [["billboard", -14.5, 16.0, 90.0, 1]],
	Vector2i(6, 7): [["crushed", 43.0, -14.0, 0.0, 2]],
	# 江滩
	Vector2i(2, 7): [["barge", 17.0, 14.5, 180.0, 0]],
	Vector2i(3, 7): [["boats", -14.0, -28.0, 90.0, 1]],
	Vector2i(4, 7): [["truck", 46.0, 13.5, 180.0, 2]],
}

## 一处占多大：横着沿马路，竖着往里。从中心到马路中线大约 14 米。
const SIZE := Vector2(14.0, 11.0)

const _CANVAS := Color(0.55, 0.52, 0.38)
const _HULL := Color(0.62, 0.30, 0.22)


func _init(plan: ZonePlan) -> void:
	super(plan, 900 + plan.index)


## 这一格有小景点就摆上。要最后一个叫：前面那些东西的编号不变，旧存档里拆过的还对得上。
func settle() -> void:
	for site: Array in WHERE.get(WorldMap.cell(_plan.index), []):
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(site[3])), Vector3(site[1], 0, site[2]))
		_make_room(pose)
		_plan._plot = pose
		_plan.trodden.append(Vector3(site[1], site[2], 4.4))
		_pull_off()
		call("_" + site[0], site[4])
		_plan._plot = Transform3D.IDENTITY


## 占着地方的树和杂物挪到这一格别处，编号照旧；石头搬走，丧尸站到前面来。靠马路这边的树也挪开，不然挡着看不见。
func _make_room(pose: Transform3D) -> void:
	var box := pose * AABB(Vector3(-SIZE.x * 0.5, 0, -SIZE.y * 0.5), Vector3(SIZE.x, 1, SIZE.y))
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	_plan._clear.append(area)
	var view := pose * AABB(Vector3(-SIZE.x * 0.5, 0, 0), Vector3(SIZE.x, 1, SIZE.y * 0.5 + 5.0))
	var front := Rect2(view.position.x, view.position.z, view.size.x, view.size.z)
	_plan._clear.append(front)
	_plan.walls = _plan.walls.filter(func(wall: ZonePlan.Block) -> bool:
		return wall.shape != _S.BALL or not area.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z)))
	for spot in _plan.spots:
		if spot.area().intersects(area) or Lands.TREES.has(spot.prop) and spot.area().intersects(front):
			var at := Vector2.INF
			# 林子密的地方多找几回。
			for attempt in 6:
				at = _plan._open_spot(maxf(spot.area().size.x, spot.area().size.y) * 0.5)
				if at != Vector2.INF:
					break
			if at != Vector2.INF:
				spot.position = Vector3(at.x, 0, at.y)
	for foe in _plan.foes:
		if area.has_point(Vector2(foe.position.x, foe.position.z)):
			foe.position = pose * Vector3(_random.randf_range(-5.0, 5.0), 0, SIZE.y * 0.5)


## 从马路上拐进来的两道车辙，和一片压秃的土，看得出能停车。
func _pull_off() -> void:
	_disc(Vector2(0, 0.6), 5.2, Color(_soil.darkened(0.16), 0.75))
	for side: float in [-0.8, 0.8]:
		_ribbon(_curve([Vector2(-7.4 + side * 0.4, 9.0 - side * 0.6), Vector2(-4.2, 6.6 + side), Vector2(0.4, 5.0 + side), Vector2(5.4, 5.2 + side)]), 0.42, _deep(0.42, 0.6))


# ---- 车 ----

## 侧翻的厢式货车，后门摔开，货撒了一地。
func _truck(kind: int) -> void:
	var paint: Color = [_S.BLUE.lightened(0.12), _S.CAR_BODY.lightened(0.1), _S.RED][kind]
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(76.0)) * Basis(Vector3.BACK, deg_to_rad(-90.0)), Vector3(1.0, 1.36, -0.6))
	var cab := Sculpts.part("cab_van")
	_piece(pose, cab[0], cab[1], paint.darkened(0.1), Basis.IDENTITY, "cab_van")
	_piece(pose, Vector3(0, 1.95, 1.55), Vector3(2.60, 2.50, 5.0), paint, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 0.67, 1.55), Vector3(2.52, 0.08, 4.9), _S.RUST.darkened(0.45))
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 1.31, 1.95, 1.55), Vector3(0.03, 0.50, 4.4), [_S.YELLOW, _S.ORANGE, _S.WHITE][kind])
		_piece(pose, Vector3(side * 0.42, 0.56, 1.0), Vector3(0.14, 0.24, 6.0), _S.STEEL.darkened(0.3))
		_piece(pose, Vector3(side * 1.0, 0.45, 2.7), Vector3(0.92, 0.30, 0.92), Color.WHITE, Basis(Vector3.BACK, PI * 0.5), "tire")
		_piece(pose, Vector3(side * 1.0, 0.45, -2.2), Vector3(0.92, 0.26, 0.92), Color.WHITE, Basis(Vector3.BACK, PI * 0.5), "tire")
		# 后门一扇敞着，一扇耷拉着。
		_piece(pose, Vector3(side * 1.36, 1.95, 4.05 + 0.6), Vector3(0.06, 2.3, 1.24), paint.darkened(0.12), Basis(Vector3.UP, side * 0.3))
	_piece(pose, Vector3(0, 1.95, 4.04), Vector3(2.36, 2.26, 0.04), _S.BLACK)
	_wall(Vector3(0.6, 1.3, -1.6), Vector3(8.4, 2.6, 3.2), paint, false)
	_disc(Vector2(-4.0, 0.0), 1.1, Color(_SOOT, 0.75))
	match kind:
		0:
			for i in 7:
				_piece(_pose(Vector2(4.6 + i % 3 * 0.8, 1.2 + i * 0.52), i * 47.0), Vector3(0, 0.22, 0), Vector3(0.62, 0.44, 0.48), _S.SAND.lightened(0.08 * (i % 3)))
			_put("pallet", Vector2(2.4, 2.2), 20)
			_put("pallet", Vector2(-1.6, 2.6), -34)
		1:
			for i in 9:
				_part(Vector3(3.4 + i * 0.32, 0.12, 2.0 + sin(i * 2.1) * 0.7), Vector3(0.18, 3.2, 0.18), _S.STEEL, _S.ROD, Vector3(90, 40 + i * 11, 0))
			_put("rebar_pile", Vector2(-0.4, 2.0), 64)
			_put("bricks", Vector2(-3.4, 2.6), 16)
		_:
			for i in 4:
				_part(Vector3(3.2 + i * 0.9, 0.42, 1.6 + i % 2 * 0.9), Vector3(0.90, 0.80, 0.70), _S.WHITE.darkened(0.06 * i), _S.BOX, Vector3(0, i * 37, 0))
			_put("trash", Vector2(-2.6, 2.0))
			_put("pallet", Vector2(0.4, 2.4), 12)
	_put("suitcase", Vector2(5.6, 3.6), 40)


## 运木头的皮卡冲出弯道，原木滚了一坡。
func _logs(_kind: int) -> void:
	var car := Sculpts.part("pickup")
	var pose := _pose(Vector2(-2.6, -1.6), 62.0)
	pose.basis *= Basis(Vector3.RIGHT, 0.10)
	pose.origin.y = 0.14
	_piece(pose, car[0], car[1], Color(0.30, 0.42, 0.30), Basis.IDENTITY, "pickup")
	_wall(Vector3(-2.6, 0.8, -1.6), Vector3(4.2, 1.6, 3.0), _S.RUST, false)
	for i in 9:
		var row := 0 if i < 5 else (1 if i < 8 else 2)
		var at := Vector3(3.6, 0.24 + row * 0.40, -3.6 + (i - [0, 5, 8][row] + row * 0.5) * 0.50)
		_part(at, Vector3(0.48, 4.4, 0.48), _S.WOOD if i % 2 else _S.DARK_WOOD, _S.ROD, Vector3(0, 0, 90))
	_wall(Vector3(3.6, 0.6, -2.6), Vector3(4.4, 1.2, 2.4), _S.WOOD, false)
	for spill: Array in [[Vector2(0.4, 1.6), 24.0], [Vector2(3.0, 2.8), -12.0], [Vector2(-1.6, 3.8), 66.0]]:
		_part(Vector3(spill[0].x, 0.22, spill[0].y), Vector3(0.46, 3.8, 0.46), _S.WOOD, _S.ROD, Vector3(90, spill[1], 0))
	for at: Vector2 in [Vector2(-6.0, -3.8), Vector2(6.2, 0.8)]:
		_model("stump", _pose(at, at.x * 40.0))
	_put("log_pile", Vector2(5.4, 3.4), 80)
	_put("branches", Vector2(-4.6, 2.2), 30)
	_put("backpack", Vector2(-0.6, 0.6), 200)


## 逃难的车队在林火里烧成了壳。
func _burnt(_kind: int) -> void:
	_disc(Vector2(-1.0, -1.0), 4.8, Color(_SOOT, 0.7))
	_burnt_car("sedan", Vector2(-4.6, -2.2), 78.0)
	_burnt_car("pickup", Vector2(1.0, -3.4), 104.0)
	_burnt_car("sedan", Vector2(5.0, 0.0), 24.0)
	# 车顶上的行李架和烧剩的箱子。
	for i in 5:
		_part(Vector3(-2.6 + i * 1.1, 0.16, 0.6 + sin(i * 2.4) * 0.9), Vector3(0.6, 0.32, 0.42), _S.BLACK.lightened(0.03 * i), _S.SLAB, Vector3(0, i * 53, 0))
	_bones(Vector2(-1.6, 1.8), 1.6, 5)
	_model("burnt_b", _pose(Vector2(-6.2, -4.6), 40.0))
	_wall(Vector3(-6.2, 1.5, -4.6), Vector3(0.5, 3.0, 0.5), _S.WOOD, false)
	_put("tires", Vector2(-1.8, 3.4))
	_put("tires", Vector2(6.0, 3.8), 70)
	_put("barrel", Vector2(2.4, 1.6))


## 山上滚下来的大石头把车压扁了。石头照这里的地形上色。
func _crushed(kind: int) -> void:
	var tone: Color = [_S.ROCK, _S.ROCK.lightened(0.1), _S.RUST.lerp(_S.SAND, 0.35)][kind]
	var title := "sedan" if kind != 1 else "pickup"
	var car := Sculpts.part(title)
	var pose := _pose(Vector2(-0.6, -0.4), 66.0)
	_piece(pose, car[0] * Vector3(1, 0.62, 1), car[1] * Vector3(1.04, 0.62, 1), [_S.BLUE, _S.YELLOW.darkened(0.2), _S.CREAM][kind], Basis.IDENTITY, title)
	for stone: Array in [[Vector3(-1.4, 1.75, -1.0), 3.4, 20.0], [Vector3(2.6, 0.7, -3.6), 2.8, 110.0], [Vector3(-4.8, 0.6, -3.4), 2.3, 250.0], [Vector3(4.6, 0.35, -0.8), 1.4, 70.0], [Vector3(-3.4, 0.25, 1.6), 1.0, 160.0]]:
		var size: float = stone[1]
		_part(stone[0], Vector3(size, size * 0.8, size * 0.86), tone.darkened(size * 0.03), "rock_a", Vector3(8, stone[2], -10))
		if size > 1.2:
			_wall(Vector3(stone[0].x, 0.7, stone[0].z), Vector3(size * 0.86, 1.4, size * 0.74), tone, false)
	for i in 14:
		var way := Vector2.from_angle(TAU * i / 14.0) * _random.randf_range(2.6, 5.0)
		_part(Vector3(way.x, 0.10, way.y * 0.8), Vector3.ONE * _random.randf_range(0.2, 0.5), tone.darkened(_random.randf() * 0.2), "rock_c", Vector3(0, _random.randf() * 360.0, 0))
	_wall(Vector3(-0.6, 0.6, -0.4), Vector3(4.2, 1.2, 2.8), tone, false)
	_put("ore", Vector2(4.8, 2.6), 50)
	if kind == 2:
		_put("gun_crate", Vector2(1.6, 3.2), 14)
	else:
		_put("suitcase", Vector2(1.6, 2.8), 24)


# ---- 歇脚的人 ----

## 猎人的棚子：一块斜拉的布，架子上晾着皮，锅还吊在火上。
func _hunter(kind: int) -> void:
	var cloth: Color = [_CANVAS, _S.DENIM][kind]
	for x: float in [-4.6, -1.0]:
		_part(Vector3(x, 1.15, -1.6), Vector3(0.10, 2.3, 0.10), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(-2.8, 2.24, -1.6), Vector3(0.09, 4.2, 0.09), _S.DARK_WOOD, _S.ROD, Vector3(0, 0, 90))
	for i in 4:
		_part(Vector3(-4.25 + i * 0.97, 1.14, -2.75), Vector3(0.99, 0.05, 3.2), cloth.darkened(0.07 * (i % 2)), _S.SLAB, Vector3(-44, 0, 0))
	_part(Vector3(-2.8, 0.10, -2.3), Vector3(1.0, 0.18, 2.1), _S.CLOTH.darkened(0.2), _S.SOFT, Vector3(0, 86, 0))
	_wall(Vector3(-2.8, 0.6, -3.0), Vector3(3.8, 1.2, 1.6), cloth, false)
	# 晾皮子的架子。
	for x: float in [2.6, 5.4]:
		for lean: float in [-18.0, 18.0]:
			_part(Vector3(x, 1.1, -2.8 + signf(lean) * 0.34), Vector3(0.08, 2.35, 0.08), _S.WOOD, _S.ROD, Vector3(-lean, 0, 0))
	_part(Vector3(4.0, 2.08, -2.8), Vector3(0.08, 3.6, 0.08), _S.WOOD, _S.ROD, Vector3(0, 0, 90))
	for i in 3:
		_part(Vector3(3.1 + i * 0.9, 1.45, -2.8), Vector3(0.66, 1.15, 0.05), [_S.SAND, _S.DARK_WOOD.lightened(0.1), _S.CREAM][i].darkened(0.12), _S.SLAB, Vector3(0, 0, i * 4 - 4))
	_wall(Vector3(4.0, 0.9, -2.8), Vector3(3.0, 1.8, 0.7), _S.WOOD, false)
	# 火堆，三根棍吊一口锅。
	_disc(Vector2(0.8, 0.8), 1.1, Color(_SOOT, 0.85))
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0) * 0.62
		_part(Vector3(0.8 + way.x, 0.10, 0.8 + way.y), Vector3(0.34, 0.24, 0.30), _S.ROCK, _S.BALL)
	for i in 3:
		var way := Vector2.from_angle(TAU * i / 3.0 + 0.4)
		_part(Vector3(0.8 + way.x * 0.42, 0.80, 0.8 + way.y * 0.42), Vector3(0.06, 1.75, 0.06), _S.DARK_WOOD, _S.ROD, Vector3(-way.y * 27.0, 0, way.x * 27.0))
	_part(Vector3(0.8, 0.62, 0.8), Vector3(0.42, 0.30, 0.42), _S.BLACK, _S.ROD)
	_model("stump", _pose(Vector2(-0.9, 1.8), 30.0))
	_model("stump", _pose(Vector2(2.6, 1.4), 200.0))
	_put("log_pile", Vector2(-5.4, 1.8), 6)
	_put("bench", Vector2(1.0, 3.2), 180)
	_put("backpack", Vector2(-3.4, 0.2), 30)


## 湖边野餐：桌子、撑开的大伞、铺在地上的毯子，人没回来。
func _picnic(_kind: int) -> void:
	for side: float in [-1.0, 1.0]:
		_part(Vector3(-2.4, 0.42, -1.6 + side * 0.86), Vector3(2.2, 0.07, 0.34), _S.WOOD)
		_part(Vector3(-2.4 + side * 0.8, 0.38, -1.6), Vector3(0.10, 0.74, 1.7), _S.DARK_WOOD)
	_part(Vector3(-2.4, 0.78, -1.6), Vector3(2.2, 0.08, 0.86), _S.WOOD)
	_part(Vector3(-2.4, 1.5, -1.6), Vector3(0.07, 3.0, 0.07), _S.STEEL, _S.ROD)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		var at: Vector3 = Vector3(-2.4, 2.72, -1.6) + turn * Vector3(0, 0, 0.82)
		_plan.details.append([_plan._plot * at, Vector3(1.24, 0.05, 1.72), _S.RED if i % 2 else _S.CREAM, _S.SLAB, _plan._plot.basis * turn * Basis(Vector3.RIGHT, 0.36)])
	_wall(Vector3(-2.4, 0.5, -1.6), Vector3(2.2, 1.0, 2.0), _S.WOOD, false)
	# 格子毯、篮子和盘子。
	for i in 16:
		_part(Vector3(2.2 + (i % 4) * 0.55, 0.05, -1.4 + (i / 4) * 0.55), Vector3(0.55, 0.04, 0.55), _S.RED if (i + i / 4) % 2 else _S.CREAM)
	_part(Vector3(2.5, 0.24, -1.0), Vector3(0.52, 0.34, 0.36), _S.SAND, _S.BOX, Vector3(0, 24, 0))
	for at: Vector2 in [Vector2(3.4, -0.6), Vector2(3.0, 0.1)]:
		_part(Vector3(at.x, 0.09, at.y), Vector3(0.26, 0.03, 0.26), _S.WHITE, _S.ROD)
	# 三脚烤炉翻倒了。
	_part(Vector3(5.4, 0.34, -2.6), Vector3(0.66, 0.36, 0.66), _S.BLACK, _S.BALL, Vector3(70, 0, 20))
	_disc(Vector2(5.4, -1.8), 0.7, Color(_SOOT, 0.8))
	for i in 3:
		_part(Vector3(-5.0 + i * 0.5, 0.5, -3.6), Vector3(0.10, 1.0, 0.10), _S.DARK_WOOD, _S.ROD, Vector3(0, 0, 12 - i * 12))
	_put("table", Vector2(5.2, 1.4), 30)
	_put("bench", Vector2(0.0, 3.4), 180)
	_put("potatoes", Vector2(-5.2, 0.6), 20)


## 蜂箱：林子边上一排彩色的木箱，推倒了几只。
func _beehives(_kind: int) -> void:
	for i in 8:
		var row := i / 4
		var at := Vector2(-4.6 + (i % 4) * 2.3 + row * 0.9, -3.8 + row * 2.6)
		var down := i in [2, 5]
		var pose := _pose(at, _random.randf_range(-12, 12))
		if down:
			pose.basis *= Basis(Vector3.BACK, PI * 0.5)
			pose.origin.y = 0.34
		var paint: Color = [_S.YELLOW, _S.WATER, _S.CREAM, _S.LEAF.lightened(0.2)][(i * 3 + row) % 4]
		for x: float in [-0.24, 0.24]:
			_piece(pose, Vector3(x, 0.14, 0), Vector3(0.07, 0.28, 0.56), _S.DARK_WOOD)
		_piece(pose, Vector3(0, 0.52, 0), Vector3(0.66, 0.48, 0.60), paint, Basis.IDENTITY, _S.BOX)
		_piece(pose, Vector3(0, 0.94, 0), Vector3(0.62, 0.32, 0.56), paint.darkened(0.12), Basis.IDENTITY, _S.BOX)
		_piece(pose, Vector3(0, 1.14, 0), Vector3(0.78, 0.08, 0.72), _S.STEEL)
		_piece(pose, Vector3(0, 0.34, 0.31), Vector3(0.40, 0.05, 0.03), _S.BLACK)
		_wall(Vector3(at.x, 0.5, at.y), Vector3(0.8, 1.0, 0.7), paint, false)
	# 摔出来的蜂巢框。
	for i in 4:
		_part(Vector3(-0.4 + i * 0.7, 0.06, 0.6 + (i % 2) * 0.5), Vector3(0.52, 0.05, 0.34), _S.YELLOW.darkened(0.2), _S.SLAB, Vector3(0, i * 50, 0))
	_put("farm_tools", Vector2(5.4, -2.0), -60)
	_put("pallet", Vector2(4.4, 2.4), 30)
	_put("potatoes", Vector2(-3.8, 2.4), 12)


## 路边的几座新坟，木十字架，最边上那座只挖了一半。
func _graves(kind: int) -> void:
	for i in 4:
		var at := Vector2(-4.4 + i * 2.5, -2.4 + sin(i * 1.7) * 0.4)
		var dug := i == 3
		if dug:
			_stroke(at - Vector2(0, 0.7), at + Vector2(0, 0.7), 1.2, _deep(0.72, 0.95))
			_part(Vector3(at.x + 1.3, 0.20, at.y), Vector3(1.0, 0.62, 2.0), _soil.darkened(0.25), _S.BALL)
			# 铁锹还插在土里。
			_part(Vector3(at.x + 1.2, 0.95, at.y + 0.2), Vector3(0.06, 1.3, 0.06), _S.WOOD, _S.ROD, Vector3(0, 0, -14))
			_part(Vector3(at.x + 1.36, 1.60, at.y + 0.2), Vector3(0.26, 0.06, 0.06), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, -14))
			continue
		if kind == 1:
			# 冻土挖不动，用石头垒的。
			for j in 11:
				_part(Vector3(at.x + sin(j * 2.3) * 0.40, 0.16 + (j % 3) * 0.12, at.y - 0.9 + j * 0.18), Vector3(0.5, 0.36, 0.44), _S.ROCK.lightened(0.04 * (j % 4)), "rock_c", Vector3(0, j * 61, 0))
		else:
			_part(Vector3(at.x, 0.10, at.y), Vector3(1.15, 0.80, 2.2), _soil.darkened(0.3), _S.BALL)
		var lean := Vector3(0, 0, [5, -7, 3][i])
		_part(Vector3(at.x, 0.98, at.y - 1.3), Vector3(0.18, 1.96, 0.12), _S.WOOD.lightened(0.25), _S.SLAB, lean)
		_part(Vector3(at.x, 1.45, at.y - 1.3), Vector3(1.10, 0.18, 0.12), _S.WOOD.lightened(0.18), _S.SLAB, lean)
		_wall(Vector3(at.x, 0.6, at.y - 1.3), Vector3(0.6, 1.2, 0.3), _S.WOOD, false)
	# 坟头放着一顶安全帽和几束野花。
	_part(Vector3(-4.4, 0.56, -1.6), Vector3(0.34, 0.24, 0.40), _S.YELLOW, _S.BALL)
	for i in 6:
		_part(Vector3(-2.2 + i * 0.12, 0.52, -1.5 + (i % 2) * 0.12), Vector3(0.10, 0.12, 0.10), [_S.PURPLE.lightened(0.3), _S.WHITE][i % 2], _S.BALL)
	_model("snow_b" if kind == 1 else "tree_dead", _pose(Vector2(-6.0, -4.4), 60.0))
	_wall(Vector3(-6.0, 1.5, -4.4), Vector3(0.5, 3.0, 0.5), _S.WOOD, false)
	_put("fence", Vector2(-6.4, -0.6), 86)
	_put("fence", Vector2(-6.2, 2.0), 94)
	_put("stones", Vector2(5.4, 1.2), 20)
	_put("backpack", Vector2(1.6, 0.4), 150)


# ---- 水边 ----

## 拖着小船来钓鱼的：船从拖车上滑下来半截，鱼竿还架着。
func _boats(kind: int) -> void:
	var paint: Color = [Color(0.32, 0.50, 0.50), _S.RED.darkened(0.1)][kind]
	var cart := Sculpts.part("tow_cart")
	var pose := _pose(Vector2(-3.4, -1.8), 72.0)
	_piece(pose, cart[0], cart[1], Color.WHITE, Basis.IDENTITY, "tow_cart")
	_hull(Transform3D(pose.basis * Basis(Vector3.RIGHT, 0.30), Vector3(-2.2, 0.88, -1.4)), paint, 1.15)
	_wall(Vector3(-3.0, 0.7, -1.7), Vector3(4.2, 1.4, 2.6), paint, false)
	_hull(Transform3D(Basis.from_euler(Vector3(0, 0.5, PI)), Vector3(3.6, 0.44, -2.8)), _S.CREAM, 1.0)
	_wall(Vector3(3.6, 0.4, -2.8), Vector3(2.0, 0.8, 3.0), _S.CREAM, false)
	# 折叠椅、小冰箱和三根架着的鱼竿。
	for x: float in [0.2, 1.4]:
		_part(Vector3(x, 0.44, 1.0), Vector3(0.52, 0.06, 0.48), _S.LEAF if x < 1.0 else _S.ORANGE)
		_part(Vector3(x, 0.76, 0.76), Vector3(0.52, 0.56, 0.05), _S.LEAF if x < 1.0 else _S.ORANGE, _S.SLAB, Vector3(-14, 0, 0))
		for lean: float in [-32.0, 32.0]:
			_part(Vector3(x, 0.22, 1.0), Vector3(0.50, 0.60, 0.04), _S.STEEL, _S.SLAB, Vector3(lean, 0, 0))
	_part(Vector3(0.8, 0.22, 0.6), Vector3(0.50, 0.40, 0.36), _S.BLUE, _S.BOX)
	_part(Vector3(0.8, 0.44, 0.6), Vector3(0.54, 0.08, 0.40), _S.WHITE)
	for i in 3:
		_part(Vector3(-0.8 + i * 0.7, 1.0, -0.4 - i * 0.3), Vector3(0.03, 2.9, 0.03), _S.BLACK.lightened(0.15 * i), _S.ROD, Vector3(-52, i * 9, 0))
	_put("barrel", Vector2(5.6, 0.4))
	_put("tires", Vector2(-5.4, 2.6))
	_put("pallet", Vector2(3.4, 2.4), 24)


## 一条敞口小船，船头朝 -Z，长三米多。
func _hull(pose: Transform3D, paint: Color, size: float) -> void:
	pose.basis = pose.basis.scaled(Vector3.ONE * size)
	_piece(pose, Vector3(0, -0.04, 0), Vector3(0.9, 0.10, 3.0), _S.DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.56, 0.20, 0), Vector3(0.09, 0.46, 3.1), paint, Basis(Vector3.BACK, -side * 0.28))
		_piece(pose, Vector3(side * 0.29, 0.20, -1.85), Vector3(0.09, 0.44, 0.95), paint, Basis(Vector3.UP, side * 0.66))
	_piece(pose, Vector3(0, 0.20, 1.55), Vector3(1.15, 0.46, 0.09), paint)
	for z: float in [-0.7, 0.4]:
		_piece(pose, Vector3(0, 0.26, z), Vector3(1.05, 0.06, 0.28), _S.WOOD)


## 退潮搁浅的旧渔船，斜在沙滩上，锈穿了半边。
func _barge(_kind: int) -> void:
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(82.0)) * Basis(Vector3.BACK, 0.20), Vector3(0.0, 0.1, -2.2))
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 1.42, 0.95, 0.6), Vector3(0.16, 1.9, 7.0), _HULL, Basis(Vector3.BACK, -side * 0.22), _S.BOX)
		_piece(pose, Vector3(side * 0.86, 1.05, -3.9), Vector3(0.16, 1.9, 2.9), _HULL.darkened(0.06), Basis(Vector3.UP, side * 0.60) * Basis(Vector3.BACK, -side * 0.16), _S.BOX)
		_piece(pose, Vector3(side * 1.62, 1.88, 0.6), Vector3(0.20, 0.14, 7.0), _S.CREAM)
		_piece(pose, Vector3(side * 1.40, 0.42, 0.2 + side), Vector3(0.20, 0.7, 2.2), _S.RUST.darkened(0.35), Basis(Vector3.BACK, -side * 0.22))
	_piece(pose, Vector3(0, 0.95, 4.1), Vector3(3.0, 1.9, 0.16), _HULL, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 1.30, 0.4), Vector3(2.9, 0.10, 7.0), _S.WOOD.darkened(0.15))
	_piece(pose, Vector3(0, 2.20, 2.2), Vector3(1.9, 1.8, 2.0), _S.WHITE.darkened(0.08), Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 2.50, 1.18), Vector3(1.5, 0.64, 0.05), _S.GLASS)
	_piece(pose, Vector3(0, 3.16, 2.1), Vector3(2.3, 0.12, 2.5), _S.BLUE)
	_piece(pose, Vector3(0, 3.2, -1.4), Vector3(0.14, 4.0, 0.14), _S.WOOD, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(0, 3.0, -0.4), Vector3(0.10, 2.8, 0.10), _S.WOOD, Basis(Vector3.RIGHT, 0.9), _S.ROD)
	_wall(Vector3(0.0, 1.2, -2.2), Vector3(9.4, 2.4, 3.4), _HULL, false)
	# 渔网和浮球。
	for i in 7:
		_part(Vector3(-4.6 + i * 0.46, 0.14, 0.9 + sin(i * 1.9) * 0.4), Vector3(0.30, 0.28, 0.30), _S.ORANGE if i % 2 else _S.CREAM, _S.BALL)
	_stroke(Vector2(-5.0, 1.0), Vector2(-1.6, 1.4), 1.3, _deep(0.5, 0.8))
	_put("pallet", Vector2(1.4, 1.6), 18)
	_put("pallet", Vector2(4.0, 2.6), -28)
	_put("barrel", Vector2(-2.6, 2.8))


# ---- 立着的大家伙 ----

## 四条腿的铁皮水塔，漏下来的水泡出一片泥。
func _water_tower(_kind: int) -> void:
	var middle := Vector2(-1.0, -2.0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_part(Vector3(middle.x + x * 1.35, 2.7, middle.y + z * 1.35), Vector3(0.20, 5.5, 0.20), _S.DARK_WOOD, _S.SLAB, Vector3(z * -4.0, 0, x * 4.0))
	for side: float in [-1.0, 1.0]:
		for lean: float in [-38.0, 38.0]:
			_part(Vector3(middle.x, 2.6, middle.y + side * 1.36), Vector3(0.08, 4.2, 0.08), _S.STEEL, _S.ROD, Vector3(0, 0, lean))
			_part(Vector3(middle.x + side * 1.36, 2.6, middle.y), Vector3(0.08, 4.2, 0.08), _S.STEEL, _S.ROD, Vector3(lean, 0, 0))
	_part(Vector3(middle.x, 5.45, middle.y), Vector3(3.5, 0.18, 3.5), _S.WOOD)
	_part(Vector3(middle.x, 6.85, middle.y), Vector3(3.2, 2.7, 3.2), _S.CAR_BODY.lightened(0.25), _S.ROD)
	for y: float in [5.9, 6.85, 7.8]:
		_part(Vector3(middle.x, y, middle.y), Vector3(3.28, 0.10, 3.28), _S.RUST, _S.ROD)
	_part(Vector3(middle.x, 8.65, middle.y), Vector3(3.7, 0.95, 3.7), _S.RUST.darkened(0.1), _S.CONE)
	_part(Vector3(middle.x + 0.4, 2.8, middle.y), Vector3(0.18, 5.2, 0.18), _S.STEEL, _S.ROD)
	for i in 13:
		_part(Vector3(middle.x, 0.4 + i * 0.4, middle.y + 1.66), Vector3(0.5, 0.05, 0.05), _S.STEEL)
	_wall(Vector3(middle.x, 1.5, middle.y), Vector3(3.0, 3.0, 3.0), _S.DARK_WOOD, false)
	_disc(Vector2(middle.x + 0.5, middle.y + 1.8), 1.9, _deep(0.55, 0.8))
	_part(Vector3(3.6, 0.30, -2.6), Vector3(2.4, 0.56, 0.9), _S.STEEL.darkened(0.1), _S.BOX)
	_part(Vector3(3.6, 0.55, -2.6), Vector3(2.2, 0.04, 0.72), _S.WATER)
	_wall(Vector3(3.6, 0.3, -2.6), Vector3(2.4, 0.6, 0.9), _S.STEEL, false)
	_put("farm_tools", Vector2(-5.0, -1.4), 80)
	_put("pallet", Vector2(4.8, 1.4), 26)
	_put("barrel", Vector2(1.8, 0.8))


## 塌了一条腿的大广告牌，画皮掉了一半，露出后面的木条。
func _billboard(kind: int) -> void:
	var pose := Transform3D(Basis(Vector3.BACK, -0.13), Vector3(0, 0, -2.6))
	for x: float in [-3.0, 0.0, 3.0]:
		_piece(pose, Vector3(x, 1.7, -0.16), Vector3(0.24, 3.6, 0.24), _S.DARK_WOOD)
		_part(Vector3(x, 1.4, -4.1), Vector3(0.14, 3.7, 0.14), _S.DARK_WOOD, _S.SLAB, Vector3(38, 0, 0))
		_wall(Vector3(x, 1.0, -3.0), Vector3(0.5, 2.0, 1.2), _S.WOOD, false)
	var sky: Color = [_S.WATER.lightened(0.25), _S.ORANGE.lightened(0.1)][kind]
	var land: Color = [_S.LEAF.lightened(0.1), _S.RUST][kind]
	for i in 8:
		# 一竖条一竖条的画，缺了两条，还有一条耷拉着。
		var x := -3.5 + i
		_piece(pose, Vector3(x, 4.1, -0.06), Vector3(0.94, 0.12, 0.06), _S.WOOD)
		_piece(pose, Vector3(x, 5.6, -0.06), Vector3(0.94, 0.12, 0.06), _S.WOOD)
		if i in [2, 6]:
			continue
		var turn := Basis(Vector3.BACK, 0.42) if i == 7 else Basis.IDENTITY
		var drop := 0.7 if i == 7 else 0.0
		_piece(pose, Vector3(x, 5.35 - drop, 0.02), Vector3(0.98, 1.70, 0.07), sky.darkened(0.05 * (i % 3)), turn)
		_piece(pose, Vector3(x, 3.95 - drop, 0.02), Vector3(0.98, 1.10, 0.07), land.darkened(0.05 * (i % 2)), turn)
	# 太阳和一辆房车的剪影。
	_piece(pose, Vector3(-2.7, 5.55, 0.07), Vector3(0.9, 0.04, 0.9), _S.YELLOW, Basis(Vector3.RIGHT, PI * 0.5), _S.ROD)
	_piece(pose, Vector3(0.9, 4.55, 0.08), Vector3(2.3, 1.0, 0.05), _S.WHITE)
	_piece(pose, Vector3(1.0, 4.75, 0.11), Vector3(1.4, 0.32, 0.03), _S.GLASS)
	for x: float in [0.2, 1.6]:
		_piece(pose, Vector3(x, 4.04, 0.11), Vector3(0.42, 0.05, 0.42), _S.BLACK, Basis(Vector3.RIGHT, PI * 0.5), _S.ROD)
	for i in 3:
		_part(Vector3(-2.2 + i * 2.0, 0.08, -0.4 + (i % 2) * 0.8), Vector3(0.94, 0.07, 1.7), [sky, land, sky][i].darkened(0.12), _S.SLAB, Vector3(0, 30 + i * 47, 0))
	_put("trash", Vector2(-4.6, 0.4))
	_put("pallet", Vector2(3.6, 1.2), 16)
	_put("backpack", Vector2(0.6, 1.6), 200)


## 倒下来的信号塔，断成两截搭在地上，机柜还立着。
func _mast(_kind: int) -> void:
	_lattice(Vector3(-5.2, 0.2, -3.0), Vector3(-3.6, 3.4, -2.8), 0)
	_lattice(Vector3(-3.6, 3.4, -2.8), Vector3(6.4, 0.7, -1.0), 1)
	_part(Vector3(-5.2, 0.16, -3.0), Vector3(1.8, 0.32, 1.8), _S.CONCRETE)
	# 摔下来的锅。
	_part(Vector3(3.4, 0.62, 0.8), Vector3(1.7, 0.42, 1.7), _S.WHITE, _S.FLARE, Vector3(58, 30, 0))
	_part(Vector3(0.8, 0.40, 0.6), Vector3(1.1, 0.30, 1.1), _S.WHITE.darkened(0.08), _S.FLARE, Vector3(-40, 80, 20))
	_wall(Vector3(-4.6, 1.2, -2.9), Vector3(2.0, 2.4, 1.4), _S.RED, false)
	_wall(Vector3(3.6, 0.7, -1.4), Vector3(5.6, 1.4, 1.2), _S.RED, false)
	for i in 2:
		_part(Vector3(-1.4 + i * 1.3, 0.95, -4.4), Vector3(1.0, 1.7, 0.7), _S.STEEL.lightened(0.05), _S.BOX)
		_part(Vector3(-1.4 + i * 1.3, 1.0, -4.03), Vector3(0.80, 1.3, 0.03), _S.DARK_STEEL)
		_part(Vector3(-1.2 + i * 1.3, 1.5, -4.00), Vector3(0.10, 0.10, 0.03), _S.FIRE_GLOW)
	_wall(Vector3(-0.75, 0.9, -4.4), Vector3(2.4, 1.8, 0.7), _S.STEEL, false)
	_put("toolbox", Vector2(-2.0, 0.6), 24)
	_put("gun_crate", Vector2(5.0, 2.8), -20)


## 一截红白相间的铁塔架子，从 from 到 to。
func _lattice(from: Vector3, to: Vector3, first: int) -> void:
	var way := (to - from).normalized()
	var turn := Basis(Quaternion(Vector3.UP, way))
	var long := from.distance_to(to)
	var steps := ceili(long / 1.3)
	for i in steps:
		var tone := _S.RED if (i + first) % 2 else _S.STEEL.darkened(0.25)
		var at := from + way * (i + 0.5) * long / steps
		for x: float in [-0.42, 0.42]:
			for z: float in [-0.42, 0.42]:
				_turned(at + turn * Vector3(x, 0, z), Vector3(0.09, long / steps, 0.09), tone, turn)
		for k in 4:
			var side := Basis(Vector3.UP, PI * 0.5 * k)
			_turned(at + turn * side * Vector3(0, 0, 0.42), Vector3(0.05, 1.5, 0.05), tone, turn * side * Basis(Vector3.BACK, 0.58 if i % 2 else -0.58))


func _turned(at: Vector3, size: Vector3, tone: Color, turn: Basis, shape: Variant = _S.SLAB) -> void:
	_plan.details.append([_plan._plot * at, size, tone, shape, _plan._plot.basis * turn])


## 停在半道上的磕头机，旁边两截油管和漏出来的油。
func _pump_jack(_kind: int) -> void:
	_part(Vector3(-0.6, 0.18, -2.2), Vector3(7.0, 0.36, 1.8), _S.CONCRETE)
	for x: float in [-0.9, 0.9]:
		for z: float in [-0.6, 0.6]:
			_part(Vector3(-0.6 + x * 0.55, 2.0, -2.2 + z), Vector3(0.18, 3.7, 0.18), _S.YELLOW.darkened(0.15), _S.SLAB, Vector3(z * -10.0, 0, x * 16.0))
	var beam := Transform3D(Basis(Vector3.BACK, 0.22), Vector3(-0.6, 3.9, -2.2))
	_piece(beam, Vector3.ZERO, Vector3(6.2, 0.42, 0.32), _S.YELLOW.darkened(0.1))
	# 马头和配重。
	_piece(beam, Vector3(3.3, -0.30, 0), Vector3(0.7, 1.7, 0.40), _S.RED, Basis.IDENTITY, _S.BOX)
	_piece(beam, Vector3(3.66, -0.30, 0), Vector3(0.22, 1.3, 0.42), _S.RED.darkened(0.15))
	_part(Vector3(3.1, 2.1, -2.2), Vector3(0.05, 3.8, 0.05), _S.STEEL, _S.ROD)
	_part(Vector3(3.1, 0.55, -2.2), Vector3(0.44, 1.1, 0.44), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(-3.4, 1.5, -2.2), Vector3(0.9, 1.9, 0.9), _S.DARK_STEEL, _S.BOX, Vector3(0, 0, 24))
	_part(Vector3(-3.2, 2.5, -1.65), Vector3(0.14, 2.6, 0.14), _S.STEEL, _S.SLAB, Vector3(0, 0, 10))
	_part(Vector3(-3.4, 0.9, -2.2), Vector3(1.4, 1.0, 1.0), _S.CAR_BODY, _S.BOX)
	_wall(Vector3(-0.6, 1.2, -2.2), Vector3(7.4, 2.4, 1.8), _S.YELLOW, false)
	_disc(Vector2(3.0, -0.4), 1.5, Color(_SOOT, 0.92))
	_disc(Vector2(4.6, 0.6), 0.9, Color(_SOOT, 0.88))
	for i in 3:
		_part(Vector3(-4.0 + i * 0.36, 0.18, 1.2 + i * 0.1), Vector3(0.32, 3.6, 0.32), _S.RUST, _S.ROD, Vector3(0, 90, 88))
	_put("barrel", Vector2(5.2, -2.4))
	_put("tires", Vector2(-0.6, 1.4))
	_put("rebar_pile", Vector2(2.4, 2.8), 70)


# ---- 天上掉下来的、地下拉上来的 ----

## 摔在树桩中间的小直升机，尾巴断了，桨叶插在土里。
func _copter(_kind: int) -> void:
	var paint := _S.RED.lightened(0.05)
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(70.0)) * Basis(Vector3.BACK, 0.34), Vector3(-1.6, 0.25, -1.6))
	_piece(pose, Vector3(0, 1.15, -0.4), Vector3(2.1, 2.0, 3.6), paint, Basis.IDENTITY, _S.BALL)
	_piece(pose, Vector3(0, 1.30, -1.35), Vector3(1.7, 1.3, 1.7), _S.GLASS, Basis.IDENTITY, _S.BALL)
	_piece(pose, Vector3(0, 1.30, 0.6), Vector3(1.8, 1.5, 1.6), _S.WHITE, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 2.20, 0.2), Vector3(0.9, 0.5, 1.4), paint.darkened(0.15), Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(0, 2.62, 0.2), Vector3(0.18, 0.5, 0.18), _S.STEEL, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(1.04, 1.25, 0.2), Vector3(0.06, 1.1, 1.0), _S.BLACK)
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.95, 0.06, -0.3), Vector3(0.10, 3.2, 0.10), _S.DARK_STEEL, Basis(Vector3.RIGHT, PI * 0.5), _S.ROD)
	for blade: Array in [[0.5, 0.05], [2.2, -0.30]]:
		_piece(pose, Vector3(cos(blade[0]) * 1.9, 2.80, 0.2 - sin(blade[0]) * 1.9), Vector3(3.8, 0.05, 0.30), _S.DARK_STEEL, Basis(Vector3.UP, blade[0]) * Basis(Vector3.BACK, blade[1]))
	# 摔断的尾巴和插在地上的桨叶。
	_part(Vector3(3.8, 0.62, -3.0), Vector3(0.62, 3.8, 0.62), paint, _S.ROD, Vector3(0, 20, 82))
	_part(Vector3(5.6, 1.15, -3.6), Vector3(0.9, 1.5, 0.12), _S.WHITE, _S.SLAB, Vector3(0, 20, -12))
	_part(Vector3(1.6, 1.2, 0.8), Vector3(0.28, 2.9, 0.06), _S.DARK_STEEL, _S.SLAB, Vector3(16, 30, 20))
	_wall(Vector3(-1.6, 1.0, -1.6), Vector3(3.6, 2.0, 2.6), paint, false)
	_wall(Vector3(4.0, 0.5, -3.1), Vector3(3.8, 1.0, 1.0), paint, false)
	_ribbon(_curve([Vector2(6.4, 1.6), Vector2(3.0, 0.4), Vector2(-0.6, -1.0)]), 2.0, _deep(0.6, 0.85))
	_disc(Vector2(-1.8, -1.4), 3.2, Color(_SOOT, 0.75))
	_model("stump", _pose(Vector2(5.4, 0.2), 10.0))
	_put("toolbox", Vector2(-5.2, 0.8), 40)
	_put("backpack", Vector2(1.0, 2.6), 120)


## 矿洞口拉出来的一截小铁轨，矿车翻在尽头。
func _mine_cart(kind: int) -> void:
	for i in 11:
		_part(Vector3(-5.2 + i * 0.95, 0.06, -1.6), Vector3(0.24, 0.12, 1.7), _S.DARK_WOOD.darkened(0.05 * (i % 3)))
	for z: float in [-0.52, 0.52]:
		_part(Vector3(-0.6, 0.18, -1.6 + z), Vector3(10.2, 0.12, 0.09), _S.RUST)
	_cart(_pose(Vector2(-3.6, -1.6), 90.0), _S.ROCK.darkened(0.1), true)
	_cart(Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.BACK, 1.45), Vector3(3.6, 0.72, -1.0)), _S.RUST, false)
	_wall(Vector3(-3.6, 0.7, -1.6), Vector3(2.0, 1.4, 1.3), _S.RUST, false)
	_wall(Vector3(3.6, 0.6, -1.2), Vector3(1.8, 1.2, 1.9), _S.RUST, false)
	for i in 12:
		var out := Vector2(4.6 + _random.randf_range(-0.6, 1.6), 0.2 + _random.randf_range(-0.9, 1.4))
		_part(Vector3(out.x, 0.12, out.y), Vector3.ONE * _random.randf_range(0.24, 0.5), _S.ROCK.darkened(_random.randf() * 0.25), "rock_c", Vector3(0, i * 67, 0))
	# 撑洞口的木架子，洞早塌了。
	for z: float in [-2.9, -0.3]:
		_part(Vector3(-5.8, 1.2, z), Vector3(0.28, 2.4, 0.28), _S.WOOD, _S.SLAB, Vector3(0, 0, 4))
	_part(Vector3(-5.8, 2.46, -1.6), Vector3(0.32, 0.30, 3.3), _S.WOOD.darkened(0.1), _S.SLAB, Vector3(6, 0, 0))
	for i in 5:
		_part(Vector3(-6.4, 0.5 + (i % 2) * 0.7, -2.8 + i * 0.6), Vector3(1.2, 1.1, 1.0), _S.ROCK.darkened(0.04 * i), "rock_a", Vector3(0, i * 70, 0))
	_wall(Vector3(-6.2, 1.0, -1.6), Vector3(1.2, 2.0, 3.2), _S.ROCK, false)
	_put("ore", Vector2(0.2, 1.4), 20)
	if kind == 1:
		_put("gun_crate", Vector2(-3.0, 1.6), 12)
	else:
		_put("barrel", Vector2(-2.6, 1.8))


func _cart(pose: Transform3D, tone: Color, full: bool) -> void:
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.52, 0.86, 0), Vector3(0.07, 0.80, 1.7), _S.RUST, Basis(Vector3.BACK, -side * 0.16))
		_piece(pose, Vector3(0, 0.86, side * 0.86), Vector3(1.06, 0.80, 0.07), _S.RUST.darkened(0.1), Basis(Vector3.RIGHT, side * 0.12))
		for z: float in [-0.5, 0.5]:
			_piece(pose, Vector3(side * 0.50, 0.30, z), Vector3(0.40, 0.09, 0.40), _S.DARK_STEEL, Basis(Vector3.BACK, PI * 0.5), _S.ROD)
	_piece(pose, Vector3(0, 0.46, 0), Vector3(0.94, 0.08, 1.6), _S.DARK_STEEL)
	if full:
		for i in 6:
			_piece(pose, Vector3((i % 2 - 0.5) * 0.46, 1.16, -0.55 + (i / 2) * 0.55), Vector3(0.56, 0.44, 0.56), tone.lightened(0.05 * (i % 3)), Basis(Vector3.UP, i * 1.3), "rock_c")


# ---- 封锁线 ----

## 军队撤走时扔下的检查站：沙袋、横杆、铁马，路灯架还支着。
func _checkpoint(_kind: int) -> void:
	_sandbags(Vector2(-4.2, -0.8), 0.0)
	_sandbags(Vector2(-4.2, -3.6), 0.0)
	_sandbags(Vector2(-5.9, -2.2), 90.0)
	_barricade(Vector2(3.4, 1.2), 8.0, false)
	_barricade(Vector2(5.4, -0.6), -36.0, true)
	# 断了的横杆。
	_part(Vector3(0.0, 0.55, 0.4), Vector3(0.36, 1.1, 0.36), _S.YELLOW, _S.BOX)
	for i in 6:
		_part(Vector3(0.5 + i * 0.52, 1.10 + i * 0.17, 0.4), Vector3(0.56, 0.12, 0.10), _S.RED if i % 2 else _S.WHITE, _S.SLAB, Vector3(0, 0, 18))
	_wall(Vector3(0.0, 0.55, 0.4), Vector3(0.4, 1.1, 0.4), _S.YELLOW, false)
	# 帆布顶的岗亭架子，四面空着。
	for x: float in [0.6, 4.2]:
		for z: float in [-4.8, -2.4]:
			_part(Vector3(x, 1.2, z), Vector3(0.10, 2.4, 0.10), _S.STEEL, _S.ROD)
			_wall(Vector3(x, 1.2, z), Vector3(0.2, 2.4, 0.2), _S.STEEL, false)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(2.4, 2.66, -3.6 + side * 0.72), Vector3(4.0, 0.06, 1.62), _CANVAS.darkened(0.12), _S.SLAB, Vector3(side * 22, 0, 0))
	_part(Vector3(2.4, 0.74, -3.8), Vector3(1.9, 0.07, 0.8), _S.DARK_LEAF)
	_part(Vector3(2.0, 0.96, -3.8), Vector3(0.56, 0.36, 0.30), _S.BLACK)
	for x: float in [1.6, 3.2]:
		_part(Vector3(x, 0.36, -3.8), Vector3(0.06, 0.72, 0.7), _S.DARK_STEEL)
	_put("cones", Vector2(6.0, 2.6))
	_put("tires", Vector2(-1.8, -2.2))
	_put("gun_crate", Vector2(-3.6, -2.2), 90)
