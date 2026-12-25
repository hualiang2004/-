class_name Interiors
extends Staging
## 把残楼的底层打开：楼上还是一圈外墙，底层换成真的墙、门和屋里的东西，能进去搜。
## 屋子由几种房间拼成，房间里用的都是现成的家具，同一种家具全图共用一份模型。
## 摆在每一格最后，前面的编号不变，旧存档还对得上。

## 房间：靠着后墙中间那一点摆，x 往右，z 往外，写法 [物件, x, z, 朝向]。loot 是能搜能拆的。
const ROOMS: Dictionary[String, Array] = {
	"store": [["cabinet", -7.4, 0.45, 0], ["desk", 5.8, 1.1, 0], ["chair", 5.8, 2.1, 180], ["bookcase", 8.5, 3.4, -90]],
	"bedroom": [["bed", -2.6, 1.3, 0], ["wardrobe", 1.4, 0.5, 0]],
	"parlor": [["sofa", -2.4, 2.6, 0], ["tv", -2.4, 5.6, 180]],
}

## 哪一格打开哪几栋：[楼的左上角（格子坐标）, 正面朝哪边, 前面的房间, 后面左右两间, 里面的丧尸]。
const WHERE: Dictionary[Vector2i, Array] = {
	Vector2i(2, 6): [[Vector2(-23, -27), 90.0, "store", ["bedroom", "parlor"], ["walker"]]],
}

const _TALL := ZonePlan.WALL_HEIGHT
## 前面的铺子占进深的几成。
const _FRONT := 0.54
const _PAPER := Color(0.84, 0.72, 0.52)
const _PANEL := Color(0.46, 0.30, 0.18)


func _init(plan: ZonePlan) -> void:
	super(plan, 5200 + plan.index)


func settle() -> void:
	for info: Array in WHERE.get(WorldMap.cell(_plan.index), []):
		for facade in _plan.facades:
			if Vector2(facade.box.position.x, facade.box.position.z).is_equal_approx(info[0]):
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
	var half := flat.x * 0.5
	var deep := flat.z
	var wall := facade.color.lightened(0.10)
	var back := -deep * _FRONT
	_shell(half, deep, wall)
	# 隔墙：前面一间铺子，后面两间，各有一扇门。
	_plan._wall_line(Vector2(-half, back), Vector2(half, back), [[half * 0.75, 1.5, "door"], [half * 1.5, 1.5, "door"]], _PAPER)
	_plan._wall_line(Vector2(-0.6, -deep), Vector2(-0.6, back), [], _PAPER)
	_furnish(info[2], Vector2(0, back))
	_furnish(info[3][0], Vector2(-half * 0.5 - 0.3, -deep))
	_furnish(info[3][1], Vector2(half * 0.5 + 0.9, -deep))
	_shopfront(half, facade.color)
	_mess(half, back)
	for kind: String in info[4]:
		var foe := ZonePlan.Foe.new()
		foe.kind = kind
		foe.position = _plan._plot * Vector3(0, 0, back * 0.55)
		_plan.foes.append(foe)


## 四面墙、地板和天花板。后墙留一个豁口，免得被堵在里面。
func _shell(half: float, deep: float, wall: Color) -> void:
	var area := Rect2(-half, -deep, half * 2.0, deep)
	_plan._ruin(area, wall, _S.WOOD, [[-half + 0.9, half - 2.7, "window"], [-0.9, 1.8, "door"], [1.8, half - 2.7, "window"]])
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.closed = true
	ZonePlan._ceiling(roof.parts, area.get_center(), area.size, _TALL, wall, "flat", 1)
	roof.parts.append([Vector3(0, _TALL + 0.06, -deep * 0.5), Vector3(area.size.x, 0.12, area.size.y), _S.CONCRETE, _S.SLAB])
	roof.box = AABB(Vector3(area.position.x, _TALL - 0.1, area.position.y), Vector3(area.size.x, 0.4, area.size.y))
	_plan.roofs.append(roof)


## at 是房间后墙的中点。
func _furnish(room: String, at: Vector2) -> void:
	for item: Array in ROOMS[room]:
		_put(item[0], at + Vector2(item[1], item[2]), item[3])


## 门头：一圈腰线、一块褪色的招牌、门口的台阶和一盏还亮着的灯，老远就看得出这栋能进。
func _shopfront(half: float, paint: Color) -> void:
	_part(Vector3(0, _TALL + 0.02, 0.16), Vector3(half * 2.0 + 0.3, 0.26, 0.42), paint.lightened(0.25))
	_part(Vector3(0, 3.36, 0.24), Vector3(5.4, 0.72, 0.14), Color(0.70, 0.27, 0.16))
	for i in 4:
		_part(Vector3(-1.5 + i * 1.0, 3.36, 0.33), Vector3(0.56, 0.34 - 0.06 * (i % 2), 0.03), _S.CREAM)
	_part(Vector3(0, 0.05, 0.6), Vector3(2.6, 0.10, 1.0), _S.CONCRETE)
	_part(Vector3(1.25, 2.05, 0.26), Vector3(0.18, 0.30, 0.18), _S.WARM_GLOW)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(side * (half - 0.2), _TALL * 0.5, 0.08), Vector3(0.42, _TALL, 0.34), paint.darkened(0.12))
	# 半开的门板，歪在一边。
	_part(Vector3(-1.24, 1.04, -0.62), Vector3(0.07, 2.0, 0.95), _S.WOOD, _S.SLAB, Vector3(0, -24, 0))


## 屋里的杂物：只是好看，除了柜台和货架都不挡路。
func _mess(half: float, back: float) -> void:
	_panelling(half, back)
	# 柜台，后面是补给柜；台上一台撬开的收银机。
	_part(Vector3(-half + 2.6, 0.50, back + 2.9), Vector3(3.6, 1.0, 0.62), _PANEL)
	_part(Vector3(-half + 2.6, 1.03, back + 2.9), Vector3(3.8, 0.07, 0.76), _S.WOOD)
	_wall(Vector3(-half + 2.6, 0.5, back + 2.9), Vector3(3.6, 1.0, 0.62), _S.WOOD, false)
	_part(Vector3(-half + 3.6, 1.20, back + 2.9), Vector3(0.46, 0.28, 0.40), _S.DARK_STEEL)
	_part(Vector3(-half + 3.6, 1.13, back + 3.2), Vector3(0.40, 0.10, 0.34), _S.STEEL)
	# 两排搬空的货架，第三个倒在地上。
	_rack(Vector2(-half + 2.4, -2.0), false)
	_rack(Vector2(-half + 4.9, -2.0), false)
	_rack(Vector2(half - 2.6, -2.4), true)
	_part(Vector3(half - 3.2, 0.04, back + 2.4), Vector3(3.6, 0.03, 2.4), Color(0.58, 0.24, 0.18))
	for i in 14:
		_part(Vector3(_random.randf_range(-half + 1.0, half - 1.0), 0.045, _random.randf_range(back + 0.6, -0.8)), Vector3(0.30, 0.012, 0.22), _S.CREAM, _S.SLAB, Vector3(0, _random.randf() * 180.0, 0))
	for at: Vector2 in [Vector2(half - 0.7, -0.9), Vector2(half - 1.4, -0.8), Vector2(half - 0.8, -1.6), Vector2(1.7, back + 0.6)]:
		var tall := _random.randf_range(0.42, 0.60)
		_part(Vector3(at.x, tall * 0.5, at.y), Vector3(0.62, tall, 0.52), Color(0.70, 0.52, 0.32), _S.SLAB, Vector3(0, at.x * 50.0, 0))
	# 墙角钻进来的藤，窗台上的盆栽早就疯长了。
	for at: Vector3 in [Vector3(-half + 0.5, 0.25, -0.5), Vector3(-half + 0.45, 0.8, -0.35), Vector3(half - 0.4, 0.3, back + 0.6), Vector3(-half + 1.1, 0.2, -0.45)]:
		_part(at, Vector3(0.62, 0.55, 0.5) * _random.randf_range(0.8, 1.2), _S.LEAF, _S.BALL)
	# 墙上的旧海报和挂钟，一盏吊灯歪着。
	for poster: Array in [[-0.9, 1.75, 0.8, 1.05, Color(0.24, 0.42, 0.46)], [0.35, 1.70, 0.7, 0.95, Color(0.80, 0.36, 0.20)], [1.2, 1.86, 0.55, 0.7, Color(0.88, 0.72, 0.30)]]:
		_part(Vector3(poster[0], poster[1], back + 0.135), Vector3(poster[2], poster[3], 0.02), poster[4], _S.SLAB, Vector3(0, 0, _random.randf_range(-5, 5)))
		_part(Vector3(poster[0], poster[1] - 0.12, back + 0.15), Vector3(poster[2] * 0.7, poster[3] * 0.45, 0.02), _S.CREAM, _S.SLAB)
	for x: float in [-half * 0.45, half * 0.45]:
		_part(Vector3(x, _TALL - 0.4, back * 0.5), Vector3(0.03, 0.7, 0.03), _S.BLACK)
		_part(Vector3(x, _TALL - 0.8, back * 0.5), Vector3(0.62, 0.22, 0.62), _S.RUST, _S.CONE)
	# 后面两间：地毯、床头柜、矮茶几、窗帘。
	var left := Vector2(-half * 0.5 - 0.3, back - 3.2)
	var right := Vector2(half * 0.5 + 0.9, back - 3.2)
	_part(Vector3(left.x + 0.6, 0.05, left.y), Vector3(2.8, 0.03, 1.9), Color(0.26, 0.38, 0.44))
	_part(Vector3(left.x - 1.7, 0.27, back * 1.0 - 6.2), Vector3(0.5, 0.54, 0.44), _S.WOOD)
	_part(Vector3(left.x - 1.7, 0.70, back * 1.0 - 6.2), Vector3(0.26, 0.32, 0.26), _S.WARM_GLOW, _S.CONE)
	_part(Vector3(right.x - 2.4, 0.045, right.y + 0.5), Vector3(3.2, 0.03, 2.6), Color(0.62, 0.40, 0.20))
	_part(Vector3(right.x - 2.4, 0.36, right.y + 0.4), Vector3(1.0, 0.06, 0.6), _S.DARK_WOOD)
	for i in 4:
		_part(Vector3(right.x - 2.8 + (i % 2) * 0.8, 0.17, right.y + 0.18 + (i / 2) * 0.44), Vector3(0.05, 0.34, 0.05), _S.DARK_WOOD)
	for i in 3:
		_part(Vector3(right.x - 2.7 + i * 0.26, 0.50, right.y + 0.3 + 0.1 * (i % 2)), Vector3(0.09, 0.24, 0.09), [_S.LEAF, _S.RUST, _S.GLASS][i], _S.ROD)


## 外墙里面钉一圈木墙裙，和外面的水泥分开，屋里暖一些。
func _panelling(half: float, back: float) -> void:
	var deep := -back / _FRONT
	const TALL := 0.86
	var strips: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		strips.append([Vector3(side * (half - 0.15), TALL * 0.5, -deep * 0.5), Vector3(0.05, TALL, deep - 0.3)])
		# 前墙让开门，后墙让开豁口。
		strips.append([Vector3(side * (half + 0.9) * 0.5, TALL * 0.5, -0.15), Vector3(half - 1.1, TALL, 0.05)])
	strips.append([Vector3((-half - 0.2) * 0.5, TALL * 0.5, -deep + 0.15), Vector3(half - 0.4, TALL, 0.05)])
	strips.append([Vector3((half + 1.8) * 0.5, TALL * 0.5, -deep + 0.15), Vector3(half - 2.0, TALL, 0.05)])
	for strip in strips:
		_part(strip[0], strip[1], _PANEL)
		_part(strip[0] + Vector3.UP * TALL * 0.5, strip[1] * Vector3(1, 0, 1) + Vector3(0.05, 0.06, 0.05), _PANEL.lightened(0.18))


## 空货架：四根立柱三层板，板上只剩几个空盒子。倒了的横在地上。
func _rack(at: Vector2, fallen: bool) -> void:
	var pose := _pose(at, 90.0 if not fallen else 24.0)
	if fallen:
		pose = pose * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.28, 0.8))
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.22, 0.22]:
			_piece(pose, Vector3(x, 0.85, z), Vector3(0.05, 1.7, 0.05), _S.DARK_STEEL)
	for j in 3:
		_piece(pose, Vector3(0, 0.25 + j * 0.62, 0), Vector3(1.95, 0.05, 0.5), _S.STEEL)
		for i in 2:
			if not fallen and _random.randf() < 0.6:
				_piece(pose, Vector3(_random.randf_range(-0.7, 0.7), 0.39 + j * 0.62, 0), Vector3(0.34, 0.22, 0.28), [_S.WOOD, _S.RED, _S.CREAM][(i + j) % 3], Basis(Vector3.UP, _random.randf_range(-0.6, 0.6)))
	if not fallen:
		_wall(Vector3(at.x, 0.85, at.y), Vector3(0.5, 1.7, 1.95), _S.STEEL, false)
