class_name Car
extends Node3D
## 面包车。这个节点永远停在世界原点，不移动也不旋转；
## 进出车只切换“外壳”和“车内”两套模型。

const ENTER_DISTANCE := 3.5
const FLOOR_Y := 0.5
const DRIVER_SPOT := Vector3(0.0, FLOOR_Y + 0.01, -1.2)

const INNER_HALF_WIDTH := 0.85
const INNER_BACK := 2.2
const INNER_FRONT := -2.4
const INNER_HEIGHT := 1.95

const _WALL := 0.08
const _SIDES: Array[float] = [-1.0, 1.0]

## 两个下车点，第一个被挡住就用第二个。
const EXIT_SPOTS: Array[Vector3] = [Vector3(2.2, 0.05, -0.5), Vector3(-2.2, 0.05, -0.5)]

var _exterior: StaticBody3D
var _interior: StaticBody3D


func _ready() -> void:
	_exterior = _build_exterior()
	_interior = _build_interior()


func show_interior(inside: bool) -> void:
	_set_active(_exterior, not inside)
	_set_active(_interior, inside)


## 禁用后节点会同时退出物理世界，看不见的那套模型不会挡人。
func _set_active(body: StaticBody3D, active: bool) -> void:
	body.visible = active
	body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _build_exterior() -> StaticBody3D:
	var shell := StaticBody3D.new()
	shell.name = "Exterior"
	add_child(shell)
	Greybox.add_solid_cube(shell, Vector3(0, 1.05, 0), Vector3(2, 1.2, 5.2), Greybox.CAR_BODY)
	Greybox.add_solid_cube(shell, Vector3(0, 2.1, 0.2), Vector3(1.9, 0.9, 4.6), Greybox.CAR_BODY)
	Greybox.add_cube(shell, Vector3(0, 2.1, -2.12), Vector3(1.7, 0.65, 0.06), Greybox.GLASS)
	for side in _SIDES:
		Greybox.add_cube(shell, Vector3(side * 0.96, 2.1, -0.1), Vector3(0.04, 0.55, 3.4), Greybox.GLASS)
		Greybox.add_cube(shell, Vector3(side * 1.01, 1.1, -0.5), Vector3(0.04, 1, 1), Greybox.RUST)
		for z: float in [-1.6, 1.6]:
			shell.add_child(_make_wheel(Vector3(side * 0.95, 0.4, z)))
	return shell


func _make_wheel(center: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.4
	mesh.bottom_radius = 0.4
	mesh.height = 0.28
	mesh.radial_segments = 16
	mesh.rings = 1
	mesh.material = Greybox.material(Greybox.GLASS)
	var wheel := MeshInstance3D.new()
	wheel.mesh = mesh
	wheel.position = center
	wheel.rotation_degrees.z = 90.0
	return wheel


func _build_interior() -> StaticBody3D:
	var room := StaticBody3D.new()
	room.name = "Interior"
	add_child(room)

	var length := INNER_BACK - INNER_FRONT
	var middle_z := (INNER_BACK + INNER_FRONT) * 0.5
	var middle_y := FLOOR_Y + INNER_HEIGHT * 0.5
	var ceiling_y := FLOOR_Y + INNER_HEIGHT
	var width := INNER_HALF_WIDTH * 2.0
	var outer_width := width + _WALL * 2.0

	Greybox.add_solid_cube(room, Vector3(0, FLOOR_Y - _WALL * 0.5, middle_z),
		Vector3(width, _WALL, length), Greybox.RUST)
	Greybox.add_solid_cube(room, Vector3(0, ceiling_y + _WALL * 0.5, middle_z),
		Vector3(outer_width, _WALL, length + _WALL * 2.0), Greybox.INTERIOR)

	const SILL := 0.95
	const HEADER := 0.3
	for side in _SIDES:
		var x := side * (INNER_HALF_WIDTH + _WALL * 0.5)
		Greybox.add_cube(room, Vector3(x, FLOOR_Y + SILL * 0.5, middle_z),
			Vector3(_WALL, SILL, length), Greybox.INTERIOR)
		Greybox.add_cube(room, Vector3(x, ceiling_y - HEADER * 0.5, middle_z),
			Vector3(_WALL, HEADER, length), Greybox.INTERIOR)
		for z: float in [INNER_BACK - 0.15, 0.6, -0.9, INNER_FRONT + 0.05]:
			Greybox.add_cube(room, Vector3(x, middle_y, z),
				Vector3(_WALL, INNER_HEIGHT, 0.12), Greybox.INTERIOR)
		Greybox.add_blocker(room, Vector3(x, middle_y, middle_z), Vector3(_WALL, INNER_HEIGHT, length))

	# 不开后窗，避免看到路面尽头。
	Greybox.add_solid_cube(room, Vector3(0, middle_y, INNER_BACK + _WALL * 0.5),
		Vector3(outer_width, INNER_HEIGHT, _WALL), Greybox.INTERIOR)

	Greybox.add_solid_cube(room, Vector3(0, FLOOR_Y + 0.45, INNER_FRONT + 0.2),
		Vector3(width, 0.9, 0.4), Greybox.ASPHALT)
	Greybox.add_cube(room, Vector3(0, ceiling_y - 0.12, INNER_FRONT),
		Vector3(width, 0.24, _WALL), Greybox.INTERIOR)
	Greybox.add_blocker(room, Vector3(0, middle_y, INNER_FRONT), Vector3(width, INNER_HEIGHT, _WALL))

	# 3×6 的 0.5 米网格线，用来感受将来摆放设施的空间。
	for i in 7:
		Greybox.add_cube(room, Vector3(0, FLOOR_Y + 0.003, 2.1 - i * 0.5),
			Vector3(1.5, 0.006, 0.015), Greybox.LINE)
	for i in 4:
		Greybox.add_cube(room, Vector3(-0.75 + i * 0.5, FLOOR_Y + 0.003, 0.6),
			Vector3(0.015, 0.006, 3), Greybox.LINE)
	return room
