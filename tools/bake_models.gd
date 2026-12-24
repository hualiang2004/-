extends SceneTree
## 把 tools/art 里雕好的 glb 转成游戏用的网格，存到 assets/models：
## godot --headless --path . --script res://tools/bake_models.gd -- <glb 文件夹>
## 树木从 Quaternius 的 Stylized Nature（CC0）转来，放在文件夹的 nature 子目录里，叶子和树皮按材质名认。
## 白桦和烧焦的树用他的 Ultimate Nature Pack（CC0，github.com/trebeljahr/quaternius-showcase 里有 glb），
## 只取树干，叶子在原来的叶团上重新贴片。其余模型的材质名写成“种类:颜色”。颜色和种类写进顶点，格式见 scripts/art/mesh_buffer.gd。

const _KINDS: Dictionary[String, Shapes.Kind] = {
	"plain": Shapes.Kind.PLAIN, "wood": Shapes.Kind.WOOD, "woodv": Shapes.Kind.WOOD, "paint": Shapes.Kind.PAINT,
	"metal": Shapes.Kind.METAL, "cloth": Shapes.Kind.CLOTH, "rubber": Shapes.Kind.RUBBER, "glass": Shapes.Kind.GLASS,
	"stone": Shapes.Kind.STONE, "skin": Shapes.Kind.SKIN, "leaf": Shapes.Kind.LEAF}
## 游戏里正面朝 -Z 的，要转半圈。
const _FLIPPED: Array[String] = ["cab_", "tow_", "old_trailer", "wreck_fire", "hut_armor"]


## 树的名字、叶子颜色（里、外、尖）、叶子贴图在 leaves.png 的哪一格、树皮最多多少面、放大几倍。
const _TREES: Dictionary[String, Dictionary] = {
	"pine-1": {"name": "pine_a", "leaf": ["1d3a24", "3f6b34", "84a548"], "cell": Vector2(0, 0), "bark": 700, "scale": 1.0},
	"pine-2": {"name": "pine_b", "leaf": ["1a3626", "386538", "78a04a"], "cell": Vector2(0, 0), "bark": 700, "scale": 1.05},
	"pine-5": {"name": "pine_c", "leaf": ["1f3d22", "446f32", "8dab46"], "cell": Vector2(0, 0), "bark": 500, "scale": 1.0},
	"commontree-3": {"name": "tree_a", "leaf": ["2c4a1c", "5c8430", "b0b848"], "cell": Vector2(0.5, 0), "bark": 500, "scale": 0.85},
	"commontree-5": {"name": "tree_b", "leaf": ["31491c", "688a30", "c0bc4c"], "cell": Vector2(0.5, 0), "bark": 500, "scale": 1.0},
	"deadtree-1": {"name": "tree_dead", "leaf": [], "cell": Vector2.ZERO, "bark": 900, "scale": 0.62},
	"BirchTree_Autumn_1": {"name": "birch_a", "leaf": ["a8701c", "dda92c", "f6dc66"], "cell": Vector2(0.5, 0), "bark": 560, "scale": 2.3, "cards": 430, "skin": "birch", "lying": true},
	"BirchTree_Autumn_5": {"name": "birch_b", "leaf": ["9c6a1c", "d29a26", "f0cf58"], "cell": Vector2(0.5, 0), "bark": 560, "scale": 1.8, "cards": 430, "skin": "birch", "lying": true},
	"CommonTree_Dead_5": {"name": "burnt_b", "leaf": [], "cell": Vector2.ZERO, "bark": 950, "scale": 2.6, "skin": "burnt", "lying": true},
	"bush-common": {"name": "bush_a", "leaf": ["34521c", "6c8c2e", "bcc04e"], "cell": Vector2(0, 0.5), "bark": 0, "scale": 0.8},
	"bush-common-flowers": {"name": "bush_b", "leaf": ["2c4c20", "5a7e34", "a4b450"], "cell": Vector2(0.5, 0), "bark": 0, "scale": 0.7},
	"fern-1": {"name": "fern", "leaf": ["2f4f22", "5b8436", "98b04c"], "cell": Vector2(0.5, 0.5), "bark": 0, "scale": 0.17},
	"plant-7": {"name": "weed", "leaf": ["35521f", "6a8c34", "b0b850"], "cell": Vector2(0.5, 0.5), "bark": 0, "scale": 1.0},
}

## 积雪的松树、烧焦的枯树用同样的树形，只换颜色。
const _TWINS: Dictionary[String, Dictionary] = {
	"pine-1": {"name": "snow_a", "skin": "snow"},
	"pine-5": {"name": "snow_b", "skin": "snow"},
	"deadtree-1": {"name": "burnt_a", "skin": "burnt", "scale": 0.72},
}
## 树皮的颜色：上面、根部、朝天的地方，还有朝天的地方盖住多少。
const _BARKS: Dictionary[String, Array] = {
	"": ["7c5038", "4d3a2e", "7c5038", 0.0], "snow": ["6a4a3a", "473831", "eef3fa", 0.9],
	"scar": ["2a2422", "2a2422", "2a2422", 0.0], "birch": ["ece7da", "8a7d6c", "ece7da", 0.0], "burnt": ["3d3633", "1c1716", "9a918a", 0.75],
}


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(Sculpts.FOLDER)
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "glb":
			_bake(folder.path_join(file), file.get_basename())
	for file in DirAccess.get_files_at(folder.path_join("nature")):
		if _TREES.has(file.get_basename()):
			var info := _TREES[file.get_basename()]
			_bake_tree(folder.path_join("nature").path_join(file), info)
			if _TWINS.has(file.get_basename()):
				_bake_tree(folder.path_join("nature").path_join(file), info.merged(_TWINS[file.get_basename()], true))
	quit()


func _bake(path: String, title: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("读不了 " + path)
		return
	var source: ImporterMesh = state.meshes[0].mesh
	var pose := Transform3D(Basis(Vector3.UP, PI if _FLIPPED.any(title.begins_with) else 0.0), Vector3.ZERO)
	var solid := MeshBuffer.new()
	var bright := MeshBuffer.new()
	var sway := MeshBuffer.new()
	for i in source.get_surface_count():
		var words: PackedStringArray = source.get_surface_material(i).resource_name.split(":")
		_convert(source.get_surface_arrays(i), pose, words[0], words[1], {"glow": bright, "sway": sway}.get(words[0], solid))
	_paint_blades(sway)
	_save(title, {"solid": solid, "bright": bright} if sway.points.is_empty() else {"solid": solid, "leaf": sway})


## 会随风摆的叶片，形状已经在网格里，贴图上只取叶子中间不透明的一条；越高摆得越多，根部暗。
func _paint_blades(buffer: MeshBuffer) -> void:
	for i in buffer.points.size():
		var up := clampf(buffer.points[i].y / 2.0, 0.0, 1.0)
		buffer.colors[i] = buffer.colors[i].darkened(0.55 * (1.0 - smoothstep(0.0, 0.5, up)))
		buffer.colors[i].a = up * up * 2.0
		buffer.marks[i] = Vector2(0.56, 0.565 + up * 0.09)


func _save(title: String, buffers: Dictionary) -> void:
	var mesh := ImporterMesh.new()
	for look: String in buffers:
		if not buffers[look].points.is_empty():
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, buffers[look].arrays(), [], {}, null, look)
	if not buffers.has("leaf"):
		mesh.generate_lods(25.0, 60.0, [])
	ResourceSaver.save(mesh.get_mesh(), Sculpts.FOLDER.path_join(title + ".res"), ResourceSaver.FLAG_COMPRESS)


func _bake_tree(path: String, info: Dictionary) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("读不了 " + path)
		return
	var source: ImporterMesh = state.meshes[0].mesh
	var solid := MeshBuffer.new()
	var leaf := MeshBuffer.new()
	var pose := Transform3D(Basis.from_scale(Vector3.ONE * info["scale"]), Vector3.ZERO)
	var skin: String = info.get("skin", "")
	if info.has("lying"):
		# Ultimate Nature Pack 的模型是躺着的，单位是厘米。
		pose.basis *= Basis(Vector3.RIGHT, -PI * 0.5) * 100.0
	var clumps := PackedVector3Array()
	for i in source.get_surface_count():
		var arrays := source.get_surface_arrays(i)
		var title := source.get_surface_material(i).resource_name
		if title.contains("Orange") or title.contains("Light"):
			for from: int in arrays[Mesh.ARRAY_INDEX]:
				clumps.append(pose * arrays[Mesh.ARRAY_VERTEX][from])
		elif title.begins_with("Black"):
			_add_bark(arrays, pose, info["bark"], "scar", solid)
		elif title.begins_with("Bark") or info.has("lying"):
			_add_bark(arrays, pose, info["bark"], skin, solid)
		else:
			_add_leaves(arrays, pose, info, leaf)
	if not clumps.is_empty():
		_add_leaves(_cards(clumps, info["cards"]), Transform3D.IDENTITY, info, leaf)
	_save(info["name"], {"solid": solid, "leaf": leaf})


## 在叶团的表面撒 count 片带好几片叶子的贴片，朝外，稍微往下垂。
func _cards(clumps: PackedVector3Array, count: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var sizes := PackedFloat32Array()
	for i in range(0, clumps.size(), 3):
		sizes.append((clumps[i + 1] - clumps[i]).cross(clumps[i + 2] - clumps[i]).length())
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for n in count:
		var i := random.rand_weighted(sizes) * 3
		var a := random.randf()
		var b := random.randf() * (1.0 - a)
		var out := (clumps[i + 2] - clumps[i]).cross(clumps[i + 1] - clumps[i]).normalized()
		var at := clumps[i] * (1.0 - a - b) + clumps[i + 1] * a + clumps[i + 2] * b - out * random.randf_range(-0.15, 0.9 if n % 3 == 0 else 0.3)
		var facing := (out + Vector3(random.randfn(), random.randfn() + 0.3, random.randfn()) * 0.45).normalized()
		var side := facing.cross(Vector3.UP.rotated(facing, random.randf() * TAU)).normalized() * random.randf_range(0.46, 0.70)
		var up := side.cross(facing)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + side * corner.x + up * corner.y - out * 0.12 * corner.length_squared())
			normals.append(facing)
			uvs.append(corner * 0.499 + Vector2(0.5, 0.5))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(points.size()))
	return arrays


## 树皮减到 most 个面以内。
func _add_bark(arrays: Array, pose: Transform3D, most: int, skin: String, into: MeshBuffer) -> void:
	var whole := ImporterMesh.new()
	whole.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	whole.generate_lods(60.0, 60.0, [])
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in whole.get_surface_lod_count(0):
		if indices.size() / 3 > most:
			indices = whole.get_surface_lod_indices(0, i)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bark: Array = _BARKS[skin]
	var spin := pose.basis.orthonormalized()
	var known: Dictionary[int, int] = {}
	for from in indices:
		if not known.has(from):
			known[from] = into.points.size()
			var at := pose * points[from]
			into.points.append(at)
			var slope := spin * normals[from]
			into.normals.append(slope)
			var tone := Color(bark[0]).lerp(Color(bark[1]), smoothstep(1.2, 0.0, at.y))
			into.colors.append(tone.lerp(Color(bark[2]), smoothstep(0.25, 0.75, slope.y) * bark[3]))
			if arrays[Mesh.ARRAY_TEX_UV] == null:
				into.marks.append(Vector2(at.y, at.x if absf(slope.z) > absf(slope.x) else at.z))
			else:
				into.marks.append(Vector2(arrays[Mesh.ARRAY_TEX_UV][from].y * 0.9, arrays[Mesh.ARRAY_TEX_UV][from].x * 0.8))
			into.rims.append(Vector2(1000, 0.2))
			into.paint.append_array([255 if at.y > 0.4 else 150, 0, 90, (Shapes.Kind.BIRCH if skin == "birch" else Shapes.Kind.WOOD) * 16 + 8])
		into.indices.append(known[from])


## 叶子的颜色从里到外、从下到上变亮，法线像一个球那样朝外，整棵树看起来是一团。
func _add_leaves(arrays: Array, pose: Transform3D, info: Dictionary, into: MeshBuffer) -> void:
	var points: PackedVector3Array = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var box := AABB(points[0], Vector3.ZERO)
	for at in points:
		box = box.expand(at)
	var wide := maxf(box.size.x, box.size.z) * 0.5
	var tones: Array = info["leaf"].map(func(tone: String) -> Color: return Color(tone))
	for i in range(0, indices.size(), 3):
		var corner := Vector2(INF, INF)
		for j in 3:
			corner = corner.min(uvs[indices[i + j]])
		corner = (corner + Vector2(0.001, 0.001)).floor()
		for j in 3:
			var from := indices[i + j]
			var at := points[from]
			var up := (at.y - box.position.y) / box.size.y
			var out := clampf(Vector2(at.x, at.z).length() / (wide * (1.25 - up)), 0.0, 1.0)
			var tone: Color = tones[0].lerp(tones[1], smoothstep(0.1, 0.8, out)).lerp(tones[2], smoothstep(0.5, 1.0, out * 0.6 + up * 0.5) * 0.7)
			if info.get("skin", "") == "snow":
				var lot := fposmod(sin(at.snappedf(0.01).dot(Vector3(12.9, 78.2, 37.7))) * 437.5, 1.0)
				tone = tone.lerp(Color("eaf1fb"), smoothstep(0.38, 0.78, out * 0.70 + lot * 0.30 + up * 0.12))
			# 透明度存风吹动的幅度。
			tone.a = clampf(up * 0.6 + out * 0.4, 0.02, 1.0)
			var round := (at - box.get_center() * Vector3(1, 0.7, 1)) * Vector3(1, 0.5, 1) + Vector3.UP * wide * 0.35
			into.indices.append(into.points.size())
			into.points.append(at)
			into.normals.append(normals[from].lerp(round.normalized(), 0.85).normalized())
			into.colors.append(tone)
			into.marks.append((uvs[from] - corner).clamp(Vector2.ONE * 0.004, Vector2.ONE * 0.996) * 0.5 + info["cell"])
			into.rims.append(Vector2.ZERO)
			into.paint.append_array([255, 0, 0, Shapes.Kind.LEAF * 16 + 8])


func _convert(arrays: Array, pose: Transform3D, kind: String, tone: String, into: MeshBuffer) -> void:
	var points: PackedVector3Array = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var baked: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# 透明度为 0 的顶点用游戏里给的漆色。
	var color := Color(1, 1, 1, 0) if tone == "tint" else Color(tone)
	# 每个三角形按朝向选一个面铺纹理；同一个顶点朝两个面用时要拆成两个。
	var known: Dictionary[Vector2i, int] = {}
	for i in range(0, indices.size(), 3):
		var facing := (points[indices[i + 1]] - points[indices[i]]).cross(points[indices[i + 2]] - points[indices[i]]).abs()
		var axis := facing.max_axis_index()
		for j in 3:
			var from := indices[i + j]
			var key := Vector2i(from, axis)
			if not known.has(key):
				known[key] = into.points.size()
				var at := points[from]
				# 木纹默认横着走，woodv 竖着走。
				var mark: Vector2 = [Vector2(at.z, at.y), Vector2(at.z, at.x), Vector2(at.x, at.y)][axis]
				if kind == "woodv":
					mark = Vector2(mark.y, mark.x)
				into.points.append(at)
				into.normals.append(pose.basis * normals[from])
				into.colors.append(color)
				into.marks.append(mark)
				into.rims.append(Vector2(1000, 0.2))
				var look := baked[from]
				into.paint.append_array([roundi(look.r * 255.0), roundi(look.g * 255.0), roundi(look.b * 255.0), _KINDS.get(kind, 0) * 16 + 8])
			into.indices.append(known[key])
