class_name Wagons
extends Node3D
## 挂在车后面的车厢：拖斗和能住人的车厢。挂在 Car 下面，但用世界坐标，自己不跟着车转，
## 位置全由车走过的路算出来，见 Trail。每节里面怎么布置由 Car 搭，这里只管外壳、位置和挡路。

## 站在车钩边上多近能挂能卸；重新挂上时，车钩离拖杆最多差多远。
const _HOOK_REACH := 2.3
const _CATCH := 4.0
## 车钩在车尾后面多远。
const _HOOK_OUT := 0.15
## 拐弯时车厢会切一点角，碰撞盒比外形每边小这么多。
const _MARGIN := 0.28

@export var car: Car

var state: GameState
## 每节车厢的外壳，次序从前往后。
var bodies: Array[StaticBody3D] = []

var _ids: Array[String] = []
var _shape := BoxShape3D.new()


func _init() -> void:
	top_level = true


func is_hitched() -> bool:
	return not bodies.is_empty() and state != null and state.build.hitched


## 改造或者读档以后重新做外壳。
func rebuild(build: CarBuild) -> void:
	for body in bodies:
		body.free()
	bodies.clear()
	_ids = build.wagons()
	for id in _ids:
		var body := StaticBody3D.new()
		body.name = "Wagon%d" % (bodies.size() + 1)
		add_child(body)
		var box := Catalog.wagon_box(id)
		Shapes.add_blocker(body, box.get_center(), box.size)
		Shapes.add_mesh(body, Shapes.merge(shell_parts(id, build)))
		bodies.append(body)
	arrange()


## 摆到该在的地方：挂着的跟着车，卸下的留在原地。
func arrange() -> void:
	if bodies.is_empty() or state == null:
		return
	var poses := _towed_poses(car.transform)
	if not state.build.hitched:
		for i in mini(poses.size(), state.wagons_at.size()):
			poses[i] = state.wagons_at[i]
	for i in bodies.size():
		bodies[i].transform = poses[i]


func _towed_poses(pose: Transform3D) -> Array[Transform3D]:
	var sizes: Array[Vector2] = []
	for id in _ids:
		sizes.append(Vector2(Catalog.WAGONS[id]["hook"], Catalog.WAGONS[id]["tail"]))
	return state.trail.place(pose, car.outer_back() + _HOOK_OUT, sizes)


# ---- 跟着车走 ----

## 车往前开到了新位置。
func follow() -> void:
	state.trail.extend(car.transform)
	if is_hitched():
		arrange()


## 车没挂东西，自己倒车。
func back_free() -> void:
	state.trail.trim(car.transform)


## 退回去 distance 米后，车会在哪儿。会撞墙就返回 null，什么都不动。
func retrace(distance: float) -> Variant:
	var kept := state.trail.poses.duplicate()
	var pose := state.trail.retrace(car.transform, distance)
	var last := _towed_poses(pose)[-1]
	if state.trail.is_guess(last.origin) and not blocks_at(_ids.size() - 1, last).is_empty():
		state.trail.poses = kept
		return null
	return pose


## 第几节放在这里会碰到什么，返回 [碰撞体, 第几个形状]。车自己和别的车厢不算。
func blocks_at(index: int, pose: Transform3D) -> Array:
	var box := Catalog.wagon_box(_ids[index])
	_shape.size = Vector3(box.size.x - _MARGIN * 2.0, 0.9, box.size.z - _MARGIN * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.exclude = car.rids()
	query.transform = pose.translated_local(Vector3(0, 0.85, box.get_center().z))
	var result: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		result.append([hit["collider"], hit["shape"]])
	return result


# ---- 位置 ----

## 每一节是 [姿势, 外框]，世界坐标。only_towed 为真时卸在路边的不算。
func blocks(only_towed := false) -> Array:
	var result: Array = []
	if only_towed and not is_hitched():
		return result
	for i in bodies.size():
		result.append([bodies[i].transform, Catalog.wagon_box(_ids[i])])
	return result


func rids() -> Array[RID]:
	var result: Array[RID] = []
	for body in bodies:
		result.append(body.get_rid())
	return result


## 整串有多长，镜头按它往后退。
func length() -> float:
	var total := 0.0
	for id in _ids if is_hitched() else []:
		total += Catalog.WAGONS[id]["hook"] + Catalog.WAGONS[id]["tail"]
	return total


## 第几节能住人的车厢的门口，世界坐标。
func door(index: int) -> Vector3:
	var box := Catalog.wagon_box(_ids[index])
	return bodies[index].transform * Vector3(box.end.x + 0.75, 0.05, _DOOR)


const _DOOR := -0.7


## 站在这里能进第几节车厢，没有返回 -1。
func door_near(point: Vector3) -> int:
	for i in bodies.size():
		if Catalog.WAGONS[_ids[i]].has("rows") and _flat(door(i), point) < 1.3:
			return i
	return -1


# ---- 挂上和卸下 ----

## 车钩的位置，世界坐标。卸下以后是第一节的拖杆头。
func hook_point() -> Vector3:
	return car.transform * Vector3(0, 0, car.outer_back() + _HOOK_OUT) if state.build.hitched \
		else bodies[0].transform * Vector3(0, 0, -Catalog.WAGONS[_ids[0]]["hook"])


func near_hook(point: Vector3) -> bool:
	return not bodies.is_empty() and _flat(hook_point(), point) < _HOOK_REACH


## 现在为什么挂不上，能挂返回空。
func hitch_problem() -> String:
	var gap := _flat(hook_point(), car.transform * Vector3(0, 0, car.outer_back() + _HOOK_OUT))
	return "" if gap < _CATCH else "把车尾倒到车厢前面 %d 米以内" % int(_CATCH)


func unhitch() -> void:
	state.wagons_at.clear()
	for body in bodies:
		state.wagons_at.append(body.transform)
	state.build.hitched = false


## 重新挂上：从车到车厢直着连一条路，以后照旧沿着走。
func hitch() -> void:
	state.build.hitched = true
	state.wagons_at.clear()
	arrange()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---- 外形 ----

## 一节车厢的全部零件，坐标见 Catalog.WAGONS。美术的模型到了以后换掉这里。
static func shell_parts(id: String, build: CarBuild) -> Array:
	var info := Catalog.WAGONS[id]
	var box := Catalog.wagon_box(id)
	var half: float = info["half"]
	var middle := box.get_center().z
	var plated := build.levels["trailer"] >= 4
	var parts: Array = [
		[Vector3(0, 0.42, middle), Vector3(half * 2 - 0.2, 0.16, box.size.z - 0.1), Shapes.DARK_STEEL],
		# 三角拖杆和钩子。
		[Vector3(0, 0.40, (info["front"] - info["hook"]) * 0.5), Vector3(0.14, 0.12, info["front"] + info["hook"]), Shapes.STEEL],
		[Vector3(0, 0.40, -info["hook"]), Vector3(0.22, 0.20, 0.22), Shapes.YELLOW, Shapes.BALL]]
	for side: float in [-1.0, 1.0]:
		parts.append([Vector3(side * (half - 0.08), 0.38, 0), Vector3(0.28, 0.76, 0.76), Color.WHITE, "wheel", Vector3(0, 0.0 if side > 0.0 else 180.0, 0)])
		parts.append([Vector3(side * half * 0.8, 0.62, box.end.z + 0.03), Vector3(0.16, 0.14, 0.06), Shapes.BAD_GLOW])
	if id == "cart":
		parts.append([Vector3(0, 0.55, middle), Vector3(half * 2, 0.08, box.size.z), Shapes.WOOD])
		for side: float in [-1.0, 1.0]:
			parts.append([Vector3(side * (half - 0.03), 0.80, middle), Vector3(0.06, 0.46, box.size.z), Shapes.WOOD.darkened(0.08)])
		for z: float in [box.position.z + 0.03, box.end.z - 0.03]:
			parts.append([Vector3(0, 0.80, z), Vector3(half * 2, 0.46, 0.06), Shapes.DARK_WOOD])
		for i in 5:
			parts.append([Vector3((i % 2 - 0.5) * 0.7, 0.78 + i % 3 * 0.08, box.position.z + 0.4 + i * 0.4), Vector3(0.52, 0.40, 0.46), [Shapes.RUST, Shapes.CLOTH, Shapes.STEEL][i % 3], Shapes.BOX, Vector3(0, i * 23, 0)])
		return parts
	var paint: Color = Shapes.DARK_STEEL if plated else Catalog.PAINTS[build.paint]["color"].lerp(Shapes.CREAM, 0.35)
	var top: float = info["height"]
	parts.append([Vector3(0, (0.5 + top) * 0.5, middle), Vector3(half * 2, top - 0.5, box.size.z), paint, Shapes.ROUND])
	parts.append([Vector3(0, top - 0.02, middle), Vector3(half * 2 + 0.10, 0.10, box.size.z + 0.10), Shapes.DARK_STEEL])
	parts.append([Vector3(0, 0.95, middle), Vector3(half * 2 + 0.04, 0.14, box.size.z + 0.04), Shapes.RUST])
	# 右边的门、踏板和雨棚。
	parts.append([Vector3(half + 0.02, 1.42, _DOOR), Vector3(0.06, 1.78, 0.78), Shapes.DARK_WOOD])
	parts.append([Vector3(half + 0.06, 1.40, _DOOR + 0.28), Vector3(0.05, 0.05, 0.12), Shapes.YELLOW])
	parts.append([Vector3(half + 0.05, 1.86, _DOOR), Vector3(0.04, 0.42, 0.44), Shapes.GLASS])
	parts.append([Vector3(half + 0.20, 0.36, _DOOR), Vector3(0.36, 0.06, 0.70), Shapes.STEEL])
	parts.append([Vector3(half + 0.22, 2.40, _DOOR), Vector3(0.50, 0.05, 0.96), Shapes.CLOTH, Shapes.BOX, Vector3(0, 0, -14)])
	for window: Array in [[1.0, 0.95], [-1.0, -0.65], [-1.0, 0.85]]:
		parts.append([Vector3(window[0] * (half + 0.02), 1.72, window[1]), Vector3(0.06, 0.66, 0.80), Shapes.DARK_STEEL])
		parts.append([Vector3(window[0] * (half + 0.05), 1.72, window[1]), Vector3(0.04, 0.54, 0.68), Shapes.GLASS])
	if plated:
		for side: float in [-1.0, 1.0]:
			for i in 4:
				parts.append([Vector3(side * (half + 0.04), 0.78, box.position.z + 0.45 + i * 0.83), Vector3(0.06, 0.62, 0.76), Shapes.STEEL])
	return parts
