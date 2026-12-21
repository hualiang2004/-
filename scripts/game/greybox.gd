class_name Greybox
extends RefCounted
## 灰盒阶段的方块工厂。每种颜色只有一份网格和材质，便于引擎合并绘制。

const SAND := Color(0.55, 0.47, 0.35)
const GRAVEL := Color(0.45, 0.42, 0.38)
const ASPHALT := Color(0.22, 0.21, 0.20)
const CONCRETE := Color(0.50, 0.47, 0.42)
const RUST := Color(0.48, 0.27, 0.17)
const ROCK := Color(0.38, 0.34, 0.30)
const LINE := Color(0.72, 0.66, 0.50)
const LOOT := Color(1.00, 0.52, 0.10)
const LOOTED := Color(0.32, 0.28, 0.24)
const CAR_BODY := Color(0.30, 0.42, 0.43)
const GLASS := Color(0.08, 0.10, 0.11)
const INTERIOR := Color(0.58, 0.52, 0.43)
const PLAYER := Color(0.75, 0.70, 0.60)

static var _cubes: Dictionary[Color, BoxMesh] = {}


static func cube_mesh(color: Color) -> BoxMesh:
	if not _cubes.has(color):
		var mesh := BoxMesh.new()
		mesh.material = material(color)
		_cubes[color] = mesh
	return _cubes[color]


static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	result.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return result


## 只显示、不挡人的方块。
static func add_cube(parent: Node3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = cube_mesh(color)
	part.position = center
	part.scale = size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## 只挡人、不显示的方块。
static func add_blocker(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)


static func add_solid_cube(
		body: StaticBody3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	add_blocker(body, center, size)
	return add_cube(body, center, size, color)
