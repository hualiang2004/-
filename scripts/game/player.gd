class_name Player
extends CharacterBody3D
## 玩家和摄像机。车内第一人称，车外第三人称，没有手动切换。

const HEIGHT := 1.7
const EYE_HEIGHT := 1.55

const _WALK_SPEED := 4.5
const _INSIDE_SPEED := 1.8
const _GRAVITY := 15.0
const _FOLLOW_DISTANCE := 4.5
const _TURN_SPEED := 12.0
const _OUTSIDE_RADIUS := 0.3
const _INSIDE_RADIUS := 0.2

@export var controls: TouchControls

## 车内颠簸，单位是度。只晃镜头，不动车和人。
var sway := Vector2.ZERO

var _inside := false
var _yaw := 0.0
var _pitch := 0.0
var _shape := CapsuleShape3D.new()
var _model := Node3D.new()
var _arm := SpringArm3D.new()
var _camera := Camera3D.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	_shape.height = HEIGHT
	_shape.radius = _OUTSIDE_RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = _shape
	collider.position.y = HEIGHT * 0.5
	add_child(collider)

	add_child(_model)
	Greybox.add_cube(_model, Vector3(0, 0.45, 0), Vector3(0.36, 0.9, 0.24), Greybox.ASPHALT)
	Greybox.add_cube(_model, Vector3(0, 1.15, 0), Vector3(0.5, 0.55, 0.28), Greybox.PLAYER)
	Greybox.add_cube(_model, Vector3(0, 1.57, 0), Vector3(0.26, 0.26, 0.26), Greybox.INTERIOR)
	Greybox.add_cube(_model, Vector3(0, 1.15, 0.24), Vector3(0.38, 0.45, 0.2), Greybox.RUST)

	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.collision_mask = 1
	_arm.margin = 0.05
	_arm.position.y = EYE_HEIGHT
	add_child(_arm)
	_camera.far = 170.0
	_arm.add_child(_camera)
	_camera.make_current()


func enter_car() -> void:
	_inside = true
	_camera.make_current()
	_shape.radius = _INSIDE_RADIUS
	_camera.near = 0.05
	_camera.fov = 65.0
	_arm.spring_length = 0.0
	_model.visible = false
	_teleport(Car.DRIVER_SPOT, 0.0, 0.0)


func exit_car() -> void:
	_inside = false
	_shape.radius = _OUTSIDE_RADIUS
	_camera.near = 0.2
	_camera.fov = 55.0
	_arm.spring_length = _FOLLOW_DISTANCE
	_model.visible = true
	var spot := Car.EXIT_SPOTS[0]
	if _is_blocked(spot):
		spot = Car.EXIT_SPOTS[1]
	# 面朝车头方向，镜头落在车旁边，不会被车身顶到脸上。
	_teleport(spot, 0.0, -12.0)


func _process(delta: float) -> void:
	var look := controls.take_look()
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, -75.0 if _inside else -65.0, 75.0 if _inside else 20.0)
	_arm.rotation_degrees = Vector3(_pitch + sway.x, _yaw, sway.y)

	var direction := _direction()
	if not _inside and direction.length_squared() > 0.01:
		var facing := atan2(-direction.x, -direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, minf(1.0, _TURN_SPEED * delta))


func _physics_process(delta: float) -> void:
	var horizontal := _direction() * (_INSIDE_SPEED if _inside else _WALK_SPEED)
	velocity = Vector3(horizontal.x, velocity.y - _GRAVITY * delta, horizontal.z)
	move_and_slide()


func _direction() -> Vector3:
	var move := controls.get_move()
	return Vector3(move.x, 0, -move.y).rotated(Vector3.UP, deg_to_rad(_yaw))


func _is_blocked(spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (HEIGHT * 0.5 + 0.02))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _teleport(spot: Vector3, yaw: float, pitch: float) -> void:
	position = spot
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = pitch
	_model.rotation.y = deg_to_rad(yaw)
