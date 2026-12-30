class_name Weather
extends Node3D
## 飘在空中的沙尘、酸雨、火星和雪。所有颗粒是一个网格，一次画完，动作全在 weather.gdshader 里，处理器不用管。
## 换种类时先稀下去再换，风向突然变也看不出来。

## 盒子里最多几粒，一粒两个三角形。
const COUNT := 1400
## 只有下雨用得上全部，别的飘这么几成。
const _LIGHT := 0.64
## 从一种换到另一种，先用多少秒散掉，再用多少秒聚起来。
const _FADE := 1.5
## 颜色、浓淡、每秒往哪边飘多少米、一粒的半宽和长度。
const KINDS: Dictionary[String, Dictionary] = {
	"dust": {"tint": Color("ffd59a", 0.50), "wind": Vector3(5.5, -0.35, 1.6), "grain": Vector2(0.014, 0.10)},
	"rain": {"tint": Color("d9ec8e", 0.42), "wind": Vector3(2.6, -16.0, 1.0), "grain": Vector2(0.011, 0.62)},
	"ember": {"tint": Color("ff8a4a", 0.85), "wind": Vector3(1.6, 0.9, 0.5), "grain": Vector2(0.016, 0.05)},
	"snow": {"tint": Color("ffffff", 0.85), "wind": Vector3(1.4, -1.5, 0.7), "grain": Vector2(0.026, 0.055)},
}

## 要飘什么、几成。
var kind := "dust"
var share := 0.0
## 不下雨的盒子：车里或屋里。shelter 是世界坐标换到盒子坐标，盒子是正负一。
var shelter := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ONE * 9.0)

var _paint := ShaderMaterial.new()
var _shown := ""
var _thick := 0.0
var _part: MeshInstance3D


func _ready() -> void:
	_paint.shader = preload("res://scripts/shaders/weather.gdshader")
	_part = Shapes.add_mesh(self, _grains())
	_part.material_override = _paint
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 顶点在着色器里才摆到镜头旁边，别按网格自己的位置裁掉。
	_part.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)


func _process(delta: float) -> void:
	var goal := share if _shown == kind else 0.0
	_thick = move_toward(_thick, goal, delta / _FADE)
	if _shown != kind and _thick <= 0.0:
		_shown = kind
		for key: String in KINDS[kind]:
			_paint.set_shader_parameter(key, KINDS[kind][key])
	_part.visible = _thick > 0.0
	_paint.set_shader_parameter("share", _thick * (1.0 if _shown == "rain" else _LIGHT))
	_paint.set_shader_parameter("shelter", shelter)


## 每一粒是一张小片，四个角写在顶点里，随机位置写在 CUSTOM0 里。
static func _grains() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var points := PackedVector3Array()
	var lots := PackedFloat32Array()
	var corners := PackedInt32Array()
	for i in COUNT:
		var lot := [random.randf(), random.randf(), random.randf(), random.randf()]
		for corner: Vector2 in [Vector2(-1, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(-1, 0.5)]:
			points.append(Vector3(corner.x, corner.y, 0))
			lots.append_array(lot)
		corners.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_CUSTOM0] = lots
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh
