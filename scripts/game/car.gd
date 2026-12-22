class_name Car
extends Node3D
## 玩家的车，三种车身共用。车头朝自己的 -Z，开到哪里这个节点就跟到哪里；
## 名字带 local 的函数和格子用车自己的坐标，其余用世界坐标。
## 进出车只切换“外壳”和“车内”两套模型。改造后整套重建，不做局部修补。

const ENTER_DISTANCE := 2.0
const CELL := Catalog.CELL

const _WALL := 0.08
const _SIDES: Array[float] = [-1.0, 1.0]
const _WALL_COLORS: Array[Color] = [
	Shapes.INTERIOR, Shapes.WOOD, Shapes.CREAM, Shapes.CREAM]
const _FLOOR_COLORS: Array[Color] = [Shapes.RUST, Shapes.DARK_WOOD, Shapes.DARK_WOOD]
const _LIGHT_COLORS: Array[Color] = [
	Shapes.WARM_GLOW, Shapes.PINK_GLOW, Shapes.BLUE_GLOW, Shapes.FIRE_GLOW]

var _build: CarBuild
var _info: Dictionary
var _span := Vector2.ZERO
var _boxes: Array[AABB] = []
var _inside := true
var _exterior: StaticBody3D
var _interior: StaticBody3D
## 俯视布置时要藏起来的部分。
var _ceiling: Node3D
var _grid: Node3D
var _furniture: Array[Node3D] = []
var _mounts: Dictionary[String, Node3D] = {}
var _welds: MeshInstance3D
## 机器会动的部分，编号见 PartModels.MOVING。
var _moving: Dictionary[String, Node3D] = {}
## 分解机里正在分解的那件垃圾。
var _junk: MeshInstance3D
var _junk_shown := ""
var _time := 0.0


## 按改造状态重建整辆车。turret_gun 是换到炮塔上的武器，可以为空。
func rebuild(build: CarBuild, turret_gun: Weapon = null) -> void:
	_build = build
	_info = Catalog.BODIES[build.body]
	_span = Catalog.inner_span(build.body, build.rows())
	_boxes = Catalog.body_boxes(build.body, build.rows())
	for body: StaticBody3D in [_exterior, _interior]:
		if body != null:
			body.free()
	_build_exterior(turret_gun)
	_build_interior()
	refresh_welds()
	set_layout_view(false)
	show_interior(_inside)


func show_interior(inside: bool) -> void:
	_inside = inside
	_set_active(_exterior, not inside)
	_set_active(_interior, inside)


## 俯视布置：掀开车顶，显示格子线。
func set_layout_view(enabled: bool) -> void:
	_ceiling.visible = not enabled
	_grid.visible = enabled


## 正在搬动的那一件先藏起来，-1 表示全部显示。
func hide_furniture(index: int) -> void:
	for i in _furniture.size():
		_furniture[i].visible = i != index


## 焊接时每贴一件就刷新，不用重建整辆车。shown 是要画出来的部件，默认全部。
func refresh_welds(shown: Assembly = null) -> void:
	if _welds != null:
		_welds.queue_free()
	_welds = Shapes.assembly(shown if shown != null else _build.welded)
	_exterior.add_child(_welds)


# ---- 尺寸 ----

func floor_y() -> float:
	return _info["floor"]


func inner_height() -> float:
	return _info["height"]


func half_width() -> float:
	return _info["half"]


func inner_front() -> float:
	return _span.x


func inner_back() -> float:
	return _span.y


func outer_front() -> float:
	return _boxes[0].position.z


func outer_back() -> float:
	return _boxes[0].end.z


func driver_spot() -> Vector3:
	return transform * Vector3(0.0, floor_y() + 0.01, _info["grid"] - (0.3 if _info["walk"] else 0.35))


## 几个下车点，前面的被挡住就用后面的。
func exit_spots() -> Array[Vector3]:
	var side := half_width() + 1.2
	var spots: Array[Vector3] = []
	for at: Vector3 in [Vector3(side, 0, -0.5), Vector3(-side, 0, -0.5), Vector3(side, 0, 1.2), Vector3(-side, 0, 1.2),
			Vector3(0, 0, outer_back() + 1.0), Vector3(0, 0, outer_front() - 1.0)]:
		spots.append(transform * at + Vector3.UP * 0.05)
	return spots


## 车身的外框，车自己的坐标。
func outline_box() -> AABB:
	return _boxes[0].merge(_boxes[1])


func covers(point: Vector3, radius: float) -> bool:
	var local := transform.affine_inverse() * point
	return absf(local.x) < half_width() + radius and local.z > outer_front() - radius and local.z < outer_back() + radius


## 把车身里的一点推到最近的侧面外。
func push_out(point: Vector3, radius: float) -> Vector3:
	var local := transform.affine_inverse() * point
	var side := 1.0 if local.x >= 0.0 else -1.0
	local.x = side * (half_width() + radius + 0.1)
	return transform * local


## 让碰撞查询跳过车自己。
func shell_rid() -> RID:
	return _exterior.get_rid()


## 一块占地的中心，在地板上，车自己的坐标。
func area_center(area: Rect2i) -> Vector3:
	return Vector3(
		(area.position.x + area.size.x * 0.5 - _build.columns() * 0.5) * CELL,
		floor_y(),
		_info["grid"] + (area.position.y + area.size.y * 0.5) * CELL)


## 地板上一点（车自己的坐标）对应的格子坐标，带小数。
func to_grid(point: Vector3) -> Vector2:
	return Vector2(point.x / CELL + _build.columns() * 0.5, (point.z - _info["grid"]) / CELL)


## 车身外缘离这一点最近的地方，在地面上。
func nearest_point(point: Vector3) -> Vector3:
	var local := transform.affine_inverse() * point
	return transform * Vector3(clampf(local.x, -half_width(), half_width()), 0,
		clampf(local.z, outer_front(), outer_back()))


func distance_to(point: Vector3) -> float:
	var edge := nearest_point(point)
	return Vector2(point.x - edge.x, point.z - edge.z).length()


## 炮塔的可转动部分。换了武器时下面有名为 Gun 的节点。
func turret(slot: String) -> Node3D:
	return _mounts.get(slot)


## 每个挂载位的位置和朝向，约定见 PartModels.MOUNTS。
func slot_transform(slot: String, id: String) -> Transform3D:
	var half := half_width()
	var middle_y := (_boxes[0].position.y + _boxes[0].end.y) * 0.5 + 0.2
	match slot:
		"nose":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0, middle_y - 0.25, outer_front()))
		"rear":
			# 能装侧面的挂件都是 +X 朝外，装到车尾要转过来。
			var faces_side: bool = "left" in Catalog.MOUNTS[id]["fits"]
			return Transform3D(Basis(Vector3.UP, -PI * 0.5 if faces_side else 0.0), Vector3(0, middle_y, outer_back() + 0.05))
		"left":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(-half - 0.05, middle_y, outer_back() - 1.8))
		"right":
			return Transform3D(Basis.IDENTITY, Vector3(half + 0.05, middle_y, outer_back() - 1.8))
	# 车顶位从前往后每隔 1.2 米一个，加长车厢后往后多出来。
	var order := int(slot.trim_prefix("roof")) - 1
	var start := _boxes[1].get_center().z if not _info["walk"] else outer_front() + 1.7
	return Transform3D(Basis.IDENTITY, Vector3(0, _boxes[1].end.y, start + order * 1.2))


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
	var first_turret := true
	for slot in _build.mounted:
		var id := _build.mounted[slot]
		var gun := turret_gun if id == "turret" and first_turret else null
		if id == "turret":
			first_turret = false
		var model := make_mount(id, gun)
		model.transform = slot_transform(slot, id)
		_exterior.add_child(model)
		_mounts[slot] = model


static func make_mount(id: String, gun: Weapon = null) -> Node3D:
	var root := Node3D.new()
	if gun == null:
		root.add_child(Shapes.model(PartModels.MOUNTS[id]))
		return root
	# 只留底座，上面架玩家拼的武器，枪口朝前。
	root.add_child(Shapes.model(PartModels.MOUNTS[id].slice(0, 2)))
	var holder := Node3D.new()
	holder.name = "Gun"
	holder.position = Vector3(0, 0.62, 0.1)
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * 1.4
	holder.add_child(Shapes.assembly(gun))
	root.add_child(holder)
	return root


## 车壳的全部外形零件，也用来画车身图标。
static func shell_parts(build: CarBuild) -> Array:
	var boxes := Catalog.body_boxes(build.body, build.rows())
	var low := boxes[0]
	var high := boxes[1]
	var paint: Color = Catalog.PAINTS[build.paint]["color"]
	var half: float = Catalog.BODIES[build.body]["half"]
	var front := low.position.z
	var back := low.end.z
	var parts: Array = [
		[low.get_center(), low.size, paint],
		[high.get_center(), high.size, paint],
		# 底盘和前后保险杠。
		[Vector3(0, low.position.y + 0.02, (front + back) * 0.5), Vector3(half * 2 - 0.1, 0.22, back - front - 0.1), Shapes.DARK_STEEL],
		[Vector3(0, low.position.y + 0.12, front - 0.06), Vector3(half * 2 + 0.06, 0.20, 0.18), Shapes.STEEL],
		[Vector3(0, low.position.y + 0.12, back + 0.06), Vector3(half * 2 + 0.06, 0.20, 0.18), Shapes.STEEL],
	]
	var lamp_y := low.position.y + low.size.y * 0.55
	for side in _SIDES:
		parts.append([Vector3(side * half * 0.72, lamp_y, front - 0.02), Vector3(0.28, 0.12, 0.28), Shapes.DARK_STEEL, Shapes.ROD, Vector3(90, 0, 0)])
		parts.append([Vector3(side * half * 0.72, lamp_y, front - 0.06), Vector3(0.22, 0.10, 0.22), Shapes.WARM_GLOW, Shapes.ROD, Vector3(90, 0, 0)])
		parts.append([Vector3(side * half * 0.82, lamp_y, back + 0.02), Vector3(0.16, 0.24, 0.08), Shapes.BAD_GLOW])
	match build.body:
		"taxi":
			_taxi_details(parts, low, high, half, paint)
		"van":
			_van_details(parts, low, high, half)
		"fire":
			_fire_details(parts, low, high, half)
	var radius: float = {"taxi": 0.36, "van": 0.42, "fire": 0.54}[build.body]
	if build.levels["suspension"] > 0:
		radius += 0.09
	var rear_axles: Array[float] = [back - 0.85]
	if build.body == "fire":
		rear_axles.append(back - 1.95)
	for z: float in [front + 0.85] + rear_axles:
		for side in _SIDES:
			parts.append([Vector3(side * (half - 0.05), radius, z), Vector3(radius * 2, 0.30, radius * 2), Shapes.BLACK, Shapes.ROD, Vector3(0, 0, 90)])
			parts.append([Vector3(side * (half + 0.07), radius, z), Vector3(radius, 0.10, radius), Shapes.STEEL, Shapes.ROD, Vector3(0, 0, 90)])
			parts.append([Vector3(side * (half + 0.01), radius * 1.9 + 0.06, z), Vector3(0.10, 0.10, radius * 2.3), Shapes.DARK_STEEL])
	_add_armor(parts, build.levels["armor"], low, high, half)
	_add_machinery(parts, build.levels, low, half)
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
		"length":
			var longer := Catalog.body_boxes(build.body, build.rows() + 2)
			for box in longer:
				parts.append([Vector3(0, box.get_center().y, box.end.z - 0.5), Vector3(box.size.x, box.size.y, 1.0), Shapes.CAR_BODY])
	return parts


static func _taxi_details(parts: Array, low: AABB, high: AABB, half: float, paint: Color) -> void:
	var glass_y := high.get_center().y - 0.02
	parts.append([Vector3(0, glass_y, high.position.z - 0.10), Vector3(high.size.x - 0.10, high.size.y * 0.86, 0.06), Shapes.GLASS, Shapes.BOX, Vector3(-28, 0, 0)])
	parts.append([Vector3(0, glass_y, high.end.z + 0.08), Vector3(high.size.x - 0.10, high.size.y * 0.80, 0.06), Shapes.GLASS, Shapes.BOX, Vector3(24, 0, 0)])
	# 玻璃后面补上斜的立柱，侧面看不会漏空。
	parts.append([Vector3(0, glass_y - 0.02, high.position.z + 0.06), Vector3(high.size.x - 0.02, high.size.y * 0.90, 0.28), paint, Shapes.BOX, Vector3(-28, 0, 0)])
	parts.append([Vector3(0, glass_y - 0.02, high.end.z - 0.08), Vector3(high.size.x - 0.02, high.size.y * 0.84, 0.28), paint, Shapes.BOX, Vector3(24, 0, 0)])
	for side in _SIDES:
		for i in 2:
			parts.append([Vector3(side * (high.end.x + 0.005), glass_y + 0.02, lerpf(high.position.z, high.end.z, 0.28 + i * 0.46)),
				Vector3(0.04, high.size.y * 0.62, high.size.z * 0.38), Shapes.GLASS])
		# 棋盘格饰条。
		for i in 14:
			parts.append([Vector3(side * (half + 0.008), low.end.y - 0.16 - 0.08 * (i % 2), lerpf(low.position.z + 1.3, low.end.z - 1.3, i / 13.0)),
				Vector3(0.02, 0.08, 0.13), Shapes.BLACK, Shapes.SLAB])
		parts.append([Vector3(side * (half + 0.08), 1.02, high.position.z + 0.02), Vector3(0.14, 0.12, 0.08), Shapes.BLACK])
	parts.append([Vector3(0, high.end.y + 0.10, high.position.z + 0.28), Vector3(0.56, 0.18, 0.18), Shapes.WARM_GLOW])
	parts.append([Vector3(0, low.end.y + 0.01, low.position.z + 0.55), Vector3(half * 1.4, 0.04, 0.80), Shapes.RUST])
	for i in 4:
		parts.append([Vector3(0, low.position.y + 0.26 + i * 0.07, low.position.z - 0.02), Vector3(half * 0.86, 0.03, 0.06), Shapes.DARK_STEEL])


static func _van_details(parts: Array, low: AABB, high: AABB, half: float) -> void:
	var glass_y := high.get_center().y - 0.03
	parts.append([Vector3(0, glass_y - 0.02, high.position.z - 0.10), Vector3(high.size.x - 0.14, high.size.y * 0.92, 0.06), Shapes.GLASS, Shapes.BOX, Vector3(-24, 0, 0)])
	parts.append([Vector3(0, glass_y, high.end.z + 0.01), Vector3(high.size.x - 0.5, high.size.y * 0.5, 0.04), Shapes.GLASS])
	for side in _SIDES:
		var count := floori(high.size.z / 0.95)
		for i in count:
			parts.append([Vector3(side * (high.end.x + 0.005), glass_y, high.position.z + 0.52 + i * 0.95), Vector3(0.04, high.size.y * 0.56, 0.74), Shapes.GLASS])
		parts.append([Vector3(side * (half + 0.01), low.get_center().y + 0.05, -0.55), Vector3(0.03, low.size.y * 0.80, 0.95), Shapes.RUST])
		parts.append([Vector3(side * (half + 0.04), low.get_center().y + 0.18, -0.24), Vector3(0.04, 0.05, 0.18), Shapes.STEEL])
		parts.append([Vector3(side * (half + 0.01), low.end.y - 0.10, low.get_center().z), Vector3(0.03, 0.08, low.size.z - 0.3), Shapes.CREAM])
		parts.append([Vector3(side * (half + 0.12), low.end.y + 0.12, low.position.z + 0.45), Vector3(0.18, 0.24, 0.08), Shapes.BLACK])
		parts.append([Vector3(side * (half - 0.16), high.end.y + 0.05, high.get_center().z), Vector3(0.06, 0.08, high.size.z - 0.3), Shapes.DARK_STEEL])
	for i in 4:
		parts.append([Vector3(0, low.position.y + 0.36 + i * 0.09, low.position.z - 0.02), Vector3(half * 0.86, 0.04, 0.06), Shapes.DARK_STEEL])


static func _fire_details(parts: Array, low: AABB, high: AABB, half: float) -> void:
	var glass_y := high.get_center().y
	parts.append([Vector3(0, glass_y - 0.02, high.position.z - 0.06), Vector3(high.size.x - 0.16, high.size.y * 0.90, 0.06), Shapes.GLASS, Shapes.BOX, Vector3(-14, 0, 0)])
	for side in _SIDES:
		parts.append([Vector3(side * (high.end.x + 0.005), glass_y, high.position.z + 0.75), Vector3(0.04, high.size.y * 0.62, 0.90), Shapes.GLASS])
		parts.append([Vector3(side * (half + 0.01), low.end.y - 0.06, low.get_center().z), Vector3(0.03, 0.14, low.size.z - 0.1), Shapes.WHITE])
		# 器材舱的卷帘门。
		var start := high.position.z + 1.7
		var count := floori((low.end.z - start - 0.2) / 1.05)
		for i in count:
			var z := start + 0.5 + i * 1.05
			for j in 5:
				parts.append([Vector3(side * (half + 0.012), low.position.y + 0.42 + j * 0.12, z), Vector3(0.03, 0.10, 0.90), Shapes.STEEL])
			parts.append([Vector3(side * (high.end.x + 0.01), glass_y, z), Vector3(0.03, high.size.y * 0.5, 0.86), Shapes.GLASS])
		# 车顶边上的梯子。
		for rail: float in [0.0, 0.26]:
			parts.append([Vector3(side * (half - 0.12 - rail), high.end.y + 0.10, high.get_center().z + 0.6), Vector3(0.05, 0.08, high.size.z - 1.5), Shapes.STEEL])
		var rungs := floori((high.size.z - 1.6) / 0.35)
		for i in rungs:
			parts.append([Vector3(side * (half - 0.25), high.end.y + 0.10, high.position.z + 1.5 + i * 0.35), Vector3(0.24, 0.04, 0.05), Shapes.STEEL])
		parts.append([Vector3(side * 0.42, high.end.y + 0.12, high.position.z + 0.35), Vector3(0.44, 0.18, 0.24), Shapes.BLUE_GLOW if side > 0 else Shapes.BAD_GLOW])
	parts.append([Vector3(0, high.end.y + 0.08, high.position.z + 0.35), Vector3(1.30, 0.10, 0.30), Shapes.DARK_STEEL])
	parts.append([Vector3(0, low.get_center().y + 0.1, low.position.z - 0.02), Vector3(half * 0.95, 0.36, 0.06), Shapes.DARK_STEEL])
	parts.append([Vector3(0.0, low.get_center().y, low.end.z + 0.08), Vector3(0.80, 0.22, 0.80), Shapes.RUST, Shapes.ROD, Vector3(90, 0, 0)])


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
	_ceiling = Node3D.new()
	room.add_child(_ceiling)

	var walls: Color = _WALL_COLORS[_build.levels["walls"]]
	var front := inner_front()
	var back := inner_back()
	var length := back - front
	var middle_z := (back + front) * 0.5
	var bottom := floor_y()
	var middle_y := bottom + inner_height() * 0.5
	var ceiling_y := bottom + inner_height()
	var half := _build.columns() * CELL * 0.5 + 0.10
	var width := half * 2.0
	var outer_width := width + _WALL * 2.0
	var solid: Array = []

	Shapes.add_blocker(room, Vector3(0, bottom - _WALL * 0.5, middle_z), Vector3(width, _WALL, length))
	solid.append([Vector3(0, bottom - _WALL * 0.5, middle_z), Vector3(width, _WALL, length), _FLOOR_COLORS[_build.levels["floor"]], Shapes.SLAB])
	for i in floori(length / 0.24):
		solid.append([Vector3(0, bottom + 0.001, front + 0.12 + i * 0.24), Vector3(width, 0.004, 0.012), _FLOOR_COLORS[_build.levels["floor"]].darkened(0.35), Shapes.SLAB])
	Shapes.add_blocker(room, Vector3(0, ceiling_y + _WALL * 0.5, middle_z), Vector3(outer_width, _WALL, length + _WALL * 2.0))
	Shapes.add_cube(_ceiling, Vector3(0, ceiling_y + _WALL * 0.5, middle_z), Vector3(outer_width, _WALL, length + _WALL * 2.0), walls)

	var sill := inner_height() * 0.48
	const HEADER := 0.22
	var posts: Array[float] = [front + 0.05]
	var post: float = _info["grid"]
	while post < back - 0.6:
		posts.append(post)
		post += 1.5
	posts.append(back - 0.15)
	for side in _SIDES:
		var x := side * (half + _WALL * 0.5)
		solid.append([Vector3(x, bottom + sill * 0.5, middle_z), Vector3(_WALL, sill, length), walls, Shapes.SLAB])
		solid.append([Vector3(x - side * 0.02, bottom + sill + 0.02, middle_z), Vector3(_WALL + 0.06, 0.05, length), walls.darkened(0.3)])
		solid.append([Vector3(x, ceiling_y - HEADER * 0.5, middle_z), Vector3(_WALL, HEADER, length), walls, Shapes.SLAB])
		for z in posts:
			solid.append([Vector3(x, middle_y, z), Vector3(_WALL, inner_height(), 0.12), walls.darkened(0.12), Shapes.SLAB])
		Shapes.add_blocker(room, Vector3(x, middle_y, middle_z), Vector3(_WALL, inner_height(), length))
		if _build.levels["walls"] >= 2:
			for i in range(1, posts.size()):
				solid.append([Vector3(side * (half - 0.02), ceiling_y - inner_height() * 0.3, posts[i] - 0.18), Vector3(0.05, inner_height() * 0.42, 0.26), Shapes.CLOTH])
		if _build.levels["walls"] >= 3:
			_add_string_lights(side * (half - 0.05), ceiling_y)

	# 不开后窗，避免看到路面尽头。
	Shapes.add_blocker(room, Vector3(0, middle_y, back + _WALL * 0.5), Vector3(outer_width, inner_height(), _WALL))
	solid.append([Vector3(0, middle_y, back + _WALL * 0.5), Vector3(outer_width, inner_height(), _WALL), walls, Shapes.SLAB])
	Shapes.add_blocker(room, Vector3(0, middle_y, front), Vector3(width, inner_height(), _WALL))
	Shapes.add_cube(_ceiling, Vector3(0, ceiling_y - 0.08, front), Vector3(width, 0.16, _WALL), walls)
	_add_cockpit(solid, half, bottom, front)
	if not _info["walk"]:
		Shapes.add_blocker(room, Vector3(0, bottom + 0.4, front + 0.2), Vector3(width, 0.8, 0.4))

	if _build.levels["floor"] >= 2:
		solid.append([Vector3(0, bottom + 0.006, middle_z + 0.4), Vector3(width - 0.6, 0.010, length - 1.2), Shapes.CLOTH, Shapes.SLAB])
		solid.append([Vector3(0, bottom + 0.009, middle_z + 0.4), Vector3(width - 0.8, 0.010, length - 1.4), Shapes.CREAM, Shapes.SLAB])
		solid.append([Vector3(0, bottom + 0.012, middle_z + 0.4), Vector3(width - 0.95, 0.010, length - 1.55), Shapes.CLOTH, Shapes.SLAB])
	Shapes.add_mesh(room, Shapes.merge(solid, false))
	_build_grid(room)
	_build_furniture(room)


## 方向盘、仪表台和挂在后视镜上的小东西。
func _add_cockpit(solid: Array, half: float, bottom: float, front: float) -> void:
	var top := bottom + inner_height() * 0.42
	solid.append([Vector3(0, (bottom + top) * 0.5, front + 0.18), Vector3(half * 2, top - bottom, 0.36), Shapes.DARK_STEEL])
	solid.append([Vector3(0, top + 0.02, front + 0.20), Vector3(half * 2, 0.05, 0.44), Shapes.BLACK])
	solid.append([Vector3(-half * 0.45, top + 0.07, front + 0.34), Vector3(0.32, 0.12, 0.10), Shapes.BLACK])
	solid.append([Vector3(-half * 0.45, top + 0.08, front + 0.395), Vector3(0.24, 0.06, 0.01), Shapes.WARM_GLOW])
	var wheel := Vector3(-half * 0.45, top + 0.02, front + 0.48)
	for i in 10:
		var angle := TAU * i / 10.0
		solid.append([wheel + Vector3(cos(angle) * 0.17, sin(angle) * 0.15, sin(angle) * -0.07), Vector3.ONE * 0.075, Shapes.BLACK, Shapes.BALL])
	solid.append([wheel, Vector3(0.32, 0.03, 0.03), Shapes.DARK_STEEL])
	solid.append([Vector3(half * 0.4, top + 0.08, front + 0.24), Vector3(0.10, 0.10, 0.10), Shapes.YELLOW, Shapes.BALL])
	solid.append([Vector3(half * 0.4, top + 0.15, front + 0.22), Vector3(0.07, 0.07, 0.07), Shapes.YELLOW, Shapes.BALL])
	if not _info["walk"]:
		for side in _SIDES:
			solid.append([Vector3(side * half * 0.5, bottom + 0.14, front + 0.86), Vector3(half * 0.8, 0.22, 0.34), Shapes.DARK_WOOD])


func _add_string_lights(x: float, ceiling_y: float) -> void:
	var bulbs: Array = []
	for i in floori((inner_back() - inner_front()) / 0.3):
		bulbs.append([Vector3(x, ceiling_y - 0.08 - 0.05 * (i % 2), inner_front() + 0.2 + i * 0.3),
			Vector3.ONE * 0.06, _LIGHT_COLORS[i % _LIGHT_COLORS.size()], Shapes.BALL])
	Shapes.add_mesh(_ceiling, Shapes.merge(bulbs, false))


## 0.5 米的格子线，只在俯视布置时显示。
func _build_grid(room: Node3D) -> void:
	_grid = Node3D.new()
	room.add_child(_grid)
	var rows := _build.rows()
	var width := _build.columns() * CELL
	var length := rows * CELL
	var y := floor_y() + 0.022
	var lines: Array = []
	for i in rows + 1:
		lines.append([Vector3(0, y, _info["grid"] + i * CELL), Vector3(width, 0.006, 0.02), Shapes.LINE, Shapes.SLAB])
	for i in _build.columns() + 1:
		lines.append([Vector3(-width * 0.5 + i * CELL, y, _info["grid"] + length * 0.5), Vector3(0.02, 0.006, length), Shapes.LINE, Shapes.SLAB])
	Shapes.add_mesh(_grid, Shapes.merge(lines, false))


func _build_furniture(room: StaticBody3D) -> void:
	_furniture.clear()
	_moving.clear()
	_junk = null
	_junk_shown = ""
	for item in _build.placed:
		var model := make_furniture(item.id, item.area(), item.turns)
		room.add_child(model)
		_furniture.append(model)
		if PartModels.MOVING.has(item.id):
			_moving[item.id] = model.get_node("Moving")
		# 家具只有静态盒状碰撞体，略小于格子，人在过道里不会被边角卡住。
		var size := Vector2(item.area().size) * CELL - Vector2.ONE * 0.04
		Shapes.add_blocker(room, area_center(item.area()) + Vector3.UP * 0.8, Vector3(size.x, 1.6, size.y))


func make_furniture(id: String, area: Rect2i, turns: int) -> Node3D:
	var model := Shapes.model(PartModels.FACILITIES[id])
	model.position = area_center(area)
	model.rotation_degrees.y = -90.0 * turns
	if PartModels.MOVING.has(id):
		var part := Shapes.model(PartModels.MOVING[id]["parts"])
		part.name = "Moving"
		part.position = PartModels.MOVING[id]["at"]
		model.add_child(part)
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
