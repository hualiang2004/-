class_name Backdrop
extends Node3D
## 天边的群山，还有从城外回头看到的城市剪影。
## 山真正的位置在一两公里外，镜头看不了那么远，所以整个模型按 _SHRINK 缩小，跟着镜头走；
## 缩放的中心就是镜头，看起来和真的摆在远处一样，走近了会变大，也会互相错开。

const _SHRINK := 0.062
## 山从离地图中心多远开始，到多远为止。
const _NEAR := 1000.0
const _FAR := 2650.0
const _SPOKES := 256
const _RINGS := 20
## 最近一层山脊上有多少棵松树。
const _PINES := 900

## 城里还在烧的几处，世界坐标的 x、z 和烟有多高。
const _FIRES: Array[Vector3] = [Vector3(-118, 214, 300), Vector3(96, 60, 240), Vector3(150, 250, 340), Vector3(-150, 20, 210)]

static var _paint: ShaderMaterial
static var _smoke_paint: ShaderMaterial

var _noise := FastNoiseLite.new()
## 圆山的起伏，比主峰平滑。
var _smooth := FastNoiseLite.new()


func _ready() -> void:
	_noise.seed = 9
	_noise.frequency = 0.00135
	_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise.fractal_octaves = 4
	_noise.fractal_gain = 0.42
	_smooth.seed = 23
	_smooth.frequency = 0.0021
	_smooth.fractal_octaves = 2
	_smooth.fractal_gain = 0.3
	for pair: Array in [[_mountains(), paint()], [_pines(), paint()], [_skyline(), paint()], [_smoke(), smoke_paint()]]:
		var part := Shapes.add_mesh(self, pair[0])
		part.material_override = pair[1]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 16000.0
	process_priority = 100


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/shaders/backdrop.gdshader")
	return _paint


static func smoke_paint() -> ShaderMaterial:
	if _smoke_paint == null:
		_smoke_paint = ShaderMaterial.new()
		_smoke_paint.shader = preload("res://scripts/shaders/smoke.gdshader")
		_smoke_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	return _smoke_paint


## 天色变了，山跟着变。烟柱按云的颜色走，不抢眼。
static func show_light(haze: Color, near: Color, far: Color, cloud: Color, light: Color, sunward: Vector3) -> void:
	paint().set_shader_parameter("near_tone", near)
	paint().set_shader_parameter("far_tone", far)
	paint().set_shader_parameter("light", light)
	paint().set_shader_parameter("sunward", sunward)
	paint().set_shader_parameter("haze", haze)
	smoke_paint().set_shader_parameter("haze", haze)
	smoke_paint().set_shader_parameter("light", cloud)
	smoke_paint().set_shader_parameter("light_power", 0.8)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	global_transform = Transform3D(Basis.from_scale(Vector3.ONE * _SHRINK), eye * (1.0 - _SHRINK))
	_paint.set_shader_parameter("eye", eye)
	_smoke_paint.set_shader_parameter("eye", eye)


## 一圈山，三层：最近是圆圆的矮山，中间一层高一些、也是圆的，最远才是主峰。北边和东北最高；南边隔着江，都低一些。
func _mountains() -> ArrayMesh:
	var center := WorldMap.bounds().get_center()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for ring in _RINGS:
		var out := _NEAR + (_FAR - _NEAR) * pow(float(ring) / (_RINGS - 1), 1.15)
		for spoke in _SPOKES:
			var angle := TAU * (spoke + 0.5 * (ring % 2)) / _SPOKES
			var at := center + Vector2.from_angle(angle) * out
			var up := _height(at, center)
			var east := _height(at + Vector2(18, 0), center) - _height(at - Vector2(18, 0), center)
			var south := _height(at + Vector2(0, 18), center) - _height(at - Vector2(0, 18), center)
			points.append(Vector3(at.x, up, at.y))
			normals.append(Vector3(-east, 36.0, -south).normalized())
			colors.append(Color(_cold(Vector2.from_angle(angle)), 0, 0, 1))
			if ring > 0:
				var here := ring * _SPOKES + spoke
				var beside := ring * _SPOKES + (spoke + 1) % _SPOKES
				var lower := here - _SPOKES
				var lower_beside := beside - _SPOKES
				if ring % 2 == 1:
					corners.append_array([here, lower, lower_beside, here, lower_beside, beside])
				else:
					corners.append_array([here, lower, beside, lower, lower_beside, beside])
	return _surface(points, normals, colors, corners, PackedVector2Array())


## 这个方向的山有多冷，决定积不积雪。
static func _cold(way: Vector2) -> float:
	return smoothstep(-0.25, 0.25, -way.y + way.x * 0.35)


func _height(at: Vector2, center: Vector2) -> float:
	var off := at - center
	var out := off.length()
	var way := off / out
	var north := smoothstep(-0.55, 0.9, -way.y)
	# 圆山看着像一个个馒头：山脊的位置里外错开，高低顺着方向慢慢变。
	var near := _round_hill(out, _NEAR + 150.0 + 70.0 * _smooth.get_noise_2dv(way * 1900.0), 250.0) * (70.0 + 150.0 * _swell(way * 1300.0)) * lerpf(0.7, 1.0, north)
	var middle := _round_hill(out, _NEAR + 620.0 + 110.0 * _smooth.get_noise_2dv(way * 1500.0 + Vector2(4000, 0)), 420.0) * (150.0 + 260.0 * _swell(way * 1700.0 + Vector2(0, 7000))) * lerpf(0.6, 1.0, north)
	var ridge := _noise.get_noise_2dv(at) * 0.5 + 0.5
	var peak := lerpf(130.0, 430.0, north) + 80.0 * maxf(0.0, way.x) * north
	var high := smoothstep(_NEAR + 800.0, _NEAR + 1400.0, out) * peak * (0.30 + 0.85 * pow(ridge, 1.35))
	return maxf(maxf(near, middle), high)


## 从山脚到山脊再下来，1 是山脊。
static func _round_hill(out: float, crest: float, half: float) -> float:
	return smoothstep(0.0, 1.0, 1.0 - absf(out - crest) / half)


func _swell(at: Vector2) -> float:
	return clampf(_smooth.get_noise_2dv(at) * 0.9 + 0.45, 0.0, 1.0)


## 最近一层圆山的脊上，一丛丛松树的剪影。顶点色的绿是 1，着色器好认。
func _pines() -> ArrayMesh:
	var center := WorldMap.bounds().get_center()
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for i in _PINES:
		var way := Vector2.from_angle(random.randf() * TAU)
		# 有的地方密，有的地方光。
		if _smooth.get_noise_2dv(way * 2600.0 + Vector2(900, 900)) < random.randf_range(-0.35, 0.25):
			continue
		var crest := _NEAR + 150.0 + 70.0 * _smooth.get_noise_2dv(way * 1900.0)
		var at := center + way * (crest + random.randf_range(-90.0, 12.0))
		var foot := Vector3(at.x, _height(at, center) - 3.0, at.y)
		var tall := random.randf_range(20.0, 44.0)
		for tier: Vector2 in [Vector2(0.10, 0.20), Vector2(0.42, 0.14)]:
			var first := points.size()
			for spoke in 5:
				var side := Vector2.from_angle(TAU * spoke / 5.0) * tall * tier.y
				points.append(foot + Vector3(side.x, tall * tier.x, side.y))
				normals.append(Vector3(side.x, 0.4 * tall, side.y).normalized())
				colors.append(Color(0, 1, 0, 1))
			points.append(foot + Vector3.UP * tall * (tier.x + 0.58))
			normals.append(Vector3.UP)
			colors.append(Color(0, 1, 0, 1))
			for spoke in 5:
				corners.append_array([first + spoke, first + 5, first + (spoke + 1) % 5])
	return _surface(points, normals, colors, corners, PackedVector2Array())


## 从城外回头看，城区的楼连成一片剪影。走进城里就看不见了，换成真的楼。
func _skyline() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	# 每栋楼的中心，着色器用它量离镜头多远。
	var centers := PackedVector2Array()
	for i in 60:
		var at := Vector3(random.randf_range(-172, 172), 0, random.randf_range(-20, 260))
		if absf(at.x) < 16.0:
			at.x += 34.0 * signf(at.x)
		var size := Vector3(random.randf_range(11, 20), random.randf_range(9, 20) + (random.randf_range(10, 26) if i % 6 == 0 else 0.0), random.randf_range(11, 20))
		var tone := Color(0.62, 0.56, 0.50).lerp(Color(0.50, 0.55, 0.60), random.randf()).darkened(random.randf() * 0.3)
		tone.a = 0.0
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.UP]:
			var u := Vector3(side.z, 0, -side.x) if side.y == 0.0 else Vector3.RIGHT
			var v := side.cross(u)
			var middle := at + Vector3.UP * size.y * 0.5 + side * size * 0.5
			var first := points.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(middle + (u * corner.x + v * corner.y) * size * 0.5)
				normals.append(side)
				colors.append(tone)
				centers.append(Vector2(at.x, at.z))
			corners.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	return _surface(points, normals, colors, corners, centers)


## 几根烟柱，越往上越宽，被风吹歪。
func _smoke() -> ArrayMesh:
	const STEPS := 14
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fire in _FIRES:
		for i in STEPS + 1:
			var t := float(i) / STEPS
			for side: float in [0.0, 1.0]:
				tool.set_uv(Vector2(side, t))
				tool.set_uv2(Vector2(fire.x, fire.y))
				tool.add_vertex(Vector3(fire.x + pow(t, 1.7) * fire.z * 0.55, 4.0 + t * fire.z, fire.y + pow(t, 1.7) * fire.z * 0.18))
	for column in _FIRES.size():
		for i in STEPS:
			var first := column * (STEPS + 1) * 2 + i * 2
			for corner: int in [0, 1, 3, 0, 3, 2]:
				tool.add_index(first + corner)
	return tool.commit()


static func _surface(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, corners: PackedInt32Array, centers: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = corners
	if not centers.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = centers
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
