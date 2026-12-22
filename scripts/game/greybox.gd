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

const WOOD := Color(0.50, 0.34, 0.20)
const DARK_WOOD := Color(0.33, 0.22, 0.14)
const CLOTH := Color(0.62, 0.28, 0.24)
const CREAM := Color(0.80, 0.74, 0.62)
const STEEL := Color(0.52, 0.55, 0.56)
const DARK_STEEL := Color(0.25, 0.26, 0.27)
const WATER := Color(0.30, 0.52, 0.62)
const LEAF := Color(0.34, 0.50, 0.24)
const PANEL := Color(0.12, 0.18, 0.34)

## 自发光颜色，不受光照影响。
const WARM_GLOW := Color(1.00, 0.80, 0.45)
const FIRE_GLOW := Color(1.00, 0.45, 0.12)
const PINK_GLOW := Color(1.00, 0.35, 0.60)
const BLUE_GLOW := Color(0.40, 0.85, 1.00)
const GOOD_GLOW := Color(0.35, 0.80, 0.40)
const BAD_GLOW := Color(0.90, 0.25, 0.20)

const _GLOWING: Array[Color] = [WARM_GLOW, FIRE_GLOW, PINK_GLOW, BLUE_GLOW, GOOD_GLOW, BAD_GLOW]

static var _cubes: Dictionary[Color, BoxMesh] = {}
static var _vertex_materials: Dictionary[bool, StandardMaterial3D] = {}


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
	if color in _GLOWING:
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return result


## 只显示、不挡人的方块。
static func add_cube(parent: Node3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := add_mesh(parent, cube_mesh(color))
	part.position = center
	part.scale = size
	return part


## parent 可以为空，由调用者自己挂到场景里。
static func add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(part)
	return part


## 把 [中心, 大小, 颜色] 的一组方块合成一个网格，颜色写进顶点。
## 最多两个表面：受光的和自发光的。
static func merge(parts: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for glowing: bool in [false, true]:
		var chosen := parts.filter(func(part: Array) -> bool: return (part[2] in _GLOWING) == glowing)
		if chosen.is_empty():
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: Array in chosen:
			var box := BoxMesh.new()
			box.size = part[1]
			var data := box.get_mesh_arrays()
			var colors := PackedColorArray()
			colors.resize(data[Mesh.ARRAY_VERTEX].size())
			colors.fill(part[2])
			data[Mesh.ARRAY_COLOR] = colors
			var source := ArrayMesh.new()
			source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
			tool.append_from(source, 0, Transform3D(Basis.IDENTITY, part[0]))
		tool.set_material(_vertex_material(glowing))
		tool.commit(mesh)
	return mesh


static func _vertex_material(glowing: bool) -> StandardMaterial3D:
	if not _vertex_materials.has(glowing):
		var result := material(WARM_GLOW if glowing else Color.WHITE)
		result.albedo_color = Color.WHITE
		result.vertex_color_use_as_albedo = true
		result.vertex_color_is_srgb = true
		_vertex_materials[glowing] = result
	return _vertex_materials[glowing]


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
