extends SceneTree
## 把 tools/art/people.py 捏好的人转成带骨骼权重的网格，连同贴图和 moves.py 的动作存到 assets/people：
## godot --headless --path . --script res://tools/bake_people.gd -- <people.py 和 moves.py 的输出文件夹>
## 贴图第一次放进来以后要再导入一次工程。

const _TO := "res://assets/people"


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_TO)
	for file in DirAccess.get_files_at(folder):
		if file.begins_with("moves"):
			_bake_moves(folder.path_join(file))
		elif file.get_extension() == "json":
			_bake(folder, file.get_basename())
	quit()


func _bake(folder: String, title: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(title + ".json")))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(data["p"])
	arrays[Mesh.ARRAY_NORMAL] = _vectors(data["n"])
	var tangents := PackedFloat32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var uvs := PackedVector2Array()
	for i in data["p"].size():
		tangents.append_array(data["t"][i])
		bones.append_array(data["b"][i])
		weights.append_array(data["w"][i])
		uvs.append(Vector2(data["uv"][i][0], data["uv"][i][1]))
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data["i"])
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, title)
	mesh.generate_lods(25.0, 60.0, [])
	var result := mesh.get_mesh()
	# 骨头的名字、上一级和关节位置跟着网格走。
	result.set_meta("bones", data["bones"])
	# 主角穿防具、首领破损时要换下几块，记住每块是哪些三角。
	if title in ["hero", "zombie_hero"] or title in ActorModel.BOSSES:
		var lumps := {}
		for lump: String in data["parts"]:
			lumps[lump] = PackedInt32Array(data["parts"][lump])
		result.set_meta("parts", lumps)
	ResourceSaver.save(result, _TO.path_join(title + ".res"), ResourceSaver.FLAG_COMPRESS)
	# 法线图不用了，着色器按三角面算朝向。
	DirAccess.copy_absolute(folder.path_join(title + ".png"), ProjectSettings.globalize_path(_TO.path_join(title + ".png")))
	print(title, "：", arrays[Mesh.ARRAY_INDEX].size() / 3, " 面，", mesh.get_surface_lod_count(0), " 级远景")


func _bake_moves(path: String) -> void:
	var result := Resource.new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for title: String in data:
		var clip: Dictionary = data[title]
		clip["frames"] = int(clip["frames"])
		clip["turns"] = PackedFloat32Array(clip["turns"])
		clip["hips"] = PackedFloat32Array(clip["hips"])
		result.set_meta(title, clip)
	ResourceSaver.save(result, _TO.path_join(path.get_file().get_basename() + ".res"), ResourceSaver.FLAG_COMPRESS)
	print("动作 ", data.size(), " 个")


static func _vectors(from: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for at: Array in from:
		result.append(Vector3(at[0], at[1], at[2]))
	return result
