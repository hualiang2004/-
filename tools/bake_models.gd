extends SceneTree
## 把 tools/art 里雕好的 glb 转成游戏用的网格，存到 assets/models：
## godot --headless --path . --script res://tools/bake_models.gd -- <glb 文件夹>
## 树、灌木和石头由 tools/bake_plants.gd 现捏；蕨和野草（fern、weed）是以前从 Quaternius 的 Stylized Nature（CC0）转来的，只留成品。模型的材质名写成“种类:颜色”。颜色和种类写进顶点，格式见 scripts/art/mesh_buffer.gd。

const _KINDS: Dictionary[String, Shapes.Kind] = {
	"plain": Shapes.Kind.PLAIN, "wood": Shapes.Kind.WOOD, "woodv": Shapes.Kind.WOOD, "paint": Shapes.Kind.PAINT,
	"metal": Shapes.Kind.METAL, "cloth": Shapes.Kind.CLOTH, "rubber": Shapes.Kind.RUBBER, "glass": Shapes.Kind.GLASS,
	"stone": Shapes.Kind.STONE, "skin": Shapes.Kind.SKIN, "leaf": Shapes.Kind.LEAF, "lacquer": Shapes.Kind.LACQUER, "chrome": Shapes.Kind.CHROME}
## 游戏里正面朝 -Z 的，要转半圈。
const _FLIPPED: Array[String] = ["cab_", "tow_", "old_trailer", "wreck_fire"]


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(Sculpts.FOLDER)
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "glb":
			_bake(folder.path_join(file), file.get_basename())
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
