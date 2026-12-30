extends SceneTree
## 把整张地图的高低、水和摆着的东西写成文件，给 paint.py 画地图页的底图用。用法见 paint.sh。

## 两米一个点。
const _GRAIN := 2.0


func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	Landscape.warm_up()
	Ground.warm_up()
	var space := WorldMap.bounds()
	var wide := int(space.size.x / _GRAIN)
	var deep := int(space.size.y / _GRAIN)
	var plans: Array[ZonePlan] = []
	for index in WorldMap.count():
		plans.append(ZonePlan.new(index))
	var ups := PackedFloat32Array()
	var water := PackedFloat32Array()
	for y in deep:
		for x in wide:
			var at := space.position + (Vector2(x, y) + Vector2.ONE * 0.5) * _GRAIN
			ups.append(plans[WorldMap.index_at(Vector3(at.x, 0, at.y))].lift(at))
			water.append(maxf(-20.0, Water.depth(at)))
	_save(out.path_join("height.bin"), ups)
	_save(out.path_join("water.bin"), water)
	var cells := []
	var trees := []
	var roofs := []
	var crops := []
	for plan in plans:
		var bits := []
		for arm: int in WorldMap.WAYS:
			bits.append(1 if WorldMap.arms(plan.index) & arm else 0)
		var there := WorldMap.cell(plan.index) - WorldMap.LOW
		cells.append({"at": [there.x, there.y], "land": WorldMap.land(plan.index), "arms": bits, "paved": WorldMap.is_paved(plan.index)})
		for spot in plan.spots:
			if spot.prop in ["pine", "tree", "bush"] and not spot.indoor:
				trees.append([spot.prop, spot.position.x, spot.position.z])
		for roof in plan.roofs:
			if not roof.near:
				roofs.append(_corners(roof.pose, roof.box))
		for facade in plan.facades:
			roofs.append(_corners(Transform3D.IDENTITY, facade.box))
		for crop in plan.crops:
			crops.append([crop.position.x, crop.position.y, crop.end.x, crop.end.y])
	var lands := {}
	for id in Lands.ALL:
		var land := Lands.ALL[id]
		lands[id] = {"dirt": land["dirt"], "turf": land["turf"], "lush": land["lush"]}
	var file := FileAccess.open(out.path_join("map.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"corner": [space.position.x, space.position.y], "size": [space.size.x, space.size.y], "grain": _GRAIN,
		"columns": WorldMap.SPREAD.x, "rows": WorldMap.SPREAD.y, "cell": [WorldMap.CELL.x, WorldMap.CELL.y], "bend": WorldMap.BEND,
		"ridge": WorldMap._RIDGE.map(func(at: Vector2i) -> Array: return [at.x - WorldMap.LOW.x, at.y - WorldMap.LOW.y]), "tunnel": [WorldMap.TUNNEL.x - WorldMap.LOW.x, WorldMap.TUNNEL.y - WorldMap.LOW.y],
		"cells": cells, "lands": lands, "trees": trees, "roofs": roofs, "crops": crops}))
	print("写好了：%d 棵树，%d 间房子" % [trees.size(), roofs.size()])
	quit()


static func _corners(pose: Transform3D, box: AABB) -> Array:
	var result := []
	for at: Vector3 in [box.position, Vector3(box.end.x, 0, box.position.z), box.end, Vector3(box.position.x, 0, box.end.z)]:
		var there := pose * Vector3(at.x, 0, at.z)
		result.append([there.x, there.z])
	return result


static func _save(path: String, values: PackedFloat32Array) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(values.to_byte_array())
