extends SceneTree
## 把每个图标用到的部分写成 json，给 tools/art/icon_paint.py 用 Blender 精细渲染。
## godot --headless --path . --script res://tools/art/icon_export.gd -- 输出.json

func _initialize() -> void:
	var all := {}
	for key in Icons.order():
		all[key] = {"view": _view(key), "parts": _gear(key) if key.begins_with("armor:") else Icons.parts_of(key).map(_part)}
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify({"order": Icons.order(), "icons": all}))
	print("导出 %d 个" % all.size())
	quit()


## 从哪边看。部件沿 +Z 伸出，从侧面看；设施正面朝 +X；其余从斜前方看。
func _view(key: String) -> Array:
	var turn := Vector3(-0.42, 0.62, 0)
	match key.get_slice(":", 0):
		"part": turn = Vector3(-0.55, 0.95, 0)
		"facility": turn = Vector3(-0.40, 1.05, 0)
		"gem": turn = Vector3(-0.30, 0.35, 0)
		"plan": turn = Vector3(-0.16, PI * 0.5 - 0.30, 0)
		"armor": turn = Vector3(-0.20, PI - 0.55, 0)
		"body", "car", "wagon": turn = Vector3(-0.32, PI - 0.75, 0)
	return _turn(Basis.from_euler(turn))


func _part(part: Array) -> Dictionary:
	var turn := Basis.IDENTITY
	if part.size() > 4:
		turn = part[4] if part[4] is Basis else Basis.from_euler(part[4] * (PI / 180.0))
	if Shapes.part_is_sculpt(part):
		var into: Array[MeshBuffer] = []
		for look in Shapes.LOOKS:
			into.append(MeshBuffer.new())
		Sculpts.append(part[3], into, Transform3D(turn, part[0]), part[1], part[2])
		return {"sculpt": part[3], "looks": range(into.size()).map(func(i: int) -> Dictionary: return _mesh(Shapes.LOOKS[i], into[i].arrays()))}
	var shape: int = part[3] if part.size() > 3 else Shapes.BOX
	var kind := Shapes.kind_of(part[2])
	if shape == Shapes.BOX and kind == Shapes.Kind.CLOTH and part[1][part[1].min_axis_index()] > 0.05:
		shape = Shapes.SOFT
	return {"at": _list(part[0]), "size": _list(part[1]), "color": _tone(part[2]), "shape": shape, "turn": _turn(turn),
		"kind": kind, "glow": Shapes.is_glowing(part[2])}


func _gear(key: String) -> Array:
	var id := "gear_" + key.get_slice(":", 1)
	var piece := ActorModel.gear_mesh(key.get_slice(":", 1))
	var looks := []
	for i in piece.mesh.get_surface_count():
		looks.append(_mesh(id, piece.mesh.surface_get_arrays(i)))
	piece.free()
	return [{"sculpt": id, "looks": looks}]


func _mesh(look: String, arrays: Array) -> Dictionary:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var flat := func(list: PackedVector3Array) -> Array: return Array(list.to_byte_array().to_float32_array())
	if points.is_empty():
		return {"look": look, "points": []}
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tones := []
	if arrays[Mesh.ARRAY_COLOR] != null:
		tones = Array((arrays[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array().to_float32_array())
	var paint := []
	if arrays[Mesh.ARRAY_CUSTOM0] != null:
		paint = Array(arrays[Mesh.ARRAY_CUSTOM0] as PackedByteArray)
	return {"look": look, "points": flat.call(points), "normals": flat.call(arrays[Mesh.ARRAY_NORMAL]),
		"uv": Array(uv.to_byte_array().to_float32_array()), "colors": tones, "paint": paint, "corners": Array(arrays[Mesh.ARRAY_INDEX])}


func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _tone(c: Color) -> Array:
	return [c.r, c.g, c.b]


## 一行一行地写。
func _turn(b: Basis) -> Array:
	return [b.x.x, b.y.x, b.z.x, b.x.y, b.y.y, b.z.y, b.x.z, b.y.z, b.z.z]
