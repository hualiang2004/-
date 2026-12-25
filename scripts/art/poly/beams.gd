class_name PolyBeams
extends Node3D
## 房车的大灯：两个假光锥，加一盏不投影的聚光灯照亮路面。原点在车头正中、灯的高度，朝 -Z。

## 光锥多长，远端半径多大。
const _LONG := 17.0
const _WIDE := 2.9
const _SPOKES := 14
## 两个灯离中线多远。
const _GAP := 0.72

var _paint := ShaderMaterial.new()
var _light := SpotLight3D.new()
var _bulbs := Node3D.new()


func _ready() -> void:
	_paint.shader = preload("res://scripts/shaders/poly/beam.gdshader")
	add_child(_bulbs)
	for side: float in [-1.0, 1.0]:
		var cone := Shapes.add_mesh(self, _cone())
		cone.material_override = _paint
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position.x = side * _GAP
		cone.rotation_degrees = Vector3(-2.2, side * -1.5, 0)
		var bulb := Shapes.model([[Vector3(side * _GAP, 0, 0.02), Vector3(0.24, 0.06, 0.24), Shapes.EYE_GLOW, Shapes.ROD, Vector3(90, 0, 0)]])
		_bulbs.add_child(bulb)
	# 两个灯只用一盏聚光灯，不投影。
	_light.light_color = Color("ffd9a0")
	_light.spot_range = 46.0
	_light.spot_angle = 27.0
	_light.spot_angle_attenuation = 0.9
	_light.spot_attenuation = 0.75
	_light.position = Vector3(0, 0.5, -0.2)
	_light.rotation_degrees.x = -3.5
	add_child(_light)


func show_look(look: Dictionary) -> void:
	var lit: bool = look["lamp"] > 0.0
	visible = lit
	_light.light_energy = look["lamp"]
	_paint.set_shader_parameter("power", look["beam"])


static func _cone() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 3
	for ring in RINGS + 1:
		var t := float(ring) / RINGS
		var out := lerpf(0.11, _WIDE, t)
		for i in _SPOKES + 1:
			var way := Vector2.from_angle(TAU * i / _SPOKES)
			tool.set_uv(Vector2(float(i) / _SPOKES, t))
			tool.set_normal(Vector3(way.x, way.y, (_WIDE - 0.11) / _LONG).normalized())
			tool.add_vertex(Vector3(way.x * out, way.y * out * 0.62, -_LONG * t))
	for ring in RINGS:
		for i in _SPOKES:
			var a := ring * (_SPOKES + 1) + i
			for corner: int in [a, a + 1, a + _SPOKES + 1, a + 1, a + _SPOKES + 2, a + _SPOKES + 1]:
				tool.add_index(corner)
	return tool.commit()
