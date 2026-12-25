class_name Tops
extends Staging
## 大山顶上的东西，一座山一样，剪影都不同，从马路上抬头就认得出是哪座。
## 正面 +Z 朝着小路上来的方向，(0, 0, 5.4) 是看风景的地方，要空着。山顶平地半径九米。
## 每处五六件能拆的，其中两件装着补给。

const _IVORY := Color(0.84, 0.82, 0.76)
const _RED_ROCK := Color(0.68, 0.34, 0.22)


func _init(plan: ZonePlan) -> void:
	super(plan, 7400 + plan.index)


func build(title: String) -> void:
	call("_" + title)


## 从 from 到 to 的一根杆子。
func _beam(from: Vector3, to: Vector3, thick: float, tone: Color, shape: Variant = _S.SLAB) -> void:
	var way := to - from
	var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	var turn := Basis.looking_at(way, up)
	if shape == _S.ROD:
		_plan.details.append([_plan._plot * ((from + to) * 0.5), Vector3(thick, way.length(), thick), tone, _S.ROD, _plan._plot.basis * turn * Basis(Vector3.RIGHT, PI * 0.5)])
	else:
		_plan.details.append([_plan._plot * ((from + to) * 0.5), Vector3(thick, thick, way.length()), tone, shape, _plan._plot.basis * turn])


# ---- 林子里 ----

## 猎人的营地：木头搭的瞭望架，挂着皮子和兽骨，火堆还支着锅。
func _hunters() -> void:
	for x: float in [-1.5, 1.5]:
		for z: float in [-5.6, -3.0]:
			_beam(Vector3(x * 1.25, -0.4, z + signf(z + 4.3) * 0.4), Vector3(x, 5.4, z), 0.22, _S.DARK_WOOD, _S.ROD)
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(side * 1.7, 0.6, -5.8), Vector3(side * 1.5, 4.6, -3.0), 0.12, _S.WOOD)
		_part(Vector3(side * 1.6, 5.9, -4.3), Vector3(0.10, 0.9, 3.0), _S.WOOD)
	_beam(Vector3(-1.7, 0.6, -3.0), Vector3(1.5, 4.6, -3.0), 0.12, _S.WOOD)
	_part(Vector3(0, 5.4, -4.3), Vector3(3.6, 0.16, 3.2), _S.WOOD)
	for z: float in [-5.7, -2.9]:
		_part(Vector3(0, 6.2, z), Vector3(3.3, 0.10, 0.10), _S.DARK_WOOD)
	for x: float in [-1.4, 1.4]:
		for z: float in [-5.5, -3.1]:
			_part(Vector3(x, 6.6, z), Vector3(0.12, 2.4, 0.12), _S.DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(0, 8.1, -4.3 + side * 0.95), Vector3(4.0, 0.12, 2.3), _S.LEAF.darkened(0.25), _S.SLAB, Vector3(side * 26.0, 0, 0))
	# 断了几级的梯子，上不去了。
	for x: float in [-0.35, 0.35]:
		_beam(Vector3(x, 0.0, -1.9), Vector3(x, 5.4, -2.7), 0.08, _S.WOOD)
	for i in 9:
		if i not in [1, 2, 5]:
			_part(Vector3(0, 0.5 + i * 0.56, -1.98 - i * 0.083), Vector3(0.7, 0.07, 0.07), _S.WOOD)
	_wall(Vector3(0, 1.6, -4.3), Vector3(4.0, 3.2, 3.6), _S.WOOD, false)
	# 晾着皮子的架子。
	_beam(Vector3(-6.2, 2.0, -2.4), Vector3(-3.4, 2.0, -3.6), 0.09, _S.WOOD, _S.ROD)
	for at: Vector2 in [Vector2(-6.1, -2.4), Vector2(-3.5, -3.5)]:
		_part(Vector3(at.x, 1.0, at.y), Vector3(0.10, 2.1, 0.10), _S.DARK_WOOD, _S.ROD)
	for i in 3:
		_part(Vector3(-5.5 + i * 0.75, 1.42, -2.7 - i * 0.32), Vector3(0.58, 1.05, 0.05), [_S.SAND, _S.DARK_WOOD.lightened(0.1), _S.CREAM][i].darkened(0.1), _S.SLAB, Vector3(0, 23, 0))
	_wall(Vector3(-4.8, 0.9, -3.0), Vector3(2.8, 1.8, 1.2), _S.WOOD, false)
	_fire_pit(Vector2(2.6, 0.6))
	_skull(Vector2(-2.6, 0.6), 200.0, 1.3)
	_bones(Vector2(-3.0, 0.8), 1.4, 5)
	_model("stump", _pose(Vector2(3.9, 1.6), 40.0))
	_put("bench", Vector2(4.4, -0.8), -70)
	_put("log_pile", Vector2(5.2, -3.6), 60)
	_put("gun_crate", Vector2(-1.4, -1.2), 14)
	_put("backpack", Vector2(1.0, -1.0), -30)
	_put("branches", Vector2(-5.2, 0.8), 40)


func _fire_pit(at: Vector2) -> void:
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0) * 0.62
		_part(Vector3(at.x + way.x, 0.10, at.y + way.y), Vector3(0.34, 0.26, 0.30), _S.ROCK, _S.BALL)
	for i in 3:
		var way := Vector2.from_angle(TAU * i / 3.0 + 0.4)
		_beam(Vector3(at.x + way.x * 0.85, 0, at.y + way.y * 0.85), Vector3(at.x, 1.6, at.y), 0.06, _S.DARK_WOOD, _S.ROD)
	_part(Vector3(at.x, 0.66, at.y), Vector3(0.44, 0.32, 0.44), _S.BLACK, _S.ROD)
	_part(Vector3(at.x, 0.10, at.y), Vector3(0.7, 0.12, 0.7), _SOOT, _S.ROD)


## 林火烧过的小教堂：四面石墙塌了一半，钟楼还立着，长椅还朝着祭台。
func _chapel() -> void:
	const HALF := 3.2
	const BACK := -6.8
	const FRONT := 1.4
	var stone := Color(0.52, 0.48, 0.45)
	# 两边的墙高高低低，窗洞是尖的；离地的那一截挡路。
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var z := BACK + 1.0 + i * 2.05
			var tall: float = [4.2, 3.4, 2.1, 3.0][i] if side > 0.0 else [3.9, 1.6, 2.8, 3.4][i]
			_part(Vector3(side * HALF, tall * 0.5, z), Vector3(0.5, tall, 1.25), stone.darkened(0.05 * (i % 3)), _S.BOX)
			if i < 3:
				_part(Vector3(side * HALF, 0.55, z + 1.02), Vector3(0.42, 1.1, 0.85), stone.darkened(0.12), _S.BOX)
				if tall > 2.6:
					_part(Vector3(side * HALF, 3.0, z + 1.02), Vector3(0.36, 0.5, 0.62), stone, _S.SLAB, Vector3(45, 0, 0))
		_wall(Vector3(side * HALF, 1.0, (BACK + FRONT) * 0.5), Vector3(0.5, 2.0, FRONT - BACK), stone, false)
		_part(Vector3(side * 2.2, 1.5, FRONT), Vector3(2.0, 3.0, 0.5), stone, _S.BOX)
		_wall(Vector3(side * 2.2, 1.5, FRONT), Vector3(2.0, 3.0, 0.5), stone, false)
		_beam(Vector3(side * HALF, 3.8, BACK + 0.8), Vector3(0, 6.2, BACK + 0.8), 0.20, _SOOT)
		_beam(Vector3(side * HALF, 3.2, -3.0), Vector3(side * 0.4, 5.6, -3.0), 0.18, _SOOT)
	_part(Vector3(0, 2.4, BACK), Vector3(HALF * 2.0 + 0.5, 4.8, 0.5), stone.darkened(0.06), _S.BOX)
	_wall(Vector3(0, 2.0, BACK), Vector3(HALF * 2.0 + 0.5, 4.0, 0.5), stone, false)
	# 后墙上一扇还剩几块彩色玻璃的圆窗。
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0) * 0.62
		_part(Vector3(way.x, 3.4 + way.y, BACK + 0.28), Vector3(0.42, 0.42, 0.04), [_S.BLUE, _S.RED, _S.YELLOW, _S.LEAF][i % 4] if i != 5 else _SOOT)
	# 门口上方的钟楼，十字架歪了。
	_part(Vector3(0, 4.0, FRONT), Vector3(2.6, 2.2, 1.2), stone.lightened(0.05), _S.BOX)
	for x: float in [-1.0, 1.0]:
		_part(Vector3(x, 6.2, FRONT), Vector3(0.44, 2.4, 1.0), stone, _S.BOX)
	_part(Vector3(0, 7.5, FRONT), Vector3(2.7, 0.34, 1.3), stone.darkened(0.1), _S.BOX)
	_part(Vector3(0, 8.5, FRONT), Vector3(2.7, 1.8, 1.5), _S.DARK_STEEL, _S.CONE)
	_part(Vector3(0, 6.5, FRONT), Vector3(0.9, 0.9, 0.9), _S.YELLOW.darkened(0.35), _S.CONE)
	_part(Vector3(0, 10.0, FRONT), Vector3(0.14, 1.7, 0.14), _S.DARK_STEEL, _S.SLAB, Vector3(0, 0, -8))
	_part(Vector3(0.04, 10.25, FRONT), Vector3(0.95, 0.14, 0.14), _S.DARK_STEEL, _S.SLAB, Vector3(0, 0, -8))
	# 石板地、祭台和蜡烛。
	_part(Vector3(0, 0.02, (BACK + FRONT) * 0.5), Vector3(HALF * 2.0, 0.05, FRONT - BACK), stone.darkened(0.25))
	_part(Vector3(0, 0.02, -2.6), Vector3(1.3, 0.07, 7.0), Color(0.46, 0.16, 0.15))
	_part(Vector3(0, 0.5, BACK + 1.0), Vector3(1.9, 1.0, 0.7), stone.lightened(0.12), _S.BOX)
	_wall(Vector3(0, 0.5, BACK + 1.0), Vector3(1.9, 1.0, 0.7), stone, false)
	for i in 5:
		_part(Vector3(-0.7 + i * 0.35, 1.12 + 0.05 * (i % 3), BACK + 1.0), Vector3(0.08, 0.24 + 0.10 * (i % 3), 0.08), _S.CREAM, _S.ROD)
		_part(Vector3(-0.7 + i * 0.35, 1.30 + 0.10 * (i % 3), BACK + 1.0), Vector3(0.06, 0.12, 0.06), _S.WARM_GLOW, _S.CONE)
	for i in 7:
		_part(Vector3(5.0 + (i % 3) * 0.7, 0.2, -5.0 + i * 0.6), Vector3(0.7, 0.5, 0.6), stone.darkened(0.04 * i), _S.BOX, Vector3(i * 13, i * 47, 0))
	_wall(Vector3(5.7, 0.3, -3.2), Vector3(2.0, 0.6, 3.8), stone, false)
	_put("bench", Vector2(-1.9, -3.4), 180)
	_put("bench", Vector2(1.9, -3.4), 180)
	_put("bench", Vector2(-1.9, -1.4), 180)
	_put("cabinet", Vector2(2.3, -6.2), 0)
	_put("bookcase", Vector2(-2.3, -6.2), 0)
	_put("suitcase", Vector2(2.0, -0.6), 40)


# ---- 麦田 ----

## 老风车磨坊：石头底座，木头塔身，四片大帆布叶子朝着马路。
func _mill() -> void:
	const Z := -3.4
	for i in 5:
		var wide := 5.0 - i * 0.5
		_part(Vector3(0, 0.9 + i * 1.8, Z), Vector3(wide, 1.84, wide), _IVORY.darkened(0.04 * (i % 2)) if i > 0 else _S.ROCK.lightened(0.15), _S.ROD)
		_part(Vector3(0, 1.8 + i * 1.8, Z), Vector3(wide + 0.12, 0.12, wide + 0.12), _S.DARK_WOOD, _S.ROD)
	_wall(Vector3(0, 2.0, Z), Vector3(4.6, 4.0, 4.6), _S.ROCK, false)
	_part(Vector3(0, 10.2, Z), Vector3(3.6, 2.2, 3.6), Color(0.62, 0.26, 0.17), _S.CONE)
	# 转轴和四片叶子，一片的帆布没了。
	_beam(Vector3(0, 8.4, Z + 1.0), Vector3(0, 8.5, Z + 2.6), 0.34, _S.DARK_WOOD, _S.ROD)
	for i in 4:
		var turn := Basis(Vector3.BACK, TAU * i / 4.0 + 0.42)
		var hub := Vector3(0, 8.5, Z + 2.5)
		_turned(hub + turn * Vector3(0, 3.0, 0), Vector3(0.18, 6.0, 0.14), _S.DARK_WOOD, turn)
		for j in 6:
			_turned(hub + turn * Vector3(0.55, 1.3 + j * 0.88, 0), Vector3(1.1, 0.07, 0.07), _S.WOOD, turn)
		_turned(hub + turn * Vector3(1.08, 3.5, 0), Vector3(0.07, 4.6, 0.07), _S.WOOD, turn)
		if i != 2:
			_turned(hub + turn * Vector3(0.58, 3.5, 0.04), Vector3(0.94, 4.4, 0.03), _S.CREAM if i != 1 else _S.CREAM.darkened(0.12), turn)
	# 门、小窗和门口的石磨。
	_part(Vector3(0, 1.1, Z + 2.42), Vector3(1.2, 2.2, 0.22), _S.DARK_WOOD)
	_part(Vector3(0, 1.1, Z + 2.50), Vector3(0.96, 1.96, 0.16), _S.WOOD)
	for y: float in [4.4, 6.4]:
		_part(Vector3(0, y, Z + 2.1 - y * 0.07), Vector3(0.62, 0.8, 0.5), _S.GLASS)
	_part(Vector3(3.6, 0.28, -0.6), Vector3(1.5, 0.5, 1.5), _S.ROCK.lightened(0.1), _S.ROD)
	_part(Vector3(3.6, 0.66, -0.6), Vector3(1.1, 0.26, 1.1), _S.ROCK, _S.ROD)
	_beam(Vector3(3.6, 0.8, -0.6), Vector3(5.0, 1.1, 0.0), 0.10, _S.WOOD, _S.ROD)
	_wall(Vector3(3.6, 0.5, -0.6), Vector3(1.4, 1.0, 1.4), _S.ROCK, false)
	for i in 4:
		_part(Vector3(-3.6 + (i % 2) * 0.7, 0.24 + (i / 3) * 0.4, -0.8 - (i % 2) * 0.3), Vector3(0.62, 0.48, 0.9), _S.SAND.lightened(0.1), _S.SOFT, Vector3(0, i * 35, 0))
	_put("farm_tools", Vector2(-4.4, -3.2), 60)
	_put("potatoes", Vector2(-2.2, 0.4), 12)
	_put("pumpkins", Vector2(5.6, -2.6), 0)
	_put("pallet", Vector2(4.4, -4.8), 20)
	_put("table", Vector2(2.6, 2.2), 30)
	_put("chair", Vector2(1.4, 2.6), 90)


func _turned(at: Vector3, size: Vector3, tone: Color, turn: Basis, shape: Variant = _S.SLAB) -> void:
	_plan.details.append([_plan._plot * at, size, tone, shape, _plan._plot.basis * turn])


# ---- 雪地 ----

## 雷达站：一颗大白球坐在水泥底座上，旁边是值班的铁皮屋。
func _radar() -> void:
	const AT := Vector3(-2.4, 0, -4.2)
	_part(AT + Vector3(0, 1.3, 0), Vector3(5.0, 2.6, 5.0), _S.CONCRETE, _S.ROD)
	_part(AT + Vector3(0, 2.66, 0), Vector3(5.4, 0.22, 5.4), _S.DARK_STEEL, _S.ROD)
	_part(AT + Vector3(0, 5.2, 0), Vector3(6.4, 6.2, 6.4), _S.WHITE, _S.BALL)
	# 球面上一道道拼缝，裂了一块，露出里面的天线。
	for i in 4:
		_turned(AT + Vector3(0, 5.2, 0), Vector3(6.46, 0.10, 6.46), _S.STEEL.lightened(0.1), Basis(Vector3.UP, i * 0.8) * Basis(Vector3.BACK, 0.9), _S.ROD)
	_turned(AT + Vector3(0, 5.2, 0), Vector3(6.46, 0.10, 6.46), _S.STEEL.lightened(0.1), Basis.IDENTITY, _S.ROD)
	var out := Vector3(0.05, 0.42, 0.9).normalized()
	_turned(AT + Vector3(0, 5.2, 0) + out * 3.12, Vector3(1.7, 1.1, 0.2), _S.BLACK, Basis.looking_at(-out), _S.SLAB)
	_part(AT + Vector3(0, 0.95, 2.5), Vector3(1.0, 1.9, 0.24), _S.DARK_STEEL)
	_wall(AT + Vector3(0, 2.0, 0), Vector3(4.6, 4.0, 4.6), _S.CONCRETE, false)
	# 铁皮值班棚：三面墙，正面敞着。
	const HUT := Vector3(4.6, 0, -3.0)
	_part(HUT + Vector3(0, 1.3, -1.6), Vector3(4.2, 2.6, 0.16), _S.CAR_BODY)
	_wall(HUT + Vector3(0, 1.3, -1.6), Vector3(4.2, 2.6, 0.16), _S.CAR_BODY, false)
	for side: float in [-1.0, 1.0]:
		_part(HUT + Vector3(side * 2.05, 1.3, 0), Vector3(0.16, 2.6, 3.2), _S.CAR_BODY.darkened(0.08))
		_wall(HUT + Vector3(side * 2.05, 1.3, 0), Vector3(0.16, 2.6, 3.2), _S.CAR_BODY, false)
	_part(HUT + Vector3(0, 2.72, 0.1), Vector3(4.6, 0.14, 3.7), _S.DARK_STEEL, _S.SLAB, Vector3(4, 0, 0))
	_part(HUT + Vector3(0, 2.86, 0.1), Vector3(4.4, 0.18, 3.5), _S.WHITE, _S.SLAB, Vector3(4, 0, 0))
	_part(HUT + Vector3(0, 0.05, 0), Vector3(4.0, 0.08, 3.2), _S.STEEL.darkened(0.2))
	_part(HUT + Vector3(0, 2.4, 0.9), Vector3(0.9, 0.10, 0.2), _S.WARM_GLOW)
	_beam(HUT + Vector3(1.8, 2.8, -1.2), HUT + Vector3(1.8, 7.6, -1.2), 0.09, _S.DARK_STEEL, _S.ROD)
	_part(HUT + Vector3(1.8, 7.65, -1.2), Vector3(0.16, 0.16, 0.16), _S.BAD_GLOW, _S.BALL)
	_put("server", Vector2(3.4, -4.1))
	_put("desk", Vector2(5.2, -4.0))
	_put("fridge", Vector2(6.1, -2.4), -90)
	_put("generator", Vector2(1.6, -4.0), 90)
	_put("gun_crate", Vector2(-3.4, 1.0), 24)


## 缆车山顶站：木头站台，一节缆车还吊在钢缆上，另一头往山下拉。
func _cable() -> void:
	_part(Vector3(0, 0.16, -3.6), Vector3(8.4, 0.32, 5.0), _S.WOOD)
	_part(Vector3(0, 0.10, -0.9), Vector3(8.4, 0.18, 0.5), _S.DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.8, -1.6]:
			_part(Vector3(side * 3.8, 2.4, z), Vector3(0.34, 4.8, 0.34), _S.DARK_WOOD)
			_wall(Vector3(side * 3.8, 2.4, z), Vector3(0.4, 4.8, 0.4), _S.WOOD, false)
		_part(Vector3(0, 5.4, -3.6 + side * 1.55), Vector3(9.4, 0.16, 3.6), Color(0.58, 0.22, 0.16), _S.SLAB, Vector3(side * 28.0, 0, 0))
		_part(Vector3(0, 5.55, -3.6 + side * 1.5), Vector3(9.2, 0.16, 3.3), _S.WHITE, _S.SLAB, Vector3(side * 28.0, 0, 0))
	# 大滑轮和钢缆，往两头伸出山顶。
	_part(Vector3(0, 4.5, -3.6), Vector3(2.8, 0.24, 2.8), _S.DARK_STEEL, _S.ROD)
	for z: float in [-4.9, -2.3]:
		_beam(Vector3(-24.0, -3.0, z), Vector3(3.0, 4.4, z), 0.07, _S.BLACK)
	for x: float in [-9.4]:
		_beam(Vector3(x, -2.4, -3.6), Vector3(x, 2.6, -3.6), 0.4, _S.STEEL, _S.ROD)
		_part(Vector3(x, 1.3, -3.6), Vector3(0.3, 0.24, 3.6), _S.STEEL)
	# 吊在半空的缆车厢，门敞着。
	const CAR := Vector3(-6.4, 0.55, -2.3)
	_part(CAR + Vector3(0, 0.1, 0), Vector3(2.3, 0.2, 1.7), _S.DARK_STEEL)
	_part(CAR + Vector3(0, 0.62, 0), Vector3(2.4, 0.9, 1.8), _S.ORANGE, _S.BOX)
	_part(CAR + Vector3(0, 1.35, 0), Vector3(2.2, 0.75, 1.6), _S.GLASS)
	_part(CAR + Vector3(0, 1.85, 0), Vector3(2.4, 0.26, 1.8), _S.ORANGE.darkened(0.12), _S.BOX)
	_beam(CAR + Vector3(0, 1.9, 0), CAR + Vector3(0.1, 2.9, 0), 0.12, _S.DARK_STEEL)
	_wall(CAR + Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 1.8), _S.ORANGE, false)
	_part(Vector3(0, 3.7, -1.3), Vector3(3.4, 0.7, 0.12), _S.BLUE)
	for i in 4:
		_part(Vector3(-1.1 + i * 0.75, 3.7, -1.22), Vector3(0.45, 0.30, 0.03), _S.WHITE)
	# 靠墙立着的滑雪板。
	for i in 4:
		_part(Vector3(3.2 - i * 0.24, 1.2, -5.7), Vector3(0.14, 1.9, 0.05), [_S.RED, _S.BLUE, _S.YELLOW, _S.LEAF][i], _S.SLAB, Vector3(10, 0, i * 3 - 4))
	_put("bench", Vector2(-1.2, -5.2))
	_put("bench", Vector2(1.6, -5.2))
	_put("sofa", Vector2(2.9, -3.2), -90)
	_put("fridge", Vector2(-3.0, -5.3))
	_put("generator", Vector2(5.8, -3.4), 0)
	_put("suitcase", Vector2(4.8, 0.8), 30)


# ---- 红岩 ----

## 风吹出来的红石拱门，正好框住下面的公路；有人在拱下面过过夜。
func _arch() -> void:
	const HALF := 4.6
	for i in 17:
		var angle := PI * i / 16.0
		var thick := 2.9 - sin(angle) * 0.9
		_part(Vector3(cos(angle) * HALF, sin(angle) * 6.6 + 0.4, -3.6 + sin(i * 1.9) * 0.25), Vector3(thick * 1.15, thick * 1.1, thick * 1.2), _RED_ROCK.darkened(0.06 * (i % 3)), "rock_" + ["a", "b", "c"][i % 3], Vector3(0, i * 53, rad_to_deg(angle)))
	for side: float in [-1.0, 1.0]:
		for i in 3:
			_part(Vector3(side * (HALF + 0.3 - i * 0.2), 0.6 + i * 0.9, -3.6), Vector3(3.0 - i * 0.4, 1.7, 2.9 - i * 0.4), _RED_ROCK.darkened(0.05 * i), "rock_a", Vector3(0, i * 70 + side * 30, 0))
		_wall(Vector3(side * HALF, 1.4, -3.6), Vector3(2.8, 2.8, 2.6), _RED_ROCK, false)
	_fire_pit(Vector2(0.4, -1.0))
	_part(Vector3(-2.0, 0.10, -1.8), Vector3(1.0, 0.18, 2.1), _S.DENIM, _S.SOFT, Vector3(0, 24, 0))
	_part(Vector3(2.4, 0.10, -2.2), Vector3(1.0, 0.18, 2.1), _S.CLOTH, _S.SOFT, Vector3(0, -32, 0))
	# 挂在拱门上的风铃和彩旗。
	for i in 9:
		var x := -3.4 + i * 0.85
		_part(Vector3(x, 4.2 - sin(PI * i / 8.0) * 0.7, -2.6), Vector3(0.36, 0.42, 0.03), [_S.ORANGE, _S.CREAM, _S.TILE][i % 3], _S.SLAB, Vector3(0, 0, i * 9 - 36))
	_beam(Vector3(-3.8, 4.4, -2.6), Vector3(0, 3.7, -2.6), 0.03, _S.BLACK)
	_beam(Vector3(0, 3.7, -2.6), Vector3(3.8, 4.4, -2.6), 0.03, _S.BLACK)
	_put("ore", Vector2(-6.4, 0.4), 20)
	_put("ore", Vector2(6.6, -0.6), 70)
	_put("backpack", Vector2(-0.8, -2.8), 24)
	_put("suitcase", Vector2(3.4, 0.2), -30)
	_put("barrel", Vector2(-3.6, 0.8))


## 一口大天线锅斜指着天，锅沿缺了一块；控制柜还亮着一盏灯。
func _dish() -> void:
	const AT := Vector3(0, 0, -4.0)
	_part(AT + Vector3(0, 0.5, 0), Vector3(4.6, 1.0, 4.6), _S.CONCRETE, _S.ROD)
	for i in 3:
		var way := Vector2.from_angle(TAU * i / 3.0 + 0.5)
		_beam(AT + Vector3(way.x * 1.9, 1.0, way.y * 1.9), AT + Vector3(way.x * 0.4, 4.4, way.y * 0.4), 0.26, _S.STEEL)
	_wall(AT + Vector3(0, 1.6, 0), Vector3(4.2, 3.2, 4.2), _S.CONCRETE, false)
	var tilt := Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.82)
	var hub := AT + Vector3(0, 5.0, 0.2)
	# 十二瓣拼成的锅面，掉了一瓣。
	for i in 12:
		if i == 7:
			continue
		var turn := tilt * Basis(Vector3.UP, TAU * i / 12.0)
		_turned(hub + turn * Vector3(0, 0.42, 1.35), Vector3(1.05, 0.08, 2.0), _S.WHITE.darkened(0.05 * (i % 2)), turn * Basis(Vector3.RIGHT, -0.24))
		_turned(hub + turn * Vector3(0, 1.18, 3.05), Vector3(1.75, 0.08, 1.8), _S.WHITE.darkened(0.05 * ((i + 1) % 2)), turn * Basis(Vector3.RIGHT, -0.56))
		_turned(hub + turn * Vector3(0, 1.68, 3.82), Vector3(2.1, 0.12, 0.12), _S.RUST, turn)
	_turned(hub + tilt * Vector3(0, 0.1, 0), Vector3(1.5, 0.4, 1.5), _S.DARK_STEEL, tilt, _S.ROD)
	for i in 3:
		var turn := tilt * Basis(Vector3.UP, TAU * i / 3.0)
		_beam(hub + turn * Vector3(0, 1.2, 2.8), hub + tilt * Vector3(0, 3.8, 0), 0.10, _S.DARK_STEEL)
	_turned(hub + tilt * Vector3(0, 3.8, 0), Vector3(0.5, 0.7, 0.5), _S.RED, tilt, _S.ROD)
	for i in 2:
		_part(Vector3(5.2, 0.95, -3.8 + i * 1.2), Vector3(0.7, 1.9, 1.05), _S.STEEL, _S.BOX)
		_part(Vector3(4.83, 1.4, -3.8 + i * 1.2), Vector3(0.03, 0.12, 0.5), _S.GOOD_GLOW if i == 0 else _S.BLACK)
	_wall(Vector3(5.2, 0.95, -3.2), Vector3(0.7, 1.9, 2.3), _S.STEEL, false)
	_put("server", Vector2(-4.6, -3.0), 90)
	_put("generator", Vector2(5.2, -0.8), 90)
	_put("toolbox", Vector2(-3.8, -0.6), 40)
	_put("table", Vector2(-4.8, -4.8), 90)
	_put("chair", Vector2(2.6, 0.4), 200)
	_put("backpack", Vector2(1.6, -0.6), 15)


# ---- 采石场 ----

## 丢下的炮兵阵地：半圈沙袋，一门榴弹炮对着山下，弹药箱还没开完。
func _battery() -> void:
	for i in 7:
		var angle := PI * (1.06 + i * 0.147)
		var way := Vector2(cos(angle), sin(angle)) * 6.2
		_sandbags(way + Vector2(0, -0.4), rad_to_deg(-angle) + 90.0)
	# 炮：大架、轮子、护盾和炮管。
	const AT := Vector3(0, 0, -2.6)
	for side: float in [-1.0, 1.0]:
		_beam(AT + Vector3(side * 0.4, 0.7, 0), AT + Vector3(side * 1.4, 0.15, 3.0), 0.20, _S.LEAF.darkened(0.35))
		_part(AT + Vector3(side * 1.15, 0.62, 0), Vector3(1.24, 0.30, 1.24), _S.BLACK, _S.ROD, Vector3(0, 0, 90))
		_part(AT + Vector3(side * 1.15, 0.62, 0), Vector3(0.6, 0.34, 0.6), _S.LEAF.darkened(0.3), _S.ROD, Vector3(0, 0, 90))
		_part(AT + Vector3(side * 0.72, 1.45, -0.5), Vector3(1.0, 1.3, 0.08), _S.LEAF.darkened(0.25), _S.SLAB, Vector3(-12, 0, 0))
	_part(AT + Vector3(0, 1.0, 0), Vector3(0.7, 0.6, 1.4), _S.LEAF.darkened(0.35), _S.BOX)
	_beam(AT + Vector3(0, 1.3, 0.8), AT + Vector3(0, 3.1, -4.4), 0.30, _S.LEAF.darkened(0.3), _S.ROD)
	_beam(AT + Vector3(0, 3.0, -4.1), AT + Vector3(0, 3.28, -4.9), 0.46, _S.DARK_STEEL, _S.ROD)
	_wall(AT + Vector3(0, 0.9, 0.2), Vector3(3.0, 1.8, 2.8), _S.LEAF, false)
	# 打空的炮弹壳。
	for i in 8:
		_part(Vector3(2.6 + (i % 4) * 0.34, 0.12, -1.0 + (i / 4) * 0.8), Vector3(0.20, 0.72, 0.20), _S.YELLOW.darkened(0.15), _S.ROD, Vector3(90, i * 23, 0))
	# 伪装网撑起来的棚子和一面旗。
	for x: float in [-6.6, -3.6]:
		for z: float in [-1.6, 1.4]:
			_part(Vector3(x, 1.2, z), Vector3(0.10, 2.4, 0.10), _S.DARK_WOOD, _S.ROD)
	for i in 4:
		_part(Vector3(-6.3 + i * 0.8, 2.42 + 0.10 * (i % 2), -0.1), Vector3(0.86, 0.06, 3.5), [_S.LEAF, _S.SAND, _S.DARK_LEAF, _S.LEAF][i].darkened(0.1), _S.SLAB, Vector3(0, 0, 8 - (i % 2) * 16))
	_beam(Vector3(4.8, 0, -4.4), Vector3(4.8, 7.4, -4.4), 0.10, _S.STEEL, _S.ROD)
	_part(Vector3(5.6, 6.8, -4.4), Vector3(1.5, 0.9, 0.04), _S.RED.darkened(0.1), _S.SLAB, Vector3(0, 0, -6))
	_put("gun_crate", Vector2(-5.6, -1.0), 90)
	_put("tires", Vector2(-3.9, -1.3), 0)
	_put("pallet", Vector2(4.2, 0.8), 20)
	_put("toolbox", Vector2(3.0, -3.0), -90)
	_put("barrel", Vector2(5.8, -1.2))
	_put("table", Vector2(-5.0, 0.8), 90)
