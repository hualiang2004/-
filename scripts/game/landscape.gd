class_name Landscape
extends RefCounted
## 地面、草丛和成片的树，步行区域和公路共用。这些只是好看，不能拆也不挡路。

## 每个区域的地貌，顺序和 ZonePlan.ZONES 一致。
## dirt 泥土色；turf 草皮色；tip、dry 草尖和枯草色；lush 草皮占多少；grass 草有多密；tall 草有多高；
## woods 边上围一圈什么树、count 多少棵，inside 是区域里面另外种多少棵。
const ZONES: Array[Dictionary] = [
	{"dirt": "8d7d5e", "turf": "5a6a33", "tip": "93a644", "dry": "cdb858", "lush": 0.78, "grass": 0.9, "tall": 0.8, "woods": ["tree_a", "tree_b", "pine_c"], "count": 150, "inside": 34},
	{"dirt": "80663f", "turf": "56742f", "tip": "9aba42", "dry": "d3c250", "lush": 0.85, "grass": 0.9, "tall": 1.0, "woods": ["tree_a", "tree_b"], "count": 150, "inside": 22},
	{"dirt": "94866c", "turf": "67693c", "tip": "9a9c4c", "dry": "c8b05c", "lush": 0.4, "grass": 0.45, "tall": 0.8, "woods": ["pine_c", "tree_b"], "count": 110, "inside": 10},
	{"dirt": "6d5b45", "turf": "465c34", "tip": "7c9646", "dry": "b3a558", "lush": 0.75, "grass": 0.8, "tall": 1.0, "woods": ["pine_a", "pine_c"], "count": 190, "inside": 30},
	{"dirt": "a88a5e", "turf": "8a7f42", "tip": "bfae52", "dry": "dcc068", "lush": 0.35, "grass": 0.45, "tall": 0.9, "woods": ["tree_b"], "count": 40, "inside": 6},
	{"dirt": "6a5437", "turf": "42602b", "tip": "7fa03c", "dry": "bcae48", "lush": 0.85, "grass": 1.0, "tall": 1.1, "woods": ["pine_a", "pine_c"], "count": 330, "inside": 0},
]
## 公路上的地貌。
const ROAD := {"dirt": "7d6b48", "turf": "4c6a2e", "tip": "8cac3e", "dry": "cbbb4c", "lush": 0.85, "grass": 1.0, "tall": 1.15}

## 远处的树片在 far_trees.png 里从左到右排，每格宽是高的一半，由 tools/render_far_trees.gd 渲染。
const FAR_TREES: Array[String] = ["pine_a", "pine_c", "tree_a", "tree_b"]
## 画片比树本身高出多少，给两边的枝条留地方。
const FAR_MARGIN := 1.14
## 多远以外换成树片。
const NEAR := 34.0

const _CELL := 18.0
const _GRASS_SIGHT := 30.0
const _BLADES := 6

static var high_quality := true

static var _far: Dictionary[String, ArrayMesh] = {}
static var _far_material: ShaderMaterial
static var _tuft: ArrayMesh


## 一块带马路的地面。paved 为 false 是土路。
static func add_ground(parent: Node3D, look: Dictionary, size: Vector2, paved := true) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/shaders/ground.gdshader")
	paint.set_shader_parameter("ground", preload("res://assets/paint/ground.png"))
	paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	paint.set_shader_parameter("dirt", Color(look["dirt"]))
	paint.set_shader_parameter("turf", Color(look["turf"]))
	paint.set_shader_parameter("lush", look["lush"])
	paint.set_shader_parameter("paved", 1.0 if paved else 0.0)
	plane.material = paint
	var part := Shapes.add_mesh(parent, plane)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## 在 area 里撒草，free 返回这个位置能不能长草。分成小块，远处的整块不画。
static func add_grass(parent: Node3D, look: Dictionary, area: Rect2, random: RandomNumberGenerator, free: Callable) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/shaders/grass.gdshader")
	paint.set_shader_parameter("root", Color(look["turf"]).darkened(0.25))
	paint.set_shader_parameter("tip", Color(look["tip"]))
	paint.set_shader_parameter("dry", Color(look["dry"]))
	var patchy := FastNoiseLite.new()
	patchy.seed = random.randi()
	patchy.frequency = 0.09
	var tries := roundi(_CELL * _CELL * 4.2)
	for column in ceili(area.size.x / _CELL):
		for row in ceili(area.size.y / _CELL):
			var corner := area.position + Vector2(column, row) * _CELL
			var middle := Vector3(corner.x + _CELL * 0.5, 0, corner.y + _CELL * 0.5)
			var places: Array[Transform3D] = []
			var looks := PackedColorArray()
			for i in tries:
				var at := corner + Vector2(random.randf(), random.randf()) * _CELL
				var thick := patchy.get_noise_2dv(at) * 0.5 + 0.5
				if not area.has_point(at) or random.randf() > look["grass"] * smoothstep(0.30, 0.62, thick) + 0.04 or not free.call(at):
					continue
				var grown: float = look["tall"] * random.randf_range(0.55, 1.0) * lerpf(0.6, 1.15, thick)
				places.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(1, grown, 1)), Vector3(at.x, 0, at.y) - middle))
				looks.append(Color(random.randf(), clampf((0.62 - thick) * 1.6 + random.randf() * 0.35, 0.0, 1.0), 0, 0))
			if places.is_empty():
				continue
			var field := MultiMesh.new()
			field.transform_format = MultiMesh.TRANSFORM_3D
			field.use_custom_data = true
			field.mesh = _tuft_mesh()
			field.instance_count = places.size()
			for i in places.size():
				field.set_instance_transform(i, places[i])
				field.set_instance_custom_data(i, looks[i])
			# 画质调低时只留一半的草。
			field.visible_instance_count = -1 if high_quality else places.size() / 2
			var patch := MultiMeshInstance3D.new()
			patch.multimesh = field
			patch.material_override = paint
			patch.position = middle
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.visibility_range_end = _GRASS_SIGHT
			parent.add_child(patch)


## 远处的树：两片交叉的画片。
static func far_tree(title: String) -> ArrayMesh:
	if not _far.has(title):
		if _far_material == null:
			_far_material = Shapes.foliage(preload("res://assets/paint/far_trees.png"))
			_far_material.set_shader_parameter("picture", 1.0)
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


## 一大片远树，places 是每棵的位置、朝向和大小。
static func add_far_woods(parent: Node3D, title: String, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = far_tree(title)
	field.instance_count = places.size()
	for i in places.size():
		field.set_instance_transform(i, places[i])
	var woods := MultiMeshInstance3D.new()
	woods.multimesh = field
	woods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(woods)
	return woods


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
