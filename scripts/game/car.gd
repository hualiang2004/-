class_name Car
extends Node3D
## 玩家的车，三种车身共用。车头朝自己的 -Z，开到哪里这个节点就跟到哪里；
## 名字带 local 的函数用车自己的坐标，摆家具用车厢坐标（见 Placement），其余用世界坐标。
## 进出车只切换“外壳”和“车内”两套模型。改造后整套重建，不做局部修补。

## 整辆车重建过了，挂在车上的营地跟着重摆。
signal rebuilt

const ENTER_DISTANCE := 2.0

const _WALL := 0.08
const _WINDOW := Vector2(0.95, 1.60) ## 窗台和窗顶离地多高
const _FRAME_BOX := AABB(Vector3(-0.98, 0.10, -2.92), Vector3(1.96, 1.30, 5.30))
const _SIDES: Array[float] = [-1.0, 1.0]
## 没选花色时，墙和地板跟着内饰和地板的等级变。
const _WALL_LOOKS: Array[Dictionary] = [
	{"color": Color(0.58, 0.44, 0.31), "second": Color(0.30, 0.20, 0.13), "pattern": "planks"},
	{"color": Color(0.78, 0.52, 0.28), "second": Color(0.42, 0.26, 0.14), "pattern": "planks"},
	{"color": Shapes.CREAM, "second": Color(0.72, 0.62, 0.48), "pattern": "panels"},
	{"color": Shapes.CREAM, "second": Color(0.72, 0.62, 0.48), "pattern": "panels"}]
const _FLOOR_LOOKS: Array[Dictionary] = [
	{"color": Color(0.50, 0.38, 0.28), "second": Color(0.24, 0.17, 0.12), "pattern": "planks"},
	{"color": Shapes.DARK_WOOD, "second": Color(0.24, 0.15, 0.10), "pattern": "planks"},
	{"color": Shapes.DARK_WOOD, "second": Color(0.24, 0.15, 0.10), "pattern": "planks"}]
## 手机一次能照亮一面墙的灯有限，只有前几盏真的发光，其余只是看着亮。
const _LAMP_ENERGY := 0.55
const _MAX_LIGHTS := 5
const _LIGHT_COLORS: Array[Color] = [
	Shapes.WARM_GLOW, Shapes.PINK_GLOW, Shapes.BLUE_GLOW, Shapes.FIRE_GLOW]

## 焊在车上的折叠营地。
@onready var camp: Camp = $Camp

## 挂在后面的车厢。
var tow := Wagons.new()
## 世界坐标的一点，地面有多高。由 Main 接到地图上。
var height := func(_at: Vector3) -> float: return 0.0

var _build: CarBuild
var _info: Dictionary
var _span := Vector2.ZERO
var _boxes: Array[AABB] = []
var _inside := true
var _exterior: StaticBody3D
var _interior: StaticBody3D
## 四面墙和车顶各一个节点，从外面看进来时藏掉挡在前面的。
var _walls: Dictionary[String, Node3D] = {}
var _cut: Array[String] = []
var _hidden: Array[int] = []
## 这一层的家具：第几件 -> 模型。
var _furniture: Dictionary[int, Node3D] = {}
var _mounts: Dictionary[String, Node3D] = {}
var _welds: MeshInstance3D
## 机器会动的部分，编号见 PartModels.MOVING。
var _moving: Dictionary[String, Node3D] = {}
## 分解机里正在分解的那件垃圾。
var _junk: MeshInstance3D
var _junk_shown := ""
var _time := 0.0
## 人在第几层，车里只搭出这一层。
var _storey := 0
## 被砸以后歪着多少度，见 lean。
var _leaning := Vector2.ZERO
## 骨架车没有壳，开车的人坐在外面看得见。
var _driver: ActorModel


func _init() -> void:
	tow.car = self
	add_child(tow)


## 按改造状态重建整辆车。turret_gun 是换到炮塔上的武器，可以为空。
func rebuild(build: CarBuild, turret_gun: Weapon = null) -> void:
	_build = build
	_info = Catalog.BODIES[build.body]
	_span = Catalog.inner_span(build.body, build.rows())
	_boxes = Catalog.body_boxes(build.body, build.rows(), build.storeys())
	if not _storey in build.rooms():
		_storey = 0
	for body: StaticBody3D in [_exterior, _interior]:
		if body != null:
			body.free()
	_mounts.clear()
	_welds = null
	_driver = null
	tow.rebuild(build)
	if not build.is_home():
		_build_frame()
		rebuilt.emit()
		return
	_build_exterior(turret_gun)
	_build_interior()
	refresh_welds()
	show_interior(_inside)
	rebuilt.emit()


func show_interior(inside: bool) -> void:
	_inside = inside and _build.is_home()
	if not _build.is_home():
		return
	var in_wagon := inside and _storey >= CarBuild.WAGON
	_set_active(_exterior, not inside or in_wagon)
	_set_active(_interior, inside)
	# 人在哪节车厢里，就只收起那一节的外壳。
	for i in tow.bodies.size():
		_set_active(tow.bodies[i], not in_wagon or i != _storey - CarBuild.WAGON)


func storey() -> int:
	return _storey


## 人在后面的车厢里。
func in_wagon() -> bool:
	return _storey >= CarBuild.WAGON


## 换到另一层或者后面的车厢：里面重新搭成那一间的样子。编号见 CarBuild.rooms。
func set_storey(index: int) -> void:
	if not index in _build.rooms():
		index = 0
	if index == _storey:
		return
	_storey = index
	_interior.free()
	_build_interior()
	show_interior(_inside)


## 这一层的前墙在哪里，车厢坐标的 z。底层前面是驾驶位，楼上只有放梯子的一小截。
func nose() -> float:
	if in_wagon():
		return -0.04
	return -float(_info["cab"]) if _storey == 0 else -Catalog.LANDING


## 梯子脚下站人的地方，世界坐标。
func ladder_spot() -> Vector3:
	return from_room(_ladder_at() + Vector3(-0.45, 0.01, 0.1))


func near_ladder(point: Vector3) -> bool:
	var at := to_room(point) - _ladder_at()
	return not in_wagon() and Vector2(at.x, at.z).length() < 1.35


func _ladder_at() -> Vector3:
	return Vector3(_build.room(_storey).end.x - 0.13, 0, -0.52)


## 像看娃娃屋一样从 eye 往车里看，挡在前面的墙和车顶先藏起来，上面挂的东西也一起藏。
## 站在车里看时传 null，全部显示。eye 是世界坐标。
func cut_away(eye: Variant = null) -> void:
	_cut.clear()
	if eye != null:
		var from := to_room(eye)
		var space := _build.room(_storey)
		for wall in _walls:
			var outside: bool = {
				"left": from.x < space.position.x, "right": from.x > space.end.x, "back": from.z > space.end.z,
				"front": from.z < nose(), "ceiling": from.y > space.end.y}[wall]
			if outside:
				_cut.append(wall)
	_show_parts()


func is_cut(wall: String) -> bool:
	return wall in _cut


## 被砸得歪一下，tilt 是歪几度，x 前后，y 左右。wagon 是第几节车厢，-1 是车自己。
func lean(tilt: Vector2, wagon := -1) -> void:
	if tilt == _leaning or not _build.is_home():
		return
	_leaning = tilt
	var pose := Basis.from_euler(Vector3(deg_to_rad(tilt.x), 0, deg_to_rad(tilt.y)))
	_exterior.basis = pose if wagon < 0 else Basis.IDENTITY
	if not tow.bodies.is_empty():
		tow.arrange()
	if wagon >= 0 and wagon < tow.bodies.size():
		tow.bodies[wagon].basis *= pose


## 车里的灯暗到几成，1 是照常。
func dim_lights(share: float) -> void:
	for model: Node3D in _furniture.values():
		if model.has_node("Light"):
			(model.get_node("Light") as OmniLight3D).light_energy = _LAMP_ENERGY * share


## 正在搬动的几件先藏起来。
func hide_furniture(indexes: Array[int]) -> void:
	_hidden = indexes
	_show_parts()


func _show_parts() -> void:
	for wall in _walls:
		_walls[wall].visible = not wall in _cut
	for i in _furniture:
		var item := _build.placed[i]
		_furniture[i].visible = not i in _hidden and not (item.on() == "wall" and _build.wall_of(item) in _cut)


## 焊接时每贴一件就刷新，不用重建整辆车。shown 是要画出来的部件，默认全部。
func refresh_welds(shown: Assembly = null) -> void:
	if not _build.is_home():
		return
	if _welds != null:
		_welds.queue_free()
	_welds = Shapes.assembly(shown if shown != null else _build.welded)
	_exterior.add_child(_welds)


# ---- 踩在地上 ----

## 停到这里，跟着地面抬高、歪着。pose 里的高低和倾斜不算数。
func put(pose: Transform3D) -> void:
	transform = settled(pose)


## 停在这里会是什么姿势。
func settled(pose: Transform3D) -> Transform3D:
	return Footing.settle(pose, outline_box(), height)


# ---- 尺寸 ----

## 这一间屋子跟着谁走：车，或者后面的某一节车厢。世界坐标。
func frame(level := _storey) -> Transform3D:
	return tow.bodies[level - CarBuild.WAGON].transform if level >= CarBuild.WAGON else transform


## 车厢坐标的原点：地板中线上，第一排的前沿。用 frame 的坐标，默认是人在的这一间。
func room_origin(level := _storey) -> Vector3:
	if level >= CarBuild.WAGON:
		return Vector3(0, Catalog.WAGONS["cabin"]["floor"], Catalog.WAGONS["cabin"]["grid"])
	return Vector3(0, _info["floor"] + Catalog.storey_step(_build.body) * level, _info["grid"])


func to_room(point: Vector3) -> Vector3:
	return frame().affine_inverse() * point - room_origin()


func from_room(point: Vector3) -> Vector3:
	return frame() * (point + room_origin())


func floor_y() -> float:
	return _info["floor"]


func half_width() -> float:
	return _info["half"]


func inner_back() -> float:
	return _span.y


func outer_front() -> float:
	return outline_box().position.z


func outer_back() -> float:
	return outline_box().end.z


## 上车后站的地方，在驾驶座右边。
func driver_spot() -> Vector3:
	return from_room(Vector3(0, 0.01, _build.room(_storey).end.z - 0.45) if in_wagon() else Vector3(0.25, 0.01, -0.3))


## 离这一点最近、站得下人的地方。摆完家具后用，免得人卡在柜子里。
func free_spot(point: Vector3) -> Vector3:
	const BODY := 0.24
	var from := to_room(point)
	var space := _build.room(_storey)
	var best := to_room(driver_spot())
	var nearest := INF
	var ahead := -0.4 if not in_wagon() else BODY
	for i in ceili(space.size.x / 0.1) + 1:
		for j in ceili((space.size.z - ahead) / 0.1) + 1:
			var at := Vector3(space.position.x + i * 0.1, 0.01, ahead + j * 0.1)
			var gap := Vector2(at.x - from.x, at.z - from.z).length()
			if gap >= nearest or absf(at.x) > space.end.x - BODY or at.z > space.end.z - BODY:
				continue
			if not _build.placed.any(func(item: Placement) -> bool: return item.storey == _storey and item.on() == "floor" and _gap_to(item, at) < BODY):
				nearest = gap
				best = at
	return from_room(best)


## 俯视时一点离一件东西的边有多远，在里面是 0。都是车厢坐标。
static func _gap_to(item: Placement, at: Vector3) -> float:
	var own := item.box()
	var local := item.pose().affine_inverse() * at
	return Vector2(maxf(0.0, maxf(own.position.x - local.x, local.x - own.end.x)),
		maxf(0.0, maxf(own.position.z - local.z, local.z - own.end.z))).length()


## 坐或者躺在第几件上：眼睛的位置、朝向（世界坐标）和抬头的角度。
func rest_pose(index: int) -> Array:
	var item := _build.placed[index]
	var pose := frame(item.storey) * Transform3D(Basis.IDENTITY, room_origin(item.storey)) * item.pose()
	if Catalog.FACILITIES[item.id]["use"] == "lie":
		# 头枕在床头，看向床尾。
		return [pose * Vector3(0, 0.72, 0.55), -pose.basis.z, 6.0]
	var low := item.id in ["beanbag", "bathtub"]
	return [pose * Vector3(0.05, 0.92 if low else 1.12, 0), pose.basis.x, -4.0]


## 坐在驾驶座上：眼睛的位置、朝向（世界坐标）和抬头的角度。
func wheel_pose() -> Array:
	return [from_room(Vector3(-half_width() * 0.52, 1.15, nose() + 0.95)), -frame().basis.z, -4.0]


## 站在 point 朝 toward 看，是不是在驾驶座旁边、脸朝车头。楼上和后面的车厢里没有驾驶座。
func near_wheel(point: Vector3, toward: Vector3) -> bool:
	if in_wagon() or _storey > 0:
		return false
	var at := to_room(point)
	return at.z < 0.5 and toward.dot(-frame().basis.z) > 0.5


## 开关灯以后只换这一件的模型。
func refresh_item(index: int) -> void:
	var old := _furniture[index]
	var lights := _furniture.values().filter(func(model: Node3D) -> bool: return model != old and model.has_node("Light")).size()
	var model := make_furniture(_build.placed[index], lights < _MAX_LIGHTS)
	_interior.add_child(model)
	_furniture[index] = model
	old.queue_free()


## 站在 point 朝 toward 看，手边能用的是第几件，没有返回 -1。
func usable_item(point: Vector3, toward: Vector3) -> int:
	var at := to_room(point)
	var ahead := frame().basis.inverse() * toward
	ahead.y = 0.0
	ahead = ahead.normalized()
	var best := -1
	var best_score := 0.95
	for i in _build.placed.size():
		var item := _build.placed[i]
		if item.storey != _storey or not Catalog.FACILITIES[item.id].has("use"):
			continue
		var gap := _gap_to(item, at)
		var way := (item.pose() * Catalog.bounds(item.id).get_center() - at) * Vector3(1, 0, 1)
		var facing := ahead.dot(way.normalized()) if way.length() > 0.15 else 1.0
		var score := gap - facing * 0.35
		if gap < 1.1 and facing > 0.35 and score < best_score:
			best = i
			best_score = score
	return best


## 几个下车点，前面的被挡住就用后面的。
func exit_spots() -> Array[Vector3]:
	var side := half_width() + 1.2
	var spots: Array[Vector3] = []
	if in_wagon():
		spots.append(tow.door(_storey - CarBuild.WAGON))
	for at: Vector3 in [Vector3(side, 0, -0.5), Vector3(-side, 0, -0.5), Vector3(side, 0, 1.2), Vector3(-side, 0, 1.2),
			Vector3(0, 0, outer_back() + 1.0), Vector3(0, 0, outer_front() - 1.0)]:
		var spot := transform * at
		spots.append(Vector3(spot.x, height.call(spot) + 0.05, spot.z))
	return spots


## 车身的外框，车自己的坐标。
func outline_box() -> AABB:
	if not _build.is_home():
		return _FRAME_BOX
	return _boxes.reduce(func(all: AABB, box: AABB) -> AABB: return all.merge(box))


## 车身和挂在后面的每节车厢，每一截是 [姿势, 外框]，世界坐标。
func solids() -> Array:
	return [[transform, outline_box()]] + tow.blocks(true)


## 停着时挡路的每一截，卸在路边的车厢也算。
func parked_blocks() -> Array:
	return [[transform, outline_box()]] + tow.blocks()


## 营地要围住的范围：车身加上挂着的车厢，车自己的坐标。
func camp_box() -> AABB:
	var box := outline_box()
	var inverse := transform.affine_inverse()
	for block: Array in tow.blocks(true):
		var part: AABB = (inverse * (block[0] as Transform3D)) * (block[1] as AABB)
		part.size.y = minf(part.size.y, box.end.y - part.position.y)
		box = box.merge(part)
	return box


func covers(point: Vector3, radius: float) -> bool:
	return solids().any(func(block: Array) -> bool: return _is_in(block, point, radius))


static func _is_in(block: Array, point: Vector3, radius: float) -> bool:
	var local := (block[0] as Transform3D).affine_inverse() * point
	var box: AABB = block[1]
	return local.x > box.position.x - radius and local.x < box.end.x + radius and local.z > box.position.z - radius and local.z < box.end.z + radius


## 把车身里的一点推到最近的侧面外。
func push_out(point: Vector3, radius: float) -> Vector3:
	for block: Array in solids():
		if _is_in(block, point, radius):
			var pose: Transform3D = block[0]
			var local := pose.affine_inverse() * point
			local.x = (1.0 if local.x >= 0.0 else -1.0) * ((block[1] as AABB).end.x + radius + 0.1)
			point = pose * local
	return point


## 让碰撞查询跳过车自己。
func rids() -> Array[RID]:
	return [_exterior.get_rid(), _interior.get_rid()] + tow.rids()


## 开着走的时候，人在车里要跟得上，让物理世界马上知道车挪到了哪儿。
func sync_shell() -> void:
	_interior.force_update_transform()


## 车身外缘离这一点最近的地方，在地面上。后面挂的车厢也算。
func nearest_point(point: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var nearest := INF
	for block: Array in solids():
		var edge := _edge_of(block, point)
		var away := Vector2(point.x - edge.x, point.z - edge.z).length()
		if away < nearest:
			nearest = away
			best = edge
	return best


static func _edge_of(block: Array, point: Vector3) -> Vector3:
	var pose: Transform3D = block[0]
	var box: AABB = block[1]
	var local := pose.affine_inverse() * point
	return pose * Vector3(clampf(local.x, box.position.x, box.end.x), 0, clampf(local.z, box.position.z, box.end.z))


func distance_to(point: Vector3) -> float:
	var edge := nearest_point(point)
	return Vector2(point.x - edge.x, point.z - edge.z).length()


## 只算车身，不算后面的车厢：能不能上车看它。
func cab_distance(point: Vector3) -> float:
	var edge := _edge_of([transform, outline_box()], point)
	return Vector2(point.x - edge.x, point.z - edge.z).length()


## 炮台能转的那一截，枪口朝它自己的 -Z。换了武器时下面有名为 Gun 的节点。
## 落地炮架只有营地展开时才有。
func turret(slot: String) -> Node3D:
	if not _mounts.has(slot) or not _mounts[slot].visible or slot == "gun5" and not _build.hitched:
		return null
	return _mounts[slot].get_node("Head")


## 营地展开或收起时，炮架上的炮台跟着出现或收走。
func show_posts(out: bool) -> void:
	for slot in _mounts:
		if Catalog.slot_kind(slot) == "post":
			_mounts[slot].visible = out
			_mounts[slot].transform = slot_transform(slot, _build.mounted[slot])


## 打一发，炮头往后一顿。
func kick(slot: String, amount: float) -> void:
	var head := turret(slot)
	if head == null:
		return
	head.position = head.basis.z * amount
	var tween := head.create_tween()
	tween.tween_property(head, "position", Vector3.ZERO, 0.12)


## 每个挂载位的位置和朝向，约定见 PartModels.MOUNTS。
func slot_transform(slot: String, id: String) -> Transform3D:
	var half := half_width()
	var middle_y := (_boxes[0].position.y + _boxes[0].end.y) * 0.5 + 0.2
	# 只有一层时，车顶最前面留给顶灯。
	var front := _boxes[-1].position.z + (1.45 if _boxes.size() <= 2 else 0.75)
	var top := _boxes[-1].end.y
	match slot:
		"gun1":
			return Transform3D(Basis.IDENTITY, Vector3(0, top, front))
		"gun2":
			return Transform3D(Basis.IDENTITY, Vector3(0, top, _boxes[-1].end.z - 0.62))
		"gun3", "gun4":
			# 车身两侧伸出去的小平台。
			var out := -1.0 if slot == "gun3" else 1.0
			return Transform3D(Basis.IDENTITY, Vector3(out * (half + 0.55), _boxes[0].end.y + 0.1, outer_front() + 2.2))
		"post1", "post2":
			return Transform3D(Basis.IDENTITY, _build.camp.spots.get(slot, CampPlan.usual(slot)).at(camp_box()) + Vector3.UP * Camp.POST_HEIGHT)
		"nose":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0, middle_y - 0.25, outer_front()))
		"rear":
			# 能装侧面的挂件都是 +X 朝外，装到车尾要转过来。
			var faces_side: bool = "left" in Catalog.MOUNTS[id]["fits"]
			return Transform3D(Basis(Vector3.UP, -PI * 0.5 if faces_side else 0.0), Vector3(0, middle_y, outer_back() + 0.05))
		"left":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(-half - 0.05, middle_y, outer_back() - 1.8))
		"gun5":
			# 第一节车厢的车顶，车厢自己的坐标。
			return Transform3D(Basis.IDENTITY, Vector3(0, Catalog.WAGONS["cabin"]["height"], 0))
		"right":
			return Transform3D(Basis.IDENTITY, Vector3(half + 0.05, middle_y, outer_back() - 1.8))
	# 车顶位在前后两座炮台之间，每隔 1.05 米一个，加长车厢后往后多出来。
	var order := int(slot.trim_prefix("roof"))
	return Transform3D(Basis.IDENTITY, Vector3(0, top, front + order * 1.05))


# ---- 骨架 ----

## 还没有小屋：装好的部件是实的，没装的是蓝色虚影。七样齐了才挡路、能开。
func _build_frame() -> void:
	_exterior = StaticBody3D.new()
	_exterior.name = "Exterior"
	add_child(_exterior)
	_interior = StaticBody3D.new()
	_interior.name = "Interior"
	add_child(_interior)
	_walls.clear()
	_furniture.clear()
	_moving.clear()
	var solid: Array = []
	var ghost: Array = []
	for id in Tech.CAR_PARTS:
		(solid if _build.fitted.has(id) else ghost).append_array(frame_parts(id))
	if not solid.is_empty():
		Shapes.add_mesh(_exterior, Shapes.merge(solid))
	if not ghost.is_empty():
		var shadow := Shapes.add_mesh(_exterior, Shapes.merge(ghost, false))
		shadow.material_override = Shapes.hologram()
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var box := outline_box()
	Shapes.add_blocker(_exterior, box.get_center(), box.size)


## 开骨架车的人坐在座位上。
func seat_driver(on: bool, look: String, weapon: Weapon, worn: Dictionary = {}) -> void:
	if _driver != null:
		_driver.queue_free()
		_driver = null
	if not on or _build.is_home():
		return
	_driver = ActorModel.new(look)
	_driver.pose = ActorModel.Pose.SIT
	_exterior.add_child(_driver)
	_driver.position = Vector3(-0.30, 0.34, 0.12)
	_driver.hold(weapon)
	_driver.wear(worn.get("head", ""), worn.get("body", ""))
	_driver.animate(0.0, 0.0)


## 第一辆车的七样东西各长什么样，车自己的坐标。
static func frame_parts(id: String) -> Array:
	var parts: Array = []
	match id:
		"frame":
			for side in _SIDES:
				parts.append([Vector3(side * 0.42, 0.50, -0.25), Vector3(0.13, 0.17, 5.0), Shapes.RUST])
				parts.append([Vector3(side * 0.46, 1.28, 0.72), Vector3(0.08, 1.45, 0.08), Shapes.DARK_STEEL, Shapes.ROD, Vector3(8, 0, 0)])
				parts.append([Vector3(side * 0.46, 1.10, 1.45), Vector3(0.07, 1.70, 0.07), Shapes.DARK_STEEL, Shapes.ROD, Vector3(-52, 0, 0)])
				parts.append([Vector3(side * 0.62, 0.62, -2.72), Vector3(0.22, 0.22, 0.12), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)])
				parts.append([Vector3(side * 0.62, 0.62, -2.80), Vector3(0.17, 0.17, 0.04), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)])
			for z: float in [-2.55, -1.45, -0.30, 0.85, 2.05]:
				parts.append([Vector3(0, 0.50, z), Vector3(0.86, 0.12, 0.14), Shapes.RUST.darkened(0.1)])
			parts.append([Vector3(0, 1.98, 0.62), Vector3(1.0, 0.08, 0.08), Shapes.DARK_STEEL, Shapes.ROD, Vector3(0, 0, 90)])
			for z: float in [-2.10, 1.60]:
				parts.append([Vector3(0, 0.40, z), Vector3(0.12, 1.75, 0.12), Shapes.DARK_STEEL, Shapes.ROD, Vector3(0, 0, 90)])
			parts.append([Vector3(0, 0.52, -2.84), Vector3(1.55, 0.16, 0.12), Shapes.STEEL])
			# 脚下垫几块木板。
			for i in 4:
				parts.append([Vector3(0, 0.61, -1.15 + i * 0.30), Vector3(1.05 - 0.08 * (i % 2), 0.05, 0.27), Shapes.WOOD.darkened(0.08 * (i % 3))])
		"engine":
			parts.append([Vector3(0, 0.78, -2.10), Vector3(0.52, 0.46, 0.72), Shapes.DARK_STEEL, Shapes.ROUND])
			parts.append([Vector3(0, 1.05, -2.10), Vector3(0.36, 0.14, 0.62), Shapes.RUST])
			for i in 4:
				parts.append([Vector3(0.31, 0.90, -2.34 + i * 0.16), Vector3(0.09, 0.22, 0.09), Shapes.STEEL, Shapes.ROD, Vector3(0, 0, 35)])
			parts.append([Vector3(0, 0.82, -2.52), Vector3(0.50, 0.50, 0.06), Shapes.STEEL])
			parts.append([Vector3(0, 0.80, -2.47), Vector3(0.36, 0.36, 0.04), Shapes.BLACK, Shapes.ROD, Vector3(90, 0, 0)])
			parts.append([Vector3(0, 1.18, -2.02), Vector3(0.26, 0.16, 0.26), Shapes.ORANGE, Shapes.ROD])
			parts.append([Vector3(0.40, 0.42, 0.10), Vector3(0.09, 4.0, 0.09), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)])
		"battery":
			parts.append([Vector3(-0.46, 0.74, -1.52), Vector3(0.26, 0.26, 0.40), Shapes.PANEL])
			parts.append([Vector3(-0.46, 0.90, -1.64), Vector3(0.07, 0.07, 0.07), Shapes.RED, Shapes.ROD])
			parts.append([Vector3(-0.46, 0.90, -1.40), Vector3(0.07, 0.07, 0.07), Shapes.BLACK, Shapes.ROD])
			parts.append([Vector3(-0.30, 0.92, -1.74), Vector3(0.04, 0.42, 0.04), Shapes.RED, Shapes.ROD, Vector3(35, 0, 60)])
		"wheels":
			for z: float in [-2.10, 1.60]:
				for side in _SIDES:
					parts.append([Vector3(side * 0.86, 0.40, z), Vector3(0.30, 0.80, 0.80), Color.WHITE, "wheel", Vector3(0, 0.0 if side > 0.0 else 180.0, 0)])
		"steering":
			parts.append([Vector3(-0.30, 0.96, -1.02), Vector3(0.06, 0.80, 0.06), Shapes.STEEL, Shapes.ROD, Vector3(42, 0, 0)])
			for i in 14:
				var angle := TAU * i / 14.0
				parts.append([Vector3(-0.30 + cos(angle) * 0.21, 1.24 + sin(angle) * 0.15, -0.76 + sin(angle) * -0.15), Vector3(0.06, 0.06, 0.06), Shapes.BLACK, Shapes.BALL])
			parts.append([Vector3(-0.30, 1.24, -0.76), Vector3(0.38, 0.04, 0.05), Shapes.DARK_STEEL])
		"seat":
			parts.append([Vector3(-0.30, 0.74, 0.12), Vector3(0.52, 0.18, 0.50), Shapes.DARK_WOOD])
			parts.append([Vector3(-0.30, 0.86, 0.12), Vector3(0.50, 0.12, 0.48), Shapes.CLOTH, Shapes.SOFT])
			parts.append([Vector3(-0.30, 1.20, 0.40), Vector3(0.50, 0.62, 0.12), Shapes.CLOTH, Shapes.SOFT, Vector3(10, 0, 0)])
		"tank":
			parts.append([Vector3(0, 0.78, 1.95), Vector3(0.42, 0.96, 0.42), Shapes.RUST, Shapes.ROD, Vector3(0, 0, 90)])
			parts.append([Vector3(0.22, 1.02, 1.95), Vector3(0.12, 0.10, 0.12), Shapes.STEEL, Shapes.ROD])
			for x: float in [-0.26, 0.26]:
				parts.append([Vector3(x, 0.78, 1.95), Vector3(0.07, 0.47, 0.47), Shapes.DARK_STEEL, Shapes.ROD, Vector3(0, 0, 90)])
	return parts


# ---- 外壳 ----

## 禁用后节点会同时退出物理世界，看不见的那套模型不会挡人。
func _set_active(body: StaticBody3D, active: bool) -> void:
	body.visible = active
	body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _build_exterior(turret_gun: Weapon) -> void:
	_exterior = StaticBody3D.new()
	_exterior.name = "Exterior"
	add_child(_exterior)
	for box in _boxes:
		Shapes.add_blocker(_exterior, box.get_center(), box.size)
	Shapes.add_mesh(_exterior, Shapes.merge(shell_parts(_build)))

	_mounts.clear()
	var custom_slot := _build.custom_slot()
	for slot in _build.mounted:
		var id := _build.mounted[slot]
		var model := make_mount(id, _build.gun_levels.get(slot, 1), turret_gun if slot == custom_slot else null)
		model.transform = slot_transform(slot, id)
		if slot in ["gun3", "gun4"]:
			var inward := 1.0 if slot == "gun3" else -1.0
			model.add_child(Shapes.model([
				[Vector3(inward * 0.12, -0.05, 0), Vector3(1.10, 0.10, 1.10), Shapes.STEEL],
				[Vector3(inward * 0.30, -0.36, 0), Vector3(0.09, 0.80, 0.09), Shapes.DARK_STEEL, Shapes.BOX, Vector3(0, 0, inward * -48.0)]]))
		(tow.bodies[0] if slot == "gun5" else _exterior).add_child(model)
		_mounts[slot] = model
	show_posts(false)


## 一件车外挂件。炮台分成不动的底座和名为 Head 的炮头；gun 是换上去的武器。
static func make_mount(id: String, level := 1, gun: Weapon = null) -> Node3D:
	var root := Node3D.new()
	if not Catalog.is_gun(id):
		root.add_child(Shapes.model(PartModels.MOUNTS[id]))
		return root
	root.add_child(Shapes.model(PartModels.GUN_BASE))
	var head := Node3D.new()
	head.name = "Head"
	root.add_child(head)
	if gun == null:
		head.add_child(Shapes.model(PartModels.gun_head(id, level)))
		return root
	# 换上玩家合成的武器，枪口朝前；护板那些照旧。
	head.add_child(Shapes.model([[Vector3(0, 0.50, 0.04), Vector3(0.40, 0.30, 0.50), Shapes.DARK_STEEL, Shapes.ROUND]] + PartModels.gun_head(id, level).slice(PartModels.GUNS[id]["head"].size())))
	var holder := Node3D.new()
	holder.name = "Gun"
	holder.position = Vector3(0, 0.74, 0.1)
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * 1.4
	holder.add_child(WeaponModels.build(gun))
	head.add_child(holder)
	return root


## 车壳的全部外形零件，也用来画车身图标。
static func shell_parts(build: CarBuild) -> Array:
	var boxes := Catalog.body_boxes(build.body, build.rows(), build.storeys())
	var low := boxes[0]
	var high := boxes[1]
	var paint: Color = Catalog.PAINTS[build.paint]["color"]
	var half: float = Catalog.BODIES[build.body]["half"]
	var front := low.position.z
	var back := low.end.z
	# 车头是雕好的模型，后面接多长的车厢都行；seam 是接缝在哪里。
	var hut := build.body == "taxi"
	var cab := Sculpts.part("cab_" + build.body, paint) if not hut else []
	var seam: float = cab[0].z + cab[1].z * 0.5 if not hut else high.position.z
	var length := back - seam
	var parts: Array = _hut_nose(paint, high) if hut else [cab]
	parts.append_array([
		# 底盘和后保险杠。
		[Vector3(0, low.position.y + 0.06, (seam + back) * 0.5), Vector3(half * 2 - 0.3, 0.22, length), Shapes.DARK_STEEL],
		[Vector3(0, low.position.y + 0.12, back + 0.08), Vector3(half * 2 + 0.08, 0.20, 0.18), Shapes.STEEL],
	])
	var lamp_y := low.position.y + low.size.y * 0.55
	for side in _SIDES:
		parts.append([Vector3(side * half * 0.86, lamp_y, back + 0.03), Vector3(0.20, 0.30, 0.08), Shapes.DARK_STEEL])
		parts.append([Vector3(side * half * 0.86, lamp_y + 0.05, back + 0.06), Vector3(0.13, 0.14, 0.06), Shapes.BAD_GLOW])
		parts.append([Vector3(side * half * 0.86, lamp_y - 0.09, back + 0.06), Vector3(0.13, 0.07, 0.06), Shapes.WARM_GLOW])
	match build.body:
		"taxi":
			_hut_details(parts, low, high, half, seam)
			# 铁甲是照 3 级车的长度做的，旧存档里更长的小屋套不上。
			if build.car_level == 3 and build.rows() == 7:
				parts.append(Sculpts.part("hut_armor"))
		"van":
			_van_details(parts, low, high, half, paint, seam)
		"fire":
			_fire_details(parts, low, high, half, paint, seam)
	var radius: float = {"taxi": 0.38, "van": 0.44, "fire": 0.56}[build.body]
	if build.levels["suspension"] > 0:
		radius += 0.07
	var axles: Array[float] = [front + 0.85, back - 0.85]
	if build.body == "fire":
		axles.append(back - 2.05)
	for z in axles:
		for side in _SIDES:
			parts.append([Vector3(side * (half - 0.08), radius, z), Vector3(0.32, radius * 2, radius * 2), Color.WHITE, "wheel", Vector3(0, 0.0 if side > 0.0 else 180.0, 0)])
			if z > front + 1.0:
				# 后轮的挡泥板，三段拼成拱形。
				for piece: Array in [[0.0, 1.0, 0.0], [-0.80, 0.70, 42.0], [0.80, 0.70, -42.0]]:
					parts.append([Vector3(side * (half + 0.03), radius * (1.0 + piece[1] * 1.22), z + piece[0] * radius * 1.12), Vector3(0.20, 0.06, radius * 1.05), Shapes.DARK_STEEL, Shapes.BOX, Vector3(-piece[2], 0, 0)])
	_add_armor(parts, build.levels["armor"], low, high, half)
	_add_machinery(parts, build.levels, low, half)
	for i in range(2, boxes.size()):
		_storey_details(parts, boxes[i], half, i == boxes.size() - 1, paint)
	return parts


## 再升一级会多出来的外形，用来做蓝光预览。看不出变化的返回空。
static func upgrade_parts(build: CarBuild, track: String) -> Array:
	var boxes := Catalog.body_boxes(build.body, build.rows())
	var half: float = Catalog.BODIES[build.body]["half"]
	var parts: Array = []
	match track:
		"armor":
			_add_armor(parts, build.levels["armor"] + 1, boxes[0], boxes[1], half + 0.02)
		"engine", "battery":
			var levels: Dictionary[String, int] = {"engine": 0, "battery": 0}
			levels[track] = build.levels[track] + 1
			_add_machinery(parts, levels, boxes[0], half)
	return parts


## 加盖的一层：木板墙、一排小窗、四角立柱，最上面一层有屋檐和烟囱。
static func _storey_details(parts: Array, box: AABB, half: float, is_top: bool, paint: Color) -> void:
	parts.append([box.get_center(), box.size - Vector3(0.06, 0, 0.06), Shapes.DARK_WOOD])
	# 两层之间压一圈车漆色的腰线。
	parts.append([Vector3(0, box.position.y + 0.06, box.get_center().z), Vector3(half * 2 + 0.12, 0.14, box.size.z + 0.12), paint])
	_plank_walls(parts, half, box.position.y + 0.14, box.size.y - 0.14, box.position.z, box.end.z)
	for side in _SIDES:
		var count := maxi(2, floori(box.size.z / 1.5))
		for i in count:
			_cabin_window(parts, Vector3(side * (half + 0.05), box.position.y + 1.24, box.position.z + box.size.z * (i + 0.5) / count), side)
	# 前后各一扇窗，后面挂一把检修梯。
	for z: float in [box.position.z - 0.01, box.end.z + 0.01]:
		parts.append([Vector3(0, box.position.y + 1.24, z), Vector3(1.10, 0.72, 0.06), Shapes.CREAM])
		parts.append([Vector3(0, box.position.y + 1.24, z + signf(z - box.get_center().z) * 0.02), Vector3(0.96, 0.58, 0.06), Shapes.GLASS])
	for i in 7:
		parts.append([Vector3(half - 0.32, box.position.y + 0.15 + i * 0.28, box.end.z + 0.09), Vector3(0.40, 0.04, 0.05), Shapes.STEEL])
	for x: float in [-0.2, 0.2]:
		parts.append([Vector3(half - 0.32 + x, box.get_center().y, box.end.z + 0.09), Vector3(0.05, box.size.y, 0.05), Shapes.STEEL])
	if is_top:
		_tin_roof(parts, half, box.end.y, box.position.z, box.end.z)
		_chimney(parts, Vector3(-half + 0.32, box.end.y, box.end.z - 0.40))


## 小屋的车头：还是那副骨架，发动机上盖一块捡来的车门，前面开一扇大窗。
static func _hut_nose(paint: Color, high: AABB) -> Array:
	var parts: Array = []
	for id: String in ["frame", "engine", "battery"]:
		for part: Array in frame_parts(id):
			if part[0].z < high.position.z - 0.02 and part[0].y < 1.3:
				parts.append(part)
	var front := high.position.z
	var half := high.end.x
	parts.append([Vector3(-0.05, 1.22, front - 0.36), Vector3(1.25, 0.05, 0.86), paint, Shapes.BOX, Vector3(-9, 2, 0)])
	parts.append([Vector3(0.32, 1.26, front - 0.32), Vector3(0.40, 0.05, 0.50), Shapes.RUST, Shapes.BOX, Vector3(-9, -4, 0)])
	# 挡风窗：一块大玻璃，两根木框，上面一截遮阳铁皮。
	parts.append([Vector3(0, 1.78, front - 0.03), Vector3(half * 2 - 0.24, 0.92, 0.06), Shapes.CREAM])
	parts.append([Vector3(0, 1.78, front - 0.05), Vector3(half * 2 - 0.38, 0.78, 0.06), Shapes.GLASS])
	parts.append([Vector3(0.12, 1.78, front - 0.07), Vector3(0.05, 0.80, 0.05), Shapes.CREAM])
	parts.append([Vector3(0, 2.34, front - 0.20), Vector3(half * 2 + 0.06, 0.04, 0.42), Shapes.RUST, Shapes.BOX, Vector3(-14, 0, 0)])
	return parts


## 骨架上搭起来的铁皮木板屋。
static func _hut_details(parts: Array, low: AABB, high: AABB, half: float, seam: float) -> void:
	# 几块颜色不一样的补丁，一看就是捡来拼的。
	for patch: Array in [[-1.0, -1.5, 1.15, 0.80, Shapes.BLUE], [1.0, -1.4, 1.30, 0.70, Shapes.RUST], [1.0, 1.7, 1.20, 0.90, Shapes.YELLOW], [-1.0, 1.9, 1.25, 0.60, Shapes.STEEL]]:
		parts.append([Vector3(patch[0] * (half + 0.045), patch[2], patch[1]), Vector3(0.04, 0.62, patch[3]), patch[4], Shapes.BOX, Vector3(patch[1] * 2.0, 0, 0)])
	var from := low.position.y + 0.30
	var tall := high.end.y - from
	var back := high.end.z
	var length := back - seam
	var middle := (seam + back) * 0.5
	parts.append([Vector3(0, from + tall * 0.5, middle), Vector3(half * 2 - 0.06, tall, length), Shapes.DARK_WOOD])
	parts.append([Vector3(0, from + 0.02, middle), Vector3(half * 2 + 0.14, 0.14, length + 0.10), Shapes.DARK_WOOD])
	_plank_walls(parts, half, from + 0.10, tall - 0.10, seam, back)
	for side in _SIDES:
		# 带窗台花箱的小窗。
		var count := maxi(1, floori(length / 1.6))
		for i in count:
			var z := seam + length * (i + 0.5) / count
			_cabin_window(parts, Vector3(side * (half + 0.05), high.position.y + 0.90, z), side)
		# 挂在侧面的工具箱和油桶。
		parts.append([Vector3(side * (half - 0.05), low.position.y + 0.12, middle - 0.25), Vector3(0.26, 0.34, 0.80), Shapes.DARK_STEEL])
		parts.append([Vector3(side * (half + 0.09), low.position.y + 0.18, middle - 0.25), Vector3(0.03, 0.05, 0.14), Shapes.STEEL])
	_tin_roof(parts, half, high.end.y, seam, back)
	# 车尾的木门和烟囱。
	parts.append([Vector3(0.0, high.position.y + 0.60, back + 0.05), Vector3(0.80, 1.40, 0.06), Shapes.CREAM])
	parts.append([Vector3(0.0, high.position.y + 0.60, back + 0.07), Vector3(0.68, 1.28, 0.06), Shapes.RUST.lerp(Shapes.WOOD, 0.5)])
	parts.append([Vector3(0.0, high.position.y + 0.92, back + 0.10), Vector3(0.34, 0.40, 0.03), Shapes.WARM_GLOW])
	parts.append([Vector3(0.28, high.position.y + 0.60, back + 0.13), Vector3(0.07, 0.07, 0.07), Shapes.YELLOW, Shapes.BALL])
	_chimney(parts, Vector3(-half + 0.32, high.end.y, back - 0.40))


## 四面横铺的木板墙，每块板深浅和厚薄都差一点，四角有立柱。
static func _plank_walls(parts: Array, half: float, from: float, tall: float, start: float, back: float) -> void:
	var count := maxi(1, roundi(tall / 0.27))
	var step := tall / count
	var length := back - start
	for i in count:
		var y := from + step * (i + 0.5)
		var tone := Shapes.WOOD.darkened([0.0, 0.10, 0.04, 0.14][i % 4])
		for side in _SIDES:
			parts.append([Vector3(side * (half - 0.01), y, (start + back) * 0.5), Vector3(0.06 + 0.012 * (i * 7 % 3), step - 0.012, length - 0.04), tone])
		parts.append([Vector3(0, y, back - 0.01), Vector3(half * 2 - 0.06, step - 0.012, 0.06 + 0.012 * (i * 5 % 3)), tone])
	for side in _SIDES:
		for z: float in [start + 0.03, back]:
			parts.append([Vector3(side * half, from + tall * 0.5, z), Vector3(0.13, tall + 0.04, 0.13), Shapes.DARK_WOOD])


## 出檐的铁皮顶，中间低低地压一条脊；顶是平的，好装炮台。
static func _tin_roof(parts: Array, half: float, y: float, start: float, back: float) -> void:
	var count := maxi(2, roundi((back - start + 0.3) / 0.55))
	var step := (back - start + 0.34) / count
	parts.append([Vector3(0, y + 0.005, (start + back) * 0.5 + 0.04), Vector3(half * 2 + 0.20, 0.07, back - start + 0.24), Shapes.DARK_WOOD])
	for i in count:
		var z := start - 0.10 + step * (i + 0.5)
		parts.append([Vector3(0, y + 0.055 + 0.008 * (i % 2), z), Vector3(half * 2 + 0.34, 0.045, step + 0.05), Shapes.RUST.darkened(0.06 * (i * 5 % 3))])


static func _chimney(parts: Array, at: Vector3) -> void:
	parts.append([at + Vector3.UP * 0.36, Vector3(0.17, 0.66, 0.17), Shapes.STEEL, Shapes.ROD])
	parts.append([at + Vector3.UP * 0.07, Vector3(0.28, 0.08, 0.28), Shapes.DARK_STEEL, Shapes.ROD])
	parts.append([at + Vector3.UP * 0.74, Vector3(0.30, 0.13, 0.30), Shapes.DARK_STEEL, Shapes.CONE])


static func _cabin_window(parts: Array, at: Vector3, side: float) -> void:
	parts.append([at, Vector3(0.05, 0.70, 0.82), Shapes.CREAM])
	parts.append([at + Vector3(side * 0.02, 0, 0), Vector3(0.05, 0.56, 0.68), Color(0.93, 0.66, 0.30)])
	parts.append([at + Vector3(side * 0.035, 0, 0), Vector3(0.04, 0.56, 0.05), Shapes.CREAM])
	parts.append([at + Vector3(side * 0.035, 0, 0), Vector3(0.04, 0.05, 0.68), Shapes.CREAM])
	parts.append([at + Vector3(side * 0.09, -0.42, 0), Vector3(0.16, 0.14, 0.78), Shapes.DARK_WOOD])
	for i in 4:
		parts.append([at + Vector3(side * 0.09, -0.31, -0.28 + i * 0.19), Vector3(0.14, 0.14, 0.16), Shapes.LEAF, Shapes.BALL])
		parts.append([at + Vector3(side * 0.13, -0.24, -0.28 + i * 0.19), Vector3(0.06, 0.06, 0.06), Shapes.PINK_GLOW if i % 2 == 0 else Shapes.YELLOW, Shapes.BALL])


static func _van_details(parts: Array, low: AABB, high: AABB, half: float, paint: Color, seam: float) -> void:
	var back := low.end.z
	var length := back - seam + 0.12
	var middle := back - length * 0.5
	var glass_y := high.get_center().y + 0.02
	parts.append([Vector3(0, low.get_center().y, middle), Vector3(half * 2, low.size.y, length), paint, Shapes.ROUND])
	parts.append([Vector3(0, high.get_center().y - 0.06, middle), Vector3(half * 2 - 0.05, high.size.y + 0.14, length), paint, Shapes.ROUND])
	parts.append([Vector3(0, low.end.y - 0.02, middle), Vector3(half * 2 - 0.02, 0.36, length - 0.06), paint])
	parts.append([Vector3(0, high.end.y - 0.02, middle), Vector3(half * 2 - 0.22, 0.10, length - 0.16), Shapes.CREAM])
	parts.append([Vector3(0, glass_y, back - 0.02), Vector3(half * 2 - 0.62, high.size.y * 0.56, 0.07), Shapes.BLACK])
	parts.append([Vector3(0, glass_y, back), Vector3(half * 2 - 0.72, high.size.y * 0.46, 0.07), Shapes.GLASS])
	parts.append([Vector3(0, low.get_center().y + 0.24, back + 0.03), Vector3(0.40, 0.05, 0.04), Shapes.STEEL])
	for side in _SIDES:
		var count := maxi(1, floori((length - 0.3) / 0.98))
		var step := (length - 0.3) / count
		for i in count:
			var z := seam + 0.12 + step * (i + 0.5)
			parts.append([Vector3(side * (half - 0.025), glass_y, z), Vector3(0.06, high.size.y * 0.62, step - 0.12), Shapes.BLACK])
			parts.append([Vector3(side * (half - 0.012), glass_y, z), Vector3(0.06, high.size.y * 0.52, step - 0.22), Shapes.GLASS])
		parts.append([Vector3(side * (half + 0.005), low.end.y - 0.29, middle), Vector3(0.03, 0.10, length - 0.1), Shapes.CREAM])
		# 拉门的缝、把手和一块生锈的补丁。
		parts.append([Vector3(side * (half + 0.002), low.get_center().y, seam + 1.15), Vector3(0.02, low.size.y * 0.8, 0.02), Shapes.BLACK, Shapes.SLAB])
		parts.append([Vector3(side * (half + 0.02), low.get_center().y + 0.18, seam + 1.0), Vector3(0.04, 0.05, 0.18), Shapes.STEEL])
		parts.append([Vector3(side * (half + 0.005), low.position.y + 0.42, seam + 0.55), Vector3(0.03, 0.36, 0.52), Shapes.RUST])
		parts.append([Vector3(side * (half - 0.16), high.end.y + 0.09, middle), Vector3(0.05, 0.06, length - 0.3), Shapes.DARK_STEEL])


static func _fire_details(parts: Array, low: AABB, high: AABB, half: float, paint: Color, seam: float) -> void:
	var back := low.end.z
	var length := back - seam + 0.04
	var middle := back - length * 0.5
	var glass_y := high.get_center().y
	var tall := high.end.y - low.position.y
	parts.append([Vector3(0, low.position.y + tall * 0.5, middle), Vector3(half * 2 - 0.06, tall, length), paint])
	parts.append([Vector3(0, high.end.y - 0.02, middle), Vector3(half * 2 + 0.04, 0.12, length + 0.02), Shapes.STEEL])
	parts.append([Vector3(0, low.position.y + 0.12, middle), Vector3(half * 2 + 0.02, 0.16, length), Shapes.STEEL])
	for side in _SIDES:
		parts.append([Vector3(side * (half - 0.01), low.end.y - 0.08, middle), Vector3(0.06, 0.18, length - 0.04), Shapes.WHITE])
		# 器材舱的卷帘门。
		var count := maxi(1, floori((length - 0.2) / 1.1))
		var step := (length - 0.2) / count
		for i in count:
			var z := seam + 0.12 + step * (i + 0.5)
			parts.append([Vector3(side * (half - 0.03), low.position.y + 0.66, z), Vector3(0.06, 0.84, step - 0.08), Shapes.DARK_STEEL])
			for j in 6:
				parts.append([Vector3(side * (half - 0.005), low.position.y + 0.33 + j * 0.13, z), Vector3(0.05, 0.115, step - 0.16), Shapes.STEEL])
			parts.append([Vector3(side * (half + 0.025), low.position.y + 0.30, z), Vector3(0.03, 0.05, 0.26), Shapes.YELLOW])
			parts.append([Vector3(side * (half - 0.035), glass_y, z), Vector3(0.06, high.size.y * 0.62, step - 0.14), Shapes.DARK_STEEL])
			parts.append([Vector3(side * (half - 0.02), glass_y, z), Vector3(0.06, high.size.y * 0.50, step - 0.26), Shapes.GLASS])
		# 车顶边上的梯子。
		for rail: float in [0.0, 0.26]:
			parts.append([Vector3(side * (half - 0.12 - rail), high.end.y + 0.12, middle), Vector3(0.05, 0.08, length - 0.3), Shapes.STEEL])
		for i in floori((length - 0.4) / 0.35):
			parts.append([Vector3(side * (half - 0.25), high.end.y + 0.12, seam + 0.3 + i * 0.35), Vector3(0.24, 0.04, 0.05), Shapes.STEEL])
		parts.append([Vector3(side * 0.42, high.end.y + 0.20, seam - 1.35), Vector3(0.46, 0.20, 0.28), Shapes.BLUE_GLOW if side > 0 else Shapes.BAD_GLOW])
	parts.append([Vector3(0, high.end.y + 0.10, seam - 1.35), Vector3(1.40, 0.08, 0.36), Shapes.DARK_STEEL])
	# 车尾盘着的水带。
	for i in 3:
		parts.append([Vector3(0, low.get_center().y + 0.1, back + 0.06), Vector3(0.80 - i * 0.22, 0.20 + i * 0.03, 0.80 - i * 0.22), Shapes.CLOTH if i % 2 == 0 else Shapes.CREAM, Shapes.ROD, Vector3(90, 0, 0)])


static func _add_armor(parts: Array, level: int, low: AABB, high: AABB, half: float) -> void:
	if level == 0:
		return
	var color := Shapes.RUST if level == 1 else Shapes.DARK_STEEL
	var count := floori((low.size.z - 0.6) / 0.8)
	for side in _SIDES:
		for i in count:
			var z := low.position.z + 0.7 + i * 0.8
			parts.append([Vector3(side * (half + 0.04), low.get_center().y + 0.08, z), Vector3(0.05, low.size.y * 0.66, 0.72), color, Shapes.BOX, Vector3(0, 0, (i % 3 - 1) * 1.5)])
			if level >= 2 and z > high.position.z + 0.3 and z < high.end.z:
				parts.append([Vector3(side * (high.end.x + 0.05), high.get_center().y, z), Vector3(0.05, 0.14, 0.76), color])
			if level >= 3:
				parts.append([Vector3(side * (half + 0.20), low.position.y + 0.42, z), Vector3(0.11, 0.34, 0.11), Shapes.STEEL, Shapes.CONE, Vector3(0, 0, -90 * side)])


## 发动机和电瓶升级后，车外也看得出来。
static func _add_machinery(parts: Array, levels: Dictionary[String, int], low: AABB, half: float) -> void:
	for i in levels["engine"]:
		parts.append([Vector3(-0.4 + i * 0.4, low.end.y + 0.10, low.position.z + 0.28), Vector3(0.24, 0.24, 0.24), Shapes.STEEL, Shapes.ROD])
	if levels["engine"] >= 2:
		parts.append([Vector3(-half - 0.07, low.end.y + 0.45, low.position.z + 1.0), Vector3(0.13, 1.5, 0.13), Shapes.STEEL, Shapes.ROD])
	for i in levels["battery"]:
		parts.append([Vector3(half + 0.06, low.position.y + 0.18, 0.1 + i * 0.36), Vector3(0.14, 0.24, 0.30), Shapes.PANEL])


# ---- 车内 ----

func _build_interior() -> void:
	var room := StaticBody3D.new()
	_interior = room
	room.name = "Interior"
	add_child(room)
	room.transform = transform.affine_inverse() * frame()
	_walls.clear()
	_cut.clear()
	_hidden.clear()
	var space := _build.room(_storey)
	var height := space.size.y
	var length := space.size.z
	var half := space.end.x
	var nose := nose()
	var middle := (length + nose) * 0.5
	var full := length - nose
	var wide := half * 2.0 + _WALL * 2.0
	var paper: Dictionary = Catalog.WALLPAPERS[_build.wallpaper] if _build.wallpaper > 0 else _WALL_LOOKS[_build.levels["walls"]]
	var ground: Dictionary = Catalog.FLOORINGS[_build.flooring] if _build.flooring > 0 else _FLOOR_LOOKS[_build.levels["floor"]]
	var trim: Color = paper["second"]

	# 碰撞用五块整板，窗户只是看得穿。
	var origin := room_origin()
	var blocks: Array = [
			[Vector3(0, -_WALL * 0.5, middle), Vector3(wide, _WALL, full)],
			[Vector3(0, height + _WALL * 0.5, middle), Vector3(wide, _WALL, full)],
			[Vector3(-half - _WALL * 0.5, height * 0.5, middle), Vector3(_WALL, height, full)],
			[Vector3(half + _WALL * 0.5, height * 0.5, middle), Vector3(_WALL, height, full)],
			[Vector3(0, height * 0.5, length + _WALL * 0.5), Vector3(wide, height, _WALL)],
			[Vector3(0, height * 0.5, nose + (0.2 if _storey == 0 else 0.0)), Vector3(wide, height, 0.4 if _storey == 0 else 0.1)]]
	if _storey == 0:
		blocks.append([Vector3(-half * 0.52, 0.4, nose + 0.86), Vector3(half * 0.62, 0.8, 0.44)])
	for block: Array in blocks:
		Shapes.add_blocker(room, block[0] + origin, block[1])

	var floor_mesh := _add_surface(room, [[Vector3(0, -_WALL * 0.5, middle), Vector3(wide, _WALL, full)]], ground)
	floor_mesh.name = "Floor"
	var cockpit: Array = []
	if _storey == 0:
		_add_cockpit(cockpit, half, height, nose)
	_add_ladder(cockpit, height)
	if not cockpit.is_empty():
		Shapes.add_mesh(room, Shapes.merge(cockpit, false)).position = origin

	for wall: String in ["left", "right", "back", "front", "ceiling"]:
		var node := Node3D.new()
		node.name = wall.capitalize()
		room.add_child(node)
		_walls[wall] = node
	_add_surface(_walls["ceiling"], [[Vector3(0, height + _WALL * 0.5, middle), Vector3(wide, _WALL, full)]],
		{"color": paper["color"].lightened(0.25), "second": paper["color"], "pattern": "planks"})
	_add_surface(_walls["back"], [[Vector3(0, height * 0.5, length + _WALL * 0.5), Vector3(wide, height, _WALL)]], paper)
	Shapes.add_mesh(_walls["back"], Shapes.merge([
		[Vector3(0, 0.05, length - 0.012), Vector3(half * 2, 0.10, 0.024), trim],
		[Vector3(0, height - 0.03, length - 0.012), Vector3(half * 2, 0.06, 0.024), trim]], false)).position = origin
	if in_wagon():
		# 车厢的门在车尾，和外面看到的是同一扇。
		Shapes.add_mesh(_walls["back"], Shapes.merge([
			[Vector3(0, 0.92, length - 0.02), Vector3(0.84, 1.84, 0.03), trim],
			[Vector3(0, 0.90, length - 0.04), Vector3(0.72, 1.76, 0.03), Shapes.WOOD],
			[Vector3(0, 1.35, length - 0.06), Vector3(0.42, 0.46, 0.02), Shapes.GLASS],
			[Vector3(0.28, 0.88, length - 0.08), Vector3(0.05, 0.05, 0.08), Shapes.YELLOW, Shapes.BALL]], false)).position = origin
	if _storey == 0:
		_add_surface(_walls["front"], [[Vector3(0, height - 0.09, nose + 0.02), Vector3(wide, 0.18, _WALL)]], paper)
	else:
		_build_front_window(half, height, nose, paper, trim)
	for side in _SIDES:
		_build_side(side, half, height, nose, length, paper, trim)
	if _build.levels["walls"] >= 3:
		_add_string_lights(half, height, length)

	if _build.levels["floor"] >= 2:
		var rug: Array = []
		for layer: Array in [[0.0, Shapes.CLOTH], [0.10, Shapes.CREAM], [0.17, Shapes.CLOTH]]:
			rug.append([Vector3(0, 0.003 + layer[0] * 0.02, length * 0.5), Vector3(0.62 - layer[0], 0.006, length - 0.5 - layer[0]), layer[1], Shapes.SLAB])
		Shapes.add_mesh(room, Shapes.merge(rug, false)).position = origin
	_build_furniture(room)


## 一组方块铺上同一种花纹。
func _add_surface(parent: Node3D, blocks: Array, look: Dictionary) -> MeshInstance3D:
	var parts := blocks.map(func(block: Array) -> Array: return [block[0], block[1], Color.WHITE, Shapes.SLAB])
	var part := Shapes.add_mesh(parent, Shapes.merge(parts, false))
	part.material_override = Surfaces.material(look)
	part.position = room_origin()
	return part


## 一面侧墙：窗与窗之间是整块的墙，好挂东西。
func _build_side(side: float, half: float, height: float, nose: float, length: float, paper: Dictionary, trim: Color) -> void:
	var node := _walls["left" if side < 0 else "right"]
	var x := side * (half + _WALL * 0.5)
	# 驾驶位一扇大窗，后面每隔一米半左右一扇小窗。
	var windows: Array[Vector2] = [Vector2(nose + 0.42, -0.22)]
	var count := maxi(1, roundi(length / 1.7))
	for i in count:
		var z := length * (i + 0.5) / count
		windows.append(Vector2(z - 0.32, z + 0.32))
	var blocks: Array = [
		[Vector3(x, _WINDOW.x * 0.5, (nose + length) * 0.5), Vector3(_WALL, _WINDOW.x, length - nose)],
		[Vector3(x, (_WINDOW.y + height) * 0.5, (nose + length) * 0.5), Vector3(_WALL, height - _WINDOW.y, length - nose)]]
	var middle := (_WINDOW.x + _WINDOW.y) * 0.5
	var tall := _WINDOW.y - _WINDOW.x
	var frames: Array = []
	var start := nose
	for window in windows:
		blocks.append([Vector3(x, middle, (start + window.x) * 0.5), Vector3(_WALL, tall, window.x - start)])
		start = window.y
		var center := (window.x + window.y) * 0.5
		var wide := window.y - window.x
		for y: float in [_WINDOW.x, _WINDOW.y]:
			frames.append([Vector3(x, y, center), Vector3(_WALL + 0.03, 0.045, wide + 0.05), trim])
		for z: float in [window.x, window.y]:
			frames.append([Vector3(x, middle, z), Vector3(_WALL + 0.03, tall, 0.045), trim])
		if window.x > 0.0:
			frames.append([Vector3(x, middle, center), Vector3(0.03, tall, 0.03), trim])
			if _build.levels["walls"] >= 2:
				# 升级内饰送的小窗帘，收在窗户两边。
				for z: float in [window.x + 0.04, window.y - 0.04]:
					frames.append([Vector3(side * (half - 0.012), middle + 0.02, z), Vector3(0.03, tall + 0.08, 0.10), Shapes.CLOTH])
	blocks.append([Vector3(x, middle, (start + length) * 0.5), Vector3(_WALL, tall, length - start)])
	frames.append([Vector3(side * (half - 0.012), 0.05, length * 0.5), Vector3(0.024, 0.10, length), trim])
	_add_surface(node, blocks, paper)
	Shapes.add_mesh(node, Shapes.merge(frames, false)).position = room_origin()


## 楼上前面是一堵带大窗的墙，能看到路。
func _build_front_window(half: float, height: float, nose: float, paper: Dictionary, trim: Color) -> void:
	var z := nose - _WALL * 0.5
	var open := half * 0.62
	var middle := (_WINDOW.x + _WINDOW.y) * 0.5
	var tall := _WINDOW.y - _WINDOW.x
	_add_surface(_walls["front"], [
		[Vector3(0, _WINDOW.x * 0.5, z), Vector3(half * 2 + _WALL * 2, _WINDOW.x, _WALL)],
		[Vector3(0, (_WINDOW.y + height) * 0.5, z), Vector3(half * 2 + _WALL * 2, height - _WINDOW.y, _WALL)],
		[Vector3(-(open + half + _WALL) * 0.5, middle, z), Vector3(half + _WALL - open, tall, _WALL)],
		[Vector3((open + half + _WALL) * 0.5, middle, z), Vector3(half + _WALL - open, tall, _WALL)]], paper)
	var frames: Array = []
	for y: float in [_WINDOW.x, _WINDOW.y]:
		frames.append([Vector3(0, y, z), Vector3(open * 2 + 0.05, 0.045, _WALL + 0.03), trim])
	for x: float in [-open, 0.0, open]:
		frames.append([Vector3(x, middle, z), Vector3(0.045, tall, _WALL + 0.03), trim])
	Shapes.add_mesh(_walls["front"], Shapes.merge(frames, false)).position = room_origin()


## 靠右墙的梯子。能上楼就顶到天花板的洞口，能下楼就在地上开一个盖板。
func _add_ladder(parts: Array, height: float) -> void:
	if _build.storeys() == 1 or in_wagon():
		return
	var at := _ladder_at()
	var goes_up := _storey < _build.storeys() - 1
	var top := height if goes_up else 0.95
	for z: float in [-0.20, 0.20]:
		parts.append([at + Vector3(0, top * 0.5, z), Vector3(0.05, top, 0.05), Shapes.YELLOW])
	for i in floori(top / 0.27):
		parts.append([at + Vector3(0, 0.18 + i * 0.27, 0), Vector3(0.05, 0.04, 0.40), Shapes.STEEL])
	if goes_up:
		parts.append([at + Vector3(-0.22, height - 0.012, 0), Vector3(0.62, 0.02, 0.62), Shapes.BLACK, Shapes.SLAB])
	if _storey > 0:
		parts.append([at + Vector3(-0.22, 0.012, 0), Vector3(0.62, 0.02, 0.62), Shapes.DARK_STEEL, Shapes.SLAB])
		parts.append([at + Vector3(-0.42, 0.03, 0), Vector3(0.05, 0.03, 0.18), Shapes.YELLOW])


## 方向盘、驾驶座、仪表台和上面的小黄鸭。
func _add_cockpit(solid: Array, half: float, height: float, nose: float) -> void:
	var top := height * 0.40
	solid.append([Vector3(0, top * 0.5, nose + 0.18), Vector3(half * 2, top, 0.36), Shapes.DARK_WOOD])
	solid.append([Vector3(0, top + 0.02, nose + 0.20), Vector3(half * 2, 0.06, 0.46), Color(0.22, 0.17, 0.15), Shapes.ROUND])
	# 手套箱、收音机和几个旋钮。
	solid.append([Vector3(half * 0.5, top * 0.62, nose + 0.37), Vector3(half * 0.62, 0.20, 0.02), Shapes.WOOD])
	solid.append([Vector3(half * 0.5, top * 0.68, nose + 0.385), Vector3(0.12, 0.025, 0.02), Shapes.STEEL])
	solid.append([Vector3(0, top * 0.66, nose + 0.37), Vector3(0.24, 0.13, 0.03), Shapes.BLACK, Shapes.ROUND])
	solid.append([Vector3(0, top * 0.70, nose + 0.388), Vector3(0.16, 0.035, 0.01), Shapes.WARM_GLOW])
	for x: float in [-0.08, 0.08]:
		solid.append([Vector3(x, top * 0.59, nose + 0.39), Vector3(0.035, 0.03, 0.035), Shapes.STEEL, Shapes.ROD, Vector3(90, 0, 0)])
	var seat := -half * 0.52
	solid.append([Vector3(seat, top + 0.07, nose + 0.34), Vector3(0.36, 0.14, 0.12), Shapes.BLACK, Shapes.ROUND])
	solid.append([Vector3(seat, top + 0.08, nose + 0.395), Vector3(0.24, 0.06, 0.01), Shapes.WARM_GLOW])
	var wheel := Vector3(seat, top + 0.02, nose + 0.48)
	for i in 16:
		var angle := TAU * i / 16.0
		solid.append([wheel + Vector3(cos(angle) * 0.17, sin(angle) * 0.15, sin(angle) * -0.07), Vector3(0.05, 0.05, 0.05), Shapes.BLACK, Shapes.BALL])
	solid.append([wheel, Vector3(0.09, 0.09, 0.05), Shapes.DARK_STEEL, Shapes.BALL])
	solid.append([wheel, Vector3(0.32, 0.03, 0.03), Shapes.DARK_STEEL])
	solid.append([Vector3(half * 0.4, top + 0.08, nose + 0.24), Vector3(0.10, 0.10, 0.10), Shapes.YELLOW, Shapes.BALL])
	solid.append([Vector3(half * 0.4, top + 0.15, nose + 0.22), Vector3(0.07, 0.07, 0.07), Shapes.YELLOW, Shapes.BALL])
	solid.append([Vector3(seat, 0.22, nose + 0.84), Vector3(half * 0.62, 0.24, 0.40), Shapes.DARK_WOOD])
	solid.append([Vector3(seat, 0.36, nose + 0.84), Vector3(half * 0.56, 0.08, 0.38), Shapes.CLOTH])
	solid.append([Vector3(seat, 0.66, nose + 1.05), Vector3(half * 0.56, 0.60, 0.09), Shapes.CLOTH, Shapes.BOX, Vector3(8, 0, 0)])
	solid.append([Vector3(seat, 1.02, nose + 1.09), Vector3(half * 0.30, 0.14, 0.08), Shapes.CLOTH, Shapes.BOX, Vector3(8, 0, 0)])
	if _build.body == "taxi":
		# 挡风玻璃外面看得见车头盖。
		solid.append([Vector3(0, 0.44, nose - 0.55), Vector3(half * 2.0, 0.14, 0.80), Catalog.PAINTS[_build.paint]["color"], Shapes.ROUND])


func _add_string_lights(half: float, height: float, length: float) -> void:
	for side in _SIDES:
		var bulbs: Array = []
		for i in floori(length / 0.3):
			bulbs.append([Vector3(side * (half - 0.05), height - 0.08 - 0.05 * (i % 2), 0.2 + i * 0.3),
				Vector3.ONE * 0.06, _LIGHT_COLORS[i % _LIGHT_COLORS.size()], Shapes.BALL])
		Shapes.add_mesh(_walls["left" if side < 0 else "right"], Shapes.merge(bulbs, false)).position = room_origin()


func _build_furniture(room: StaticBody3D) -> void:
	_furniture.clear()
	_moving.clear()
	_junk = null
	_junk_shown = ""
	var lights := 0
	for i in _build.placed.size():
		var item := _build.placed[i]
		if item.storey != _storey:
			continue
		var model := make_furniture(item, lights < _MAX_LIGHTS)
		lights += 1 if model.has_node("Light") else 0
		room.add_child(model)
		_furniture[i] = model
		if PartModels.MOVING.has(item.id):
			_moving[item.id] = model.get_node("Moving")
		if item.on() != "floor":
			continue
		# 只有地上的东西挡人，盒子比外形略小，走过时不会被边角勾住。
		var own := Catalog.bounds(item.id)
		var collider := Shapes.add_blocker(room, Vector3.ZERO, Vector3(maxf(0.1, own.size.x - 0.06), own.size.y, maxf(0.1, own.size.z - 0.06)))
		collider.transform = Transform3D(Basis.IDENTITY, room_origin(item.storey)) * item.pose() * Transform3D(Basis.IDENTITY, own.get_center())


## 一件东西的模型，位置是车自己的坐标。关着的灯不亮。
func make_furniture(item: Placement, lit := false) -> Node3D:
	var is_lamp: bool = Catalog.FACILITIES[item.id].get("use") == "lamp"
	var model := Shapes.model(PartModels.unlit(item.id) if is_lamp and item.off else PartModels.FACILITIES[item.id])
	model.transform = Transform3D(Basis.IDENTITY, room_origin(item.storey)) * item.pose()
	if PartModels.MOVING.has(item.id):
		var part := Shapes.model(PartModels.MOVING[item.id]["parts"])
		part.name = "Moving"
		part.position = PartModels.MOVING[item.id]["at"]
		model.add_child(part)
	if is_lamp and not item.off and lit:
		var glow := PartModels.glow_of(item.id)
		var light := OmniLight3D.new()
		light.name = "Light"
		light.light_color = glow[1]
		light.light_energy = _LAMP_ENERGY
		light.omni_range = 2.6
		light.position = glow[0] + Vector3(0.12, 0, 0)
		model.add_child(light)
	return model


# ---- 机器 ----

## 机器在干活时转起来，分解机里能看见正在分解的那件垃圾慢慢沉下去。
func animate_machines(factory: Factory, delta: float) -> void:
	_time += delta
	for id in _moving:
		var part := _moving[id]
		var info := PartModels.MOVING[id]
		if not factory.is_working(id):
			continue
		var pace := minf(3.0, factory.speed(id))
		if info.has("axis"):
			part.rotate_object_local(info["axis"], delta * 4.0 * pace)
		else:
			part.position.y = info["at"].y + sin(_time * 5.0 * pace) * float(info["bob"])
		if id == "drone":
			# 在外面飞的时候，机座是空的。
			part.visible = false
	if _moving.has("drone") and not factory.is_working("drone"):
		_moving["drone"].visible = true
	_show_junk(factory)


func _show_junk(factory: Factory) -> void:
	var prop: String = factory.jobs["grinder"]["item"] if factory.jobs.has("grinder") else ""
	if prop != _junk_shown:
		_junk_shown = prop
		if _junk != null:
			_junk.queue_free()
			_junk = null
		if prop != "" and _moving.has("grinder"):
			_junk = Shapes.model(Props.ALL[prop]["parts"])
			var box := Props.bounds(prop)
			_junk.scale = Vector3.ONE * 0.42 / maxf(box.size.x, maxf(box.size.y, box.size.z))
			_moving["grinder"].get_parent().add_child(_junk)
	if _junk != null:
		var sink := factory.progress("grinder")
		_junk.position = Vector3(randf_range(-0.01, 0.01), lerpf(0.86, 0.50, sink), randf_range(-0.01, 0.01))


## 机器的位置，世界坐标，用来飘数字。
func machine_position(id: String) -> Vector3:
	return _moving[id].global_position + Vector3.UP * 0.35 if _moving.has(id) else position
