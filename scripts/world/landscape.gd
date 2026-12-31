class_name Landscape
extends RefCounted
## 整张大地图的地面、土坡，还有草丛、麦子和远处的树片。土坡挡不挡路由 ZonePlan 管，其余只是好看。

## 远处的树片在 far_trees.png 里从左到右排，每格宽是高的一半，由 tools/render_far_trees.gd 渲染。
const FAR_TREES: Array[String] = ["pine_a", "pine_c", "tree_a", "tree_b", "birch_a", "birch_b", "snow_a", "snow_b", "burnt_a", "burnt_b", "yucca_a", "yucca_b", "yucca_c", "mire_a", "mire_b", "mire_c"]
## 画片比树本身高出多少，给两边的枝条留地方。
const FAR_MARGIN := 1.14
## 多远以外换成树片。
const NEAR := 34.0

## 地面离零高度一点点，免得和贴地的东西抢。
const GROUND := 0.02
const CROP_TALL := 0.55

const _CELL := 18.0
const _GRASS_SIGHT := 40.0
## 多近以内画细的草，再远换成几片粗的，省面数。按小块的中心算。
const _GRASS_FINE := 17.0
## 每平方米试着种几丛。
const _THICK := 8.0
const _BLADES := 9
const _REED_BED := 14.0
const _REED_SIGHT := 40.0

static var high_quality := true

static var _far: Dictionary[String, ArrayMesh] = {}
static var _far_material: ShaderMaterial
static var _border_material: ShaderMaterial
static var _tufts: Dictionary[bool, ArrayMesh] = {}
static var _grass_paint: Dictionary[String, ShaderMaterial] = {}
static var _night := 0.0
static var _ground_paint: ShaderMaterial
static var _crop_paint: ShaderMaterial


## 整张地图一块地，马路和地貌都画在上面。每一格的颜色和路写进几张小图交给着色器。
static func add_ground(parent: Node3D) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = WorldMap.bounds().size + Vector2.ONE * 500.0
	plane.material = ground_paint()
	var part := Shapes.add_mesh(parent, plane)
	var middle := WorldMap.bounds().get_center()
	part.position = Vector3(middle.x, GROUND, middle.y)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## 平地和土坡共用的材质，颜色只看世界坐标，接缝处看不出来。
static func ground_paint() -> ShaderMaterial:
	if _ground_paint != null:
		return _ground_paint
	Steppe.warm_up()
	var rows := Image.create(WorldMap.SPREAD.x, WorldMap.SPREAD.y, false, Image.FORMAT_RGBA8)
	var roads := Image.create(WorldMap.SPREAD.x, WorldMap.SPREAD.y, false, Image.FORMAT_RGBA8)
	for slot in WorldMap.SPREAD.x * WorldMap.SPREAD.y:
		var at := Vector2i(slot % WorldMap.SPREAD.x, slot / WorldMap.SPREAD.x)
		# 地图外面的那几格照最近的一格上色，但是没有路。
		var i := WorldMap.index_of(at + WorldMap.LOW)
		if not WorldMap.has_cell(at + WorldMap.LOW):
			rows.set_pixelv(at, Color8(Lands.of(i)["row"], 255, 0))
			roads.set_pixelv(at, Color8(0, 0, 0, 0))
			continue
		var den := Vector2.ZERO
		var burnt := 1.0
		for id in WorldMap.LAIRS:
			if id != "zero" and WorldMap.index_at(WorldMap.LAIRS[id]) == i:
				den = (Vector2(WorldMap.LAIRS[id].x, WorldMap.LAIRS[id].z) - WorldMap.area(i).position) / WorldMap.CELL
				burnt = 0.34 if id == "oiler" else 1.0
		rows.set_pixelv(at, Color8(Lands.of(i)["row"], roundi(burnt * 255.0), 0))
		roads.set_pixelv(at, Color8(WorldMap.arms(i), 255 if WorldMap.is_paved(i) else 0, roundi(den.x * 255.0), roundi(den.y * 255.0)))
	_ground_paint = ShaderMaterial.new()
	_ground_paint.shader = preload("res://scripts/shaders/ground.gdshader")
	_ground_paint.set_shader_parameter("palette", preload("res://assets/paint/palette.png"))
	_ground_paint.set_shader_parameter("surfaces", preload("res://assets/paint/surfaces.webp"))
	_ground_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	_ground_paint.set_shader_parameter("rows", ImageTexture.create_from_image(rows))
	_ground_paint.set_shader_parameter("roads", ImageTexture.create_from_image(roads))
	_ground_paint.set_shader_parameter("corner", WorldMap.bounds().position)
	_ground_paint.set_shader_parameter("cell", WorldMap.CELL)
	_ground_paint.set_shader_parameter("bend", WorldMap.BEND)
	# 哪儿是土路、哪儿长草、哪儿露沙，和草丛用的是同一份。
	_ground_paint.set_shader_parameter("cover", ImageTexture.create_from_image(Ground.picture()))
	_ground_paint.set_shader_parameter("cover_corner", WorldMap.bounds().position)
	_ground_paint.set_shader_parameter("cover_size", WorldMap.bounds().size)
	return _ground_paint


## 一片有高低的地，lift 是算高度的函数（世界坐标的 x、z）。平的地方不做，露出底下那块大地。
## step 是一格多宽。skirt 是假的时候只要整格都高出来的部分，边上不往下垂。可以在别的线程里做，材质最后由主线程套上。
## path 问世界坐标的一点是不是小路，1 是路中间。写进顶点色的红：1 是平常的地面，0 是小路，没写顶点色的网格也就都是平常的地面。
## road 问这一点能不能画上马路，写进绿，0 是能画。别的坡伸到路边也不画。
static func raise_ground(area: Rect2, step: float, lift: Callable, skirt := true, path := Callable(), road := Callable()) -> ArrayMesh:
	var wide := ceili(area.size.x / step)
	var deep := ceili(area.size.y / step)
	var heights := PackedFloat32Array()
	heights.resize((wide + 3) * (deep + 3))
	for y in deep + 3:
		for x in wide + 3:
			heights[y * (wide + 3) + x] = lift.call(area.position + Vector2(x - 1, y - 1) * step)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var corners := PackedInt32Array()
	var known: Dictionary[int, int] = {}
	for y in range(1, deep + 1):
		for x in range(1, wide + 1):
			var quad: Array[int] = []
			var tall := 0.0
			var low := INF
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key := (y + corner.y) * (wide + 3) + x + corner.x
				quad.append(key)
				tall = maxf(tall, heights[key])
				low = minf(low, heights[key])
			if tall <= 0.0 or low <= 0.0 and not skirt:
				continue
			for key in quad:
				if not known.has(key):
					known[key] = points.size()
					var up := heights[key]
					var at := area.position + Vector2(key % (wide + 3) - 1, key / (wide + 3) - 1) * step
					# 坡脚往地里埋一点，接缝就在地面上。
					points.append(Vector3(at.x, up + GROUND if up > 0.0 else -0.25, at.y))
					normals.append(Vector3(heights[key - 1] - heights[key + 1], step * 2.0, heights[key - wide - 3] - heights[key + wide + 3]).normalized())
					if path.is_valid():
						tints.append(Color(1.0 - path.call(at), 0.0 if road.is_valid() and road.call(at) else 1.0, 1))
			var a := known[quad[0]]
			var b := known[quad[1]]
			var c := known[quad[2]]
			var d := known[quad[3]]
			if Relief.splits_ac(heights[quad[0]], heights[quad[1]], heights[quad[2]], heights[quad[3]]):
				corners.append_array([a, b, c, a, c, d])
			else:
				corners.append_array([a, b, d, b, c, d])
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not tints.is_empty():
		arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 外面那圈山坡有多宽。
const RIM := 100.0


## 地图边界外面的山坡有多高，地图里面是 0。
static func rim(at: Vector2) -> float:
	var out := WorldMap.beyond(at)
	if out <= 0.0 or out > RIM:
		return 0.0
	var rough := Hill.rough(at * 0.5)
	return maxf(0.05, smoothstep(0.0, 74.0, out) * (21.0 + rough * 16.0) + smoothstep(0.0, 9.0, out) * (1.6 + rough * 2.0))


## 麦田：一片齐腰高的麦子顶，走近了还会长出一丛丛麦穗。没有麦田返回 null。
static func sow(crops: Array[Rect2]) -> ArrayMesh:
	if crops.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for crop in crops:
		var corners: Array[Vector2] = [crop.position, Vector2(crop.end.x, crop.position.y), crop.end, Vector2(crop.position.x, crop.end.y)]
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(0, 1))
		for i: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(Vector3(corners[i].x, CROP_TALL, corners[i].y))
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			var out := (b - a).orthogonal().normalized()
			tool.set_normal(Vector3(out.x, 0.4, out.y).normalized())
			for corner: Array in [[a, 0.0], [b, 1.0], [a, 1.0], [a, 0.0], [b, 0.0], [b, 1.0]]:
				tool.set_uv(Vector2(1, corner[1]))
				tool.add_vertex(Vector3(corner[0].x, CROP_TALL * corner[1], corner[0].y))
	return tool.commit()


static func crop_paint() -> ShaderMaterial:
	if _crop_paint == null:
		_crop_paint = ShaderMaterial.new()
		_crop_paint.shader = preload("res://scripts/shaders/crop.gdshader")
		_crop_paint.set_shader_parameter("noise", preload("res://assets/paint/noise.png"))
	return _crop_paint


## 算好一格地图里的草，可以在别的线程里做。mask 是一米一格的 [宽 × 长]：0 随便长，1 不长，2 是麦田。
## 分成小块，远处的整块不画。返回 [[小块中心, MultiMesh]]。
static func grow_grass(index: int, mask: PackedByteArray, lift: Callable) -> Array:
	var look := Lands.of(index)
	var area := WorldMap.area(index)
	var random := RandomNumberGenerator.new()
	random.seed = 900 + index
	var blooms := look.has("bloom")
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
				var kind := mask[mini(int(inside.y), int(area.size.y) - 1) * wide + mini(int(inside.x), wide - 1)]
				if kind == 1:
					continue
				# 小片的疏密再叠上大片的疏密：有的地方齐膝深，有的地方只剩几根。
				var broad := Hill.rough(at * 0.34 + Vector2(500, 0))
				var thick := patchy.get_noise_2dv(at) * 0.5 + 0.5 + broad * 0.55
				if kind == 0:
					# 照底图长：一片密、一片光。
					var cover := Ground.cover(at)
					thick = 0.30 + cover.g * 0.5
					if cover.r > 0.4 or random.randf() > cover.g * look["grass"] + 0.01:
						continue
				var grown: float = look["tall"] * random.randf_range(0.55, 1.0) * clampf(lerpf(0.6, 1.15, thick), 0.45, 1.5)
				var dry := clampf((0.62 - thick) * 1.6 + random.randf() * 0.35, 0.0, 1.0)
				var up: float = lift.call(at)
				if kind == 2:
					grown = random.randf_range(1.35, 1.75)
					dry = random.randf_range(0.8, 1.0)
				# 野花一片一片地开，1 和 2 是两种颜色。
				var bloom := 0.0
				if blooms and kind == 0:
					var drift := Hill.rough(at * 1.3 + Vector2(-700, 90))
					if absf(drift) > 0.20 and random.randf() < 0.42:
						bloom = 1.0 if drift > 0.0 else 2.0
						grown = maxf(grown, look["tall"] * 0.9)
				var turn := random.randf() * TAU
				var c := cos(turn)
				var s := sin(turn)
				buffer.append_array([c, 0.0, s, at.x - middle.x, 0.0, grown, 0.0, up, -s, 0.0, c, at.y - middle.y,
					random.randf(), dry, bloom, 0.0])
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
		var plain := field.duplicate() as MultiMesh
		plain.mesh = _tuft_mesh(true)
		for far: bool in [false, true]:
			var patch := MultiMeshInstance3D.new()
			patch.multimesh = plain if far else field
			patch.material_override = _grass_material(WorldMap.land(index))
			patch.position = entry[0]
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.visibility_range_begin = _GRASS_FINE if far else 0.0
			patch.visibility_range_end = _GRASS_SIGHT if far else _GRASS_FINE
			parent.add_child(patch)


## 芦苇丛按小块合在一起画，返回 [[小块中心, MultiMesh]]。
static func reed_beds(places: Array[Transform3D]) -> Array:
	var beds: Dictionary[Vector2i, Array] = {}
	for place in places:
		beds.get_or_add(Vector2i((Vector2(place.origin.x, place.origin.z) / _REED_BED).floor()), []).append(place)
	var result: Array = []
	for at in beds:
		var middle := Vector3(at.x + 0.5, 0, at.y + 0.5) * _REED_BED
		var bed := MultiMesh.new()
		bed.transform_format = MultiMesh.TRANSFORM_3D
		bed.mesh = Sculpts.mesh("reeds")
		bed.instance_count = beds[at].size()
		for i in beds[at].size():
			bed.set_instance_transform(i, (beds[at][i] as Transform3D).translated(-middle))
		result.append([middle, bed])
	return result


static func add_reeds(parent: Node3D, beds: Array) -> void:
	for entry: Array in beds:
		var bed := MultiMeshInstance3D.new()
		bed.multimesh = entry[1]
		bed.position = entry[0]
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.visibility_range_end = _REED_SIGHT
		parent.add_child(bed)


## 夜里草伏低一些、草尖暗下来，SkyLight 跟着天色改。
static func show_night(amount: float) -> void:
	_night = amount
	for paint: ShaderMaterial in _grass_paint.values():
		paint.set_shader_parameter("night", amount)


static func _grass_material(land: String) -> ShaderMaterial:
	if not _grass_paint.has(land):
		var look := Lands.ALL[land]
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/shaders/grass.gdshader")
		paint.set_shader_parameter("root", Color(look["turf"]).darkened(0.25))
		paint.set_shader_parameter("tip", Color(look["tip"]))
		paint.set_shader_parameter("dry", Color(look["dry"]))
		if look.has("bloom"):
			paint.set_shader_parameter("bloom_a", Color(look["bloom"][0]))
			paint.set_shader_parameter("bloom_b", Color(look["bloom"][1]))
		paint.set_shader_parameter("night", _night)
		_grass_paint[land] = paint
	return _grass_paint[land]


## 在主线程里先把共用的东西准备好，别的线程只读：几个线程一起往里写会丢数据。
static func warm_up() -> void:
	Sculpts.warm_up()
	Facades.warm_up()
	Hill.warm_up()
	Steppe.warm_up()
	WorldMap.index_of(WorldMap.HOME)
	WorldMap.arms(0)
	WorldMap.blocks()
	Mire.warm_up()
	for prop in Props.ALL:
		Props.bounds(prop)
	_tuft_mesh()
	_tuft_mesh(true)
	for title in FAR_TREES:
		far_tree(title)
	for look in Shapes.LOOKS:
		Shapes.material(look)


## 画片有多高。枝条伸得比树还宽的，按宽来定，免得两边被切掉。
static func far_tall(title: String) -> float:
	var box := Sculpts.mesh(title).get_aabb()
	var reach := maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
	return maxf(box.end.y * FAR_MARGIN, reach * 4.1)


## 远处的树：两片交叉的画片。
static func far_tree(title: String) -> ArrayMesh:
	if not _far.has(title):
		if _far_material == null:
			_far_material = Shapes.foliage(preload("res://assets/paint/far_trees.png"))
			_far_material.set_shader_parameter("picture", 1.0)
			_far_material.set_shader_parameter("near", NEAR)
		var tall := far_tall(title)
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


## 一丛草：几片细长的弯草叶，每片三个三角形；远处用的只有几片粗的，每片一个。UV.x 是这片叶子的随机数。
static func _tuft_mesh(plain := false) -> ArrayMesh:
	if _tufts.has(plain):
		return _tufts[plain]
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5 if plain else _BLADES:
		var turn := i * 2.39996 + random.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x) * random.randf_range(0.011, 0.018) * (2.3 if plain else 1.0)
		var foot := out * random.randf_range(0.02, 0.21)
		var tall := random.randf_range(0.28, 0.62)
		var knee := foot + out * 0.05 + Vector3.UP * tall * 0.55
		var end := foot + out * random.randf_range(0.10, 0.28) + Vector3.UP * tall
		var lot := random.randf()
		var corners: Array = [[foot - side, 0.0], [foot + side, 0.0], [end, 1.0]]
		if not plain:
			corners = [[foot - side, 0.0], [foot + side, 0.0], [knee + side * 0.8, 0.55], [foot - side, 0.0], [knee + side * 0.8, 0.55], [knee - side * 0.8, 0.55], [knee - side * 0.8, 0.55], [knee + side * 0.8, 0.55], [end, 1.0]]
		for corner: Array in corners:
			tool.set_normal(out)
			tool.set_uv(Vector2(lot, corner[1]))
			tool.add_vertex(corner[0])
	_tufts[plain] = tool.commit()
	return _tufts[plain]
