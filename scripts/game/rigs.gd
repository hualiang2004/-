class_name Rigs
extends RefCounted
## 营地里自己干活的大机器：锯木架和钻机。规则见 Factory，摆在哪儿见 CampPlan，外形见 PartModels。
## 原点在底座中心的地上。

## 每件多大，拿来挡路。
const SIZES: Dictionary[String, Vector3] = {"sawmill": Vector3(0.9, 1.2, 1.5), "drill": Vector3(1.0, 1.8, 0.9)}


## 整台，停着的样子，给图标和蓝光预览。
static func parts(id: String) -> Array:
	var part := PartModels.MOVING[id]
	return PartModels.FACILITIES[id] + Shapes.posed(part["parts"], Transform3D(Basis.IDENTITY, part["at"]))


## 摆出来的一台，会动的那块叫 Moving。
static func make(id: String) -> Node3D:
	var model := Shapes.model(PartModels.FACILITIES[id])
	var part := Shapes.model(PartModels.MOVING[id]["parts"])
	part.name = "Moving"
	part.position = PartModels.MOVING[id]["at"]
	model.add_child(part)
	return model


## 干活时动起来。
static func turn(model: Node3D, id: String, pace: float, time: float, delta: float) -> void:
	var info := PartModels.MOVING[id]
	var part: Node3D = model.get_node("Moving")
	part.rotate_object_local(info["axis"], delta * 9.0 * pace)
	if info.has("bob"):
		part.position.y = info["at"].y + sin(time * 3.0 * pace) * float(info["bob"])
