class_name Mire
extends RefCounted
## 毒雾沼泽的底子：哪儿是水洼、哪儿要干、木栈道和木台在哪儿、毒雾多浓。只算数，不碰画面，别的线程也能用。
## 坐标全是世界坐标的 x、z。改了要重画底图，见 tools/bake_ground.gd。摆什么见 MireSights。

## 一定有水的地方和一定干的地方：圆心 x、z 和半径。
const POOLS: Array[Vector3] = [
	Vector3(-481, 6, 46), Vector3(-592, 264, 44), Vector3(-392, 268, 40), Vector3(-409, 112, 15), Vector3(-446, -300, 40),
	Vector3(-510, -330, 34), Vector3(-546, -84, 13), Vector3(-566, -34, 12), Vector3(-430, -120, 20), Vector3(-450, 210, 24), Vector3(-520, 110, 26)]
const DRY: Array[Vector3] = [Vector3(-560, -420, 21), Vector3(-558, -62, 9), Vector3(-392, 160, 9), Vector3(-566, 160, 9), Vector3(-362, -432, 16)]
## 水浅、蹚得过去的地方：小镇的街、货轮两边，还有寨子北边那条摸进去的路。
const SHALLOWS: Array[Vector3] = [Vector3(-392, 264, 46), Vector3(-592, 266, 50), Vector3(-606, 180, 16), Vector3(-481, -46, 17), Vector3(-446, -300, 14)]
const _WADE := 3.6
## 架在水上的木栈道，一段段折线。
# 不写成 const：常量里的 PackedVector2Array 从别的脚本读出来是坏的。
static var walks: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(-367, -300), Vector2(-398, -292), Vector2(-440, -300), Vector2(-478, -322), Vector2(-512, -362), Vector2(-544, -402)]),
	PackedVector2Array([Vector2(-367, 8), Vector2(-408, 0), Vector2(-446, 6), Vector2(-470, 5)]),
	PackedVector2Array([Vector2(-593, 36), Vector2(-560, 28), Vector2(-516, 16), Vector2(-490, 8)]),
	PackedVector2Array([Vector2(-480, -4), Vector2(-479, -24)]), PackedVector2Array([Vector2(-470, 11), Vector2(-468, 30)]),
	PackedVector2Array([Vector2(-566, 157), Vector2(-574, 196), Vector2(-590, 230), Vector2(-590, 252)]),
	PackedVector2Array([Vector2(-392, 157), Vector2(-389, 192), Vector2(-392, 224)]),
	PackedVector2Array([Vector2(-400, 143), Vector2(-405, 131)])]
## 栈道半边多宽是平的，两边多远以内落回水里；离地多高。
const WALK_HALF := 1.5
const _WALK_EDGE := 0.9
const WALK_TALL := 0.45
## 木台：占地和高度。
const PADS: Array[Array] = [
	[Rect2(-492, -6, 22, 20), 1.0], [Rect2(-453, 0, 11, 13), 0.85], [Rect2(-487, -34, 15, 12), 1.0], [Rect2(-475, 28, 14, 11), 0.9],
	[Rect2(-445, -305, 10, 10), 0.9], [Rect2(-413, 122, 13, 7), 0.6]]
const _PAD_EDGE := 1.0
## 毒雾总不散的几处：圆心和半径。
const MIASMA: Array[Vector3] = [Vector3(-556, -62, 52), Vector3(-560, -420, 62), Vector3(-394, 266, 48), Vector3(-592, 264, 50), Vector3(-486, -340, 40)]

## 漫过马路的两片：小镇路口和去巢穴的路口。只有 DRIFT 这么浓，开过去眼前一白，停在里面过夜才吃亏。
const DRIFTS: Array[Vector3] = [Vector3(-360, 150, 47), Vector3(-360, -300, 47)]
const DRIFT := 0.6

## 躲在雾里的丧尸：[种类, x, z]。屋里、船舱里、树和菌子后面，走近了才看得见。都走得到，浓度都过一半。
const LURKERS: Array[Array] = [
	["walker", -382.3, 264.3], ["runner", -402.8, 253.3], ["walker", -382.3, 240.1], ["walker", -396.8, 270.8], ["fat", -409.8, 270.1], ["walker", -404.2, 282.4], ["runner", -389.3, 251.3],
	["runner", -602.4, 260.5], ["walker", -585.1, 262.9], ["walker", -587.9, 276.5], ["spitter", -575.2, 272.3], ["walker", -611.4, 270.3],
	["walker", -567.2, -55.3], ["spitter", -552.2, -74.5], ["walker", -545.8, -49.9], ["runner", -541.7, -35.9], ["walker", -568.0, -68.7],
	["walker", -548.3, -430.1], ["runner", -573.6, -410.3], ["walker", -558.1, -440.3], ["walker", -565.3, -397.9], ["spitter", -545.6, -444.3], ["runner", -553.0, -393.7]]

## 巢穴那片雾是第几片，去巢穴的路口那片跟着它散。首领打赢以后散掉，nest_clear 由 World.refresh_landmarks 照存档里的旗子设。
const NEST_CLOUD := 1
const NEST_DRIFT := 1
const NEST_FLAG := "mire_nest"
static var nest_clear := false
## 打破的菌囊旁边散开的几处：圆心 x、z 和半径，只对巢穴那片雾有用。照存档里的旗子设。
static var holes: Array[Vector3] = []
## 停着的车上净化塔清掉的一圈：圆心 x、z 和半径，半径是 0 就没有。
static var cleared := Vector3.ZERO
## 打破的毒气桶冒出来的雾：圆心 x、z 和半径。只在主线程里改。
static var puffs: Array[Vector3] = []

## 每一格挨着哪些水洼、干地、栈道和木台，先挑好，免得每个点都从头比。
static var _near: Dictionary[int, Array] = {}


## 栈道和木台的台面。当成一座小坡来算，人和丧尸才站得上去；画面上不算，见 ZonePlan.seen_lift。
class Pad extends Hill:
	var _index := 0

	func _init(index: int) -> void:
		_index = index
		var area := WorldMap.area(index)
		super(area.get_center(), Vector2.ZERO, 0.0, 1.0)
		eased = true
		# 从格子里随便一段栈道上算起，才知道走得到。
		var best := INF
		for walk in Mire.walks:
			for i in walk.size() - 1:
				for step in 11:
					var at: Vector2 = walk[i].lerp(walk[i + 1], step / 10.0)
					if area.grow(-4.0).has_point(at) and at.distance_to(area.get_center()) < best:
						best = at.distance_to(area.get_center())
						middle = at

	func reach() -> float:
		return 100.0

	func ease(_toward: Vector2) -> void:
		pass

	func lift(at: Vector2) -> float:
		return Mire.deck(at, _index)

	func worn(_at: Vector2) -> float:
		return 0.0


## 在主线程里先准备好，别的线程只读。
static func warm_up() -> void:
	if not _near.is_empty():
		return
	var found: Dictionary[int, Array] = {}
	for index in WorldMap.count():
		if WorldMap.land(index) != Water.BOG:
			continue
		var area := WorldMap.area(index)
		var touches := func(ring: Vector3) -> bool:
			var at := Vector2(ring.x, ring.y)
			return at.distance_to(at.clamp(area.position, area.end)) < ring.z + 34.0
		found[index] = [POOLS.filter(touches), DRY.filter(touches), # 后面三项是栈道、木台、浅水
			walks.filter(func(walk: PackedVector2Array) -> bool: return Array(walk).any(func(at: Vector2) -> bool: return area.grow(44.0).has_point(at))),
			PADS.filter(func(pad: Array) -> bool: return area.grow(16.0).intersects(pad[0])), SHALLOWS.filter(touches)]
	_near = found


static func near(index: int) -> Array:
	if _near.is_empty():
		warm_up()
	return _near.get(index, [[], [], [], [], []])


## 离一条栈道的中线多远。
static func off_walk(at: Vector2, walk: PackedVector2Array) -> float:
	var best := INF
	for i in walk.size() - 1:
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, walk[i], walk[i + 1])))
	return best


static func _off_pad(at: Vector2, area: Rect2) -> float:
	return at.distance_to(at.clamp(area.position, area.end))


## 沼泽里的一点离岸多少米，写法同 Water.depth。
static func depth(at: Vector2, index: int) -> float:
	var close := near(index)
	var deep := (Hill.rough(at * 0.2 + Vector2(400, -90)) + 0.03) * 40.0 + Hill.rough(at * 1.1) * 2.4
	var ragged := Hill.rough(at * 0.9)
	# 挨着老地方的那边慢慢变干，水不会齐刷刷断在地界上。
	deep = minf(deep, (-306.0 - at.x) * 0.5 + ragged * 14.0)
	for pool: Vector3 in close[0]:
		deep = maxf(deep, pool.z - at.distance_to(Vector2(pool.x, pool.y)) + ragged * 4.0)
	for dry: Vector3 in close[1]:
		deep = minf(deep, at.distance_to(Vector2(dry.x, dry.y)) - dry.z + ragged * 3.0)
	for shoal: Vector3 in close[4]:
		deep = minf(deep, _WADE + maxf(0.0, at.distance_to(Vector2(shoal.x, shoal.y)) - shoal.z) + ragged)
	for walk: PackedVector2Array in close[2]:
		deep = minf(deep, off_walk(at, walk) * 1.5 + 0.9)
	for pad: Array in close[3]:
		deep = minf(deep, _off_pad(at, pad[0]) * 1.5 + 1.6)
	if WorldMap.arms(index) != 0:
		deep = minf(deep, WorldMap.road_distance(Vector3(at.x, 0, at.y)) - 9.0 + ragged * 3.0)
	return deep


## 栈道和木台把地面垫高了多少。
static func deck(at: Vector2, index: int) -> float:
	var close := near(index)
	var up := 0.0
	for walk: PackedVector2Array in close[2]:
		up = maxf(up, WALK_TALL * (1.0 - smoothstep(WALK_HALF, WALK_HALF + _WALK_EDGE, off_walk(at, walk))))
	for pad: Array in close[3]:
		up = maxf(up, pad[1] * (1.0 - smoothstep(0.0, _PAD_EDGE, _off_pad(at, pad[0]))))
	return up


## 站在窄栈道上，不在木台上。
static func is_walk(at: Vector2) -> bool:
	return at.x < -300.0 and walks.any(func(walk: PackedVector2Array) -> bool: return off_walk(at, walk) < WALK_HALF) \
		and not PADS.any(func(pad: Array) -> bool: return (pad[0] as Rect2).has_point(at))


static func has_deck(index: int) -> bool:
	var area := WorldMap.area(index).grow(-4.0)
	return not near(index)[3].is_empty() and near(index)[3].any(func(pad: Array) -> bool: return area.intersects(pad[0])) \
		or near(index)[2].any(func(walk: PackedVector2Array) -> bool: return Array(walk).any(func(at: Vector2) -> bool: return area.has_point(at)))


## 这一点的毒雾有多浓，0 是没有，1 是待久了要出事。马路上只有 DRIFTS 两处漫过来，开车路过沾不了多少。
static func poison(at: Vector2) -> float:
	if at.x > -300.0:
		return 0.0
	var best := 0.0
	for i in MIASMA.size():
		if not (nest_clear and i == NEST_CLOUD):
			var thick := _thick(MIASMA[i], at)
			for hole in holes if i == NEST_CLOUD else [] as Array[Vector3]:
				thick *= smoothstep(hole.z * 0.75, hole.z, at.distance_to(Vector2(hole.x, hole.y)))
			best = maxf(best, thick)
	for i in DRIFTS.size():
		if not (nest_clear and i == NEST_DRIFT):
			best = maxf(best, DRIFT * _thick(DRIFTS[i], at))
	for puff in puffs:
		best = maxf(best, 1.0 - smoothstep(puff.z * 0.8, puff.z, at.distance_to(Vector2(puff.x, puff.y))))
	if cleared.z > 0.0:
		best *= smoothstep(cleared.z * 0.85, cleared.z + 3.0, at.distance_to(Vector2(cleared.x, cleared.y)))
	return best


## 菌母死了以后，巢穴那一带不再长出丧尸。
static func is_calm(at: Vector3) -> bool:
	var nest := MIASMA[NEST_CLOUD]
	return nest_clear and Vector2(at.x - nest.x, at.z - nest.y).length() < nest.z


static func _thick(cloud: Vector3, at: Vector2) -> float:
	return 1.0 - smoothstep(cloud.z * 0.55, cloud.z, at.distance_to(Vector2(cloud.x, cloud.y)) + Hill.rough(at * 0.7) * 7.0)
