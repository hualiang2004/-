class_name Shapes
extends RefCounted
## 所有模型都由几种基本形状拼成，在这里合成网格。颜色写进顶点，全场只用三种材质，
## 所以手机上画得快，以后换正式模型也不影响规则代码。
##
## 一个部分写作 [中心, 大小, 颜色, 形状, 旋转]，后两项可以省略。旋转写角度，也可以直接给 Basis。

enum { BOX, ROD, BALL, CONE, SLAB, WEDGE, FLARE }

const SAND := Color(0.62, 0.52, 0.37)
const GRAVEL := Color(0.50, 0.47, 0.43)
const SOIL := Color(0.36, 0.25, 0.17)
const GRASS := Color(0.45, 0.46, 0.27)
const ASPHALT := Color(0.27, 0.26, 0.27)
const CONCRETE := Color(0.60, 0.57, 0.52)
const BRICK := Color(0.58, 0.33, 0.25)
const PLASTER := Color(0.74, 0.67, 0.54)
const TILE := Color(0.50, 0.58, 0.57)
const RUST := Color(0.56, 0.31, 0.19)
const ROCK := Color(0.45, 0.41, 0.37)
const LINE := Color(0.80, 0.66, 0.30)
const LOOT := Color(1.00, 0.55, 0.12)
const LOOTED := Color(0.32, 0.28, 0.24)
const CAR_BODY := Color(0.30, 0.42, 0.43)
const GLASS := Color(0.13, 0.17, 0.20)
const INTERIOR := Color(0.62, 0.55, 0.45)
const PLAYER := Color(0.75, 0.70, 0.60)

const WOOD := Color(0.60, 0.41, 0.24)
const DARK_WOOD := Color(0.38, 0.25, 0.16)
const CLOTH := Color(0.68, 0.27, 0.22)
const DENIM := Color(0.28, 0.36, 0.50)
const CREAM := Color(0.86, 0.80, 0.68)
const WHITE := Color(0.84, 0.85, 0.83)
const STEEL := Color(0.60, 0.63, 0.65)
const DARK_STEEL := Color(0.27, 0.28, 0.30)
const BLACK := Color(0.10, 0.10, 0.11)
const WATER := Color(0.30, 0.55, 0.68)
const LEAF := Color(0.36, 0.52, 0.24)
const DARK_LEAF := Color(0.24, 0.37, 0.20)
const PANEL := Color(0.13, 0.20, 0.38)
const YELLOW := Color(0.92, 0.70, 0.16)
const ORANGE := Color(0.93, 0.45, 0.12)
const RED := Color(0.75, 0.16, 0.12)
const BLUE := Color(0.20, 0.38, 0.66)
const PURPLE := Color(0.42, 0.30, 0.52)
const SKIN := Color(0.86, 0.63, 0.44)
const ZOMBIE_SKIN := Color(0.55, 0.62, 0.45)
const HAIR := Color(0.17, 0.18, 0.24)

## 自发光颜色，不受光照影响。
const WARM_GLOW := Color(1.00, 0.80, 0.45)
const FIRE_GLOW := Color(1.00, 0.45, 0.12)
const PINK_GLOW := Color(1.00, 0.35, 0.60)
const BLUE_GLOW := Color(0.40, 0.85, 1.00)
const GOOD_GLOW := Color(0.35, 0.80, 0.40)
const BAD_GLOW := Color(0.90, 0.25, 0.20)
const EYE_GLOW := Color(1.00, 0.97, 0.85)

const _GLOWING: Array[Color] = [
	WARM_GLOW, FIRE_GLOW, PINK_GLOW, BLUE_GLOW, GOOD_GLOW, BAD_GLOW, EYE_GLOW]

const _ROUND := 12

static var _cubes: Dictionary[Color, Mesh] = {}
static var _models: Dictionary[Array, ArrayMesh] = {}
static var _materials: Dictionary[bool, StandardMaterial3D] = {}
static var _hologram: ShaderMaterial
static var _blob: PlaneMesh


## 只显示、不挡人的方块。没有倒角，适合墙、地面这类大块。
static func add_cube(parent: Node3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := add_mesh(parent, cube_mesh(color))
	part.position = center
	part.scale = size
	return part


static func cube_mesh(color: Color) -> Mesh:
	if not _cubes.has(color):
		_cubes[color] = merge([[Vector3.ZERO, Vector3.ONE, color, SLAB]], false)
	return _cubes[color]


static func model(parts: Array) -> MeshInstance3D:
	return add_mesh(null, model_mesh(parts))


## 同一组部分只合成一次。
static func model_mesh(parts: Array) -> Mesh:
	if not _models.has(parts):
		_models[parts] = merge(parts)
	return _models[parts]


## parent 可以为空，由调用者自己挂到场景里。
static func add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	if parent != null:
		parent.add_child(part)
	return part


## 只挡人、不显示的方块。
static func add_blocker(body: CollisionObject3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)
	return collider


static func add_solid_cube(
		body: StaticBody3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	add_blocker(body, center, size)
	return add_cube(body, center, size, color)


static func is_glowing(color: Color) -> bool:
	return color in _GLOWING


## 把一组部分合成一个网格，最多两个表面：受光的和自发光的。
## shaded 会让靠近地面的部分暗一点，不用实时阴影也有体积感。
static func merge(parts: Array, shaded := true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var low := INF
	var high := -INF
	for part: Array in parts:
		var half: float = part[1].y * 0.5
		low = minf(low, part[0].y - half)
		high = maxf(high, part[0].y + half)
	for glowing: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := 0
		for part: Array in parts:
			if (part[2] in _GLOWING) == glowing:
				_append(tool, part, low, high, shaded and not glowing)
				count += 1
		if count == 0:
			continue
		tool.set_material(material(glowing))
		tool.commit(mesh)
	return mesh


## 把一组部分整体搬到另一个姿势，用来把几件部件合成一个网格。
static func posed(parts: Array, pose: Transform3D) -> Array:
	return parts.map(func(part: Array) -> Array:
		var turn := Basis.IDENTITY
		if part.size() > 4:
			turn = part[4] if part[4] is Basis else Basis.from_euler(part[4] * (PI / 180.0))
		return [pose * part[0], part[1], part[2], part[3] if part.size() > 3 else BOX, pose.basis * turn])


## 整个拼装体合成一个网格。
static func assembly(source: Assembly) -> MeshInstance3D:
	var parts: Array = []
	for piece in source.pieces:
		parts.append_array(posed(Components.ALL[piece.id]["parts"], piece.pose))
	return add_mesh(null, null if parts.is_empty() else merge(parts, false))


## 脚下的一小片影子，关掉实时阴影时人物也不会飘。
static func add_blob_shadow(parent: Node3D, radius: float) -> void:
	if _blob == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.0)])
		gradient.offsets = PackedFloat32Array([0.25, 1.0])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.albedo_texture = texture
		_blob = PlaneMesh.new()
		_blob.size = Vector2.ONE * 2.0
		_blob.material = ink
	var shadow := add_mesh(parent, _blob)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.05
	shadow.scale = Vector3(radius, 1, radius)


static func material(glowing: bool) -> StandardMaterial3D:
	if not _materials.has(glowing):
		var result := StandardMaterial3D.new()
		result.vertex_color_use_as_albedo = true
		result.vertex_color_is_srgb = true
		result.roughness = 0.85
		result.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if glowing:
			result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[glowing] = result
	return _materials[glowing]


## 蓝色发光的预览材质，用来表示“可以拆”和“还没装上”。
static func hologram() -> ShaderMaterial:
	if _hologram == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.35, 0.75, 1.0);
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float pulse = 0.85 + 0.15 * sin(TIME * 5.0);
	ALBEDO = tint * (0.32 + rim * 0.9) * pulse;
	ALPHA = 1.0;
}
"""
		_hologram = ShaderMaterial.new()
		_hologram.shader = shader
	return _hologram


static func _append(tool: SurfaceTool, part: Array, low: float, high: float, shaded: bool) -> void:
	var shape: int = part[3] if part.size() > 3 else BOX
	var turn := Basis.IDENTITY
	if part.size() > 4:
		turn = part[4] if part[4] is Basis else Basis.from_euler(part[4] * (PI / 180.0))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	_make(shape, part[1], points, normals)
	var color: Color = part[2]
	for i in points.size():
		var at: Vector3 = turn * points[i] + part[0]
		var tone := color
		if shaded:
			var height := (at.y - low) / maxf(high - low, 0.01)
			tone = color.darkened(0.28 * (1.0 - smoothstep(0.0, 0.55, height)))
		tool.set_color(tone)
		tool.set_normal((turn * normals[i]).normalized())
		tool.add_vertex(at)


## 生成一种形状的三角形，中心在原点。
static func _make(shape: int, size: Vector3, points: PackedVector3Array, normals: PackedVector3Array) -> void:
	match shape:
		BOX:
			_box(size * 0.5, minf(0.05, minf(size.x, minf(size.y, size.z)) * 0.22), points, normals)
		SLAB:
			_box(size * 0.5, 0.0, points, normals)
		WEDGE:
			_taper(size * 0.5, 0.12, 1.0, points, normals)
		FLARE:
			_taper(size * 0.5, 0.12, 0.42, points, normals)
		ROD:
			_lathe([Vector2(0, -0.5), Vector2(0.44, -0.5), Vector2(0.5, -0.46), Vector2(0.5, 0.46),
				Vector2(0.44, 0.5), Vector2(0, 0.5)], false, size, points, normals)
		CONE:
			_lathe([Vector2(0, -0.5), Vector2(0.5, -0.5), Vector2(0.06, 0.5), Vector2(0, 0.5)],
				false, size, points, normals)
		BALL:
			var arc: Array[Vector2] = []
			for i in 9:
				var angle := PI * i / 8.0
				arc.append(Vector2(sin(angle) * 0.5, -cos(angle) * 0.5))
			_lathe(arc, true, size, points, normals)


## 带倒角的方块：六个面、十二条棱、八个角。棱上法线渐变，看起来是圆的。
static func _box(half: Vector3, bevel: float, points: PackedVector3Array, normals: PackedVector3Array) -> void:
	var inner := half - Vector3.ONE * bevel
	# 每个角在三个相邻的面上各有一个顶点。
	var corner := func(sign: Vector3, axis: int) -> Vector3:
		var at := sign * inner
		at[axis] = sign[axis] * half[axis]
		return at
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var quad: Array[Vector3] = []
			for pair: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var sign := Vector3.ZERO
				sign[axis] = side
				sign[u] = pair.x
				sign[v] = pair.y
				quad.append(corner.call(sign, axis))
			_quad(quad, [normal, normal, normal, normal], points, normals)
		if bevel <= 0.0:
			continue
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var a := Vector3.ZERO
				a[axis] = -1.0
				a[u] = su
				a[v] = sv
				var b := a
				b[axis] = 1.0
				var nu := Vector3.ZERO
				nu[u] = su
				var nv := Vector3.ZERO
				nv[v] = sv
				_quad([corner.call(a, u), corner.call(b, u), corner.call(b, v), corner.call(a, v)],
					[nu, nu, nv, nv], points, normals)
	if bevel <= 0.0:
		return
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var sign := Vector3(sx, sy, sz)
				_triangle([corner.call(sign, 0), corner.call(sign, 1), corner.call(sign, 2)],
					[Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)], points, normals)


## 刀刃：-Y 一边是厚的刀背，+Y 一边是薄刃。thin 是刃口的厚度比例，
## narrow 是刀背的长度比例，小于 1 时像斧头一样张开。
static func _taper(half: Vector3, thin: float, narrow: float, points: PackedVector3Array, normals: PackedVector3Array) -> void:
	var corner := func(x: float, y: float, z: float) -> Vector3:
		return Vector3(x * half.x * (thin if y > 0.0 else 1.0), y * half.y, z * half.z * (1.0 if y > 0.0 else narrow))
	for face: Array in [
			[Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)],
			[Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, 1)],
			[Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
			[Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],
			[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
			[Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]]:
		var at := face.map(func(sign: Vector3) -> Vector3: return corner.call(sign.x, sign.y, sign.z))
		var normal: Vector3 = (at[1] - at[0]).cross(at[3] - at[0]).normalized()
		var middle: Vector3 = (at[0] + at[2]) * 0.5
		if normal.dot(middle) < 0.0:
			normal = -normal
		_quad(at, [normal, normal, normal, normal], points, normals)


## 沿 Y 轴旋转一条轮廓线，得到圆柱、圆锥或球。
static func _lathe(
		profile: Array, smooth: bool, size: Vector3,
		points: PackedVector3Array, normals: PackedVector3Array) -> void:
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
		var na := a.normalized() if smooth else slope
		var nb := b.normalized() if smooth else slope
		for j in _ROUND:
			var t0 := TAU * j / _ROUND
			var t1 := TAU * (j + 1) / _ROUND
			var place := func(p: Vector2, t: float) -> Vector3:
				return Vector3(p.x * cos(t), p.y, p.x * sin(t)) * size
			var face := func(n: Vector2, t: float) -> Vector3:
				return (Vector3(n.x * cos(t), n.y, n.x * sin(t)) / size).normalized()
			_quad([place.call(a, t0), place.call(a, t1), place.call(b, t1), place.call(b, t0)],
				[face.call(na, t0), face.call(na, t1), face.call(nb, t1), face.call(nb, t0)], points, normals)


static func _quad(at: Array, n: Array, points: PackedVector3Array, normals: PackedVector3Array) -> void:
	_triangle([at[0], at[1], at[2]], [n[0], n[1], n[2]], points, normals)
	_triangle([at[0], at[2], at[3]], [n[0], n[2], n[3]], points, normals)


## 自动把正面转到法线那一侧，生成形状时不用操心顶点顺序。
static func _triangle(at: Array, n: Array, points: PackedVector3Array, normals: PackedVector3Array) -> void:
	var cross: Vector3 = (at[1] - at[0]).cross(at[2] - at[0])
	if cross.length_squared() < 1e-14:
		return
	var order := [0, 2, 1] if cross.dot(n[0] + n[1] + n[2]) > 0.0 else [0, 1, 2]
	for i: int in order:
		points.append(at[i])
		normals.append(n[i])
