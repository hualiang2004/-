class_name RoadSites
extends Staging
## 能放突发事件的路段，按路网挑出来的：路边有一块平地，两边走得通，离首领、营地和任务地点都远。
## 路边那块地一直空着、踩秃了，像是常有车停的地方；事件自己的东西由 scripts/game/wayside.gd 临时摆。
## 地图可以随便换，编号存在存档里，要删就换成别的地方，别挪动后面的。

## 马路中线上的 x、z，空地在路的哪一边（单位向量 x、z），尸群从哪儿过马路（中线上的 x、z，没有就不放尸群）。
const ALL: Array[Array] = [
	[Vector2(0, -666), Vector2(1, 0), Vector2(0, -666)],
	[Vector2(40, -600), Vector2(0, 1), Vector2(32, -600)],
	[Vector2(0, -484), Vector2(-1, 0), Vector2(0, -484)],
	[Vector2(360, -568), Vector2(1, 0), Vector2(360, -564)],
	[Vector2(88, -450), Vector2(0, 1), Vector2(36, -450)],
	[Vector2(168, -450), Vector2(0, 1), Vector2(192, -450)],
	[Vector2(720, -402), Vector2(1, 0), Vector2(720, -410)],
	[Vector2(720, -196), Vector2(1, 0), Vector2(720, -192)],
	[Vector2(448, -150), Vector2(0, 1), Vector2(448, -150)],
	[Vector2(524, -150), Vector2(0, 1), Vector2(568, -150)],
	[Vector2(632, -150), Vector2(0, -1), Vector2(632, -150)],
	[Vector2(600, -118), Vector2(1, 0), Vector2(600, -98)],
	[Vector2(-208, 150), Vector2(0, -1), Vector2(-196, 150)],
	[Vector2(120, 190), Vector2(-1, 0), Vector2(120, 194)],
	[Vector2(360, 234), Vector2(-1, 0), Vector2(360, 190)],
	[Vector2(600, 234), Vector2(1, 0), Vector2(600, 182)],
	[Vector2(152, 300), Vector2(0, -1), Vector2.INF],
	[Vector2(312, 300), Vector2(0, -1), Vector2(284, 300)],
	[Vector2(404, 300), Vector2(0, -1), Vector2(448, 300)],
	[Vector2(552, 300), Vector2(0, -1), Vector2.INF],
]
## 空地中心离马路中线多远，沿着路和垂直于路各占多大。
const ASIDE := 9.6
const SPACE := Vector2(13.0, 7.2)


func _init(plan: ZonePlan) -> void:
	super(plan, 9100 + plan.index)


static func count() -> int:
	return ALL.size()


## 马路中线上的那一点。
static func road(index: int) -> Vector3:
	var at: Vector2 = ALL[index][0]
	return Vector3(at.x, 0, at.y)


## 空地中心，+Z 朝着马路，X 沿着马路。
static func pose(index: int) -> Transform3D:
	var out: Vector2 = ALL[index][1]
	var back := Vector3(-out.x, 0, -out.y)
	return Transform3D(Basis(Vector3.UP.cross(back), Vector3.UP, back), road(index) - back * ASIDE)


## 尸群从哪儿过马路，没有返回 null。
static func crossing(index: int) -> Variant:
	var at: Vector2 = ALL[index][2]
	return Vector3(at.x, 0, at.y) if at.is_finite() else null


static func area(index: int) -> Rect2:
	var here := pose(index)
	var size := SPACE if absf(here.basis.x.x) > 0.5 else Vector2(SPACE.y, SPACE.x)
	return Rect2(Vector2(here.origin.x, here.origin.z) - size * 0.5, size)


func settle() -> void:
	for i in ALL.size():
		var here := pose(i)
		if WorldMap.index_at(here.origin) != _plan.index:
			continue
		var local := area(i)
		local.position -= Vector2(_plan.origin.x, _plan.origin.z)
		_claim(local, Vector2(-26.0, 0.0) if absf(here.basis.x.x) < 0.5 else Vector2(0.0, -26.0))
		var middle := here.origin - _plan.origin
		for step: float in [-4.4, -1.6, 1.6, 4.4]:
			var at := middle + here.basis.x * step + here.basis.z * 0.6
			_plan.trodden.append(Vector3(at.x, at.z, 3.3))
