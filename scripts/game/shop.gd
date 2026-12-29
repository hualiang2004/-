class_name Shop
extends Node3D
## 修车铺：开局的家。做好的设施由玩家自己选地方摆，见 Homestead 和 Placer；封上门板，夜里丧尸得先砸门。
## 房子本身由 World 摆，这里只管后来添的工作台、床、炉子、门板和料堆。

signal door_broken

## 站在旁边时按钮上的字。fire 不用按，站着就暖和。
const ACTIONS: Dictionary[String, String] = {
	"bench": "看成长", "straw": "躺下睡觉", "furnace": "看工坊", "grinder": "看工坊", "forge": "合成武器",
}
## 模型放大几倍，车里用的搬到屋外显得太小。
const _SCALES: Dictionary[String, float] = {"bench": 1.35, "grinder": 1.6, "furnace": 1.7}
## 站在篝火边每秒回多少生命。
const WARMTH := 1.6
const _REACH := 2.0
const _FIRE_REACH := 3.2
const _DOOR := Vector3(0.24, 2.3, ZonePlan.DOOR_WIDE)
## 每种材料堆成一堆，攒多少多出一块。
const _PILES: Dictionary[String, Dictionary] = {
	"wood": {"at": Vector3(0, 0, -3.0), "each": 6}, "stone": {"at": Vector3(0, 0, -1.0), "each": 6},
	"scrap": {"at": Vector3(0, 0, 1.0), "each": 6}, "steel": {"at": Vector3(0, 0, 3.0), "each": 3},
}
const _PILE_LIMIT := 12
## 屋里的地方，世界坐标的 x 和 z。
const _INSIDE := Rect2(10.4, -12.6, 10.8, 10.2)

@export var world: World

var state: GameState
## 料堆的位置，背包里的东西往这里飞。
var pile := Node3D.new()

var _stations: Dictionary[String, Node3D] = {}
## 每样设施自己的碰撞体。
var _solids: Dictionary[String, CollisionShape3D] = {}
var _body: StaticBody3D
var _door: Node3D
## 开局那张塌了的床，修好以后换掉。
var _broken_bed: Node3D
var _door_solid := false
var _door_shape: CollisionShape3D
var _flames: Node3D
var _piles: Dictionary[String, MeshInstance3D] = {}
var _shown: Dictionary[String, int] = {}
var _time := 0.0
var _grid: WalkGrid


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	add_child(_body)
	add_child(pile)
	pile.position = at("piles")
	world.cell_ready.connect(_on_cell_ready)


## 换了一份进度，全部重摆。
func reset() -> void:
	for id: String in _stations.keys():
		_remove_station(id)
	for child in _body.get_children():
		child.free()
	if _broken_bed != null:
		_broken_bed.queue_free()
		_broken_bed = null
	_flames = null
	_grid = world.grid
	_door = null
	_door_solid = false
	for id in _piles:
		_piles[id].queue_free()
	_piles.clear()
	_shown.clear()
	refresh()


## 点亮了、摆下了、收走了东西以后，照现在的样子补上。
func refresh() -> void:
	var placed := state.build.homestead.placed
	for id: String in _stations.keys():
		if not placed.has(id) or not _stations[id].transform.is_equal_approx(seat(id, placed[id])):
			_remove_station(id)
	for id in placed:
		if not _stations.has(id):
			_add_station(id)
	if state.lit.has("straw") == (_broken_bed != null):
		if _broken_bed != null:
			_broken_bed.queue_free()
			_broken_bed = null
		else:
			_broken_bed = Shapes.model(_broken_bed_parts())
			add_child(_broken_bed)
			_broken_bed.position = at("straw")
	if state.lit.has("board") and _door == null:
		_door = Node3D.new()
		_door.add_child(Shapes.model(_door_parts()))
		add_child(_door)
		_door.position = at("door")
		# 挡视线，自己人走近时跟着门板一起让开。
		_door_shape = Shapes.add_blocker(_body, at("door") + Vector3.UP * _DOOR.y * 0.5, _DOOR)
	_set_door(has_door())


static func at(id: String) -> Vector3:
	return WorldMap.LANDMARKS[id]


# ---- 摆设 ----

## 踩在地上的样子：存档里只记平面位置，高低和倾斜现算。
func seat(id: String, pose: Transform3D) -> Transform3D:
	return Footing.settle(pose, _solid_box(id), world.height)


## 那一格的地面刚摆出来，才知道有多高。
func _on_cell_ready(index: int) -> void:
	# 正在换进度，格子刚换成新的，等 reset() 一起重摆。
	if _grid != world.grid:
		return
	if state != null and state.build.homestead.placed.values().any(func(pose: Transform3D) -> bool: return WorldMap.index_at(pose.origin) == index):
		refresh()


func _add_station(id: String) -> void:
	var place := station_model(id)
	add_child(place)
	place.transform = seat(id, state.build.homestead.placed[id])
	_stations[id] = place
	match id:
		"fire":
			_flames = Shapes.model([
				[Vector3(0, 0.34, 0), Vector3(0.40, 0.62, 0.40), Shapes.FIRE_GLOW, Shapes.CONE],
				[Vector3(0.09, 0.26, 0.06), Vector3(0.24, 0.42, 0.24), Shapes.WARM_GLOW, Shapes.CONE]])
			place.add_child(_flames)
			var light := OmniLight3D.new()
			light.light_color = Shapes.FIRE_GLOW
			light.light_energy = 1.8
			light.omni_range = 9.0
			light.position.y = 1.0
			place.add_child(light)
	# 床不挡路，人要躺上去。
	if id == "straw":
		return
	var size: Vector3 = Homestead.ITEMS[id]["size"]
	_solids[id] = Shapes.add_blocker(_body, place.transform * (Vector3.UP * size.y * 0.5), size)
	_solids[id].basis = place.basis
	_grid.block_box(place.transform, _solid_box(id), 1)


func _remove_station(id: String) -> void:
	if _solids.has(id):
		_grid.block_box(_stations[id].transform, _solid_box(id), -1)
		_solids[id].free()
		_solids.erase(id)
	if id == "fire":
		_flames = null
	_stations[id].queue_free()
	_stations.erase(id)


static func _solid_box(id: String) -> AABB:
	var size: Vector3 = Homestead.ITEMS[id]["size"]
	return AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)


## 一样设施的样子，正面朝 +X。
static func station_model(id: String) -> Node3D:
	var result := Node3D.new()
	var model := Shapes.model(station_parts(id))
	model.scale = Vector3.ONE * _SCALES.get(id, 1.0)
	result.add_child(model)
	return result


## 床腿断了一边，床垫滑到地上。
static func _broken_bed_parts() -> Array:
	return [
		[Vector3(0, 0.20, -0.05), Vector3(0.96, 0.12, 1.92), Shapes.DARK_WOOD, Shapes.BOX, Vector3(0, 0, -16)],
		[Vector3(-0.42, 0.16, 0.86), Vector3(0.08, 0.32, 0.08), Shapes.DARK_WOOD],
		[Vector3(-0.42, 0.16, -0.92), Vector3(0.08, 0.32, 0.08), Shapes.DARK_WOOD],
		[Vector3(0.12, 0.42, 0.98), Vector3(0.96, 0.70, 0.05), Shapes.DARK_WOOD, Shapes.BOX, Vector3(-12, 0, -9)],
		[Vector3(0.30, 0.22, -0.10), Vector3(0.90, 0.14, 1.70), Shapes.CREAM, Shapes.SOFT, Vector3(0, 9, -20)],
		[Vector3(0.66, 0.07, -0.50), Vector3(0.70, 0.12, 0.90), Shapes.CLOTH, Shapes.SOFT, Vector3(0, 24, 0)],
		[Vector3(0.72, 0.06, 0.62), Vector3(0.09, 0.06, 0.62), Shapes.WOOD, Shapes.BOX, Vector3(0, 38, 0)]]


static func station_parts(id: String) -> Array:
	match id:
		"board":
			return _door_parts()
		"bench":
			return PartModels.FACILITIES["workbench"]
		"grinder", "furnace":
			var moving := PartModels.MOVING[id]
			return PartModels.FACILITIES[id] + Shapes.posed(moving["parts"], Transform3D(Basis.IDENTITY, moving["at"]))
		"fire":
			return Camp.campfire_parts(1)
		"straw":
			return PartModels.FACILITIES["bed"]
	return [
		# 合成炉：石头底座、铁砧和一口烧红的炉膛。
		[Vector3(0, 0.40, 0), Vector3(1.0, 0.80, 0.90), Shapes.ROCK],
		[Vector3(0, 0.86, 0), Vector3(1.08, 0.12, 0.98), Shapes.CONCRETE],
		[Vector3(0.51, 0.42, 0), Vector3(0.04, 0.42, 0.50), Shapes.BLACK],
		[Vector3(0.53, 0.36, 0), Vector3(0.03, 0.26, 0.40), Shapes.FIRE_GLOW],
		[Vector3(0.18, 1.02, 0.20), Vector3(0.24, 0.20, 0.30), Shapes.DARK_STEEL],
		[Vector3(0.18, 1.15, 0.20), Vector3(0.30, 0.08, 0.52), Shapes.STEEL],
		[Vector3(-0.28, 1.30, -0.20), Vector3(0.30, 0.80, 0.30), Shapes.RUST, Shapes.ROD],
		[Vector3(-0.28, 1.74, -0.20), Vector3(0.44, 0.10, 0.44), Shapes.DARK_STEEL, Shapes.ROD],
		[Vector3(0.62, 0.95, -0.36), Vector3(0.05, 0.60, 0.05), Shapes.WOOD, Shapes.ROD, Vector3(18, 0, 14)]]


static func _door_parts() -> Array:
	var parts: Array = []
	for i in 6:
		var z := lerpf(-0.66, 0.66, i / 5.0)
		parts.append([Vector3(0, 1.08 + 0.03 * (i % 2), z), Vector3(0.08, 2.16 - 0.06 * (i % 2), 0.25), Shapes.WOOD.darkened([0.0, 0.14, 0.06][i % 3])])
	for y: float in [0.45, 1.65]:
		parts.append([Vector3(-0.07, y, 0), Vector3(0.07, 0.17, 1.58), Shapes.DARK_WOOD])
	parts.append([Vector3(-0.08, 1.05, 0), Vector3(0.06, 0.16, 1.75), Shapes.DARK_WOOD, Shapes.BOX, Vector3(40, 0, 0)])
	parts.append([Vector3(-0.12, 1.05, 0.52), Vector3(0.08, 0.20, 0.06), Shapes.STEEL])
	return parts


## 料堆跟着库存长高，一眼看得出攒了多少。
func _show_piles() -> void:
	for id in _PILES:
		var count := mini(_PILE_LIMIT, ceili(state.build.materials[id] / float(_PILES[id]["each"])))
		if _shown.get(id, 0) == count:
			continue
		_shown[id] = count
		if not _piles.has(id):
			_piles[id] = MeshInstance3D.new()
			add_child(_piles[id])
			_piles[id].position = at("piles") + _PILES[id]["at"]
		_piles[id].mesh = Shapes.model_mesh(_pile_parts(id, count)) if count > 0 else null


static func _pile_parts(id: String, count: int) -> Array:
	var parts: Array = []
	for i in count:
		# 从下往上一层五块、四块、三块地码。
		var row := 0
		var order := i
		while order >= 5 - row:
			order -= 5 - row
			row += 1
		var side := (order - (4 - row) * 0.5)
		match id:
			"wood":
				parts.append([Vector3(0, 0.12 + row * 0.20, side * 0.25), Vector3(0.24, 1.5 - 0.1 * (i % 3), 0.24), Shapes.WOOD.darkened(0.08 * (i % 3)), Shapes.ROD, Vector3(0, 0, 90)])
			"stone":
				parts.append([Vector3(0.12 * (i % 2), 0.15 + row * 0.24, side * 0.30), Vector3(0.40 - 0.05 * (i % 3), 0.30, 0.36), Shapes.ROCK.lightened(0.05 * (i % 3)), Shapes.BALL])
			"scrap":
				parts.append([Vector3(0.06 * (i % 3), 0.06 + row * 0.12, side * 0.28), Vector3(0.80, 0.05, 0.42), Shapes.RUST.darkened(0.10 * (i % 2)), Shapes.BOX, Vector3(6 * (i % 3) - 6, 17 * (i % 4), 5 * (i % 2))])
			_:
				parts.append([Vector3(0, 0.07 + row * 0.13, side * 0.22), Vector3(0.90, 0.12, 0.17), Shapes.STEEL])
	return parts


# ---- 门 ----

## 门板立着，丧尸进不来。
func has_door() -> bool:
	return state != null and state.lit.has("board") and state.door > 0.0


func _set_door(solid: bool) -> void:
	if _door != null:
		_door.visible = solid
		_door_shape.disabled = not solid
	if solid == _door_solid:
		return
	_door_solid = solid
	var box := _door_area()
	_grid.block(box, 1 if solid else -1)


static func _door_area() -> Rect2:
	var middle := at("door")
	return Rect2(middle.x - _DOOR.x * 0.5, middle.z - _DOOR.z * 0.5, _DOOR.x, _DOOR.z)


static func is_inside(point: Vector3) -> bool:
	return _INSIDE.has_point(Vector2(point.x, point.z))


## 一个在屋里一个在屋外，中间隔着门板。
func separates(from: Vector3, to: Vector3) -> bool:
	return _door_solid and is_inside(from) != is_inside(to)


## 门外站人砸门的地方。
static func doorstep() -> Vector3:
	return at("door") + Vector3(-0.7, 0, 0)


func hit_door(amount: float) -> void:
	if not has_door():
		return
	state.door = maxf(0.0, state.door - amount)
	_door.rotation.x = randf_range(-0.03, 0.03)
	if state.door <= 0.0:
		_set_door(false)
		Sounds.play("break", 0.0)
		door_broken.emit()


## 站在篝火边每秒回多少血。
func warmth(point: Vector3) -> float:
	return WARMTH if _stations.has("fire") and _flat(point, _stations["fire"].position) < _FIRE_REACH else 0.0


## 身边能用的东西，没有返回空。
func nearest(point: Vector3) -> String:
	var best := ""
	var closest := _REACH
	for id in _stations:
		if not ACTIONS.has(id):
			continue
		var away := _flat(point, _stations[id].position)
		if away < closest:
			closest = away
			best = id
	return best


## 站在铺子里、车棚下或者院子里，背着的东西能倒进料堆。
static func is_home(point: Vector3) -> bool:
	return point.x > 7.0 and point.x < 25.0 and point.z > -14.0 and point.z < 13.0


func tick(delta: float, player: Vector3) -> void:
	_time += delta
	if _flames != null:
		_flames.scale = Vector3(1.0, 1.0 + sin(_time * 9.0) * 0.12, 1.0)
		_flames.rotation.y += delta * 1.5
	if absf(player.x - at("bay").x) > 140.0 or absf(player.z - at("bay").z) > 140.0:
		return
	_show_piles()
	if _door != null and _door_solid:
		# 自己人走近时门往旁边滑开，丧尸推不动。
		var near := _flat(player, at("door")) < 1.6
		_door_shape.disabled = near
		_door.position.z = move_toward(_door.position.z, at("door").z - (1.55 if near else 0.0), delta * 6.0)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
