class_name Shapes
extends RefCounted
## 所有模型都在这里合成网格。颜色和材质种类写进顶点，全场共用一个材质 painted.gdshader，
## 所以手机上画得快。
##
## 一个部分写作 [中心, 大小, 颜色, 形状, 旋转]，后两项可以省略。旋转写角度，也可以直接给 Basis。
## 形状可以是下面几种基本形状，也可以是 assets/models 里一个雕好的模型的名字，见 Sculpts。
## 用雕好的模型时，大小是它的外框，颜色是它的漆色。

## SOFT 是鼓起来的软垫，ROUND 是大圆角的壳子。
enum { BOX, ROD, BALL, CONE, SLAB, WEDGE, FLARE, SOFT, ROUND }

## 材质种类，决定画成什么质感，和 painted.gdshader 里的编号一致。
enum Kind { PLAIN, WOOD, PAINT, METAL, CLOTH, RUBBER, GLASS, STONE, SKIN, LEAF, BRICK, BIRCH, BARK, LACQUER, CHROME, TILES }

const SAND := Color(0.62, 0.52, 0.37)
const GRAVEL := Color(0.50, 0.47, 0.43)
const SOIL := Color(0.36, 0.25, 0.17)
const GRASS := Color(0.45, 0.46, 0.27)
const ASPHALT := Color(0.27, 0.26, 0.27)
const CONCRETE := Color(0.60, 0.57, 0.52)
const BRICK := Color(0.58, 0.33, 0.25)
## 墙脚砌的黄砖，比整面的红砖浅。
const PALE_BRICK := Color(0.72, 0.49, 0.32)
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

## 屋顶的瓦：红陶瓦、青灰石板瓦、褐色木瓦。
const ROOF_RED := Color(0.63, 0.31, 0.21)
const ROOF_SLATE := Color(0.32, 0.37, 0.41)
const ROOF_BROWN := Color(0.47, 0.31, 0.21)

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
const SOUR_GLOW := Color(1.00, 0.66, 0.08)
const BAD_GLOW := Color(0.90, 0.25, 0.20)
const EYE_GLOW := Color(1.00, 0.97, 0.85)
const SPORE_GLOW := Color(0.30, 0.92, 0.74) ## 沼泽里的荧光菌

const _GLOWING: Array[Color] = [
	WARM_GLOW, FIRE_GLOW, PINK_GLOW, BLUE_GLOW, GOOD_GLOW, SOUR_GLOW, BAD_GLOW, EYE_GLOW, SPORE_GLOW]

const _ROUND := 14
const _FAR := 1000.0 ## 没有直边的面，边缘距离写成很大

## 一个网格里能有的三种表面，各用一个材质。
const LOOKS: Array[String] = ["solid", "bright", "leaf"]

## 没列出来的颜色按 PLAIN 画。
const _KINDS: Dictionary[Color, Kind] = {
	WOOD: Kind.WOOD, DARK_WOOD: Kind.WOOD, CLOTH: Kind.CLOTH, DENIM: Kind.CLOTH, INTERIOR: Kind.CLOTH,
	STEEL: Kind.METAL, DARK_STEEL: Kind.METAL, RUST: Kind.METAL, CAR_BODY: Kind.PAINT,
	YELLOW: Kind.PAINT, ORANGE: Kind.PAINT, RED: Kind.PAINT, BLUE: Kind.PAINT, WHITE: Kind.PAINT,
	GLASS: Kind.GLASS, WATER: Kind.GLASS, PANEL: Kind.GLASS, BLACK: Kind.RUBBER,
	CONCRETE: Kind.STONE, PLASTER: Kind.STONE, ROCK: Kind.STONE, ASPHALT: Kind.STONE, GRAVEL: Kind.STONE,
	ROOF_RED: Kind.TILES, ROOF_SLATE: Kind.TILES, ROOF_BROWN: Kind.TILES,
	SAND: Kind.STONE, SOIL: Kind.STONE, BRICK: Kind.BRICK, PALE_BRICK: Kind.BRICK, TILE: Kind.STONE,
	LEAF: Kind.LEAF, DARK_LEAF: Kind.LEAF, GRASS: Kind.LEAF, SKIN: Kind.SKIN, ZOMBIE_SKIN: Kind.SKIN, HAIR: Kind.SKIN,
}

## 刷了漆的木板墙，颜色和上面的都不一样，只认这几种，不拿去给别的颜色做参照。
const _BOARDS: Array[Color] = [Color(0.88, 0.86, 0.80), Color(0.50, 0.59, 0.65), Color(0.80, 0.72, 0.58), Color(0.42, 0.17, 0.13)]

## 诊所、旅店这些刷白的外墙：发黄的白灰，楼上一层比一层暗一点。也是只认这几个。
const CHALK := Color(0.74, 0.70, 0.61)
static var _chalks: Array[Color] = [CHALK, CHALK.darkened(0.05), CHALK.darkened(0.10)]

static var _cubes: Dictionary[Color, Mesh] = {}
static var _models: Dictionary[Array, ArrayMesh] = {}
static var _materials: Dictionary[String, Material] = {}
static var _kinds: Dictionary[Color, Kind] = {}
## 大地图在别的线程里合成网格，两边都会往 _kinds 里记。
static var _lock := Mutex.new()
static var _hologram: ShaderMaterial
static var _highlight: ShaderMaterial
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


## 把一组部分合成一个网格，最多三个表面：受光的、自发光的和树叶。
## shaded 会让靠近地面的部分暗一点，不用实时阴影也有体积感。
static func merge(parts: Array, shaded := true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var low := INF
	var high := -INF
	for part: Array in parts:
		var half: float = part[1].y * 0.5
		low = minf(low, part[0].y - half)
		high = maxf(high, part[0].y + half)
	var buffers: Array[MeshBuffer] = []
	for look in LOOKS:
		buffers.append(MeshBuffer.new())
	for part: Array in parts:
		_append(buffers, part, low, high, shaded)
	for i in LOOKS.size():
		buffers[i].commit(mesh, material(LOOKS[i]))
	return mesh


static func part_is_sculpt(part: Array) -> bool:
	return part.size() > 3 and part[3] is String


## 这种颜色画成什么质感。调暗、调亮过的颜色跟着最接近的原色走。
static func kind_of(color: Color) -> Kind:
	if _KINDS.has(color):
		return _KINDS[color]
	if _BOARDS.has(color):
		return Kind.WOOD
	if _chalks.has(color):
		return Kind.STONE
	_lock.lock()
	if not _kinds.has(color):
		var best := Kind.PLAIN
		var nearest := 0.035
		var tone := Vector3(color.r, color.g, color.b)
		for known in _KINDS:
			var other := Vector3(known.r, known.g, known.b)
			if _KINDS[known] == Kind.TILES or known == PALE_BRICK or tone.length() < 0.05 or other.length() < 0.05:
				continue
			# 比色相，明暗差得不多才算同一种东西。
			var gap := tone.normalized().distance_to(other.normalized())
			var ratio := tone.length() / other.length()
			if gap < nearest and ratio > 0.4 and ratio < 1.5:
				nearest = gap
				best = _KINDS[known]
		_kinds[color] = best
	var kind := _kinds[color]
	_lock.unlock()
	return kind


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


static func material(look: String) -> Material:
	if not _materials.has(look):
		match look:
			"bright":
				var light := StandardMaterial3D.new()
				light.vertex_color_use_as_albedo = true
				light.vertex_color_is_srgb = true
				light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_materials[look] = light
			"solid":
				var paint := ShaderMaterial.new()
				paint.shader = preload("res://scripts/shaders/painted.gdshader")
				paint.set_shader_parameter("surfaces", preload("res://assets/paint/surfaces.webp"))
				_materials[look] = paint
			"leaf":
				_materials[look] = foliage(preload("res://assets/paint/leaves.png"))
	return _materials[look]


## 树叶的材质，atlas 是叶子的贴图。
static func foliage(atlas: Texture2D) -> ShaderMaterial:
	var leaf := ShaderMaterial.new()
	leaf.shader = preload("res://scripts/shaders/leaf.gdshader")
	leaf.set_shader_parameter("atlas", atlas)
	return leaf


## 半透明的蓝色预览材质，用来表示“还没装上”。
static func hologram() -> ShaderMaterial:
	if _hologram == null:
		_hologram = _ghost(0.62)
	return _hologram


## 淡淡的一层蓝光，罩在“可以拆”“可以捡”的东西上，看得清本来的样子。
static func highlight() -> ShaderMaterial:
	if _highlight == null:
		_highlight = _ghost(0.09)
	return _highlight


static func _ghost(strength: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/shaders/ghost.gdshader")
	result.set_shader_parameter("strength", strength)
	return result


static func _append(buffers: Array[MeshBuffer], part: Array, low: float, high: float, shaded: bool) -> void:
	var turn := Basis.IDENTITY
	if part.size() > 4:
		turn = part[4] if part[4] is Basis else Basis.from_euler(part[4] * (PI / 180.0))
	if part_is_sculpt(part):
		Sculpts.append(part[3], buffers, Transform3D(turn, part[0]), part[1], part[2])
		return
	var color: Color = part[2]
	var kind := kind_of(color)
	var shape: int = part[3] if part.size() > 3 else BOX
	# 布做的方块自动鼓起来，看着是软的。
	if shape == BOX and kind == Kind.CLOTH and part[1][part[1].min_axis_index()] > 0.05:
		shape = SOFT
	var into := buffers[1 if color in _GLOWING else 0]
	into.begin(Transform3D(turn, part[0]), color, kind, low, high, shaded)
	_make(shape, part[1], into)


## 生成一种形状的三角形，中心在原点。
static func _make(shape: int, size: Vector3, into: MeshBuffer) -> void:
	match shape:
		BOX:
			_box(size * 0.5, minf(0.05, minf(size.x, minf(size.y, size.z)) * 0.24), into)
		SLAB:
			_box(size * 0.5, 0.0, into)
		SOFT:
			_pillow(size * 0.5, 0.42, into)
		ROUND:
			_pillow(size * 0.5, 0.20, into)
		WEDGE:
			_taper(size * 0.5, 0.12, 1.0, into)
		FLARE:
			_taper(size * 0.5, 0.12, 0.42, into)
		ROD:
			_lathe([Vector2(0, -0.5), Vector2(0.44, -0.5), Vector2(0.5, -0.46), Vector2(0.5, 0.46),
				Vector2(0.44, 0.5), Vector2(0, 0.5)], false, size, into)
		CONE:
			_lathe([Vector2(0, -0.5), Vector2(0.5, -0.5), Vector2(0.06, 0.5), Vector2(0, 0.5)],
				false, size, into)
		BALL:
			var arc: Array[Vector2] = []
			for i in 9:
				var angle := PI * i / 8.0
				arc.append(Vector2(sin(angle) * 0.5, -cos(angle) * 0.5))
			_lathe(arc, true, size, into)


## 带倒角的方块：六个面、十二条棱、八个角。棱上法线渐变，看起来是圆的。
static func _box(half: Vector3, bevel: float, into: MeshBuffer) -> void:
	var inner := half - Vector3.ONE * bevel
	# 每个角在三个相邻的面上各有一个顶点。
	var corner := func(sign: Vector3, axis: int) -> Vector3:
		var at := sign * inner
		at[axis] = sign[axis] * half[axis]
		return at
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		# 纹理的 x 沿着长的那一边走，木纹才顺着木板。
		var along := u if half[u] >= half[v] else v
		var across := v if along == u else u
		var rim := Vector2(half[along], half[across])
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var quad: Array[Vector3] = []
			var marks: Array[Vector2] = []
			for pair: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var sign := Vector3.ZERO
				sign[axis] = side
				sign[u] = pair.x
				sign[v] = pair.y
				var at: Vector3 = corner.call(sign, axis)
				quad.append(at)
				marks.append(Vector2(at[along], at[across]))
			into.quad(quad, [normal, normal, normal, normal], marks, rim, 0.0)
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
				var reach := half[axis]
				into.quad([corner.call(a, u), corner.call(b, u), corner.call(b, v), corner.call(a, v)],
					[nu, nu, nv, nv], [Vector2(-reach, 0), Vector2(reach, 0), Vector2(reach, bevel), Vector2(-reach, bevel)], Vector2(_FAR, _FAR), 0.8)
	if bevel <= 0.0:
		return
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var sign := Vector3(sx, sy, sz)
				into.triangle([corner.call(sign, 0), corner.call(sign, 1), corner.call(sign, 2)],
					[Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)], [Vector2.ZERO, Vector2(bevel, 0), Vector2(0, bevel)], Vector2(_FAR, _FAR), 1.0)


## 超椭球：soft 越大越圆。软垫、枕头和大圆角的外壳都用它。
static func _pillow(half: Vector3, soft: float, into: MeshBuffer) -> void:
	const RINGS := 8
	const SPOKES := 16
	var bend := func(value: float, power: float) -> float: return signf(value) * pow(absf(value), power)
	var rows: Array[PackedVector3Array] = []
	var slopes: Array[PackedVector3Array] = []
	for i in RINGS + 1:
		var tilt := -PI * 0.5 + PI * i / RINGS
		var row := PackedVector3Array()
		var slope := PackedVector3Array()
		for j in SPOKES + 1:
			# 错开半格，让八个角各有一个顶点。
			var spin := TAU * (j + 0.5) / SPOKES
			var flat := Vector2(cos(spin), sin(spin))
			row.append(Vector3(bend.call(cos(tilt), soft) * bend.call(flat.x, soft), bend.call(sin(tilt), soft), bend.call(cos(tilt), soft) * bend.call(flat.y, soft)) * half)
			slope.append((Vector3(bend.call(cos(tilt), 2.0 - soft) * bend.call(flat.x, 2.0 - soft), bend.call(sin(tilt), 2.0 - soft), bend.call(cos(tilt), 2.0 - soft) * bend.call(flat.y, 2.0 - soft)) / half).normalized())
		rows.append(row)
		slopes.append(slope)
	for i in RINGS:
		for j in SPOKES:
			var at := [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			var marks := at.map(func(p: Vector3) -> Vector2: return Vector2(p.x + p.y, p.z + p.y))
			into.quad(at, [slopes[i][j], slopes[i][j + 1], slopes[i + 1][j + 1], slopes[i + 1][j]], marks, Vector2(_FAR, _FAR), 0.0)


## 刀刃：-Y 一边是厚的刀背，+Y 一边是薄刃。thin 是刃口的厚度比例，
## narrow 是刀背的长度比例，小于 1 时像斧头一样张开。
static func _taper(half: Vector3, thin: float, narrow: float, into: MeshBuffer) -> void:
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
		into.quad(at, [normal, normal, normal, normal], at.map(func(p: Vector3) -> Vector2: return Vector2(p.z, p.y)), Vector2(half.z, half.y), 0.0)


## 沿 Y 轴旋转一条轮廓线，得到圆柱、圆锥或球。
static func _lathe(profile: Array, smooth: bool, size: Vector3, into: MeshBuffer) -> void:
	# 细杆子不用那么圆。
	var spokes := _ROUND if maxf(size.x, size.z) > 0.12 else 8
	var girth := (size.x + size.z) * 0.25 * TAU
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var slope := Vector2(b.y - a.y, a.x - b.x).normalized()
		var na := a.normalized() if smooth else slope
		var nb := b.normalized() if smooth else slope
		var is_side := absf(b.y - a.y) > 0.5
		var is_rim := not smooth and not is_side and absf(b.y - a.y) > 0.01
		# 侧面的上下两头有边，别处没有。
		var rim := Vector2(size.y * 0.5, _FAR) if is_side and not smooth else Vector2(_FAR, _FAR)
		for j in spokes:
			var t0 := TAU * j / spokes
			var t1 := TAU * (j + 1) / spokes
			var place := func(p: Vector2, t: float) -> Vector3:
				return Vector3(p.x * cos(t), p.y, p.x * sin(t)) * size
			var face := func(n: Vector2, t: float) -> Vector3:
				return (Vector3(n.x * cos(t), n.y, n.x * sin(t)) / size).normalized()
			var mark := func(p: Vector2, t: float) -> Vector2:
				return Vector2(p.y * size.y, t / TAU * girth) if is_side or smooth else Vector2(p.x * cos(t) * size.x, p.x * sin(t) * size.z)
			into.quad([place.call(a, t0), place.call(a, t1), place.call(b, t1), place.call(b, t0)],
				[face.call(na, t0), face.call(na, t1), face.call(nb, t1), face.call(nb, t0)],
				[mark.call(a, t0), mark.call(a, t1), mark.call(b, t1), mark.call(b, t0)], rim, 0.7 if is_rim else 0.0)
