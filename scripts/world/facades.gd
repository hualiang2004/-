class_name Facades
extends RefCounted
## 进不去的残楼的外墙：一栋楼只有四面墙，窗户由着色器画。屋檐、水箱和雨棚另外放在 ZonePlan.details 里。

static var _paint: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/facade.gdshader")
		_paint.set_shader_parameter("strokes", preload("res://assets/paint/paint.png"))
		_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	return _paint


## 可以在别的线程里做。没有楼返回 null。
static func build(facades: Array[ZonePlan.Facade]) -> ArrayMesh:
	if facades.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for facade in facades:
		var box := facade.box
		var tint := facade.color
		tint.a = clampf(facade.seed_value * 0.49 + (0.505 if facade.shops else 0.0), 0.0, 1.0)
		var corners: Array[Vector2] = [Vector2(box.position.x, box.end.z), Vector2(box.end.x, box.end.z), Vector2(box.end.x, box.position.z), Vector2(box.position.x, box.position.z)]
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			var way := (b - a).normalized()
			var wide := a.distance_to(b)
			tool.set_normal(Vector3(-way.y, 0, way.x))
			tool.set_uv2(Vector2(wide, box.size.y))
			tool.set_color(tint)
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				var at := a + way * wide * corner.x
				tool.set_uv(Vector2(wide * corner.x, box.size.y * corner.y))
				tool.add_vertex(Vector3(at.x, box.position.y + box.size.y * corner.y, at.y))
	return tool.commit()
