class_name Marks
extends RefCounted
## 地上和石头上的印子。每道印子是一条带子，圆的就是很短的带子；一格地图里的合成一个网格，一次画完。
## 先放的在下面，后放的盖在上面。

static var _paint: ShaderMaterial


## 一道印子。中间有多宽、什么颜色，边缘怎么毛糙由着色器管。
class Mark:
	var points: PackedVector3Array
	## 每个点上朝外的方向，平地都朝上。
	var normals: PackedVector3Array
	var half := 0.5
	var tone: Color


	func _init(at: PackedVector3Array, out: PackedVector3Array, wide: float, color: Color) -> void:
		points = at
		normals = out
		half = wide * 0.5
		tone = color


## 没有印子返回 null。
static func build(marks: Array[Mark]) -> ArrayMesh:
	if marks.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for mark in marks:
		var count := mark.points.size()
		var long := 0.0
		for i in count - 1:
			long += mark.points[i].distance_to(mark.points[i + 1])
		var gone := -long * 0.5
		tool.set_color(mark.tone)
		tool.set_uv2(Vector2(mark.half, long * 0.5))
		for i in count:
			if i > 0:
				gone += mark.points[i - 1].distance_to(mark.points[i])
			var way := mark.points[mini(i + 1, count - 1)] - mark.points[maxi(i - 1, 0)]
			var side := way.cross(mark.normals[i]).normalized() * mark.half
			tool.set_normal(mark.normals[i])
			for hand: float in [-1.0, 1.0]:
				tool.set_uv(Vector2(hand * mark.half, gone))
				tool.add_vertex(mark.points[i] + side * hand)
			if i > 0:
				var at := first + i * 2
				for corner: int in [at - 2, at, at - 1, at - 1, at, at + 1]:
					tool.add_index(corner)
		first += count * 2
	return tool.commit()


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/mark.gdshader")
		_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
		# 垫在水面、烟和别的半透明东西下面。
		_paint.render_priority = -1
	return _paint
