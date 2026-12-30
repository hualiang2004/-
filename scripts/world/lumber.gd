class_name Lumber
extends Staging
## 大山的伐木站：从加油站往北，右转去采石岭的路口。锯木棚、吊原木的木头架子、自己住的帐篷，门前一棵刚放倒的松树压着人。
## 放在这一格最后，用自己的骰子：前面那些东西的编号不变，旧存档还对得上。改了位置要重画底图，见 tools/bake_ground.gd。

## 在哪一格，离格子中心的 x、z。正面朝南，朝着马路。
const WHERE := Vector2i(5, 4)
const _AT := Vector2(24.0, -14.0)
## 占多大：横着沿马路，竖着往里。
const _SPACE := Rect2(-12.5, -7.5, 25.0, 15.5)

const _CANVAS := Color(0.72, 0.50, 0.26)
const _FRESH := Color(0.86, 0.66, 0.40) ## 刚锯开的木头
const _BARK := Color(0.42, 0.287, 0.168) ## 木头色调暗三成
const _DUST := Color(0.80, 0.63, 0.40)


func _init(plan: ZonePlan) -> void:
	super(plan, 5400 + plan.index)


func settle() -> void:
	if WorldMap.cell(_plan.index) != WHERE:
		return
	_make_room()
	_plan._plot = _pose(_AT, 0.0)
	_ground_marks()
	_mill(Vector2(-6.6, -3.2))
	_derrick(Vector2(3.6, -5.0))
	_camp(Vector2(9.6, -2.6))
	_felled(Vector2(1.6, 3.2))
	_gate()
	_put("log_pile", Vector2(-1.0, -6.2), 90)
	_put("log_pile", Vector2(10.6, 3.6), 80)
	_put("toolbox", Vector2(-10.6, -1.2), 90)
	_put("branches", Vector2(6.8, 5.8), 20)
	_plan._plot = Transform3D.IDENTITY


## 占着地方的树和杂物挪到这一格别处，编号照旧；石头搬走，丧尸赶到外面去。
func _make_room() -> void:
	var area := Rect2(_SPACE.position + _AT, _SPACE.size)
	_plan._clear.append(area)
	_plan.walls = _plan.walls.filter(func(wall: ZonePlan.Block) -> bool:
		return wall.shape != _S.BALL or not area.intersects(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z)))
	for spot in _plan.spots:
		if not spot.area().intersects(area):
			continue
		var at := Vector2.INF
		for attempt in 6:
			at = _plan._open_spot(maxf(spot.area().size.x, spot.area().size.y) * 0.5)
			if at != Vector2.INF:
				break
		if at != Vector2.INF:
			spot.position = Vector3(at.x, _plan.relief.at(at + Vector2(_plan.origin.x, _plan.origin.z)), at.y)
	for foe in _plan.foes:
		if area.grow(8.0).has_point(Vector2(foe.position.x, foe.position.z)):
			foe.position = Vector3(_AT.x + 30.0, foe.position.y, _AT.y - 24.0)


# ---- 地上 ----

## 从马路拐进来的车辙，踩秃的土，锯木棚前面一大片木屑。
func _ground_marks() -> void:
	for bare: Vector2 in [Vector2(-7, -1), Vector2(0, 1), Vector2(7, 0)]:
		_plan.trodden.append(Vector3(bare.x + _AT.x, bare.y + _AT.y, 5.2))
	for side: float in [-0.8, 0.8]:
		_ribbon(_curve([Vector2(-11.6 + side * 0.4, 9.6 - side * 0.6), Vector2(-8.4, 6.2 + side), Vector2(-4.0, 4.6 + side), Vector2(-3.0, 2.0 + side)]), 0.42, _deep(0.42, 0.6))
	for heap: Vector3 in [Vector3(-6.0, 0.6, 2.4), Vector3(-9.6, -0.6, 1.4), Vector3(0.6, 3.4, 2.2), Vector3(4.6, 3.8, 1.3), Vector3(8.0, 0.8, 1.1)]:
		_disc(Vector2(heap.x, heap.y), heap.z, Color(_DUST, 0.75))


# ---- 锯木棚 ----

## 四面敞着的铁皮棚，里头一台大锯台，原木推到一半停在那儿。
func _mill(at: Vector2) -> void:
	var long := 9.6
	var deep := 5.6
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block_post(at + Vector2(x * (long * 0.5 - 0.3), z * (deep * 0.5 - 0.3)), 3.3)
	_tin_roof(at, Vector2(long, deep), 3.3)
	# 后面半截挡风的木板墙。
	for i in 11:
		var tall := 1.5 + 0.25 * sin(i * 2.7)
		_part(Vector3(at.x - long * 0.5 + 0.7 + i * 0.82, tall * 0.5, at.y - deep * 0.5 + 0.2), Vector3(0.74, tall, 0.07), _S.WOOD.darkened(0.07 * (i % 4)), _S.SLAB, Vector3(0, 0, sin(i * 5.1) * 2.0))
	_wall(Vector3(at.x, 0.8, at.y - deep * 0.5 + 0.2), Vector3(long - 0.6, 1.6, 0.16), _S.WOOD, false)
	# 锯台：两道轨，立着的圆锯片，轨上那根原木锯开了一道。
	var bench := at + Vector2(0.4, 0.2)
	for z: float in [-0.42, 0.42]:
		_part(Vector3(bench.x, 0.74, bench.y + z), Vector3(6.4, 0.14, 0.14), _S.STEEL.darkened(0.25))
	for i in 5:
		_part(Vector3(bench.x - 2.8 + i * 1.4, 0.35, bench.y), Vector3(0.16, 0.70, 1.05), _S.DARK_WOOD)
	_part(Vector3(bench.x - 1.4, 1.10, bench.y), Vector3(0.58, 3.2, 0.58), _BARK, _S.ROD, Vector3(0, 0, 90))
	for x: float in [-3.02, 0.22]:
		_part(Vector3(bench.x + x, 1.10, bench.y), Vector3(0.50, 0.04, 0.50), _FRESH, _S.ROD, Vector3(0, 0, 90))
	_part(Vector3(bench.x + 0.5, 1.04, bench.y), Vector3(1.36, 0.035, 1.36), _S.STEEL, _S.ROD, Vector3(90, 0, 0))
	for i in 16:
		var way := Vector2.from_angle(TAU * i / 16.0) * 0.70
		_part(Vector3(bench.x + 0.5 + way.x, 1.04 + way.y, bench.y), Vector3(0.13, 0.13, 0.03), _S.STEEL.darkened(0.15), _S.SLAB, Vector3(0, 0, 45.0 + 360.0 * i / 16.0))
	_part(Vector3(bench.x + 0.5, 1.04, bench.y + 0.06), Vector3(0.24, 0.10, 0.24), _S.RED, _S.ROD, Vector3(90, 0, 0))
	for i in 3:
		_part(Vector3(bench.x + 2.0, 0.86 + i * 0.07, bench.y - 0.1 + i * 0.05), Vector3(2.4, 0.06, 0.44), _FRESH.darkened(0.06 * i))
	_wall(Vector3(bench.x, 0.7, bench.y), Vector3(6.4, 1.4, 1.1), _S.WOOD, false)
	# 带锯片转的柴油机，皮带还挂着。
	var engine := bench + Vector2(1.2, -1.7)
	_part(Vector3(engine.x, 0.55, engine.y), Vector3(1.3, 0.8, 0.75), _S.ORANGE.darkened(0.15), _S.BOX)
	_part(Vector3(engine.x + 0.35, 1.25, engine.y), Vector3(0.12, 0.9, 0.12), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(engine.x - 0.72, 0.62, engine.y + 0.1), Vector3(0.62, 0.10, 0.62), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, 90))
	_part(Vector3(engine.x - 0.74, 0.82, engine.y + 0.86), Vector3(0.10, 0.03, 1.6), _S.BLACK, _S.SLAB, Vector3(-14, 0, 0))
	_wall(Vector3(engine.x, 0.6, engine.y), Vector3(1.4, 1.2, 0.8), _S.ORANGE, false)
	# 锯好的板子码在棚边，锯末堆在下风口。
	for i in 7:
		_part(Vector3(at.x + 2.7 + 0.04 * (i % 3), 0.10 + i * 0.11, at.y + 1.9), Vector3(2.9, 0.08, 0.9), _FRESH.darkened(0.05 * (i % 3)))
	_wall(Vector3(at.x + 2.7, 0.45, at.y + 1.9), Vector3(2.9, 0.9, 0.9), _S.WOOD, false)
	_part(Vector3(at.x - 3.7, 0.30, at.y + 1.5), Vector3(1.9, 0.9, 1.7), _DUST, _S.CONE)
	_part(Vector3(at.x - 3.0, 0.16, at.y + 2.0), Vector3(1.2, 0.5, 1.1), _DUST.darkened(0.06), _S.CONE)
	# 棚檐下的灯，天黑老远看得见。
	for x: float in [-2.4, 2.4]:
		_part(Vector3(at.x + x, 2.86, at.y + 2.5), Vector3(0.26, 0.30, 0.26), _S.WARM_GLOW)
		_part(Vector3(at.x + x, 3.08, at.y + 2.5), Vector3(0.52, 0.14, 0.52), _S.DARK_STEEL, _S.CONE)


## 单坡的铁皮顶，前高后低：一张压一张，新旧不一，掀掉的那张用油布补着。
func _tin_roof(at: Vector2, size: Vector2, base: float) -> void:
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.ceiling = base
	roof.box = AABB(Vector3(at.x - size.x * 0.5, base - 0.1, at.y - size.y * 0.5), Vector3(size.x, 1.6, size.y))
	var lean := atan2(0.9, size.y)
	var turn := Basis(Vector3.RIGHT, -lean)
	var middle := Vector3(at.x, base + 0.55, at.y)
	var reach := size.y + 1.1
	for x: float in [-0.5, -0.17, 0.17, 0.5]:
		roof.parts.append([middle + Vector3(x * (size.x - 0.6), -0.10, 0), Vector3(0.14, 0.18, reach - 0.3), _S.DARK_WOOD, _S.SLAB, turn])
	for z: float in [-1.0, 1.0]:
		roof.parts.append([middle + turn * Vector3(0, -0.24, z * (size.y * 0.5 - 0.3)), Vector3(size.x, 0.20, 0.18), _S.DARK_WOOD, _S.SLAB, turn])
	const SHEETS := 11
	var wide := (size.x + 1.0) / SHEETS
	for i in SHEETS:
		var from := middle + Vector3((i - (SHEETS - 1) * 0.5) * wide, 0, 0)
		if i == 7:
			roof.parts.append([from + turn * Vector3(0, 0.05, 0.3), Vector3(wide * 1.5, 0.05, reach * 0.8), _S.BLUE.darkened(0.12), _S.SLAB, turn * Basis(Vector3.UP, 0.04)])
			continue
		var tone: Color = [_S.RUST, _S.STEEL.darkened(0.12), _S.RUST.darkened(0.12), _S.RUST.lightened(0.08), _S.STEEL.darkened(0.24)][i * 3 % 5]
		var sheet := turn * Basis(Vector3.UP, _random.randf_range(-0.012, 0.012))
		roof.parts.append([from + sheet * Vector3(0, 0.02 + 0.03 * (i % 2), _random.randf_range(-0.12, 0.12)), Vector3(wide + 0.08, 0.05, reach), tone, _S.SLAB, sheet])
		for rib in 3:
			roof.parts.append([from + sheet * Vector3((rib - 1) * wide * 0.33, 0.06 + 0.03 * (i % 2), 0), Vector3(0.08, 0.05, reach), tone.darkened(0.08), _S.SLAB, sheet])
	_plan.roofs.append(roof)


func _block_post(at: Vector2, tall: float) -> void:
	_part(Vector3(at.x, tall * 0.5, at.y), Vector3(0.28, tall, 0.28), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(at.x, tall * 0.5, at.y), Vector3(0.28, tall, 0.28), _S.DARK_WOOD, false)


# ---- 吊架和原木 ----

## 三脚的木头吊架，钢绳上还挂着一根原木。比树高，在马路上就看得见。
func _derrick(at: Vector2) -> void:
	var top := Vector3(at.x, 8.6, at.y)
	for foot: Vector2 in [Vector2(-2.6, -1.4), Vector2(2.6, -1.4), Vector2(0.0, 2.6)]:
		var from := Vector3(at.x + foot.x, 0.0, at.y + foot.y)
		_beam(from, top + (top - from).normalized() * 0.5, 0.30, _S.DARK_WOOD)
		_wall(Vector3(from.x, 1.0, from.z) + Vector3(-foot.x, 0, -foot.y) * 0.08, Vector3(0.5, 2.0, 0.5), _S.WOOD, false)
	_part(top + Vector3(0, 0.05, 0), Vector3(0.7, 0.36, 0.7), _S.RUST, _S.ROD)
	_part(top + Vector3(0, 0.75, 0), Vector3(0.10, 1.1, 0.10), _S.DARK_WOOD, _S.ROD)
	_part(top + Vector3(0.42, 1.05, 0), Vector3(0.78, 0.44, 0.03), _S.ORANGE)
	_part(Vector3(at.x, 6.2, at.y), Vector3(0.05, 4.4, 0.05), _S.DARK_STEEL, _S.ROD)
	_part(Vector3(at.x, 4.05, at.y), Vector3(0.24, 0.30, 0.24), _S.YELLOW.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(at.x, 3.95, at.y), Vector3(at.x + side * 1.0, 3.35, at.y), 0.05, _S.DARK_STEEL)
	_log(Vector3(at.x, 3.05, at.y), 4.6, 0.56, Vector3(0, 12, 86))
	# 底下码好的原木，一层比一层少。
	for row in 3:
		for i in 4 - row:
			_log(Vector3(at.x + 0.15 * (i % 2), 0.29 + row * 0.49, at.y - 0.9 + (i - (3 - row) * 0.5) * 0.57), 5.0, 0.56, Vector3(0, 0, 90))
	_wall(Vector3(at.x, 0.75, at.y - 0.9), Vector3(5.0, 1.5, 2.3), _S.WOOD, false)


## 一根原木，两头是新茬。
func _log(at: Vector3, long: float, thick: float, turn: Vector3) -> void:
	var shade := _random.randf_range(0.86, 1.14)
	_part(at, Vector3(thick, long, thick), Color(_BARK.r * shade, _BARK.g * shade, _BARK.b * shade), _S.ROD, turn)
	_part(at, Vector3(thick * 0.82, long + 0.05, thick * 0.82), _FRESH, _S.ROD, turn)


## 从一点连到另一点的圆木。
func _beam(from: Vector3, to: Vector3, thick: float, tone: Color) -> void:
	var up := (to - from).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_piece(Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5), Vector3.ZERO, Vector3(thick, from.distance_to(to), thick), tone, Basis.IDENTITY, _S.ROD)


# ---- 住的地方 ----

## 帆布搭的人字帐篷，门口一堆火、两截当凳子的木头，绳上晾着衣服。
func _camp(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x + side * 0.85, 1.05, at.y - 1.4), Vector3(0.06, 2.75, 3.4), _CANVAS.darkened(0.10 if side > 0.0 else 0.0), _S.SLAB, Vector3(0, 0, side * 39.0))
	_part(Vector3(at.x, 1.0, at.y - 3.0), Vector3(1.7, 1.7, 0.05), _CANVAS.darkened(0.2), _S.SLAB, Vector3(0, 0, 45))
	_beam(Vector3(at.x, 2.08, at.y - 3.3), Vector3(at.x, 2.08, at.y + 0.6), 0.10, _S.DARK_WOOD)
	for z: float in [-3.2, 0.4]:
		_part(Vector3(at.x, 1.05, at.y + z), Vector3(0.10, 2.1, 0.10), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(at.x, 0.12, at.y - 1.5), Vector3(0.95, 0.20, 2.1), _S.CLOTH, _S.BOX)
	_part(Vector3(at.x, 0.28, at.y - 2.3), Vector3(0.70, 0.16, 0.40), _S.CREAM, _S.BOX)
	_wall(Vector3(at.x, 1.0, at.y - 1.4), Vector3(2.6, 2.0, 3.3), _CANVAS, false)
	var fire := at + Vector2(-0.6, 2.2)
	_disc(fire, 0.9, Color(_SOOT, 0.8))
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0) * 0.46
		_part(Vector3(fire.x + way.x, 0.09, fire.y + way.y), Vector3(0.28, 0.20, 0.24), _S.ROCK.darkened(0.05 * (i % 3)), _S.BALL)
	for i in 3:
		_part(Vector3(fire.x, 0.14, fire.y), Vector3(0.11, 0.70, 0.11), _SOOT.lightened(0.05), _S.ROD, Vector3(90, i * 60.0, 0))
	_part(Vector3(fire.x, 0.17, fire.y), Vector3(0.22, 0.12, 0.22), _S.FIRE_GLOW, _S.CONE)
	for stool: Vector2 in [Vector2(-1.35, 0.3), Vector2(1.3, 0.5)]:
		_part(Vector3(fire.x + stool.x, 0.22, fire.y + stool.y), Vector3(0.52, 0.44, 0.52), _BARK, _S.ROD)
		_part(Vector3(fire.x + stool.x, 0.45, fire.y + stool.y), Vector3(0.44, 0.03, 0.44), _FRESH, _S.ROD)
	# 晾衣绳从帐篷拉到旁边的杆子。
	var pole := Vector3(at.x + 2.4, 0, at.y + 1.6)
	_part(pole + Vector3(0, 1.0, 0), Vector3(0.09, 2.0, 0.09), _S.DARK_WOOD, _S.ROD)
	_beam(Vector3(at.x, 2.04, at.y + 0.4), pole + Vector3(0, 1.9, 0), 0.02, _S.CREAM)
	for cloth: Array in [[0.38, _S.CLOTH], [0.62, _S.DENIM], [0.82, _S.CREAM]]:
		var hang := Vector3(at.x, 2.04, at.y + 0.4).lerp(pole + Vector3(0, 1.9, 0), cloth[0])
		_part(hang - Vector3(0, 0.34, 0), Vector3(0.46, 0.62, 0.03), cloth[1], _S.SLAB, Vector3(0, -27, 3))
	# 劈柴的木墩，斧头还砍在上面。
	var block := at + Vector2(-3.0, 1.2)
	_model("stump", _pose(block, 40.0))
	var axe := Sculpts.part("tool_axe_2")
	# 斧刃吃进木墩里，柄斜着翘起来。
	var held := Basis(Vector3.UP, -2.2) * Basis(Vector3.RIGHT, 0.55)
	_piece(Transform3D(held, Vector3(block.x, 0.36, block.y) - held * Vector3(0, -0.26, 0.74)), axe[0], axe[1], Color.WHITE, Basis.IDENTITY, "tool_axe_2")
	for i in 6:
		_part(Vector3(block.x - 0.7 + i * 0.26, 0.10, block.y + 0.8 + 0.22 * sin(i * 2.3)), Vector3(0.14, 0.15, 0.5), _FRESH.darkened(0.05 * (i % 3)), _S.SLAB, Vector3(0, i * 41, 0))


# ---- 压着人的那棵树 ----

## 刚放倒的松树：树干那一段是单独一件（logger_trunk），锯得开；树梢在东边，树桩在西边。人坐在树干北边，面朝马路。
func _felled(at: Vector2) -> void:
	_plan._mark("logger", at.x, at.y - 1.0)
	_plan._mark("logger_trunk", at.x, at.y)
	_model("stump", _pose(at + Vector2(-4.0, 0.3), 10.0))
	var crown := Sculpts.part("pine_a")
	var pose := Transform3D(Basis(Vector3.UP, -0.06) * Basis(Vector3.BACK, -PI * 0.5), Vector3(at.x + 2.2, 0.62, at.y))
	_piece(pose, crown[0] * Vector3(0.5, 0.75, 0.5), crown[1] * Vector3(0.5, 0.75, 0.5), crown[2], Basis.IDENTITY, "pine_a")


## 路边的招牌：两根桩子夹一块板，板上钉着圆锯片。
func _gate() -> void:
	var at := Vector2(-10.9, 6.2)
	for x: float in [-1.5, 1.5]:
		_part(Vector3(at.x + x, 1.35, at.y), Vector3(0.24, 2.7, 0.24), _S.DARK_WOOD, _S.ROD)
	_part(Vector3(at.x, 2.0, at.y), Vector3(3.5, 0.95, 0.12), _S.WOOD, _S.SLAB, Vector3(0, 0, -2))
	_part(Vector3(at.x, 2.62, at.y), Vector3(3.7, 0.16, 0.30), _S.DARK_WOOD, _S.SLAB, Vector3(0, 0, -2))
	_part(Vector3(at.x, 2.0, at.y + 0.10), Vector3(0.84, 0.05, 0.84), _S.STEEL, _S.ROD, Vector3(90, 0, 0))
	for i in 12:
		var way := Vector2.from_angle(TAU * i / 12.0) * 0.43
		_part(Vector3(at.x + way.x, 2.0 + way.y, at.y + 0.10), Vector3(0.12, 0.12, 0.04), _S.STEEL.darkened(0.15), _S.SLAB, Vector3(0, 0, 45.0 + 30.0 * i))
	_part(Vector3(at.x, 2.0, at.y + 0.13), Vector3(0.16, 0.05, 0.16), _S.RED, _S.ROD, Vector3(90, 0, 0))
	_wall(Vector3(at.x, 1.3, at.y), Vector3(3.4, 2.6, 0.3), _S.WOOD, false)
