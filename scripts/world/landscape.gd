class_name Landscape
extends RefCounted
## 整张大地图的地面，还有草丛和远处的树片。这些只是好看，不挡路。

## 每个区域的地貌，顺序和 ZonePlan.ZONES 一致。
## dirt 泥土色；turf 草皮色；tip、dry 草尖和枯草色；lush 草皮占多少；grass 草有多密；tall 草有多高；paved 是柏油路。
const ZONES: Array[Dictionary] = [
	{"dirt": "8d7d5e", "turf": "5a6a33", "tip": "93a644", "dry": "cdb858", "lush": 0.78, "grass": 0.9, "tall": 0.8, "paved": true},
	{"dirt": "80663f", "turf": "56742f", "tip": "9aba42", "dry": "d3c250", "lush": 0.85, "grass": 0.9, "tall": 1.0, "paved": true},
	{"dirt": "94866c", "turf": "67693c", "tip": "9a9c4c", "dry": "c8b05c", "lush": 0.4, "grass": 0.45, "tall": 0.8, "paved": true},
	{"dirt": "6d5b45", "turf": "465c34", "tip": "7c9646", "dry": "b3a558", "lush": 0.75, "grass": 0.8, "tall": 1.0, "paved": true},
	{"dirt": "a88a5e", "turf": "8a7f42", "tip": "bfae52", "dry": "dcc068", "lush": 0.35, "grass": 0.45, "tall": 0.9, "paved": true},
	{"dirt": "6a5437", "turf": "42602b", "tip": "7fa03c", "dry": "bcae48", "lush": 0.85, "grass": 1.0, "tall": 1.1, "paved": false},
]
## 远处的树片在 far_trees.png 里从左到右排，每格宽是高的一半，由 tools/render_far_trees.gd 渲染。
const FAR_TREES: Array[String] = ["pine_a", "pine_c", "tree_a", "tree_b", "birch_a", "birch_b", "snow_a", "snow_b", "burnt_a", "burnt_b"]
## 画片比树本身高出多少，给两边的枝条留地方。
const FAR_MARGIN := 1.14
## 多远以外换成树片。
const NEAR := 34.0

const _CELL := 18.0
const _GRASS_SIGHT := 28.0
## 每平方米试着种几丛。
const _THICK := 3.4
const _BLADES := 6

static var high_quality := true

static var _far: Dictionary[String, ArrayMesh] = {}
static var _far_material: ShaderMaterial
static var _border_material: ShaderMaterial
static var _tuft: ArrayMesh
static var _grass_paint: Array[ShaderMaterial] = []


## 整张地图一块地，马路和地貌都画在上面。每一格的颜色和路写进几张小图交给着色器。
static func add_ground(parent: Node3D) -> MeshInstance3D:
	var dirt := Image.create(WorldMap.COLUMNS, WorldMap.ROWS, false, Image.FORMAT_RGBA8)
	var turf := Image.create(WorldMap.COLUMNS, WorldMap.ROWS, false, Image.FORMAT_RGBA8)
	var roads := Image.create(WorldMap.COLUMNS, WorldMap.ROWS, false, Image.FORMAT_RGBA8)
	for i in WorldMap.count():
		var look := ZONES[WorldMap.biome(i)]
		var at := WorldMap.cell(i)
		var soil := Color(look["dirt"])
		soil.a = look["lush"]
		dirt.set_pixelv(at, soil)
		turf.set_pixelv(at, Color(look["turf"]))
		roads.set_pixelv(at, Color8(WorldMap.arms(i), 255 if look["paved"] else 0, 0))
	var plane := PlaneMesh.new()
	plane.size = WorldMap.bounds().size + Vector2.ONE * 500.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/shaders/ground.gdshader")
	paint.set_shader_parameter("ground", preload("res://assets/paint/ground.png"))
	paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	paint.set_shader_parameter("dirts", ImageTexture.create_from_image(dirt))
	paint.set_shader_parameter("turfs", ImageTexture.create_from_image(turf))
	paint.set_shader_parameter("roads", ImageTexture.create_from_image(roads))
	paint.set_shader_parameter("corner", WorldMap.bounds().position)
	paint.set_shader_parameter("cell", WorldMap.CELL)
	paint.set_shader_parameter("bend", WorldMap.BEND)
	plane.material = paint
	var part := Shapes.add_mesh(parent, plane)
	var middle := WorldMap.bounds().get_center()
	part.position = Vector3(middle.x, 0.02, middle.y)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## 算好一格地图里的草，可以在别的线程里做。mask 是一米一格的 [宽 × 长]，1 表示不长草。
## 分成小块，远处的整块不画。返回 [[小块中心, MultiMesh]]。
static func grow_grass(index: int, mask: PackedByteArray) -> Array:
	var look := ZONES[WorldMap.biome(index)]
	var area := WorldMap.area(index)
	var random := RandomNumberGenerator.new()
	random.seed = 900 + index
	var patchy := FastNoiseLite.new()
	patchy.seed = 77
	patchy.frequency = 0.09
	var wide := int(area.size.x)
	var result: Array = []
	for column in ceili(area.size.x / _CELL):
		for row in ceili(area.size.y / _CELL):
			var corner := area.position + Vector2(column, row) * _CELL
			var size := (area.end - corner).min(Vector2.ONE * _CELL)
			var middle := corner + size * 0.5
			var buffer := PackedFloat32Array()
			var count := 0
			for i in roundi(size.x * size.y * _THICK):
				var at := corner + Vector2(random.randf(), random.randf()) * size
				var inside := at - area.position
				if mask[mini(int(inside.y), int(area.size.y) - 1) * wide + mini(int(inside.x), wide - 1)] == 1:
					continue
				var thick := patchy.get_noise_2dv(at) * 0.5 + 0.5
				if random.randf() > look["grass"] * smoothstep(0.30, 0.62, thick) + 0.04:
					continue
				var grown: float = look["tall"] * random.randf_range(0.55, 1.0) * lerpf(0.6, 1.15, thick)
				var turn := random.randf() * TAU
				var c := cos(turn)
				var s := sin(turn)
				buffer.append_array([c, 0.0, s, at.x - middle.x, 0.0, grown, 0.0, 0.0, -s, 0.0, c, at.y - middle.y,
					random.randf(), clampf((0.62 - thick) * 1.6 + random.randf() * 0.35, 0.0, 1.0), 0.0, 0.0])
				count += 1
			if count == 0:
				continue
			var field := MultiMesh.new()
			field.transform_format = MultiMesh.TRANSFORM_3D
			field.use_custom_data = true
			field.mesh = _tuft_mesh()
			field.instance_count = count
			field.buffer = buffer
			result.append([Vector3(middle.x, 0, middle.y), field])
	return result


static func add_grass(parent: Node3D, index: int, patches: Array) -> void:
	for entry: Array in patches:
		var field: MultiMesh = entry[1]
		# 画质调低时只留一半的草。
		field.visible_instance_count = -1 if high_quality else field.instance_count / 2
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = field
		patch.material_override = _grass_material(WorldMap.biome(index))
		patch.position = entry[0]
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.visibility_range_end = _GRASS_SIGHT
		parent.add_child(patch)


static func _grass_material(biome: int) -> ShaderMaterial:
	if _grass_paint.is_empty():
		for look in ZONES:
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://scripts/shaders/grass.gdshader")
			paint.set_shader_parameter("root", Color(look["turf"]).darkened(0.25))
			paint.set_shader_parameter("tip", Color(look["tip"]))
			paint.set_shader_parameter("dry", Color(look["dry"]))
			_grass_paint.append(paint)
	return _grass_paint[biome]


## 在主线程里先把共用的东西准备好，别的线程只读：几个线程一起往里写会丢数据。
static func warm_up() -> void:
	Sculpts.warm_up()
	WorldMap.arms(0)
	for prop in Props.ALL:
		Props.bounds(prop)
	_tuft_mesh()
	for title in FAR_TREES:
		far_tree(title)
	for look in Shapes.LOOKS:
		Shapes.material(look)


## 远处的树：两片交叉的画片。
static func far_tree(title: String) -> ArrayMesh:
	if not _far.has(title):
		if _far_material == null:
			_far_material = Shapes.foliage(preload("res://assets/paint/far_trees.png"))
			_far_material.set_shader_parameter("picture", 1.0)
			_far_material.set_shader_parameter("near", NEAR)
		var tall := Sculpts.mesh(title).get_aabb().end.y * FAR_MARGIN
		var cell := FAR_TREES.find(title)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for turn: float in [0.4, 0.4 + PI * 0.5]:
			var side := Vector3(cos(turn), 0, sin(turn)) * tall * 0.25
			for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(side * corner.x + Vector3.UP * tall * corner.y)
				normals.append((side.normalized() * corner.x * 0.6 + Vector3(0, 0.8, 0)).normalized())
				uvs.append(Vector2((cell + 0.5 + corner.x * 0.49) / FAR_TREES.size(), 1.0 - corner.y))
				colors.append(Color(1, 1, 1, corner.y * 0.4))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		_far[title] = ArrayMesh.new()
		_far[title].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_far[title].surface_set_material(0, _far_material)
	return _far[title]


## 地图外面那圈树走多近都是树片。
static func border_material() -> ShaderMaterial:
	if _border_material == null:
		_border_material = _far_material.duplicate()
		_border_material.set_shader_parameter("near", 0.0)
	return _border_material


## 一格地图里所有的远树，一种树一次画完。近处那几棵由着色器藏起来，换成真的树。
static func far_woods(title: String, places: Array[Transform3D]) -> MultiMesh:
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = far_tree(title)
	field.instance_count = places.size()
	for i in places.size():
		field.set_instance_transform(i, places[i])
	return field


## 一丛草：几片弯的草叶，每片三个三角形。
static func _tuft_mesh() -> ArrayMesh:
	if _tuft != null:
		return _tuft
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _BLADES:
		var turn := TAU * i / _BLADES + random.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x) * random.randf_range(0.022, 0.034)
		var foot := out * random.randf_range(0.02, 0.13)
		var tall := random.randf_range(0.34, 0.62)
		var knee := foot + out * 0.05 + Vector3.UP * tall * 0.55
		var end := foot + out * random.randf_range(0.14, 0.26) + Vector3.UP * tall
		for corner: Array in [[foot - side, 0.0], [foot + side, 0.0], [knee + side * 0.8, 0.55], [foot - side, 0.0], [knee + side * 0.8, 0.55], [knee - side * 0.8, 0.55], [knee - side * 0.8, 0.55], [knee + side * 0.8, 0.55], [end, 1.0]]:
			tool.set_normal(out)
			tool.set_uv(Vector2(0, corner[1]))
			tool.add_vertex(corner[0])
	_tuft = tool.commit()
	return _tuft
