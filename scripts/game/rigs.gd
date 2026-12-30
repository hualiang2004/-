class_name Rigs
extends RefCounted
## 营地里自己干活的大机器：锯木架和钻机的外形。规则见 Factory，摆在哪儿见 CampPlan。
## 原点在底座中心的地上。有 home_ 开头的细模型就用细模型，没有就用这里的方块。

## 每件多大，拿来挡路。
const SIZES: Dictionary[String, Vector3] = {"sawmill": Vector3(1.6, 1.0, 0.9), "drill": Vector3(1.0, 1.8, 1.0)}

const _BODIES: Dictionary[String, Array] = {
	"sawmill": [
		[Vector3(0, 0.62, 0), Vector3(1.60, 0.10, 0.62), Shapes.WOOD],
		[Vector3(-0.62, 0.30, 0.24), Vector3(0.10, 0.60, 0.10), Shapes.DARK_WOOD], [Vector3(0.62, 0.30, 0.24), Vector3(0.10, 0.60, 0.10), Shapes.DARK_WOOD],
		[Vector3(-0.62, 0.30, -0.24), Vector3(0.10, 0.60, 0.10), Shapes.DARK_WOOD], [Vector3(0.62, 0.30, -0.24), Vector3(0.10, 0.60, 0.10), Shapes.DARK_WOOD],
		[Vector3(0.30, 0.30, 0), Vector3(0.50, 0.42, 0.40), Shapes.DARK_STEEL],
		[Vector3(-0.30, 0.78, 0.18), Vector3(0.90, 0.22, 0.22), Color(0.51, 0.35, 0.20), Shapes.ROD, Vector3(0, 0, 90)],
		[Vector3(0.58, 0.72, -0.30), Vector3(0.22, 0.12, 0.10), Shapes.YELLOW]],
	"drill": [
		[Vector3(0, 0.08, 0), Vector3(1.00, 0.16, 1.00), Shapes.DARK_STEEL],
		[Vector3(-0.36, 0.95, -0.36), Vector3(0.09, 1.70, 0.09), Shapes.YELLOW], [Vector3(0.36, 0.95, -0.36), Vector3(0.09, 1.70, 0.09), Shapes.YELLOW],
		[Vector3(0, 1.72, -0.18), Vector3(0.86, 0.14, 0.50), Shapes.YELLOW],
		[Vector3(0, 1.40, -0.30), Vector3(0.46, 0.44, 0.30), Shapes.RUST],
		[Vector3(0.36, 0.34, 0.30), Vector3(0.26, 0.36, 0.26), Shapes.RED, Shapes.ROD]],
}
## 会动的那一块：at 装在哪儿    axis 绕着转    bob 上下动多少
const _MOVING: Dictionary[String, Dictionary] = {
	"sawmill": {"at": Vector3(0.18, 0.70, 0), "axis": Vector3.BACK, "parts": [
		[Vector3.ZERO, Vector3(0.56, 0.03, 0.56), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)],
		[Vector3.ZERO, Vector3(0.60, 0.07, 0.02), Shapes.DARK_STEEL], [Vector3.ZERO, Vector3(0.07, 0.60, 0.02), Shapes.DARK_STEEL]]},
	"drill": {"at": Vector3(0, 0.78, 0), "axis": Vector3.UP, "bob": 0.10, "parts": [
		[Vector3.ZERO, Vector3(0.14, 1.30, 0.14), Shapes.STEEL, Shapes.ROD],
		[Vector3(0, 0.20, 0), Vector3(0.24, 0.05, 0.10), Shapes.DARK_STEEL], [Vector3(0, -0.10, 0), Vector3(0.10, 0.05, 0.24), Shapes.DARK_STEEL],
		[Vector3(0, -0.40, 0), Vector3(0.24, 0.05, 0.10), Shapes.DARK_STEEL]]},
}


static func body(id: String) -> Array:
	return [Sculpts.part("home_" + id)] if Sculpts.has("home_" + id) else _BODIES[id]


static func moving(id: String) -> Dictionary:
	return PartModels.MOVING.get(id, _MOVING[id])


## 整台，停着的样子，给图标和蓝光预览。
static func parts(id: String) -> Array:
	var part := moving(id)
	return body(id) + Shapes.posed(part["parts"], Transform3D(Basis.IDENTITY, part["at"]))


## 摆出来的一台，会动的那块叫 Moving。
static func make(id: String) -> Node3D:
	var model := Shapes.model(body(id))
	var part := Shapes.model(moving(id)["parts"])
	part.name = "Moving"
	part.position = moving(id)["at"]
	model.add_child(part)
	return model


## 干活时动起来。
static func turn(model: Node3D, id: String, pace: float, time: float, delta: float) -> void:
	var info := moving(id)
	var part: Node3D = model.get_node("Moving")
	if info.has("axis"):
		part.rotate_object_local(info["axis"], delta * 9.0 * pace)
	if info.has("bob"):
		part.position.y = info["at"].y + sin(time * 3.0 * pace) * float(info["bob"])
