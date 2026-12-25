class_name PolyWeather
extends Node3D
## 雨、风沙、火星和暗角。雨沙是一个网格一次画完，动作全在 weather.gdshader 里，处理器每帧什么都不做。

## 盒子里最多几粒，一粒两个三角形。
const COUNT := 900

var _paint := ShaderMaterial.new()
var _corners := PolyCorners.new()


func _ready() -> void:
	_paint.shader = preload("res://scripts/shaders/poly/weather.gdshader")
	var part := Shapes.add_mesh(self, _grains())
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 顶点在着色器里才摆到镜头旁边，别按网格自己的位置裁掉。
	part.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	var layer := CanvasLayer.new()
	# 在三维画面上面，在界面下面。
	layer.layer = -1
	add_child(layer)
	layer.add_child(_corners)
	_corners.set_anchors_preset(Control.PRESET_FULL_RECT)


func show_look(look: Dictionary) -> void:
	var rain: Dictionary = look["weather"]
	_paint.set_shader_parameter("tint", Color(Color(rain["tint"]), rain["alpha"]))
	for key: String in ["wind", "grain", "share"]:
		_paint.set_shader_parameter(key, rain[key])
	_corners.strength = look["corner"]
	_corners.queue_redraw()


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
