extends "res://tests/test_case.gd"
## 美术资源：该有外形的都有外形，图标集没过期，模型没超面数。归美术专员。

## 一个模型最多多少三角面。整车、整棵树这类大件也不该超过，手机画不动。
const _MAX_TRIANGLES := 4500


func run() -> void:
	_test_shapes()
	_test_icons()
	_test_budget()
	_test_people()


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


## 每种丧尸和每个人都有自己的模型和动作，面数不超。
func _test_people() -> void:
	var problems: Array[String] = []
	for kind in Foes.ALL:
		if not ActorModel.LOOKS.has(kind):
			problems.append("丧尸没有样子 " + kind)
	var moves: Resource = load("res://assets/people/moves.res")
	for look in ActorModel.LOOKS:
		var info: Dictionary = ActorModel.LOOKS[look]
		for title: String in info["models"]:
			var mesh := load("res://assets/people/%s.res" % title) as ArrayMesh
			if mesh == null:
				problems.append("人物读不出来 " + title)
			elif mesh.surface_get_array_index_len(0) / 3 > _MAX_TRIANGLES:
				problems.append("%s 有 %d 个三角面" % [title, mesh.surface_get_array_index_len(0) / 3])
		for key: String in ["walk", "claws", "hits", "falls"]:
			for title: String in info.get(key, []):
				if not moves.has_meta(title):
					problems.append("%s 缺动作 %s" % [look, title])
	_check(problems.is_empty(), "人物的模型和动作都齐全：%s" % [problems])
	# 挥一下、挨打、换样子、倒下，都不能出错。
	for look in ActorModel.LOOKS:
		var actor := ActorModel.new(look)
		tree.root.add_child(actor)
		actor.swing(0.8)
		actor.flinch()
		for i in 12:
			actor.animate(0.05, i * 0.4)
		actor.fall_down()
		actor.free()
	_check(true, "每个角色都能动")
