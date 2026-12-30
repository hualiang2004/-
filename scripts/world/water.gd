class_name Water
extends RefCounted
## 湖、江和沼泽里的水洼。水面只比地高一点点，湖和江走不进去，水洼浅的地方蹚得过去；岸边是湿泥和芦苇。形状全由 depth 决定，不碰画面的部分别的线程也能用。

## 湖：中心和两个方向的半径。
const _LAKE := Vector2(226, -245)
const _LAKE_HALF := Vector2(90, 126)
## 湖的西岸大概在哪儿。
const _WEST := 163.0
## 江从南边横着流过去。
const _BANK := 337.0
const _FAR_BANK := 371.0
## 水面离地多高。
const _LEVEL := 0.07
const _STEP := 4.0
## 挡路的方块一条多宽。
const _STRIP := 1.5

## 沼泽在这条线西边，水洼到这儿就收住。深过这么多才走不过去。
const _BOG_EAST := -302.0
const _BOG_DEEP := 5.0
const BOG := "W"

const _BOG_LOOK := {"shallow": Color("74784a"), "deep": Color("29382c"), "mud": Color("3a3122"), "froth": 0.10, "weed": 0.43, "weed_tone": Color("5d6a33")}

static var _paint: ShaderMaterial
static var _bog_paint: ShaderMaterial


## 世界坐标的一点离岸多少米，水里是正的，岸上是负的。离得远时只是大概。
static func depth(at: Vector2) -> float:
	var best := -100.0
	var off := at - _LAKE
	if absf(off.x) < 150.0 and absf(off.y) < 190.0:
		var far := (off / _LAKE_HALF).length()
		best = (1.0 - far) * 95.0 + Hill.rough(at * 0.42) * 17.0 + Hill.rough(at * 1.7) * 2.4
		# 西岸收在荒原边上，不往那边漫。
		best = minf(best, at.x - _WEST + Hill.rough(at * 0.7) * 9.0)
	if at.x < _BOG_EAST:
		best = _bog(at)
	if at.y > 300.0:
		var bank := _BANK + Hill.rough(Vector2(at.x * 0.55, 40.0)) * 8.0 + Hill.rough(at * 1.7) * 1.6
		best = maxf(best, minf(at.y - bank, _FAR_BANK - at.y))
	return best


## 沼泽里的水洼，东边到老地图跟前收住。
static func _bog(at: Vector2) -> float:
	return minf(Mire.depth(at, WorldMap.index_at(Vector3(at.x, 0, at.y))), (_BOG_EAST - at.x) * 0.7 - 2.0)


## 这一点的水深得走不过去。
static func blocks(at: Vector2) -> bool:
	var deep := depth(at)
	return deep > (_BOG_DEEP if at.x < _BOG_EAST and at.y < 326.0 else 0.6)


## 这一格里挨不挨着水。
static func touches(index: int) -> bool:
	var area := WorldMap.area(index)
	return area.end.y > 350.0 or WorldMap.land(index) == BOG or area.grow(10.0).intersects(Rect2(_LAKE - _LAKE_HALF, _LAKE_HALF * 2.0).grow(10.0))


## 水面挡路的地方，一条条的方块，世界坐标。
static func banks(index: int) -> Array[AABB]:
	var result: Array[AABB] = []
	if not touches(index):
		return result
	var area := WorldMap.area(index)
	var wide := int(area.size.x / _STRIP)
	for row in int(area.size.y / _STRIP):
		var start := -1
		for column in wide + 1:
			var wet := column < wide and blocks(area.position + Vector2(column + 0.5, row + 0.5) * _STRIP)
			if wet and start < 0:
				start = column
			elif not wet and start >= 0:
				result.append(AABB(Vector3(area.position.x + start * _STRIP, -0.5, area.position.y + row * _STRIP), Vector3((column - start) * _STRIP, 1.6, _STRIP)))
				start = -1
	return result


static func add_to(parent: Node3D) -> void:
	var space := WorldMap.bounds()
	var areas: Array[Rect2] = [Rect2(_LAKE - _LAKE_HALF, _LAKE_HALF * 2.0).grow(24.0)]
	for i in ceili((space.size.x + 160.0) / 576.0):
		areas.append(Rect2(space.position.x - 80.0 + i * 576.0, 320.0, 576.0, 58.0))
	for area in areas:
		_add_surface(parent, _surface(area), paint())
	# 水洼一格一块，看不见的不画。
	for index in WorldMap.count():
		if WorldMap.land(index) == BOG:
			var area := WorldMap.area(index)
			area.end.y = minf(area.end.y, 320.0)
			_add_surface(parent, _surface(area), bog_paint())


static func _add_surface(parent: Node3D, surface: ArrayMesh, look: ShaderMaterial) -> void:
	var part := Shapes.add_mesh(parent, surface)
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 水面的网格，离岸多少米写在 UV.x 里，岸上几米也盖住，好画湿泥。
static func _surface(area: Rect2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for column in ceili(area.size.x / _STEP):
		for row in ceili(area.size.y / _STEP):
			var corners: Array[Vector2] = []
			var deepest := -INF
			for off: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				corners.append(area.position + (Vector2(column, row) + off) * _STEP)
				deepest = maxf(deepest, depth(corners[-1]))
			if deepest < -5.0:
				continue
			for i: int in [0, 1, 2, 0, 2, 3]:
				tool.set_uv(Vector2(depth(corners[i]), 0))
				tool.add_vertex(Vector3(corners[i].x, _LEVEL, corners[i].y))
	tool.index()
	return tool.commit()


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/water.gdshader")
		_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	return _paint


static func bog_paint() -> ShaderMaterial:
	if _bog_paint == null:
		_bog_paint = paint().duplicate()
		for key: String in _BOG_LOOK:
			_bog_paint.set_shader_parameter(key, _BOG_LOOK[key])
	return _bog_paint


static func show_sky(glint: Color) -> void:
	paint().set_shader_parameter("sky", glint)
	bog_paint().set_shader_parameter("sky", glint.lerp(Color(0.52, 0.60, 0.36), 0.35))
