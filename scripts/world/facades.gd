class_name Facades
extends RefCounted
## 进不去的残楼的外墙：一栋楼只有四面墙，玻璃和砖缝由着色器画；走近了再摆上凸出来的窗框和窗台，见 windows()。
## 屋檐、水箱和雨棚另外放在 ZonePlan.details 里。

const _STOREY := 3.0
const _FRAME_SIZE := Vector2(0.72, 0.78) ## 窗框模型的窗洞有多大，别的窗照比例拉

static var _paint: ShaderMaterial
static var _window: ArrayMesh


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/facade.gdshader")
		_paint.set_shader_parameter("surfaces", preload("res://assets/paint/surfaces.webp"))
	return _paint


## 挑一个种子，让着色器画出第几种墙：抹灰、清水砖、水泥板、瓷砖。算法和 facade.gdshader 里的 make 一致。
static func seed_for(make: int, random: RandomNumberGenerator) -> float:
	var pick := 0.5
	for i in 40:
		pick = random.randf_range(0.03, 0.97)
		var lots := [_lot(pick * 0.49), _lot(pick * 0.49 + 0.505)]
		if lots.all(func(lot: float) -> bool: return absf(fposmod(lot * 7.31, 1.0) * 4.0 - make - 0.5) < 0.42):
			break
	return pick


static func _lot(alpha: float) -> float:
	return fposmod(floorf(floorf(alpha * 255.0) / 255.0 * 254.0 + 0.5) / 254.0 * 2.0, 1.0)


## 四面墙上炸开的窟窿，顺序和 build() 里的四面墙一样：[离墙左边多远, 离墙脚多高, 半宽, 半高]，没有的是零。
## 着色器照着挖洞，Scrap 照着摆断掉的楼板。
static func holes(facade: ZonePlan.Facade) -> Array[Vector4]:
	var result: Array[Vector4] = []
	var random := RandomNumberGenerator.new()
	random.seed = hash([roundi(facade.seed_value * 1000.0), roundi(facade.box.size.x * 10.0), roundi(facade.box.size.z * 10.0)])
	var levels := floori(facade.box.size.y / _STOREY + 0.1)
	for i in 4:
		var long := facade.box.size.x if i % 2 == 0 else facade.box.size.z
		var level := random.randi_range(1, maxi(1, levels - 1))
		var hole := Vector4(random.randf_range(0.26, 0.74) * long, level * _STOREY + 1.45, random.randf_range(1.7, 2.6), random.randf_range(1.35, 1.75))
		result.append(hole if random.randf() < 0.42 and levels > 1 else Vector4.ZERO)
	return result


## 每栋楼一组窗框，走近了才画。窗洞的位置和大小要和 facade.gdshader 里算的一致。
static func windows(facades: Array[ZonePlan.Facade]) -> Array[MultiMesh]:
	var result: Array[MultiMesh] = []
	for facade in facades:
		var box := facade.box
		var alpha := clampf(facade.seed_value * 0.49 + (0.505 if facade.shops else 0.0), 0.0, 1.0)
		var lot := _lot(alpha)
		var make := floori(fposmod(lot * 7.31, 1.0) * 4.0)
		var tone := facade.color.lightened(0.12).lerp(Color(0.62, 0.56, 0.47), 0.5)
		var poses: Array[Transform3D] = []
		var corners := corners_of(facade)
		var gaps := holes(facade)
		for i in 4:
			var from := corners[i]
			var way := (corners[(i + 1) % 4] - from).normalized()
			var long := from.distance_to(corners[(i + 1) % 4])
			var columns := maxi(1, floori((long - 1.0) / 2.7))
			var wide := (long - 1.0) / columns
			var hole := Vector2(0.80 if lot >= 0.6 else 0.62, 0.78)
			match make:
				1: hole = Vector2(0.52, 0.86)
				2: hole = Vector2(wide * 0.5 - 0.30, 0.72)
				3: hole = Vector2(0.92, 0.66)
			var turn := Basis(Vector3(way.x, 0, way.y), Vector3.UP, Vector3(-way.y, 0, way.x))
			for level in range(1 if facade.shops else 0, floori(box.size.y / _STOREY + 0.1)):
				for column in columns:
					var gap := gaps[i]
					if gap.z > 0.0 and Vector2(0.5 + (column + 0.5) * wide - gap.x, level * _STOREY + 1.62 - gap.y).length() < gap.z + 0.5:
						continue
					var at := from + way * (0.5 + (column + 0.5) * wide)
					poses.append(Transform3D(turn * Basis.from_scale(Vector3(hole.x / _FRAME_SIZE.x, hole.y / _FRAME_SIZE.y, 1.0)), Vector3(at.x, box.position.y + level * _STOREY + 1.62, at.y)))
		var set := MultiMesh.new()
		set.transform_format = MultiMesh.TRANSFORM_3D
		set.use_colors = true
		set.mesh = _window
		set.instance_count = poses.size()
		for i in poses.size():
			set.set_instance_transform(i, poses[i])
			set.set_instance_color(i, tone)
		result.append(set)
	return result


## 四个墙角，按顺序两两之间是一面墙，墙面朝外。
static func corners_of(facade: ZonePlan.Facade) -> Array[Vector2]:
	var box := facade.box
	return [Vector2(box.position.x, box.end.z), Vector2(box.end.x, box.end.z), Vector2(box.end.x, box.position.z), Vector2(box.position.x, box.position.z)]


## 窗框的模型要先在主线程里合好。
static func warm_up() -> void:
	if _window != null:
		return
	var w := _FRAME_SIZE.x
	var h := _FRAME_SIZE.y
	var tone := Color(1, 1, 1)
	_window = Shapes.merge([
		[Vector3(-w - 0.07, 0, 0.05), Vector3(0.14, h * 2.0, 0.16), tone, Shapes.SLAB],
		[Vector3(w + 0.07, 0, 0.05), Vector3(0.14, h * 2.0, 0.16), tone, Shapes.SLAB],
		[Vector3(0, h + 0.10, 0.08), Vector3(w * 2.0 + 0.44, 0.20, 0.24), tone, Shapes.SLAB],
		[Vector3(0, -h - 0.06, 0.12), Vector3(w * 2.0 + 0.48, 0.13, 0.34), tone, Shapes.SLAB],
		[Vector3(0, -h - 0.19, 0.05), Vector3(w * 2.0 + 0.20, 0.14, 0.14), tone.darkened(0.18), Shapes.SLAB]], false)


## 可以在别的线程里做。没有楼返回 null。
static func build(facades: Array[ZonePlan.Facade]) -> ArrayMesh:
	if facades.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for facade in facades:
		var box := facade.box
		var tint := facade.color
		tint.a = clampf(facade.seed_value * 0.49 + (0.505 if facade.shops else 0.0), 0.0, 1.0)
		var corners := corners_of(facade)
		var gaps := holes(facade)
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			var way := (b - a).normalized()
			var wide := a.distance_to(b)
			tool.set_normal(Vector3(-way.y, 0, way.x))
			tool.set_uv2(Vector2(wide, box.size.y))
			tool.set_color(tint)
			tool.set_custom(0, Color(gaps[i].x, gaps[i].y, gaps[i].z, gaps[i].w))
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				var at := a + way * wide * corner.x
				tool.set_uv(Vector2(wide * corner.x, box.size.y * corner.y))
				tool.add_vertex(Vector3(at.x, box.position.y + box.size.y * corner.y, at.y))
	return tool.commit()
