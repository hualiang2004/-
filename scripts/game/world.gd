class_name World
extends Node3D
## 当前可步行的区域。同一时刻只存在一个，在黑屏时整体替换。
## 平面图来自 ZonePlan；这里负责摆出模型、碰撞，以及拆掉以后清理干净。

const REACH := 1.5
const LANDMARK_REACH := 2.2

const _SHOW_DISTANCE := 62.0
const _TALL_DISTANCE := 95.0

## 任务地点的样子和按钮文字。look 表示站着一个人。
const LANDMARKS: Dictionary[String, Dictionary] = {
	"sample": {"action": "取出样本", "parts": [
		[Vector3(0, 0.55, 0), Vector3(0.90, 1.10, 0.70), Shapes.WHITE],
		[Vector3(0, 1.15, 0), Vector3(0.96, 0.10, 0.76), Shapes.STEEL],
		[Vector3(0, 1.32, 0), Vector3(0.18, 0.26, 0.18), Shapes.GOOD_GLOW, Shapes.ROD],
		[Vector3(0, 0.60, 0.36), Vector3(0.50, 0.50, 0.02), Shapes.BLUE_GLOW]]},
	"filter": {"action": "拆下滤芯", "parts": [
		[Vector3(0, 0.70, 0), Vector3(1.10, 1.40, 0.90), Shapes.BLUE],
		[Vector3(-0.30, 1.60, 0), Vector3(0.30, 0.60, 0.30), Shapes.WHITE, Shapes.ROD],
		[Vector3(0.30, 1.60, 0), Vector3(0.30, 0.60, 0.30), Shapes.BLUE_GLOW, Shapes.ROD],
		[Vector3(0, 0.80, 0.46), Vector3(0.60, 0.30, 0.02), Shapes.WHITE]]},
	"synth": {"action": "启动合成机", "parts": [
		[Vector3(0, 0.30, 0), Vector3(2.60, 0.60, 1.60), Shapes.DARK_STEEL],
		[Vector3(0, 1.50, 0), Vector3(1.10, 1.90, 1.10), Shapes.BLUE_GLOW, Shapes.ROD],
		[Vector3(0, 2.55, 0), Vector3(1.40, 0.24, 1.40), Shapes.WHITE, Shapes.ROD],
		[Vector3(-1.00, 1.00, 0.30), Vector3(0.40, 0.90, 0.60), Shapes.WHITE],
		[Vector3(1.00, 1.00, 0.30), Vector3(0.40, 0.90, 0.60), Shapes.WHITE],
		[Vector3(1.00, 1.20, 0.61), Vector3(0.26, 0.20, 0.02), Shapes.GOOD_GLOW]]},
	"lin": {"action": "和林婶说话", "look": "lin"},
	"can": {"action": "和阿灿说话", "look": "can"},
}

var plan: ZonePlan
var grid: WalkGrid

var _body: StaticBody3D
var _state: GameState
var _models: Dictionary[int, MeshInstance3D] = {}
var _colliders: Dictionary[int, CollisionShape3D] = {}
var _landmarks: Dictionary[String, Node3D] = {}
var _highlighted := -1
## 车停着时挡住的格子，开走时要还回去。
var _parked: Array = []


func unload() -> void:
	_parked.clear()
	_models.clear()
	_colliders.clear()
	_landmarks.clear()
	_highlighted = -1
	plan = null
	if _body != null:
		_body.free()
		_body = null


func load_zone(index: int, state: GameState) -> void:
	unload()
	_state = state
	plan = ZonePlan.new(index)
	grid = WalkGrid.new()
	_body = StaticBody3D.new()
	_body.name = "Ground"
	add_child(_body)

	var ground: Color = ZonePlan.ZONES[index]["ground"]
	Shapes.add_blocker(_body, Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	Shapes.add_cube(_body, Vector3(0, -0.5, 0), Vector3(420, 1, 420), ground)
	for side: float in [-1.0, 1.0]:
		Shapes.add_blocker(_body, Vector3(side * ZonePlan.HALF_X, 5, 0), Vector3(1, 12, ZonePlan.HALF_Z * 2))
		Shapes.add_blocker(_body, Vector3(0, 5, side * ZonePlan.HALF_Z), Vector3(ZonePlan.HALF_X * 2, 12, 1))
	_add_scenery(ground)
	for spot in plan.spots:
		if not state.taken[index].has(spot.id):
			_add_spot(spot)
	refresh_landmarks()


## 最近的、还没拆的东西；够不着返回 -1。
## toward 是面朝的方向，差不多近时选面前的；current 是正在拆的，还够得着就不换。
func nearest_spot(from: Vector3, toward := Vector3.ZERO, current := -1) -> int:
	var best := -1
	var best_score := INF
	var at := Vector2(from.x, from.z)
	for id in _models:
		var spot := plan.spots[id]
		if absf(spot.position.x - from.x) > 5.0 or absf(spot.position.z - from.z) > 5.0:
			continue
		var area := spot.area()
		var distance := at.distance_to(at.clamp(area.position, area.end))
		if distance >= REACH:
			continue
		if id == current:
			return id
		var score := distance - toward.dot((spot.position - from).normalized()) * 0.6
		if score < best_score:
			best_score = score
			best = id
	return best


## 要拆的那一件罩上蓝光。
func highlight(id: int) -> void:
	if id == _highlighted:
		return
	if _models.has(_highlighted):
		_models[_highlighted].material_overlay = null
	_highlighted = id
	if _models.has(id):
		_models[id].material_overlay = Shapes.hologram()


## 拆的时候晃一晃，amount 为 0 时摆正。
func shake_spot(id: int, amount: float) -> void:
	if _models.has(id):
		var spot := plan.spots[id]
		_models[id].position = spot.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * amount


func remove_spot(id: int) -> void:
	_state.taken[plan.index][id] = true
	if not _models.has(id):
		return
	_models[id].queue_free()
	_models.erase(id)
	if _colliders.has(id):
		_colliders[id].queue_free()
		_colliders.erase(id)
		grid.block(plan.spots[id].area(), -1)


## 车停到新位置，丧尸会绕着它走。box 是车身外框。
func park_car(pose: Transform3D, box: AABB) -> void:
	lift_car()
	_parked = [pose, box]
	grid.block_box(pose, box, 1)


func lift_car() -> void:
	if not _parked.is_empty():
		grid.block_box(_parked[0], _parked[1], -1)
		_parked.clear()


## 物理形状属于哪一件东西，墙和地面返回 -1。
func spot_of_shape(shape: int) -> int:
	var node: Node = _body.shape_owner_get_owner(_body.shape_find_owner(shape))
	return node.get_meta("spot", -1)


## 不挡路的小东西里，哪些被车身盖住了。
func soft_spots_under(pose: Transform3D, box: AABB) -> Array[int]:
	var inverse := pose.affine_inverse()
	var result: Array[int] = []
	for id in _models:
		if _colliders.has(id):
			continue
		var local := inverse * plan.spots[id].position
		if local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z:
			result.append(id)
	return result


## 过了一夜，把重新出现的东西摆回来；压在车底下的先不摆。
func refresh_spots(car_area: Rect2) -> void:
	for spot in plan.spots:
		if not _models.has(spot.id) and not _state.taken[plan.index].has(spot.id):
			if car_area.intersects(spot.area()):
				_state.taken[plan.index][spot.id] = true
			else:
				_add_spot(spot)


func spots_left() -> int:
	return _models.size()


## 身边能互动的任务地点，没有返回空。
func nearest_landmark(from: Vector3) -> String:
	for id in _landmarks:
		if _landmarks[id].position.distance_to(from) < LANDMARK_REACH + (0.8 if id == "synth" else 0.0):
			return id
	return ""


## 按任务进度决定哪些地点还在。
func refresh_landmarks() -> void:
	if plan == null:
		return
	for id in plan.landmarks:
		var wanted := _landmark_wanted(id)
		if wanted == _landmarks.has(id):
			continue
		if wanted:
			_add_landmark(id)
		else:
			_landmarks[id].queue_free()
			_landmarks.erase(id)


func _landmark_wanted(id: String) -> bool:
	match id:
		"sample":
			return plan.index == 0 and not _state.flags.has("sample")
		"filter":
			return not _state.flags.has("filter")
		"can":
			return not _state.flags.has("can_joined")
	return true


func _add_landmark(id: String) -> void:
	var info := LANDMARKS[id]
	var place := Node3D.new()
	_body.add_child(place)
	place.position = plan.landmarks[id]
	_landmarks[id] = place
	if info.has("look"):
		var person := ActorModel.new(info["look"])
		place.add_child(person)
		person.animate(0.0, 0.0)
	else:
		place.add_child(Shapes.model(info["parts"]))
	# 面朝马路。
	place.rotation.y = PI * 0.5 * (-1.0 if place.position.x > 0.0 else 1.0) + (PI if info.has("look") else 0.0)
	var size := Vector3(0.6, 1.6, 0.6) if info.has("look") else Vector3(1.2, 1.6, 1.2)
	Shapes.add_blocker(_body, place.position + Vector3.UP * 0.8, size)


func _add_spot(spot: ZonePlan.Spot) -> void:
	var info := Props.ALL[spot.prop]
	var model := Shapes.model(info["parts"])
	model.position = spot.position
	model.rotation_degrees.y = spot.yaw
	model.visibility_range_end = _TALL_DISTANCE if Props.bounds(spot.prop).size.y > 2.2 else _SHOW_DISTANCE
	_body.add_child(model)
	_models[spot.id] = model
	if info.get("walk", false):
		return
	var box := Props.bounds(spot.prop)
	# 树冠很大，只有树干挡路。
	if spot.prop == "tree":
		box = AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 2.4, 0.4))
	elif spot.prop in ["lamp_post", "stop_sign"]:
		box = AABB(Vector3(-0.15, 0, -0.15), Vector3(0.3, 2.4, 0.3))
	var turn := Basis(Vector3.UP, deg_to_rad(spot.yaw))
	var collider := Shapes.add_blocker(_body, spot.position + turn * box.get_center(), box.size)
	collider.basis = turn
	collider.set_meta("spot", spot.id)
	_colliders[spot.id] = collider
	grid.block(spot.area(), 1)


## 墙、地板和远景合成几个大网格，一次画完。
func _add_scenery(ground: Color) -> void:
	var walls: Array = []
	for wall in plan.walls:
		walls.append([wall.box.get_center(), wall.box.size, wall.color, Shapes.BOX])
		# 墙脚压一条深色，和地面分得开。
		walls.append([wall.box.get_center() * Vector3(1, 0, 1) + Vector3.UP * 0.08,
			Vector3(wall.box.size.x + 0.05, 0.16, wall.box.size.z + 0.05), wall.color.darkened(0.45), Shapes.SLAB])
		Shapes.add_blocker(_body, wall.box.get_center(), wall.box.size)
		grid.block(Rect2(wall.box.position.x, wall.box.position.z, wall.box.size.x, wall.box.size.z), 1)
	if not walls.is_empty():
		Shapes.add_mesh(_body, Shapes.merge(walls, false))

	var flat: Array = [[Vector3(0, 0.005, 0), Vector3(ZonePlan.ROAD_HALF * 2 - 1, 0.03, 400), Shapes.ASPHALT, Shapes.SLAB]]
	for side: float in [-1.0, 1.0]:
		flat.append([Vector3(side * 5.0, 0.03, 0), Vector3(1.2, 0.10, ZonePlan.HALF_Z * 2), Shapes.CONCRETE, Shapes.SLAB])
		flat.append([Vector3(side * 28.4, 0.004, 0), Vector3(3.4, 0.02, ZonePlan.HALF_Z * 2), ground.darkened(0.18), Shapes.SLAB])
	for i in 24:
		flat.append([Vector3(0, 0.025, -92 + i * 8.0), Vector3(0.18, 0.02, 3.2), Shapes.LINE, Shapes.SLAB])
	for block in plan.decor:
		flat.append([block.box.get_center(), block.box.size, block.color, Shapes.CONE if block.cone else (Shapes.SLAB if block.box.size.y < 0.1 else Shapes.BOX)])
	_add_details(flat, ground)
	Shapes.add_mesh(_body, Shapes.merge(flat, false)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## 草丛、裂缝和天边的楼影，只是好看。
func _add_details(parts: Array, ground: Color) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 900 + plan.index
	for i in 150:
		var at := Vector2(random.randf_range(-52, 52), random.randf_range(-70, 70))
		if absf(at.x) < 5.8:
			parts.append([Vector3(at.x * 0.8, 0.022, at.y), Vector3(random.randf_range(0.3, 1.6), 0.02, random.randf_range(0.2, 0.9)),
				Shapes.ASPHALT.darkened(0.25), Shapes.SLAB])
		elif i % 3 == 0:
			for j in 3:
				parts.append([Vector3(at.x + j * 0.12, 0.14, at.y + j % 2 * 0.1), Vector3(0.10, 0.36, 0.10),
					Shapes.GRASS.darkened(0.1 * j), Shapes.CONE, Vector3(random.randf_range(-18, 18), 0, random.randf_range(-18, 18))])
		else:
			parts.append([Vector3(at.x, 0.006, at.y), Vector3(random.randf_range(0.8, 3.0), 0.02, random.randf_range(0.8, 2.4)),
				ground.darkened(random.randf_range(0.05, 0.14)), Shapes.SLAB])
	for i in 26:
		var angle := TAU * i / 26.0
		var far := random.randf_range(88, 118)
		var tall := random.randf_range(8, 30) if plan.index != 1 else random.randf_range(3, 9)
		parts.append([Vector3(cos(angle) * far, tall * 0.5, sin(angle) * far),
			Vector3(random.randf_range(9, 18), tall, random.randf_range(9, 18)), Shapes.CONCRETE.darkened(0.2), Shapes.SLAB])
