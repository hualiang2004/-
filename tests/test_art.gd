extends "res://tests/test_case.gd"
## 美术资源：该有外形的都有外形，图标集没过期，模型没超面数。归美术专员。

## 一个模型最多多少三角面。整车、整棵树这类大件也不该超过，手机画不动。
const _MAX_TRIANGLES := 4500


func run() -> void:
	_test_shapes()
	_test_icons()
	_test_budget()


func _test_shapes() -> void:
	var problems: Array[String] = []
	for id in Catalog.MOUNTS:
		if PartModels.mount_parts(id).is_empty():
			problems.append("挂件没有外形 " + id)
	for id in Catalog.FACILITIES:
		if not PartModels.FACILITIES.has(id):
			problems.append("设施没有外形 " + id)
	_check(problems.is_empty(), "清单里的东西都有外形：%s" % [problems])


## 图标按 Icons.order() 的顺序排在一张大图里，多一件少一件后面的就全错位。
func _test_icons() -> void:
	var drawn := FileAccess.get_file_as_string(Icons.DRAWN).split("\n", false)
	var wanted := PackedStringArray(Icons.order())
	var missing := Array(wanted).filter(func(id: String) -> bool: return not id in drawn)
	var sheet: Texture2D = load(Icons.SHEET)
	_check(drawn == wanted and sheet.get_height() == Icons.rows() * Icons.SIZE,
		"图标集和清单对得上，对不上要重新运行 tools/render_icons.gd。没画的：%s" % [missing])


func _test_budget() -> void:
	var heaviest := 0
	var count := 0
	for file in DirAccess.get_files_at("res://assets/models"):
		var mesh := load("res://assets/models".path_join(file)) as Mesh
		if mesh == null:
			_check(false, "模型读不出来 " + file)
			continue
		var triangles := mesh.get_faces().size() / 3
		count += 1
		heaviest = maxi(heaviest, triangles)
		if triangles > _MAX_TRIANGLES:
			_check(false, "%s 有 %d 个三角面，上限 %d" % [file, triangles, _MAX_TRIANGLES])
	print("模型 %d 个，最重的 %d 个三角面" % [count, heaviest])
	_check(count > 0, "模型读得到")
