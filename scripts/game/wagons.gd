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

var world: World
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
	var poses := _towed_poses(Footing.flat(car.transform))
	if not state.build.hitched:
		for i in mini(poses.size(), state.wagons_at.size()):
			poses[i] = state.wagons_at[i]
	for i in bodies.size():
		bodies[i].transform = _settled(i, poses[i])


## 第几节停在这里，跟着地面抬高、歪着。
func _settled(index: int, pose: Transform3D) -> Transform3D:
	return Footing.settle(pose, Catalog.wagon_box(_ids[index]), car.height)


## 离这一点最近的是第几节，车头更近就返回 -1。
func nearest(point: Vector3) -> int:
	var best := -1
	var away := _flat(car.position, point)
	for i in bodies.size():
		if _flat(bodies[i].position, point) < away:
			best = i
			away = _flat(bodies[i].position, point)
	return best


func _towed_poses(pose: Transform3D) -> Array[Transform3D]:
	var sizes: Array[Vector2] = []
	for id in _ids:
		sizes.append(Vector2(Catalog.WAGONS[id]["hook"], Catalog.WAGONS[id]["tail"]))
	return state.trail.place(pose, car.outer_back() + _HOOK_OUT, sizes)


# ---- 跟着车走 ----

## 车往前开到了新位置。
func follow() -> void:
	state.trail.extend(Footing.flat(car.transform))
	if is_hitched():
		arrange()


## 车没挂东西，自己倒车。
func back_free() -> void:
	state.trail.trim(Footing.flat(car.transform))


## 退回去 distance 米后，车会在哪儿。会撞墙就返回 null，什么都不动。
func retrace(distance: float) -> Variant:
	var kept := state.trail.poses.duplicate()
	var pose := state.trail.retrace(Footing.flat(car.transform), distance)
	var last := _towed_poses(pose)[-1]
	if state.trail.is_guess(last.origin) and not blocks_at(_ids.size() - 1, last).is_empty():
		state.trail.poses = kept
		return null
	return pose


## 第几节放在这里会碰到什么，返回 [碰撞体, 第几个形状]。车自己、别的车厢和脚下的地不算。
func blocks_at(index: int, pose: Transform3D) -> Array:
	var box := Catalog.wagon_box(_ids[index])
	_shape.size = Vector3(box.size.x - _MARGIN * 2.0, 0.9, box.size.z - _MARGIN * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.exclude = car.rids()
	query.transform = _settled(index, pose).translated_local(Vector3(0, 0.85, box.get_center().z))
	var result: Array = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		if world.spot_of_shape(hit["collider"], hit["shape"]) != World.GROUND:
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
	return bodies[index].transform * Vector3(0, 0.05, box.end.z + 0.75)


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

## 一节车厢的模型，原点在两轮之间的地面上。装了东西的拖斗堆着货，钢板车厢外面套一层板。
static func shell_parts(id: String, build: CarBuild) -> Array:
	if id == "cart":
		var parts := [Sculpts.part("tow_cart")]
		if build.materials.values().any(func(count: int) -> bool: return count >= 20):
			parts.append(Sculpts.part("tow_load"))
		return parts
	var shell := [Sculpts.part("tow_cabin", Catalog.PAINTS[build.paint]["color"])]
	if build.levels["trailer"] >= 4:
		shell.append(Sculpts.part("tow_armor"))
	return shell
