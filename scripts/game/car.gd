class_name Car
extends Node3D
## 面包车。这个节点永远停在世界原点，不移动也不旋转；
## 进出车只切换“外壳”和“车内”两套模型。改造后整套重建，不做局部修补。

const ENTER_DISTANCE := 2.0
const FLOOR_Y := 0.5
const DRIVER_SPOT := Vector3(0.0, FLOOR_Y + 0.01, -1.2)

const CELL := 0.5
const INNER_HALF_WIDTH := 0.85
const INNER_FRONT := -2.4
const INNER_HEIGHT := 1.95

const _FRONT := -2.6
const _GRID_FRONT := -0.9
const _WALL := 0.08
const _SIDES: Array[float] = [-1.0, 1.0]
const _WALL_COLORS: Array[Color] = [
	Greybox.INTERIOR, Greybox.WOOD, Greybox.CREAM, Greybox.CREAM]
const _FLOOR_COLORS: Array[Color] = [Greybox.RUST, Greybox.DARK_WOOD, Greybox.DARK_WOOD]
const _LIGHT_COLORS: Array[Color] = [
	Greybox.WARM_GLOW, Greybox.PINK_GLOW, Greybox.BLUE_GLOW, Greybox.FIRE_GLOW]

## 两个下车点，第一个被挡住就用第二个。
const EXIT_SPOTS: Array[Vector3] = [Vector3(2.2, 0.05, -0.5), Vector3(-2.2, 0.05, -0.5)]

var _rows := Catalog.BASE_ROWS
var _inside := true
var _exterior: StaticBody3D
var _interior: StaticBody3D
## 俯视布置时要藏起来的部分。
var _ceiling: Node3D
var _grid: Node3D
var _furniture: Array[Node3D] = []


## 按改造状态重建整辆车。
func rebuild(build: CarBuild) -> void:
	_rows = build.rows()
	for body: StaticBody3D in [_exterior, _interior]:
		if body != null:
			body.free()
	_exterior = _build_exterior(build)
	_interior = _build_interior(build)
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


func inner_back() -> float:
	return _GRID_FRONT + _rows * CELL + 0.1


## 一块占地的中心，在地板上。
static func area_center(area: Rect2i) -> Vector3:
	return Vector3(
		(area.position.x + area.size.x * 0.5 - Catalog.COLUMNS * 0.5) * CELL,
		FLOOR_Y,
		_GRID_FRONT + (area.position.y + area.size.y * 0.5) * CELL)


## 地板上一点对应的格子坐标，带小数。
static func to_grid(point: Vector3) -> Vector2:
	return Vector2(point.x / CELL + Catalog.COLUMNS * 0.5, (point.z - _GRID_FRONT) / CELL)


## 从车外一点到车身边缘的距离。
func distance_to(point: Vector3) -> float:
	var outside := Vector2(
		maxf(absf(point.x) - 1.0, 0.0),
		maxf(maxf(_FRONT - point.z, point.z - _outer_back()), 0.0))
	return outside.length()


func _outer_back() -> float:
	return inner_back() + 0.4


## 禁用后节点会同时退出物理世界，看不见的那套模型不会挡人。
func _set_active(body: StaticBody3D, active: bool) -> void:
	body.visible = active
	body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _build_exterior(build: CarBuild) -> StaticBody3D:
	var shell := StaticBody3D.new()
	shell.name = "Exterior"
	add_child(shell)
	var paint: Color = Catalog.PAINTS[build.paint]["color"]
	var back := _outer_back()
	var length := back - _FRONT
	var middle := (back + _FRONT) * 0.5
	Greybox.add_solid_cube(shell, Vector3(0, 1.05, middle), Vector3(2, 1.2, length), paint)
	Greybox.add_solid_cube(shell, Vector3(0, 2.1, middle + 0.2), Vector3(1.9, 0.9, length - 0.6), paint)
	Greybox.add_cube(shell, Vector3(0, 2.1, -2.12), Vector3(1.7, 0.65, 0.06), Greybox.GLASS)

	var big_wheels: bool = build.levels["suspension"] > 0
	for side in _SIDES:
		Greybox.add_cube(shell, Vector3(side * 0.96, 2.1, middle - 0.1),
			Vector3(0.04, 0.55, length - 1.8), Greybox.GLASS)
		Greybox.add_cube(shell, Vector3(side * 1.01, 1.1, -0.5), Vector3(0.04, 1, 1), Greybox.RUST)
		for z: float in [-1.6, back - 1.0]:
			shell.add_child(_make_wheel(Vector3(side * 0.95, 0.4, z), 0.5 if big_wheels else 0.4))
	_add_armor(shell, build.levels["armor"], back)
	_add_machinery(shell, build.levels)
	for slot in build.mounted:
		var model := PartModels.build(PartModels.MOUNTS[build.mounted[slot]])
		model.transform = _slot_transform(slot, build.mounted[slot])
		shell.add_child(model)
	return shell


func _add_armor(shell: StaticBody3D, level: int, back: float) -> void:
	if level == 0:
		return
	var color := Greybox.RUST if level == 1 else Greybox.DARK_STEEL
	var start := 0.15
	var count := floori((back - start) / 0.8)
	for side in _SIDES:
		for i in count:
			var z := start + 0.4 + i * 0.8
			Greybox.add_cube(shell, Vector3(side * 1.03, 1.1, z), Vector3(0.05, 0.8, 0.72), color)
			if level >= 2:
				Greybox.add_cube(shell, Vector3(side * 1.0, 2.1, z), Vector3(0.05, 0.16, 0.76), color)
			if level >= 3:
				Greybox.add_cube(shell, Vector3(side * 1.18, 0.9, z), Vector3(0.28, 0.07, 0.07), Greybox.STEEL)
		Greybox.add_cube(shell, Vector3(side * 1.03, 1.1, -1.8), Vector3(0.05, 0.5, 1.2), color)


## 发动机和电瓶升级后，车外也看得出来。
func _add_machinery(shell: StaticBody3D, levels: Dictionary[String, int]) -> void:
	for i in levels["engine"]:
		Greybox.add_cube(shell, Vector3(-0.5 + i * 0.5, 1.72, -2.42), Vector3(0.34, 0.16, 0.3), Greybox.STEEL)
	if levels["engine"] >= 2:
		Greybox.add_cube(shell, Vector3(-1.06, 1.9, -1.55), Vector3(0.12, 1.7, 0.12), Greybox.STEEL)
	for i in levels["battery"]:
		Greybox.add_cube(shell, Vector3(1.04, 0.62, 0.0 + i * 0.36), Vector3(0.14, 0.26, 0.3), Greybox.PANEL)


## 每个挂载位的位置和朝向，约定见 PartModels.MOUNTS。
func _slot_transform(slot: String, id: String) -> Transform3D:
	var back := _outer_back()
	match slot:
		"nose":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.8, _FRONT))
		"rear":
			# 能装侧面的挂件都是 +X 朝外，装到车尾要转过来。
			var faces_side: bool = "left" in Catalog.MOUNTS[id]["fits"]
			return Transform3D(Basis(Vector3.UP, -PI * 0.5 if faces_side else 0.0), Vector3(0, 1.3, back + 0.05))
		"left":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(-1.05, 1.3, back - 1.8))
		"right":
			return Transform3D(Basis.IDENTITY, Vector3(1.05, 1.3, back - 1.8))
	# 车顶位从前往后每隔 1.2 米一个，加长车厢后往后多出来。
	var order := int(slot.trim_prefix("roof")) - 1
	return Transform3D(Basis.IDENTITY, Vector3(0, 2.55, -0.9 + order * 1.2))


func _make_wheel(center: Vector3, radius: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.28
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.material = Greybox.material(Greybox.GLASS)
	var wheel := MeshInstance3D.new()
	wheel.mesh = mesh
	wheel.position = Vector3(center.x, radius, center.z)
	wheel.rotation_degrees.z = 90.0
	return wheel


func _build_interior(build: CarBuild) -> StaticBody3D:
	var room := StaticBody3D.new()
	room.name = "Interior"
	add_child(room)
	_ceiling = Node3D.new()
	room.add_child(_ceiling)

	var walls: Color = _WALL_COLORS[build.levels["walls"]]
	var back := inner_back()
	var length := back - INNER_FRONT
	var middle_z := (back + INNER_FRONT) * 0.5
	var middle_y := FLOOR_Y + INNER_HEIGHT * 0.5
	var ceiling_y := FLOOR_Y + INNER_HEIGHT
	var width := INNER_HALF_WIDTH * 2.0
	var outer_width := width + _WALL * 2.0

	Greybox.add_solid_cube(room, Vector3(0, FLOOR_Y - _WALL * 0.5, middle_z),
		Vector3(width, _WALL, length), _FLOOR_COLORS[build.levels["floor"]])
	Greybox.add_blocker(room, Vector3(0, ceiling_y + _WALL * 0.5, middle_z),
		Vector3(outer_width, _WALL, length + _WALL * 2.0))
	Greybox.add_cube(_ceiling, Vector3(0, ceiling_y + _WALL * 0.5, middle_z),
		Vector3(outer_width, _WALL, length + _WALL * 2.0), walls)

	const SILL := 0.95
	const HEADER := 0.3
	var posts: Array[float] = [INNER_FRONT + 0.05]
	var post := -0.9
	while post < back - 0.6:
		posts.append(post)
		post += 1.5
	posts.append(back - 0.15)
	for side in _SIDES:
		var x := side * (INNER_HALF_WIDTH + _WALL * 0.5)
		Greybox.add_cube(room, Vector3(x, FLOOR_Y + SILL * 0.5, middle_z), Vector3(_WALL, SILL, length), walls)
		Greybox.add_cube(room, Vector3(x, ceiling_y - HEADER * 0.5, middle_z),
			Vector3(_WALL, HEADER, length), walls)
		for z in posts:
			Greybox.add_cube(room, Vector3(x, middle_y, z), Vector3(_WALL, INNER_HEIGHT, 0.12), walls)
		Greybox.add_blocker(room, Vector3(x, middle_y, middle_z), Vector3(_WALL, INNER_HEIGHT, length))
		if build.levels["walls"] >= 2:
			_add_curtains(room, side, posts, ceiling_y)
		if build.levels["walls"] >= 3:
			_add_string_lights(side, back, ceiling_y)

	# 不开后窗，避免看到路面尽头。
	Greybox.add_solid_cube(room, Vector3(0, middle_y, back + _WALL * 0.5),
		Vector3(outer_width, INNER_HEIGHT, _WALL), walls)

	Greybox.add_solid_cube(room, Vector3(0, FLOOR_Y + 0.45, INNER_FRONT + 0.2),
		Vector3(width, 0.9, 0.4), Greybox.DARK_STEEL)
	Greybox.add_cube(_ceiling, Vector3(0, ceiling_y - 0.12, INNER_FRONT), Vector3(width, 0.24, _WALL), walls)
	Greybox.add_blocker(room, Vector3(0, middle_y, INNER_FRONT), Vector3(width, INNER_HEIGHT, _WALL))

	if build.levels["floor"] >= 2:
		Greybox.add_cube(room, Vector3(0, FLOOR_Y + 0.004, middle_z + 0.4),
			Vector3(1.1, 0.008, length - 1.2), Greybox.CLOTH)
		Greybox.add_cube(room, Vector3(0, FLOOR_Y + 0.006, middle_z + 0.4),
			Vector3(0.9, 0.008, length - 1.4), Greybox.CREAM)
	_build_grid(room)
	_build_furniture(room, build)
	return room


func _add_curtains(room: Node3D, side: float, posts: Array[float], ceiling_y: float) -> void:
	for i in range(1, posts.size()):
		Greybox.add_cube(room, Vector3(side * (INNER_HALF_WIDTH - 0.02), ceiling_y - 0.6, posts[i] - 0.18),
			Vector3(0.03, 0.85, 0.24), Greybox.CLOTH)


func _add_string_lights(side: float, back: float, ceiling_y: float) -> void:
	var count := floori((back - INNER_FRONT) / 0.3)
	for i in count:
		Greybox.add_cube(_ceiling,
			Vector3(side * (INNER_HALF_WIDTH - 0.05), ceiling_y - 0.08 - 0.05 * (i % 2), INNER_FRONT + 0.2 + i * 0.3),
			Vector3.ONE * 0.05, _LIGHT_COLORS[i % _LIGHT_COLORS.size()])


## 0.5 米的格子线，只在俯视布置时显示。
func _build_grid(room: Node3D) -> void:
	_grid = Node3D.new()
	room.add_child(_grid)
	var width := Catalog.COLUMNS * CELL
	var length := _rows * CELL
	for i in _rows + 1:
		Greybox.add_cube(_grid, Vector3(0, FLOOR_Y + 0.012, _GRID_FRONT + i * CELL),
			Vector3(width, 0.006, 0.015), Greybox.LINE)
	for i in Catalog.COLUMNS + 1:
		Greybox.add_cube(_grid, Vector3(-width * 0.5 + i * CELL, FLOOR_Y + 0.012, _GRID_FRONT + length * 0.5),
			Vector3(0.015, 0.006, length), Greybox.LINE)


func _build_furniture(room: StaticBody3D, build: CarBuild) -> void:
	_furniture.clear()
	for item in build.placed:
		var model := make_furniture(item.id, item.area(), item.turns)
		room.add_child(model)
		_furniture.append(model)
		# 家具只有静态盒状碰撞体，略小于格子，人在过道里不会被边角卡住。
		var size := Vector2(item.area().size) * CELL - Vector2.ONE * 0.04
		Greybox.add_blocker(room, area_center(item.area()) + Vector3.UP * 0.8, Vector3(size.x, 1.6, size.y))


static func make_furniture(id: String, area: Rect2i, turns: int) -> Node3D:
	var model := PartModels.build(PartModels.FACILITIES[id])
	model.position = area_center(area)
	model.rotation_degrees.y = -90.0 * turns
	return model
