class_name Sculpts
extends RefCounted
## 雕好的模型，放在 assets/models，由 tools/art 里的脚本生成。
## 人物和车轮这类要单独动的，用 mesh() 直接拿网格；其余写进 Shapes 的部分列表，和方块圆柱合成一个网格。

const FOLDER := "res://assets/models"

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _surfaces: Dictionary[String, Array] = {}


static func has(title: String) -> bool:
	return _meshes.has(title) or ResourceLoader.exists(FOLDER.path_join(title + ".res"))


static func mesh(title: String) -> ArrayMesh:
	if not _meshes.has(title):
		var result: ArrayMesh = load(FOLDER.path_join(title + ".res"))
		for i in result.get_surface_count():
			result.surface_set_material(i, Shapes.material(result.surface_get_name(i)))
		_meshes[title] = result
	return _meshes[title]


## 把模型都读进来。大地图在别的线程里合成网格，那里不能向显卡要数据，会互相等死。
static func warm_up() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".res"):
			_surface_arrays(file.trim_suffix(".res"))


static func _surface_arrays(title: String) -> Array:
	if not _surfaces.has(title):
		var source := mesh(title)
		_surfaces[title] = range(source.get_surface_count()).map(source.surface_get_arrays)
	return _surfaces[title]


## 按原来的大小放进部分列表，at 是模型原点的位置。
static func part(title: String, tint := Color.WHITE, at := Vector3.ZERO) -> Array:
	var box := mesh(title).get_aabb()
	return [box.get_center() + at, box.size, tint, title]


## 把模型拉伸到 size 那么大，中心放在 pose，漆成 tint。
static func append(title: String, buffers: Array[MeshBuffer], pose: Transform3D, size: Vector3, tint: Color) -> void:
	var source := mesh(title)
	var box := source.get_aabb()
	var fit := pose * Transform3D(Basis.from_scale(size / box.size), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -box.get_center())
	var slope := Transform3D(fit.basis.inverse().transposed(), Vector3.ZERO)
	var surfaces := _surface_arrays(title)
	for i in source.get_surface_count():
		var arrays: Array = surfaces[i]
		var into := buffers[Shapes.LOOKS.find(source.surface_get_name(i))]
		var first := into.points.size()
		into.points.append_array(fit * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		into.normals.append_array(slope * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		# 叶子的透明度存的是风吹动的幅度，不是要不要上漆。
		into.colors.append_array(arrays[Mesh.ARRAY_COLOR] if source.surface_get_name(i) == "leaf" else _tinted(arrays[Mesh.ARRAY_COLOR], tint))
		into.marks.append_array(arrays[Mesh.ARRAY_TEX_UV])
		into.rims.append_array(arrays[Mesh.ARRAY_TEX_UV2])
		into.paint.append_array(arrays[Mesh.ARRAY_CUSTOM0])
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var start := into.indices.size()
		into.indices.resize(start + corners.size())
		for j in corners.size():
			into.indices[start + j] = first + corners[j]


static func _tinted(colors: PackedColorArray, tint: Color) -> PackedColorArray:
	var result := colors.duplicate()
	for i in result.size():
		if result[i].a < 0.5:
			result[i] = tint
	return result

