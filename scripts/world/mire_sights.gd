class_name MireSights
extends RaiderCamps
## 毒雾沼泽里摆的东西：荧光菌林、木台寨子、搁浅的货轮、泡水的小镇、栈道和观鸟塔、采药人的船屋、沼泽深处的巢穴。
## 位置都用世界坐标写，和 Mire 里的水洼、栈道、木台对得上；放在土坡和树前面，它们自己会让开。
## 一处景点可能跨两格，每一格只摆自己这边的。

const _HERE: Dictionary[String, Vector2] = {
	"camp": Vector2(-481, 5), "ship": Vector2(-590, 264), "town": Vector2(-392, 262), "birds": Vector2(-440, -300),
	"doctor": Vector2(-409, 114), "nest": Vector2(-560, -420), "slide": Vector2(-360, -470), "warning": Vector2(-318, 150), "way_in": Vector2(-592, 29)}
## 寨子清掉以后设上的旗子，设完调 World.refresh_landmarks，就换成有人住的样子。
const HOME := "stilts_home"
## 木台寨子里人站哪儿、躲哪儿，世界坐标，写法同 RaiderCamps.ALL：x、离地多高、z、脸朝哪边。
const STILTS: Dictionary[String, Array] = {
	"guard": [[-444.2, 0.85, 6.6, 90], [-472.0, 1.0, 5.8, 90], [-470.8, 0.9, 30.0, 90], [-481.0, 1.0, -25.6, 0]],
	"boss": [[-485.2, 1.0, 5.0, 0]],
	"bow": [[-450.1, 4.9, 2.5, 90], [-473.6, 1.0, -4.2, 90]],
	"cover": [[-477.6, 1.0, -0.6, 90], [-472.6, 1.0, 9.6, 90], [-474.4, 1.0, 2.4, 90], [-476.4, 1.0, 11.0, 90], [-489.0, 1.0, 11.2, -90], [-480.4, 1.0, 12.0, 0], [-446.4, 0.85, 10.0, 90], [-474.4, 1.0, -26.6, 0]],
	# 两条没人看着的路：西边的小栈道，和北边能蹚水过来的浅滩。
	"flank": [[-512.0, 0.45, 14.6, 90], [-481.0, 0.0, -44.0, 0]],
	"gap": [[-490.6, 1.0, 7.6, 90], [-480.0, 0.45, -20.0, 0]],
	"gate": [[-440.6, 0.45, 5.2, 90]],
	"cage": [[-483.9, 1.0, -28.6, 0]],
	# 在大屋里睡觉的五个，听见哨子才出来。
	"asleep": [[-487.8, 1.0, 5.0, 90], [-487.8, 1.0, 6.6, 90], [-482.6, 1.0, 3.4, -90], [-482.6, 1.0, 5.0, -90], [-482.6, 1.0, 6.6, -90]],
	# 毒气桶，离掩体两到四米。
	"gas": [[-480.4, 1.0, -1.6, 0], [-479.6, 1.0, 9.4, 0], [-448.4, 0.85, 8.2, 0]],
	# 西边小栈道外的丧尸，会顺着栈道走过来。
	"herd": [[-533.0, 0.0, 24.0, 90], [-535.6, 0.0, 26.4, 90], [-532.0, 0.0, 28.0, 90], [-530.4, 0.0, 31.0, 90], [-534.6, 0.0, 30.4, 90]],
	"loot": [[-488.0, 1.0, 1.4, 0]],
	"resident": [[-478.6, 1.0, 2.8, 90], [-481.6, 1.0, -25.4, 180], [-464.0, 0.9, 31.4, 0]],
}
## 沼泽巢穴：首领不会走，长在正中的四米空地里；三个菌囊围着它。写法同上。
const NEST: Dictionary[String, Array] = {
	"boss": [[-560.0, 0.0, -420.0, 0]],
	"sacs": [[-560.0, 0.0, -430.0, 0], [-551.3, 0.0, -415.0, 0], [-568.7, 0.0, -415.0, 0]],
}
## 寨子另外三座木台的中心：东边的门台、北台、南台。
const _GATE := Vector2(-447.5, 6.5)
const _NORTH := Vector2(-479.5, -28)
const _SOUTH := Vector2(-468, 33.5)
const _GROVE := Vector2(-556, -62)
const _MOSS := Color(0.33, 0.42, 0.19)
const _BARK := Color(0.30, 0.23, 0.16)
const _MUD := Color(0.25, 0.21, 0.15)
const _HULL_RED := Color(0.44, 0.22, 0.15)
const _HULL_DARK := Color(0.17, 0.22, 0.27)
const _PLANK := Color(0.47, 0.35, 0.22)

var _area: Rect2
var _dressing := false


func _init(plan: ZonePlan) -> void:
	super(plan)
	_random.seed = 6700 + plan.index
	_area = WorldMap.area(plan.index)


static func stilts(kind: String) -> Array[Transform3D]:
	return _poses(STILTS[kind])


static func nest(kind: String) -> Array[Transform3D]:
	return _poses(NEST[kind])


static func _poses(spots: Array) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for spot: Array in spots:
		result.append(Transform3D(Basis(Vector3.UP, deg_to_rad(spot[3])), Vector3(spot[0], spot[1], spot[2])))
	return result


func settle() -> void:
	if Mire.has_deck(_plan.index):
		_plan.hills.append(Mire.Pad.new(_plan.index))
	for id in _HERE:
		if _owns(_HERE[id]):
			_plan._plot = _at(_HERE[id])
			call("_" + id)
	_plan._plot = Transform3D.IDENTITY
	_walks()
	_grove()
	_strays()
	_plan._plot = Transform3D.IDENTITY


func _owns(at: Vector2) -> bool:
	return _area.has_point(at)


func _at(at: Vector2, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(at.x - _plan.origin.x, 0, at.y - _plan.origin.z))


## 摆在木台上的：画出来的东西抬到台面上，挡路的方块和能拆的东西后面会自己跟着地面抬。会换的那两套摆设不会自己抬，这里一起抬。
func _raised(up: float, work: Callable) -> void:
	var from := _plan.details.size()
	var walls := _plan.walls.size()
	var roofs := _plan.roofs.size()
	work.call()
	for i in range(from, _plan.details.size()):
		_plan.details[i][0].y += up
	for i in range(roofs, _plan.roofs.size()):
		_plan.roofs[i].pose.origin.y += up
	if _dressing:
		for i in range(walls, _plan.walls.size()):
			_plan.walls[i].box.position.y += up


# ---- 木栈道和木台 ----

func _walks() -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	for walk: PackedVector2Array in Mire.near(_plan.index)[2]:
		for i in walk.size() - 1:
			var from := walk[i]
			var to := walk[i + 1]
			var way := (to - from).normalized()
			var yaw := rad_to_deg(atan2(way.x, way.y))
			var count := roundi(from.distance_to(to) / 0.62)
			for j in count:
				var at := from.lerp(to, (j + 0.5) / count)
				if not _owns(at) or Mire.deck(at, _plan.index) > Mire.WALK_TALL + 0.12:
					continue
				_plan._plot = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(at.x - here.x, 0, at.y - here.y))
				# 烂掉了几块，有的翘着一头。
				if _random.randf() > 0.06:
					_part(Vector3(_random.randf_range(-0.08, 0.08), Mire.WALK_TALL - 0.03, 0), Vector3(2.5 + _random.randf_range(-0.2, 0.25), 0.09, 0.52), _PLANK.darkened(_random.randf() * 0.22), _S.SLAB, Vector3(0, _random.randf_range(-3, 3), _random.randf_range(-1.6, 1.6)))
				if j % 6 == 0:
					for side: float in [-1.0, 1.0]:
						var tall := 1.25 if (j / 6) % 2 == 0 else 0.85
						_part(Vector3(side * 1.34, tall * 0.5, 0), Vector3(0.17, tall, 0.17), _BARK, _S.ROD, Vector3(_random.randf_range(-4, 4), 0, _random.randf_range(-4, 4)))
				if j % 30 == 12:
					_hanging_lamp(Vector2(1.34, 0))
				_plan._clear.append(Rect2(at.x - here.x - 1.9, at.y - here.y - 1.9, 3.8, 3.8))
	for pad: Array in Mire.near(_plan.index)[3]:
		_pad(pad[0], pad[1])
	_plan._plot = Transform3D.IDENTITY


## 栈道边一根歪杆子，挑着一盏罩了铁丝的灯。
func _hanging_lamp(at: Vector2) -> void:
	_part(Vector3(at.x, 1.5, at.y), Vector3(0.12, 3.0, 0.12), _BARK, _S.ROD)
	_part(Vector3(at.x - 0.28, 2.92, at.y), Vector3(0.66, 0.07, 0.07), _BARK)
	_part(Vector3(at.x - 0.50, 2.66, at.y), Vector3(0.22, 0.30, 0.22), _S.WARM_GLOW)
	_part(Vector3(at.x - 0.50, 2.86, at.y), Vector3(0.36, 0.12, 0.36), _S.DARK_STEEL, _S.CONE)


## 一座木台：台面一条条木板，四周露着桩子，桩子上缠着苔藓。
func _pad(area: Rect2, up: float) -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	_plan._plot = Transform3D(Basis.IDENTITY, Vector3(-here.x, 0, -here.y))
	var middle := area.get_center()
	var deck := area.grow(0.35)
	if not _owns(middle):
		return
	_plan._clear.append(Rect2(area.position - here, area.size).grow(1.5))
	var rows := ceili(deck.size.y / 0.95)
	for i in rows:
		var z := deck.position.y + (i + 0.5) * deck.size.y / rows
		var cut := deck.position.x + deck.size.x * _random.randf_range(0.3, 0.7)
		for half: Vector2 in [Vector2(deck.position.x, cut - 0.03), Vector2(cut + 0.03, deck.end.x)]:
			_part(Vector3((half.x + half.y) * 0.5, up - 0.04, z), Vector3(half.y - half.x, 0.10, deck.size.y / rows - 0.05), _PLANK.darkened(_random.randf() * 0.2))
	for side: float in [deck.position.y, deck.end.y]:
		_part(Vector3(middle.x, up - 0.12, side), Vector3(deck.size.x, 0.26, 0.16), _BARK)
	for side: float in [deck.position.x, deck.end.x]:
		_part(Vector3(side, up - 0.12, middle.y), Vector3(0.16, 0.26, deck.size.y), _BARK)
	var around := (deck.size.x + deck.size.y) * 2.0
	for i in roundi(around / 3.4):
		var at := _around(deck, i / roundf(around / 3.4))
		_part(Vector3(at.x, up * 0.5, at.y), Vector3(0.30, up + 0.5, 0.30), _BARK, _S.ROD)
		if i % 3 == 0:
			_part(Vector3(at.x, up * 0.4, at.y), Vector3(0.38, 0.34, 0.38), _MOSS, _S.BALL)


static func _around(box: Rect2, t: float) -> Vector2:
	var along := t * (box.size.x + box.size.y) * 2.0
	if along < box.size.x:
		return Vector2(box.position.x + along, box.position.y)
	along -= box.size.x
	if along < box.size.y:
		return Vector2(box.end.x, box.position.y + along)
	along -= box.size.y
	if along < box.size.x:
		return Vector2(box.end.x - along, box.end.y)
	return Vector2(box.position.x, box.end.y - (along - box.size.x))


# ---- 荧光菌林 ----

## 比人还高的大菌子，围着一截倒了的空心树，越往中间越高越密。底下一丛丛小的能采。
func _grove() -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	if not _area.grow(46.0).has_point(_GROVE):
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var taken: Array[Vector3] = []
	for i in 400:
		var at := _GROVE + Vector2.from_angle(dice.randf() * TAU) * (5.5 + 36.0 * dice.randf())
		var small := i % 4 == 0
		var size := 0.5 if small else dice.randf_range(0.75, 1.0) * lerpf(2.2, 1.0, clampf((at.distance_to(_GROVE) - 5.0) / 34.0, 0.0, 1.0))
		var turn := dice.randf() * TAU
		if Water.depth(at) > 1.4 or WorldMap.road_distance(Vector3(at.x, 0, at.y)) < 8.0 \
				or taken.any(func(other: Vector3) -> bool: return at.distance_to(Vector2(other.x, other.y)) < (size + other.z) * 1.15 + 0.4):
			continue
		taken.append(Vector3(at.x, at.y, size))
		if not _area.grow(-1.5).has_point(at):
			continue
		_plan._plot = _at(at, rad_to_deg(turn))
		if small:
			_put("glow_cap", Vector2.ZERO)
			continue
		var title := "glow_cap_a" if i % 3 else "glow_cap_b"
		var wide := 0.5 * size
		_model(title, Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.07, 0.07), 0, dice.randf_range(-0.07, 0.07))).scaled(Vector3.ONE * size), Vector3.ZERO))
		_plan._plot = _at(at)
		_wall(Vector3(0, 0.9, 0), Vector3(wide, 1.8, wide), _S.WOOD, false)
		_plan._clear.append(Rect2(at - here - Vector2.ONE * size * 0.7, Vector2.ONE * size * 1.4))
	if _owns(_GROVE):
		# 正中一截倒了多年的空心树，长满了菌子，旁边有人采到一半的筐。
		_plan._plot = _at(_GROVE)
		_part(Vector3(0.4, 0.62, -1.6), Vector3(1.3, 6.4, 1.3), _BARK, _S.ROD, Vector3(0, 0, 90))
		_part(Vector3(0.4, 1.18, -1.6), Vector3(5.4, 0.24, 0.9), _MOSS, _S.BALL)
		_wall(Vector3(0.4, 0.6, -1.6), Vector3(6.4, 1.2, 1.2), _S.WOOD, false)
		for i in 7:
			var foot := Vector3(-2.2 + i * 0.8, 1.1 + 0.1 * (i % 2), -1.5 + 0.3 * sin(i * 2.6))
			_part(foot + Vector3(0, 0.16, 0), Vector3(0.09, 0.34, 0.09), _S.CREAM, _S.ROD)
			_part(foot + Vector3(0, 0.38, 0), Vector3(0.44, 0.22, 0.44), _S.SPORE_GLOW, _S.CONE)
		_put("backpack", Vector2(2.2, 1.0), 30)
		_put("glow_cap", Vector2(-1.8, 0.8))
		_put("glow_cap", Vector2(0.4, 1.8), 70)
		_put("herb", Vector2(-3.2, 1.8))


# ---- 木台寨子 ----

## 四座木台用栈道连着，立在大水洼中间。东边栈道是正门，西边一条小栈道没人看着，北边可以蹚水摸进来。
func _camp() -> void:
	var outfit := ZonePlan.Outfit.new()
	outfit.flag = HOME
	_plan.outfits.append(outfit)
	# 主台：头目的大屋、火堆和旗杆。原点是主台中心。
	_raised(1.0, func() -> void:
		_hall(Vector2(-4.2, -0.4))
		_fire_pit(Vector2(4.6, 3.2))
		_crates(Vector2(5.6, -5.6), 6.0)
		_crates(Vector2(8.6, 6.8), 82.0)
		_rail(Vector2(-10.6, -10.4), Vector2(-3.0, -10.4))
		_rail(Vector2(4.2, -10.4), Vector2(10.6, -10.4))
		_rail(Vector2(-10.6, 8.8), Vector2(6.0, 8.8)))
	_put("gun_crate", Vector2(-7.6, -5.6), 90)
	_put("toolbox", Vector2(-1.6, -6.4))
	var drums := _plan.spots.size()
	_put("blast_drum", Vector2(2.2, -8.0))
	_put("blast_drum", Vector2(-6.8, 7.2))
	# 东边的门台，栈道从这儿进来，一座瞭望台。
	_plan._plot = _at(_GATE)
	_raised(0.85, func() -> void: _tower(Vector2(-2.6, -4.0)))
	_put("blast_drum", Vector2(2.0, 5.4))
	_plan._plot = Transform3D.IDENTITY
	for gas in stilts("gas"):
		_plan._plot = _at(Vector2(gas.origin.x, gas.origin.z))
		_put("gas_drum", Vector2.ZERO, gas.origin.z * 40.0)
	for i in range(drums, _plan.spots.size()):
		outfit.only_before.append(_plan.spots[i].id)
	# 北台晾着鱼。
	_plan._plot = _at(_NORTH)
	_raised(1.0, func() -> void:
		_fish_rack(Vector2(4.0, 0.4))
		_hut(Vector2(3.4, -4.0), 0.0))
	_put("pallet", Vector2(-5.4, 3.4), 20)
	# 南台：睡觉的棚子和码头，系着两条船。
	_plan._plot = _at(_SOUTH)
	_raised(0.9, func() -> void:
		_hut(Vector2(-3.4, 1.2), 0.0)
		_hut(Vector2(3.2, 1.4), 0.0)
		_crates(Vector2(5.6, -3.2), 90.0))
	_put("backpack", Vector2(0.2, 3.2), 30)
	_put("barrel", Vector2(-5.8, -3.0))
	_boat(Vector2(-10.6, 1.0), 12.0)
	_boat(Vector2(9.8, 3.0), -160.0)
	_dressing = true
	_dress(outfit.before, _camp_held)
	_dress(outfit.after, _camp_home)
	_dressing = false


## 掠夺者占着的时候。
func _camp_held() -> void:
	_plan._plot = _at(_HERE["camp"])
	_raised(1.0, func() -> void:
		_pole(Vector2(9.0, -8.6), 9.6, _FLAG, true)
		_sandbags(Vector2(9.2, -2.6), 90.0)
		_sandbags(Vector2(-9.6, 6.4), 90.0)
		for at: Vector2 in [Vector2(9.4, 2.4), Vector2(-9.8, 1.6)]:
			_fire_drum(at)
		_hand(Transform3D(Basis.IDENTITY, Vector3(-4.2, 2.9, 2.6)), 1.2, _CLAY)
		_throne(Vector2(-4.2, -3.6))
		# 五个铺位，靠着两边的墙。
		for bed: Vector2 in [Vector2(-7.0, 0.0), Vector2(-7.0, 1.6), Vector2(-1.4, -1.6), Vector2(-1.4, 0.0), Vector2(-1.4, 1.6)]:
			_part(Vector3(bed.x, 0.10, bed.y), Vector3(1.9, 0.16, 0.8), [_S.DENIM, _S.CLOTH, _S.INTERIOR.darkened(0.3)][int(bed.y + 3.0) % 3], _S.BOX)
			_part(Vector3(bed.x + signf(bed.x + 4.2) * 0.7, 0.22, bed.y), Vector3(0.36, 0.14, 0.6), _S.CREAM.darkened(0.2), _S.BOX))
	_plan._plot = _at(_GATE)
	_raised(0.85, func() -> void:
		_sandbags(Vector2(3.6, 3.6), 90.0)
		for z: float in [-3.0, 2.0]:
			_totem(Vector2(5.0, z)))
	_plan._plot = _at(_NORTH)
	_raised(1.0, func() -> void: _cage(Vector2(-4.4, -2.2)))
	_plan._plot = _at(_HERE["camp"])
	_lights(Vector3(9.0, 7.0, -8.6), Vector3(31.0, 6.4, -2.6))
	_lights(Vector3(9.0, 7.0, -8.6), Vector3(4.6, 5.0, -36.0))


## 幸存者住进来以后：黄旗、灯串、换东西的摊子，笼子那儿种上了药草，大屋里摆开长桌吃饭。
func _camp_home() -> void:
	_plan._plot = _at(_HERE["camp"])
	_raised(1.0, func() -> void:
		_pole(Vector2(9.0, -8.6), 9.6, _CHEER, false)
		_home_mark(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.3), Vector3(-4.2, 3.0, 2.6)))
		_stall(Vector2(2.8, -2.2))
		for at: Vector2 in [Vector2(9.6, 2.8), Vector2(-9.8, 1.6)]:
			_lamp(at)
		for i: int in [0, 1, 3, 4]:
			_rag(Vector3(-8.2 + i * 2.0, 2.5, 2.85), 0.8 + 0.2 * (i % 2), _CHEER if i % 2 == 0 else _S.WHITE)
		# 长桌、长凳和碗。
		_part(Vector3(-4.2, 0.74, -1.6), Vector3(4.2, 0.10, 0.95), _S.WOOD)
		for x: float in [-6.0, -2.4]:
			_part(Vector3(x, 0.36, -1.6), Vector3(0.12, 0.72, 0.8), _S.DARK_WOOD)
		for z: float in [-2.55, -0.65]:
			_part(Vector3(-4.2, 0.42, z), Vector3(3.8, 0.08, 0.34), _S.WOOD.darkened(0.1))
			for x: float in [-5.8, -2.6]:
				_part(Vector3(x, 0.20, z), Vector3(0.10, 0.40, 0.30), _S.DARK_WOOD)
		for i in 6:
			_part(Vector3(-5.8 + (i / 2) * 1.6, 0.84, -1.85 + 0.5 * (i % 2)), Vector3(0.26, 0.11, 0.26), [_S.CREAM, _S.BLUE, _S.ORANGE][i % 3], _S.ROD)
		_wall(Vector3(-4.2, 0.4, -1.6), Vector3(4.2, 0.8, 1.0), _S.WOOD, false))
	_plan._plot = _at(_GATE)
	_raised(0.85, func() -> void:
		# 图腾柱拆了，换成两根刷黄的灯柱和一道布条。
		for z: float in [-3.0, 2.0]:
			_part(Vector3(5.0, 1.6, z), Vector3(0.24, 3.2, 0.24), _BARK, _S.ROD)
			_part(Vector3(5.0, 0.9, z), Vector3(0.28, 0.5, 0.28), _CHEER, _S.ROD)
			_part(Vector3(5.0, 3.34, z), Vector3(0.30, 0.34, 0.30), _S.WARM_GLOW)
			_part(Vector3(5.0, 3.60, z), Vector3(0.50, 0.18, 0.50), _S.DARK_STEEL, _S.CONE)
			_wall(Vector3(5.0, 1.6, z), Vector3(0.5, 3.2, 0.5), _S.WOOD, false)
		_beam(Vector3(5.0, 3.05, -3.0), Vector3(5.0, 3.05, 2.0), 0.05, _S.CREAM)
		for i in 7:
			_rag(Vector3(5.0, 3.0, -2.6 + i * 0.7), 0.55 + 0.1 * (i % 3), [_CHEER, _S.WHITE, _S.LEAF][i % 3], 90.0))
	_plan._plot = _at(_NORTH)
	_raised(1.0, func() -> void:
		# 四只旧船壳当菜箱，种药草。
		for i in 4:
			var at := Vector2(-6.0 + (i % 2) * 3.4, -4.0 + (i / 2) * 2.3)
			_part(Vector3(at.x, 0.24, at.y), Vector3(2.5, 0.48, 1.0), _HULL_DARK.lightened(0.1), _S.BOX)
			_part(Vector3(at.x, 0.48, at.y), Vector3(2.3, 0.06, 0.8), _MUD)
			for j in 3:
				_model("herb", Transform3D(Basis(Vector3.UP, i + j * 2.0).scaled(Vector3.ONE * 0.72), Vector3(at.x - 0.75 + j * 0.75, 0.52, at.y)))
			_wall(Vector3(at.x, 0.4, at.y), Vector3(2.5, 0.8, 1.0), _S.WOOD, false)
		for i in 2:
			_part(Vector3(0.6 + i * 0.8, 0.5, -5.2), Vector3(0.66, 1.0, 0.66), _S.BLUE, _S.ROD)
			_part(Vector3(0.6 + i * 0.8, 0.98, -5.2), Vector3(0.56, 0.06, 0.56), _S.WATER, _S.ROD)
		_wall(Vector3(1.0, 0.5, -5.2), Vector3(1.6, 1.0, 0.7), _S.BLUE, false))
	_plan._plot = _at(_SOUTH)
	_raised(0.9, func() -> void:
		# 两个棚子中间晾着衣服。
		for x: float in [-1.6, 1.4]:
			_part(Vector3(x, 1.0, -2.6), Vector3(0.09, 2.0, 0.09), _S.DARK_WOOD, _S.ROD)
		_beam(Vector3(-1.6, 1.95, -2.6), Vector3(1.4, 1.95, -2.6), 0.02, _S.CREAM)
		for i in 4:
			_part(Vector3(-1.1 + i * 0.72, 1.6, -2.6), Vector3(0.50, 0.66, 0.03), [_S.CLOTH, _S.CREAM, _S.DENIM, _CHEER][i], _S.SLAB, Vector3(0, 0, 3 - i * 2))
		_wall(Vector3(-0.1, 1.0, -2.6), Vector3(3.2, 2.0, 0.2), _S.WOOD, false))
	_plan._plot = _at(_HERE["camp"])
	for to: Vector3 in [Vector3(31.0, 6.4, -2.6), Vector3(4.6, 5.0, -36.0), Vector3(-4.2, 6.2, 1.8), Vector3(10.0, 4.6, 26.0)]:
		_lights(Vector3(9.0, 7.0, -8.6), to)


## 拖拉机座椅焊在船锚上，是头目的椅子。
func _throne(at: Vector2) -> void:
	_part(Vector3(at.x, 0.05, at.y + 2.0), Vector3(4.6, 0.04, 4.0), _S.CLOTH.darkened(0.2))
	_part(Vector3(at.x, 0.45, at.y), Vector3(1.1, 0.9, 0.9), _S.RUST.darkened(0.2))
	_part(Vector3(at.x, 1.35, at.y - 0.4), Vector3(1.0, 1.2, 0.2), _S.CLOTH, _S.BOX)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x + side * 0.75, 1.9, at.y - 0.5), Vector3(0.14, 1.3, 0.14), _BONE, _S.CONE, Vector3(0, 0, side * -24))
	_wall(Vector3(at.x, 0.7, at.y), Vector3(1.2, 1.4, 1.0), _S.RUST, false)


## 头目的大屋：圆木墙，前面敞着，船壳板拼的大屋顶，屋脊上插着鱼骨。
func _hall(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 5:
			_part(Vector3(at.x + side * 3.9, 0.25 + i * 0.44, at.y - 1.0), Vector3(0.44, 7.0, 0.44), _S.DARK_WOOD.lightened(0.04 * (i % 2)), _S.ROD, Vector3(90, 0, 0))
		_wall(Vector3(at.x + side * 3.9, 1.1, at.y - 1.0), Vector3(0.5, 2.2, 7.0), _S.DARK_WOOD, false)
	for i in 5:
		_part(Vector3(at.x, 0.25 + i * 0.44, at.y - 4.4), Vector3(0.44, 8.2, 0.44), _S.DARK_WOOD.lightened(0.04 * (i % 2)), _S.ROD, Vector3(0, 0, 90))
	_wall(Vector3(at.x, 1.1, at.y - 4.4), Vector3(8.2, 2.2, 0.5), _S.DARK_WOOD, false)
	for x: float in [-3.7, 3.7]:
		_part(Vector3(at.x + x, 1.3, at.y + 2.8), Vector3(0.30, 2.6, 0.30), _BARK, _S.ROD)
		_wall(Vector3(at.x + x, 1.3, at.y + 2.8), Vector3(0.4, 2.6, 0.4), _BARK, false)
	var roof := ZonePlan.Roof.new()
	roof.pose = _plan._plot
	roof.ceiling = 2.3
	roof.box = AABB(Vector3(at.x - 5.0, 2.2, at.y - 5.2), Vector3(10.0, 3.0, 8.8))
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, side * -0.56)
		for i in 8:
			var tone: Color = [_PLANK, _HULL_DARK, _PLANK.darkened(0.12), _MOSS, _PLANK.darkened(0.2)][(i * 3 + int(side)) % 5]
			roof.parts.append([Vector3(at.x + side * 2.55, 3.45, at.y - 4.6 + i * 1.08), Vector3(5.9 + _random.randf_range(-0.2, 0.4), 0.12, 1.14), tone, _S.SLAB, turn])
	roof.parts.append([Vector3(at.x, 4.95, at.y - 0.8), Vector3(0.30, 9.2, 0.30), _BARK, _S.ROD, Basis(Vector3.RIGHT, PI * 0.5)])
	for i in 6:
		roof.parts.append([Vector3(at.x, 5.45, at.y + 3.2 - i * 0.7), Vector3(0.12, 1.1 - i * 0.12, 0.12), _BONE, _S.CONE, Basis(Vector3.RIGHT, -0.3)])
	_plan.roofs.append(roof)
	_part(Vector3(at.x, 2.2, at.y - 0.4), Vector3(0.30, 0.36, 0.30), _S.WARM_GLOW)


## 睡两个人的小棚：三面草席，顶上压着渔网和苔藓。
func _hut(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.1, 1.1]:
			_piece(pose, Vector3(x, 1.1, z), Vector3(0.16, 2.2, 0.16), _BARK, Basis.IDENTITY, _S.ROD)
		_piece(pose, Vector3(x, 0.95, 0), Vector3(0.07, 1.7, 2.2), _S.INTERIOR.darkened(0.25))
	_piece(pose, Vector3(0, 0.95, -1.1), Vector3(2.8, 1.7, 0.07), _S.INTERIOR.darkened(0.32))
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.95, 2.45, 0), Vector3(2.2, 0.14, 3.0), _MOSS.darkened(0.1 if side > 0.0 else 0.0), Basis(Vector3.BACK, side * -0.5))
	_piece(pose, Vector3(0, 0.22, -0.2), Vector3(2.2, 0.26, 1.3), _S.DENIM, Basis.IDENTITY, _S.BOX)
	_wall(Vector3(at.x, 0.9, at.y - 0.1), Vector3(3.0, 1.8, 2.3), _S.WOOD, false)


## 台边的矮栏杆，绑着浮标和红布条。
func _rail(from: Vector2, to: Vector2) -> void:
	var way := (to - from).normalized()
	var count := maxi(1, roundi(from.distance_to(to) / 2.0))
	for i in count + 1:
		var at := from.lerp(to, float(i) / count)
		_part(Vector3(at.x, 0.55, at.y), Vector3(0.14, 1.1, 0.14), _BARK, _S.ROD)
		if i % 2 == 1:
			_part(Vector3(at.x, 0.75, at.y + 0.14), Vector3(0.30, 0.36, 0.30), [_S.ORANGE, _S.WHITE][i / 2 % 2], _S.BALL)
	_beam(Vector3(from.x, 0.98, from.y), Vector3(to.x, 0.98, to.y), 0.09, _S.DARK_WOOD)
	var middle := (from + to) * 0.5
	_wall(Vector3(middle.x, 0.55, middle.y), Vector3(absf(way.x) * from.distance_to(to) + 0.2, 1.1, absf(way.y) * from.distance_to(to) + 0.2), _S.WOOD, false)


## 门口的图腾：木桩上摞着头骨和轮胎，两边伸出鹿角一样的钢筋。
func _totem(at: Vector2) -> void:
	_part(Vector3(at.x, 1.6, at.y), Vector3(0.26, 3.2, 0.26), _BARK, _S.ROD)
	_part(Vector3(at.x, 1.5, at.y), Vector3(0.80, 0.26, 0.80), _S.BLACK, _S.ROD)
	_part(Vector3(at.x, 2.35, at.y), Vector3(0.62, 0.55, 0.62), _BONE, _S.BALL)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(at.x + 0.27, 2.38, at.y + side * 0.13), Vector3(0.10, 0.14, 0.14), _S.BLACK, _S.BALL)
		_beam(Vector3(at.x, 2.6, at.y), Vector3(at.x, 3.5, at.y + side * 0.9), 0.07, _S.RUST)
		_beam(Vector3(at.x, 3.05, at.y + side * 0.45), Vector3(at.x, 3.7, at.y + side * 0.4), 0.06, _S.RUST)
	_rag(Vector3(at.x + 0.18, 1.9, at.y), 1.0, _CLAY, 90.0)
	_wall(Vector3(at.x, 1.6, at.y), Vector3(0.5, 3.2, 0.5), _S.WOOD, false)


func _fish_rack(at: Vector2) -> void:
	for x: float in [-1.6, 1.6]:
		_part(Vector3(at.x + x, 1.0, at.y), Vector3(0.12, 2.0, 0.12), _BARK, _S.ROD)
	_beam(Vector3(at.x - 1.8, 1.9, at.y), Vector3(at.x + 1.8, 1.9, at.y), 0.08, _BARK)
	for i in 6:
		_part(Vector3(at.x - 1.3 + i * 0.52, 1.45, at.y), Vector3(0.07, 0.62 + 0.1 * (i % 2), 0.22), [_S.STEEL, _S.ROCK, _S.STEEL.darkened(0.2)][i % 3], _S.BALL)
	_wall(Vector3(at.x, 1.0, at.y), Vector3(3.6, 2.0, 0.3), _S.WOOD, false)


## 平底小船，停在水里。
func _boat(at: Vector2, yaw: float) -> void:
	var pose := _pose(at, yaw)
	pose.origin.y = 0.10
	_piece(pose, Vector3(0, 0.06, 0), Vector3(1.1, 0.12, 3.6), _PLANK.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 0.62, 0.30, 0), Vector3(0.10, 0.50, 3.7), _PLANK, Basis(Vector3.BACK, side * -0.25))
		_piece(pose, Vector3(0, 0.32, side * 1.85), Vector3(1.3, 0.46, 0.10), _PLANK.darkened(0.1), Basis(Vector3.RIGHT, side * 0.35))
	for z: float in [-0.8, 0.7]:
		_piece(pose, Vector3(0, 0.40, z), Vector3(1.2, 0.07, 0.30), _S.WOOD)
	_piece(pose, Vector3(0.2, 0.50, 0.3), Vector3(0.08, 2.9, 0.08), _S.WOOD, Basis.from_euler(Vector3(1.45, 0.2, 0)), _S.ROD)
	_wall(Vector3(at.x, 0.4, at.y), _foot(yaw, Vector3(1.4, 0.8, 3.8)), _S.WOOD, false)


# ---- 搁浅的货轮 ----

## 一条四十多米的小货轮，在水洼里断成两截，从断口能走进两头的货舱。船头朝东。
func _ship() -> void:
	const TALL := 6.4
	const HALF := 4.6
	# 每一段：从哪儿到哪儿、往哪边歪几度。
	for part: Array in [[-25.0, -3.4, 3.2, 1.6], [3.4, 16.0, -4.6, -3.0]]:
		var from: float = part[0]
		var to: float = part[1]
		var pose := Transform3D(Basis.from_euler(Vector3(deg_to_rad(part[2]), 0, deg_to_rad(part[3]))), Vector3((from + to) * 0.5, -0.5, 0))
		var long := to - from
		var count := roundi(long / 3.1)
		for side: float in [-1.0, 1.0]:
			for i in count:
				var x := -long * 0.5 + (i + 0.5) * long / count
				var lean := Basis(Vector3.RIGHT, side * 0.07)
				_piece(pose, Vector3(x, 1.35, side * (HALF - 0.12)), Vector3(long / count + 0.03, 2.7, 0.26), _HULL_RED.darkened(0.08 * (i % 3)), lean)
				_piece(pose, Vector3(x, 4.5, side * (HALF + 0.10)), Vector3(long / count + 0.03, 3.7, 0.26), _HULL_DARK.lightened(0.05 * (i % 2)), lean)
				# 铆钉缝和往下淌的锈。
				_piece(pose, Vector3(x + long / count * 0.5, 3.4, side * (HALF + 0.2)), Vector3(0.10, 5.8, 0.10), _HULL_DARK.darkened(0.25), lean)
				if i % 2 == 0:
					_piece(pose, Vector3(x + _random.randf_range(-1, 1), 4.4, side * (HALF + 0.27)), Vector3(_random.randf_range(0.2, 0.6), 2.6, 0.04), _S.RUST.darkened(0.1), lean)
			_piece(pose, Vector3(0, 2.72, side * (HALF + 0.12)), Vector3(long, 0.16, 0.16), _S.WHITE.darkened(0.2))
			_piece(pose, Vector3(0, TALL + 0.55, side * (HALF + 0.18)), Vector3(long, 0.10, 0.10), _S.WHITE.darkened(0.15))
			for i in count + 1:
				_piece(pose, Vector3(-long * 0.5 + i * long / count, TALL + 0.28, side * (HALF + 0.18)), Vector3(0.08, 0.6, 0.08), _S.WHITE.darkened(0.15))
			_wall(Vector3((from + to) * 0.5, 2.6, side * HALF), Vector3(long, 5.2, 0.5), _HULL_DARK, false)
		# 甲板当屋顶，走进货舱时会让开视线。
		var deck := ZonePlan.Roof.new()
		deck.pose = _plan._plot
		deck.ceiling = 4.2
		deck.box = AABB(Vector3(from, 4.4, -HALF), Vector3(long, 8.0, HALF * 2.0))
		deck.parts.append([pose * Vector3(0, TALL, 0), Vector3(long, 0.20, HALF * 2.0 + 0.2), _S.RUST.darkened(0.22), _S.SLAB, pose.basis])
		for i in 3:
			var x := -long * 0.32 + i * long * 0.27
			var tone: Color = [_S.BLUE.darkened(0.2), _S.ORANGE.darkened(0.25), _S.LEAF.darkened(0.15), _S.STEEL.darkened(0.2)][(i + int(from > 0.0) * 2) % 4]
			if from < 0.0 and i == 0:
				continue
			for up in 2 if i == 1 else 1:
				var box := pose * Vector3(x, TALL + 1.4 + up * 2.5, 0.3 * i)
				deck.parts.append([box, Vector3(2.5, 2.4, 6.2), tone.darkened(0.12 * up), _S.BOX, pose.basis])
				for rib in 5:
					deck.parts.append([box + pose.basis * Vector3(0, 0, -2.4 + rib * 1.2), Vector3(2.58, 2.2, 0.14), tone.darkened(0.2 + 0.1 * up), _S.SLAB, pose.basis])
		_plan.roofs.append(deck)
		# 断口：撕开的钢板和露出来的肋骨。
		var lip := to if from < 0.0 else from
		var out := 1.0 if from < 0.0 else -1.0
		for i in 9:
			var way := i / 8.0 * PI
			var edge := Vector3(lip - pose.origin.x + out * _random.randf_range(0.1, 0.9), 0, 0)
			if i in [0, 8]:
				_piece(pose, edge + Vector3(0, 3.0, cos(way) * HALF), Vector3(1.6, _random.randf_range(1.6, 3.2), 0.18), _HULL_DARK, Basis.from_euler(Vector3(0, out * 0.4, _random.randf_range(-0.3, 0.3))))
			else:
				_piece(pose, edge + Vector3(0, TALL - 0.1, cos(way) * (HALF - 0.4)), Vector3(_random.randf_range(0.8, 1.9), 0.12, 0.9), _S.RUST.darkened(0.15), Basis.from_euler(Vector3(0, 0, out * _random.randf_range(-0.7, -0.1))))
		for i in 3:
			var x := lip - out * (1.2 + i * 2.6)
			for side: float in [-1.0, 1.0]:
				_part(Vector3(x, 2.6, side * (HALF - 0.35)), Vector3(0.22, 5.6, 0.30), _S.RUST.darkened(0.2))
			_part(Vector3(x, 5.2, 0), Vector3(0.22, 0.26, HALF * 2.0 - 0.6), _S.RUST.darkened(0.2))
	# 船头：两边收成一个尖，锚链垂到水里。
	for side: float in [-1.0, 1.0]:
		for level: Array in [[1.2, 2.8, _HULL_RED, 0.0], [4.5, 4.2, _HULL_DARK, 0.5]]:
			_part(Vector3(19.4 + level[3], level[0] - 0.4, side * 2.3), Vector3(8.4, level[1], 0.28), level[2], _S.SLAB, Vector3(side * 5.0, side * 32.0, -3))
	_part(Vector3(18.6, 5.8, 0), Vector3(6.0, 0.2, 5.4), _S.RUST.darkened(0.22), _S.SLAB, Vector3(0, 0, -3))
	_part(Vector3(17.0, 7.6, 0), Vector3(0.16, 3.4, 0.16), _S.WHITE.darkened(0.2), _S.ROD, Vector3(0, 0, -5))
	for i in 5:
		_part(Vector3(21.6 + i * 0.12, 4.0 - i * 0.8, 1.6 + i * 0.1), Vector3(0.12, 0.7, 0.12), _S.DARK_STEEL, _S.ROD)
	_wall(Vector3(19.0, 2.4, 0), Vector3(6.6, 4.8, 5.4), _HULL_DARK, false)
	_wall(Vector3(15.8, 2.4, 0), Vector3(0.5, 4.8, 9.0), _HULL_DARK, false)
	_wall(Vector3(-24.9, 2.4, 0), Vector3(0.5, 4.8, 9.0), _HULL_DARK, false)
	_part(Vector3(-25.0, 2.6, 0), Vector3(0.3, 6.6, 9.4), _HULL_DARK)
	# 船尾三层的驾驶楼，烟囱歪着。
	var tilt := Transform3D(Basis.from_euler(Vector3(deg_to_rad(3.2), 0, deg_to_rad(1.6))), Vector3(-20.6, 5.7, 0))
	for level in 3:
		var size := Vector3(7.0 - level * 1.0, 2.5, 8.0 - level * 1.1)
		_piece(tilt, Vector3(-level * 0.4, 1.3 + level * 2.55, 0), size, _S.WHITE.darkened(0.10 + 0.05 * level), Basis.IDENTITY, _S.BOX)
		_piece(tilt, Vector3(-level * 0.4, 2.58 + level * 2.55, 0), size + Vector3(0.5, -2.36, 0.5), _S.RUST.darkened(0.1))
		for i in 4 - level / 2:
			var z := (i - (3 - level / 2) * 0.5) * 1.7
			_piece(tilt, Vector3(size.x * 0.5 - level * 0.4 + 0.02, 1.55 + level * 2.55, z), Vector3(0.08, 1.0, 1.2), _S.GLASS)
			for side: float in [-1.0, 1.0]:
				_piece(tilt, Vector3(-1.6 + i * 1.1 - level * 0.4, 1.55 + level * 2.55, side * (size.z * 0.5 + 0.02)), Vector3(0.7, 0.8, 0.08), _S.GLASS)
	_piece(tilt, Vector3(-4.6, 7.6, 0.8), Vector3(1.9, 4.6, 1.9), _S.RED.darkened(0.15), Basis.from_euler(Vector3(0.14, 0, 0.10)), _S.ROD)
	_piece(tilt, Vector3(-4.9, 9.5, 1.1), Vector3(1.96, 0.8, 1.96), _S.BLACK, Basis.from_euler(Vector3(0.14, 0, 0.10)), _S.ROD)
	_piece(tilt, Vector3(0.4, 9.4, -1.0), Vector3(0.14, 4.0, 0.14), _S.WHITE, Basis.IDENTITY, _S.ROD)
	_piece(tilt, Vector3(0.4, 10.6, -1.0), Vector3(0.10, 0.10, 2.6), _S.WHITE)
	# 掉进水里的货柜，和断口底下漏出来的油。
	for box: Array in [[Vector2(-1.0, 11.0), 24.0, _S.ORANGE.darkened(0.25)], [Vector2(11.0, 10.6), -40.0, _S.BLUE.darkened(0.2)], [Vector2(-12.0, -11.0), 8.0, _S.RED.darkened(0.2)]]:
		var pose := Transform3D(Basis.from_euler(Vector3(0.16, deg_to_rad(box[1]), 0.2)), Vector3(box[0].x, 0.7, box[0].y))
		_piece(pose, Vector3.ZERO, Vector3(2.5, 2.4, 6.2), box[2], Basis.IDENTITY, _S.BOX)
		for rib in 5:
			_piece(pose, Vector3(0, 0, -2.4 + rib * 1.2), Vector3(2.58, 2.2, 0.14), (box[2] as Color).darkened(0.2))
		_wall(Vector3(box[0].x, 1.0, box[0].y), Vector3(5.0, 2.0, 5.0), _S.STEEL, false)
	_plan._clear.append(Rect2(_plan._plot.origin.x - 27, _plan._plot.origin.z - 14, 54, 28))
	_put("gun_crate", Vector2(-19.0, -2.6), 90)
	_put("toolbox", Vector2(-14.0, 3.0))
	_put("generator", Vector2(-21.0, 2.0), 90)
	_plan._mark("ship_filter", -16.6, -3.2)
	for at: Vector2 in [Vector2(-9.6, -3.0), Vector2(8.6, 3.0), Vector2(12.8, -2.8)]:
		_put("pallet", at, at.x * 30.0)
	_put("barrel", Vector2(6.2, -3.2))
	_put("barrel", Vector2(-6.4, 3.3))
	_put("locker", Vector2(14.6, 0.6), -90)
	_put("suitcase", Vector2(-0.6, -2.8), 40)


# ---- 泡水的小镇 ----

## 一条淹了的街：三间还能进，药店里有药；两间只剩屋顶露在水上。街尾歪着教堂的钟楼。
func _town() -> void:
	var town := _HERE["town"]
	for house: Array in [["clinic", Vector2(-398, 246), 90.0], ["house", Vector2(-386, 240), -90.0], ["shop", Vector2(-386, 270), -90.0]]:
		_plan._plot = _at(house[1], house[2])
		_plan._fill_plot(house[0])
		if house[0] == "clinic":
			# 采药人落在这儿的药箱。
			_plan._mark("doctor_box", -0.8, -11.8)
	_plan._plot = _at(town)
	_sunk_roof(Vector2(-14.0, 14.0), 90.0, _S.ROOF_SLATE, 0.10)
	_sunk_roof(Vector2(26.0, 27.0), 0.0, _S.ROOF_RED, -0.16)
	_steeple(Vector2(-4.0, 34.0))
	_sunk_car(Vector2(2.0, -4.0), 24.0)
	_sunk_car(Vector2(-2.4, 16.0), 200.0)
	for lamp: Array in [[Vector2(-2.6, -14.0), 7.0], [Vector2(9.0, 4.0), -12.0], [Vector2(-3.0, 9.0), 16.0]]:
		_part(Vector3(lamp[0].x, 2.3, lamp[0].y), Vector3(0.14, 4.8, 0.14), _S.DARK_STEEL, _S.ROD, Vector3(0, 0, lamp[1]))
		_part(Vector3(lamp[0].x - sin(deg_to_rad(lamp[1])) * 2.4 + 0.5, 4.62, lamp[0].y), Vector3(1.0, 0.10, 0.24), _S.DARK_STEEL)
		_wall(Vector3(lamp[0].x, 1.6, lamp[0].y), Vector3(0.4, 3.2, 0.4), _S.STEEL, false)
	# 屋顶上有人待过：一面求救的床单，两把椅子。
	_boat(Vector2(4.6, 12.0), 66.0)
	_put("suitcase", Vector2(1.6, 6.0), 20)
	_put("mailbox", Vector2(-3.4, -8.0), 90)
	_put("trash", Vector2(3.2, -12.0))


## 只剩一截屋顶露在水面上。
func _sunk_roof(at: Vector2, yaw: float, tone: Color, tilt: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, tilt), Vector3(at.x, 0.2, at.y))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_piece(pose, Vector3(-3.6 + i * 2.4, 1.15, side * 2.1), Vector3(2.45, 0.22, 5.0), tone.darkened(0.06 * ((i + int(side)) % 3)), Basis(Vector3.RIGHT, side * 0.56))
	_piece(pose, Vector3(0, 2.45, 0), Vector3(9.9, 0.22, 0.4), tone.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_piece(pose, Vector3(side * 4.5, 0.9, 0), Vector3(0.2, 1.7, 4.6), _S.PLASTER)
	_piece(pose, Vector3(2.6, 2.5, 1.0), Vector3(0.9, 2.2, 0.9), _S.CONCRETE, Basis.IDENTITY, _S.BOX)
	_piece(pose, Vector3(-1.4, 1.62, 1.5), Vector3(1.8, 0.10, 1.4), _MOSS, Basis(Vector3.RIGHT, 0.56))
	_wall(Vector3(at.x, 1.1, at.y), _foot(yaw, Vector3(9.8, 2.2, 7.6)), tone, false)


## 教堂只剩钟楼，歪着，钟还挂着。小镇的招牌，从马路上就看得见。
func _steeple(at: Vector2) -> void:
	var pose := Transform3D(Basis.from_euler(Vector3(0.10, 0.3, -0.13)), Vector3(at.x, -0.6, at.y))
	_piece(pose, Vector3(0, 4.0, 0), Vector3(4.2, 8.0, 4.2), _S.WHITE.darkened(0.12), Basis.IDENTITY, _S.BOX)
	for i in 6:
		for turn in 4:
			_piece(pose, Basis(Vector3.UP, turn * PI * 0.5) * Vector3(0, 1.1 + i * 1.2, 2.12), Vector3(4.25, 0.07, 0.06), _S.WHITE.darkened(0.3), Basis(Vector3.UP, turn * PI * 0.5))
	_piece(pose, Vector3(0, 8.1, 0), Vector3(4.9, 0.3, 4.9), _S.WOOD.darkened(0.2))
	for x: float in [-1.8, 1.8]:
		for z: float in [-1.8, 1.8]:
			_piece(pose, Vector3(x, 9.5, z), Vector3(0.42, 2.6, 0.42), _S.WHITE.darkened(0.15))
	_piece(pose, Vector3(0, 9.6, 0), Vector3(1.3, 1.2, 1.3), _S.YELLOW.darkened(0.35), Basis.IDENTITY, _S.CONE)
	_piece(pose, Vector3(0, 10.9, 0), Vector3(4.9, 0.3, 4.9), _S.WOOD.darkened(0.2))
	_piece(pose, Vector3(0, 13.2, 0), Vector3(4.6, 4.6, 4.6), _S.ROOF_SLATE, Basis.IDENTITY, _S.CONE)
	_piece(pose, Vector3(0, 16.2, 0), Vector3(0.16, 1.8, 0.16), _S.DARK_STEEL)
	_piece(pose, Vector3(0, 16.4, 0), Vector3(1.0, 0.16, 0.16), _S.DARK_STEEL)
	for side: float in [0.0, PI * 0.5, PI]:
		_piece(pose, Basis(Vector3.UP, side) * Vector3(0, 5.2, 2.13), Vector3(1.1, 2.2, 0.08), _S.GLASS, Basis(Vector3.UP, side))
	_wall(Vector3(at.x, 3.0, at.y), Vector3(4.8, 6.0, 4.8), _S.WHITE, false)


## 淹到车窗的轿车。
func _sunk_car(at: Vector2, yaw: float) -> void:
	var car := Sculpts.part("sedan")
	var pose := _pose(at, yaw)
	pose.basis *= Basis.from_euler(Vector3(0.10, 0, 0.07))
	pose.origin.y = -0.55
	_piece(pose, car[0], car[1], [_S.BLUE.darkened(0.2), _S.CREAM.darkened(0.2)][int(yaw > 90.0)], Basis.IDENTITY, "sedan")
	_wall(Vector3(at.x, 0.5, at.y), _foot(yaw, Vector3(1.9, 1.0, 4.4)), _S.RUST, false)


# ---- 栈道和观鸟塔 ----

## 九米高的木塔立在水中间，爬梯断了；站在台子上能把附近几格看清楚。
func _birds() -> void:
	_raised(0.95, func() -> void:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_beam(Vector3(x * 2.1, -0.6, z * 2.1), Vector3(x * 1.35, 8.0, z * 1.35), 0.28, _BARK)
				_part(Vector3(x * 1.7, 9.4, z * 1.7), Vector3(0.14, 2.6, 0.14), _S.DARK_WOOD, _S.ROD)
				_wall(Vector3(x * 2.0, 1.3, z * 2.0), Vector3(0.4, 2.6, 0.4), _S.WOOD, false)
		for level in 3:
			var wide := 1.95 - level * 0.22
			for side: float in [-1.0, 1.0]:
				_beam(Vector3(-wide, 0.6 + level * 2.5, side * wide), Vector3(wide, 2.8 + level * 2.5, side * wide), 0.11, _S.WOOD)
				_beam(Vector3(side * wide, 0.6 + level * 2.5, wide), Vector3(side * wide, 2.8 + level * 2.5, -wide), 0.11, _S.WOOD)
		for i in 8:
			_part(Vector3(-1.82 + i * 0.52, 8.1, 0), Vector3(0.49, 0.12, 4.2), _PLANK.darkened(0.06 * (i % 3)))
		for side: float in [-1.0, 1.0]:
			for y: float in [8.7, 9.1]:
				_part(Vector3(0, y, side * 1.85), Vector3(3.9, 0.16, 0.08), _S.WOOD)
				_part(Vector3(side * 1.85, y, 0), Vector3(0.08, 0.16, 3.9), _S.WOOD)
		_part(Vector3(0, 11.3, 0), Vector3(5.6, 1.7, 5.6), _MOSS.darkened(0.15), _S.CONE)
		# 梯子只剩上半截，下半截掉在水里。
		for x: float in [-0.35, 0.35]:
			_beam(Vector3(x, 4.2, 2.45), Vector3(x, 8.4, 1.95), 0.08, _S.WOOD)
		for i in 8:
			_part(Vector3(0, 4.5 + i * 0.5, 2.42 - i * 0.06), Vector3(0.7, 0.07, 0.07), _S.WOOD)
		# 塔下架着一台望远镜，对着巢穴那边。
		_part(Vector3(-3.4, 0.7, -3.0), Vector3(0.10, 1.4, 0.10), _S.DARK_STEEL, _S.ROD)
		_part(Vector3(-3.5, 1.5, -3.1), Vector3(0.24, 0.8, 0.24), _S.BLUE, _S.ROD, Vector3(76, 48, 0)))
	_plan.lookouts.append(_plan._plot * Vector3(-3.0, 0, -2.0))
	_put("backpack", Vector2(3.6, 3.4), 40)
	_put("bench", Vector2(3.4, -2.8), -90)
	_put("gun_crate", Vector2(-3.6, 3.4), 20)


# ---- 采药人的船屋 ----

## 住人的平底船，靠在自家的小码头上。刷过蓝漆的小屋、烟囱、晾着的药草，码头上一排种在旧轮胎里的药。
func _doctor() -> void:
	# 船停在台子北边的水里。
	var hull := Vector3(0, 0, -0.5)
	_part(hull + Vector3(0, 0.35, 0), Vector3(12.4, 0.9, 5.0), _HULL_DARK.lightened(0.08), _S.BOX)
	_part(hull + Vector3(0, 0.84, 0), Vector3(12.8, 0.14, 5.4), _PLANK)
	for side: float in [-1.0, 1.0]:
		_part(hull + Vector3(side * 6.5, 0.45, 0), Vector3(1.2, 0.8, 4.2), _HULL_DARK.lightened(0.08), _S.SLAB, Vector3(0, 0, side * 28))
		for i in 4:
			_part(hull + Vector3(-5.2 + i * 3.4, 0.45, side * 2.72), Vector3(0.62, 0.26, 0.62), _S.BLACK, _S.ROD, Vector3(90, 0, 0))
	var hut := hull + Vector3(-1.2, 0.9, -0.2)
	for i in 8:
		_part(hut + Vector3(-3.0 + i * 0.86, 1.2, 1.6), Vector3(0.84, 2.4, 0.10), Color(0.50, 0.59, 0.65).darkened(0.05 * (i % 2)))
		_part(hut + Vector3(-3.0 + i * 0.86, 1.2, -1.6), Vector3(0.84, 2.4, 0.10), Color(0.50, 0.59, 0.65).darkened(0.08))
	for side: float in [-1.0, 1.0]:
		_part(hut + Vector3(side * 3.44, 1.2, 0), Vector3(0.10, 2.4, 3.3), Color(0.50, 0.59, 0.65).darkened(0.1))
		_part(hut + Vector3(0, 2.75, side * 1.05), Vector3(7.8, 0.14, 2.5), _S.ROOF_RED.darkened(0.05), _S.SLAB, Vector3(side * 24, 0, 0))
	_part(hut + Vector3(0.6, 1.05, 1.67), Vector3(1.0, 2.05, 0.08), _S.YELLOW.darkened(0.12))
	for x: float in [-1.8, 2.4]:
		_part(hut + Vector3(x, 1.45, 1.68), Vector3(1.0, 0.9, 0.06), _S.WARM_GLOW)
		_part(hut + Vector3(x, 1.45, 1.72), Vector3(0.08, 0.94, 0.05), _S.WHITE)
		_part(hut + Vector3(x, 0.90, 1.80), Vector3(1.2, 0.18, 0.26), _S.WOOD)
		for i in 3:
			_part(hut + Vector3(x - 0.36 + i * 0.36, 1.08, 1.82), Vector3(0.26, 0.24, 0.22), [_S.RED, _S.YELLOW, _S.PURPLE][i], _S.BALL)
	_part(hut + Vector3(-2.2, 3.7, -0.4), Vector3(0.28, 1.7, 0.28), _S.DARK_STEEL, _S.ROD)
	_part(hut + Vector3(-2.2, 4.6, -0.4), Vector3(0.50, 0.22, 0.50), _S.DARK_STEEL, _S.CONE)
	# 船尾一排晾药草的绳子。
	for x: float in [2.6, 5.9]:
		_part(hull + Vector3(x, 1.9, 1.9), Vector3(0.10, 2.2, 0.10), _S.DARK_WOOD, _S.ROD)
	_beam(hull + Vector3(2.6, 2.9, 1.9), hull + Vector3(5.9, 2.9, 1.9), 0.03, _S.CREAM)
	for i in 6:
		_part(hull + Vector3(2.9 + i * 0.54, 2.55, 1.9), Vector3(0.24, 0.62, 0.24), [_S.LEAF, _S.PURPLE.lightened(0.15), _MOSS][i % 3], _S.CONE, Vector3(180, 0, 0))
	_wall(hull + Vector3(0, 1.2, 0), Vector3(12.8, 2.4, 5.4), _HULL_DARK, false)
	# 搭到台子上的跳板。
	_part(Vector3(1.4, 0.80, 4.2), Vector3(1.5, 0.10, 5.0), _PLANK, _S.SLAB, Vector3(3, 0, 0))
	# 码头上的药圃，和给病人坐的长凳。原点往南十一米是台子中心。
	_plan._plot = _at(Vector2(-406.5, 125.5))
	_raised(0.65, func() -> void:
		for i in 5:
			_part(Vector3(-5.2 + i * 1.3, 0.14, 2.6), Vector3(1.0, 0.28, 1.0), _S.BLACK, _S.ROD)
			_part(Vector3(-5.2 + i * 1.3, 0.26, 2.6), Vector3(0.72, 0.10, 0.72), _MUD, _S.ROD)
			_part(Vector3(-5.2 + i * 1.3, 0.50, 2.6), Vector3(0.52, 0.52, 0.52), [_S.LEAF, _MOSS, _S.LEAF.lightened(0.1)][i % 3], _S.BALL)
			_part(Vector3(-5.1 + i * 1.3, 0.76, 2.7), Vector3(0.20, 0.20, 0.20), [_S.PURPLE.lightened(0.2), _S.YELLOW, _S.WHITE][i % 3], _S.BALL)
		_wall(Vector3(-2.6, 0.3, 2.6), Vector3(6.4, 0.6, 1.0), _S.BLACK, false)
		_lamp(Vector2(5.4, 2.8))
		# 一块木牌，画着红十字。
		_part(Vector3(4.6, 1.0, -2.8), Vector3(0.12, 2.0, 0.12), _S.DARK_WOOD, _S.ROD)
		for side: float in [-0.09, 0.09]:
			_part(Vector3(4.6, 1.75, -2.8 + side), Vector3(1.1, 0.9, 0.06), _S.WHITE)
			_part(Vector3(4.6, 1.75, -2.8 + side * 1.5), Vector3(0.62, 0.20, 0.05), _S.RED)
			_part(Vector3(4.6, 1.75, -2.8 + side * 1.5), Vector3(0.20, 0.62, 0.05), _S.RED))
	_plan._mark("herbalist", 1.0, -1.6)
	_put("herb", Vector2(-1.8, -2.4))
	_put("herb", Vector2(-3.4, -2.2), 40)
	_put("bench", Vector2(3.0, 2.4), 180)


# ---- 沼泽巢穴 ----

## 沼泽最深处：一圈枯树中间，肋骨一样拱起来的泥柱，柱脚结着发酸的卵。首领长在拱底下，正中四米见方空着，见 NEST。
func _nest() -> void:
	_plan.trodden.append(Vector3(_plan._plot.origin.x, _plan._plot.origin.z, 13.0))
	_plan._clear.append(Rect2(_plan._plot.origin.x - 19, _plan._plot.origin.z - 19, 38, 38))
	_disc(Vector2.ZERO, 11.0, Color(_MUD, 0.75))
	for i in 5:
		var z := -5.0 + i * 2.5
		var wide := 6.6 - absf(i - 2) * 0.7
		var last := Vector3.ZERO
		for side: float in [-1.0, 1.0]:
			last = Vector3(side * wide, -0.3, z)
			for j in range(1, 7):
				var t := j / 6.0
				var next := Vector3(side * wide * cos(t * PI * 0.5), sin(t * PI * 0.5) * (6.8 - absf(i - 2) * 0.5), z - t * 0.8)
				_beam(last, next, 0.95 - t * 0.55, _MUD.lightened(0.05 * (j % 2)))
				last = next
			_wall(Vector3(side * wide, 1.4, z), Vector3(1.0, 2.8, 1.0), _S.SOIL, false)
	# 泥柱之间挂着黏液，地上一窝窝的卵。
	for i in 20:
		var side := 1.0 if i % 2 else -1.0
		var at := Vector3(side * _random.randf_range(4.7, 6.2), 0, _random.randf_range(-5.4, 5.4))
		var size := _random.randf_range(0.35, 0.72)
		_part(Vector3(at.x, size * 0.42, at.z), Vector3(size, size * 1.25, size), Color(0.62, 0.64, 0.36).darkened(_random.randf() * 0.2), _S.BALL)
		if i % 3 == 0:
			_part(Vector3(at.x - side * size * 0.28, size * 0.55, at.z), Vector3.ONE * size * 0.62, _S.SOUR_GLOW, _S.BALL)
	for i in 9:
		var x := _random.randf_range(-4.0, 4.0)
		var top := sqrt(maxf(0.0, 1.0 - x * x / 40.0)) * 5.8
		var fall := _random.randf_range(0.8, 2.6)
		_part(Vector3(x, top - fall * 0.5, _random.randf_range(-5.4, 4.6)), Vector3(0.12, fall, 0.12), Color(0.58, 0.64, 0.34), _S.CONE, Vector3(180, 0, 0))
	for i in 11:
		var way := Vector2.from_angle(TAU * i / 11.0 + 0.3) * _random.randf_range(15.5, 18.5)
		if way.y > 9.0 and absf(way.x) < 8.0 or way.x > 9.0 and way.y > 4.0:
			continue
		_model("tree_dead", _pose(way, i * 77.0).scaled_local(Vector3.ONE * _random.randf_range(1.1, 1.6)))
		_wall(Vector3(way.x, 1.5, way.y), Vector3(0.6, 3.0, 0.6), _S.WOOD, false)
	_bones(Vector2(2.0, 10.0), 5.0, 14)
	_skull(Vector2(-4.0, 9.0), 30.0, 1.6)
	_skull(Vector2(5.2, 11.0), -60.0, 1.3)
	# 从路上拖进来的一道泥印。
	for i in 16:
		_disc(Vector2(15.0 - i * 0.95, 17.0 - i * 1.3) + Vector2(sin(i * 0.8), 0) * 0.5, 1.3, Color(_MUD.darkened(0.3), 0.5))
	_put("gun_crate", Vector2(-11.0, -6.0), 60)
	_put("backpack", Vector2(11.4, -4.0), 20)
	_put("backpack", Vector2(-3.0, 12.4), 160)


# ---- 路边 ----

## 往北的路到这儿塌了：半边山滚下来，把路埋死。以后从这儿通到水库。
func _slide() -> void:
	for i in 34:
		var size := _random.randf_range(4.6, 8.0) if i < 14 else _random.randf_range(1.2, 3.4)
		var at := Vector2(-15.0 + (i % 7) * 5.0 + _random.randf_range(-1.6, 1.6), -7.0 + (i / 7) * 5.4) if i < 14 else Vector2(_random.randf_range(-15.0, 15.0), _random.randf_range(0.0, 6.5))
		_part(Vector3(at.x, size * 0.26, at.y), Vector3(size, size * 0.95, size * 0.95), _S.ROCK.darkened(0.12 + _random.randf() * 0.2), ["rock_a", "rock_b", "rock_c"][i % 3], Vector3(_random.randf_range(-18, 18), _random.randf() * 360.0, 0))
	# 连根滚下来的树，夹在石头里。
	for lean: Array in [[Vector3(-5.0, 2.6, -2.0), Vector3(62, 20, 0)], [Vector3(6.4, 3.0, -3.0), Vector3(48, -50, 10)]]:
		_part(lean[0], Vector3(0.6, 9.0, 0.6), _BARK, _S.ROD, lean[1])
	_wall(Vector3(0, 2.4, -4.0), Vector3(34.0, 4.8, 12.0), _S.ROCK, false)
	_plan._clear.append(Rect2(_plan._plot.origin.x - 19, _plan._plot.origin.z - 13, 38, 27))
	for x: float in [-3.0, 3.0]:
		_barricade(Vector2(x, 9.0), 0.0, x > 0.0)


## 进沼泽的路口：骷髅牌、一排旧防毒面具，提醒前面有毒雾。
func _warning() -> void:
	for side: Array in [[Vector2(6.0, -8.2), 90.0], [Vector2(-9.0, 8.2), 90.0]]:
		var pose := _pose(side[0], side[1])
		for x: float in [-1.0, 1.0]:
			_piece(pose, Vector3(x, 1.4, 0), Vector3(0.16, 2.8, 0.16), _BARK, Basis.IDENTITY, _S.ROD)
		_piece(pose, Vector3(0, 2.1, 0.09), Vector3(2.7, 1.7, 0.08), _S.YELLOW.darkened(0.1))
		_piece(pose, Vector3(0, 2.28, 0.18), Vector3(0.90, 0.80, 0.12), _S.BLACK, Basis.IDENTITY, _S.BALL)
		_piece(pose, Vector3(0, 1.84, 0.18), Vector3(0.50, 0.34, 0.12), _S.BLACK, Basis.IDENTITY, _S.BOX)
		for eye: float in [-0.2, 0.2]:
			_piece(pose, Vector3(eye, 2.28, 0.24), Vector3(0.24, 0.26, 0.08), _S.YELLOW.darkened(0.1), Basis.IDENTITY, _S.BALL)
		for i in 4:
			_piece(pose, Vector3(-1.05 + i * 0.7, 1.05, 0.12), Vector3(0.34, 0.40, 0.26), _S.LEAF.darkened(0.45), Basis.IDENTITY, _S.BALL)
			for eye: float in [-0.08, 0.08]:
				_piece(pose, Vector3(-1.05 + i * 0.7 + eye, 1.10, 0.25), Vector3(0.12, 0.12, 0.05), _S.GLASS, Basis.IDENTITY, _S.BALL)
			_piece(pose, Vector3(-1.05 + i * 0.7, 0.92, 0.27), Vector3(0.14, 0.16, 0.14), _S.DARK_STEEL, Basis.IDENTITY, _S.BALL)
		_wall(Vector3(side[0].x, 1.4, side[0].y), Vector3(0.4, 2.8, 2.4), _S.WOOD, false)
	_put("barrel", Vector2(3.0, -9.6))
	_put("suitcase", Vector2(-6.0, 9.6), 30)


## 菌林隔着深水，从马路边走不过去。栈道口立一根高杆子挑着灯，木牌指着栈道，底下长着一小丛荧光菌。
func _way_in() -> void:
	var pose := _pose(Vector2.ZERO, -60.0)
	_piece(pose, Vector3(0, 2.0, 0), Vector3(0.18, 4.0, 0.18), _BARK, Basis.IDENTITY, _S.ROD)
	_piece(pose, Vector3(0.35, 3.86, 0), Vector3(0.9, 0.09, 0.09), _BARK)
	_piece(pose, Vector3(0.68, 3.46, 0), Vector3(0.34, 0.46, 0.34), _S.WARM_GLOW)
	_piece(pose, Vector3(0.68, 3.76, 0), Vector3(0.52, 0.16, 0.52), _S.DARK_STEEL, Basis.IDENTITY, _S.CONE)
	_piece(pose, Vector3(0.42, 2.25, 0.12), Vector3(1.7, 0.56, 0.08), _S.YELLOW.darkened(0.1))
	_piece(pose, Vector3(1.36, 2.25, 0.12), Vector3(0.42, 0.42, 0.075), _S.YELLOW.darkened(0.1), Basis(Vector3.BACK, PI * 0.25))
	# 牌子上画着一朵会发光的菌子。
	_piece(pose, Vector3(0.30, 2.17, 0.17), Vector3(0.10, 0.28, 0.04), _S.CREAM)
	_piece(pose, Vector3(0.30, 2.34, 0.18), Vector3(0.44, 0.20, 0.05), _S.SPORE_GLOW, Basis.IDENTITY, _S.BALL)
	_model("glow_cap_b", Transform3D(Basis.from_scale(Vector3.ONE * 0.3), Vector3(-0.5, 0, -0.4)))
	_wall(Vector3(0, 1.4, 0), Vector3(0.3, 2.8, 0.3), _S.WOOD, false)


## 每格散着几丛药草，长在水边；水里露着几截枯木，漂着睡莲。
func _strays() -> void:
	var here := Vector2(_plan.origin.x, _plan.origin.z)
	var herbs := 0
	for i in 400:
		var at := _area.position + Vector2(_random.randf(), _random.randf()) * _area.size
		var wet := Water.depth(at)
		_plan._plot = Transform3D(Basis(Vector3.UP, _random.randf() * TAU), Vector3(at.x - here.x, 0, at.y - here.y))
		var local := at - here
		if herbs < 4 and wet > -2.0 and wet < 0.4 and _plan.is_open(Rect2(local - Vector2.ONE * 0.6, Vector2.ONE * 1.2)):
			_put("herb", Vector2.ZERO)
			herbs += 1
		elif i % 9 == 0 and wet > 2.0 and wet < 9.0 and Mire.deck(at, _plan.index) <= 0.0:
			# 斜插在水里的枯树桩。
			var tall := _random.randf_range(1.0, 3.4)
			_part(Vector3(0, tall * 0.4, 0), Vector3(0.34, tall, 0.34), _BARK, _S.ROD, Vector3(_random.randf_range(-22, 22), 0, _random.randf_range(-22, 22)))
			_part(Vector3(0, 0.16, 0), Vector3(0.7, 0.24, 0.7), _MOSS, _S.BALL)
		elif i % 5 == 1 and wet > 1.0 and Mire.deck(at, _plan.index) <= 0.0:
			for j in 3:
				var off := Vector2.from_angle(j * 2.4 + i) * (0.2 + j * 0.62)
				_model("lily_bloom" if j == 0 and i % 2 else "lily", Transform3D(Basis(Vector3.UP, j * 2.0).scaled(Vector3.ONE * (1.25 - j * 0.22)), Vector3(off.x, 0.225, off.y)))
