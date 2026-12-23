class_name Player
extends CharacterBody3D
## 玩家和摄像机。车内第一人称，车外第三人称，没有手动切换。

const HEIGHT := 1.7

const _STANDING_EYE := 1.50
const _WALK_SPEED := 4.6
const _INSIDE_SPEED := 1.8
const _GRAVITY := 15.0
const _FOLLOW_DISTANCE := 5.2
const _TURN_SPEED := 12.0
## 抡家伙的时候脚下慢下来。
const _SWING_WALK := 0.6
## 背后有东西挡着，镜头被顶到这么近就抬高，从头顶上看过去；再近就先不画人，免得头发挡住屏幕。
const _TIGHT := Vector2(1.6, 3.4)
const _LIFT := 0.85
const _HIDE_AT := 1.3
const _OUTSIDE_RADIUS := 0.3
const _INSIDE_RADIUS := 0.2

@export var controls: TouchControls

## 车内颠簸，单位是度。只晃镜头，不动车和人。
var sway := Vector2.ZERO
var model: ActorModel

var _inside := false
## 正坐着或者躺着，推摇杆就起身。
var _resting := false
var _stand_at := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _arm := SpringArm3D.new()
var _camera := Camera3D.new()
var _shake := 0.0
var _facing_left := 0.0
var _step_left := 0.0
var _swing_left := 0.0
## 镜头抬高了几成。
var _lifted := 0.0
## 手电筒挂在人身上，进了车跟着人一起藏起来。
var _torch := SpotLight3D.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | Camp.LAYER

	_shape.height = HEIGHT
	_shape.radius = _OUTSIDE_RADIUS
	_collider.shape = _shape
	_collider.position.y = HEIGHT * 0.5
	add_child(_collider)

	model = ActorModel.new("hero")
	add_child(model)
	_torch.position = Vector3(0, 1.35, -0.35)
	_torch.rotation_degrees.x = -8.0
	_torch.spot_range = 16.0
	_torch.spot_angle = 32.0
	_torch.light_energy = 5.0
	_torch.light_color = Color(1.0, 0.95, 0.82)
	_torch.visible = false
	model.add_child(_torch)

	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.collision_mask = 1
	_arm.margin = 0.05
	_arm.position.y = _STANDING_EYE
	add_child(_arm)
	_camera.far = 230.0
	_arm.add_child(_camera)
	_camera.make_current()


## 上车。at 是站在车里哪儿，世界坐标，默认在驾驶座旁边。
func enter_car(car: Car, at: Vector3 = car.driver_spot()) -> void:
	_inside = true
	_resting = false
	_collider.disabled = false
	_camera.make_current()
	_shape.radius = _INSIDE_RADIUS
	_camera.near = 0.05
	_camera.fov = 65.0
	_arm.spring_length = 0.0
	_arm.position.y = _STANDING_EYE
	model.visible = false
	teleport(at, rad_to_deg(car.frame().basis.get_euler().y), 0.0)


func exit_car(car: Car) -> void:
	go_outside()
	var spots := car.exit_spots()
	var free := spots.filter(func(at: Vector3) -> bool: return not _is_blocked(at))
	var spot: Vector3 = free[0] if not free.is_empty() else spots[0]
	# 面朝车头方向，镜头落在车旁边，不会被车身顶到脸上。
	teleport(spot, rad_to_deg(car.rotation.y), -18.0)


## 换成车外的第三人称，位置不动。
func go_outside() -> void:
	_inside = false
	_resting = false
	_collider.disabled = false
	_shape.radius = _OUTSIDE_RADIUS
	_camera.make_current()
	_camera.near = 0.2
	_camera.fov = 58.0
	_arm.spring_length = _FOLLOW_DISTANCE
	_arm.position.y = _STANDING_EYE
	model.visible = true
	model.rotation.x = 0.0
	model.pose = ActorModel.Pose.NORMAL


## 车带着里面的人一起走。
func carry(before: Transform3D, after: Transform3D) -> void:
	var move := after * before.affine_inverse()
	position = move * position
	_stand_at = move * _stand_at
	_yaw += rad_to_deg(angle_difference(before.basis.get_euler().y, after.basis.get_euler().y))
	force_update_transform()


## 坐下或者躺下：眼睛到 eye，朝 ahead 看。
func rest(eye: Vector3, ahead: Vector3, pitch: float) -> void:
	_stand_at = position if not _resting else _stand_at
	_resting = true
	_collider.disabled = true
	_arm.position.y = 0.0
	teleport(eye, rad_to_deg(atan2(-ahead.x, -ahead.z)), pitch)


## 在车外躺下，例如修车铺里的草床。镜头还在身后。
func lie_down(at: Vector3, yaw: float) -> void:
	_stand_at = position
	_resting = true
	_collider.disabled = true
	model.pose = ActorModel.Pose.LIE
	teleport(at, yaw, -38.0)
	model.rotation.x = PI * 0.5


func get_up() -> void:
	if not _resting:
		return
	_resting = false
	model.rotation.x = 0.0
	model.pose = ActorModel.Pose.NORMAL
	_collider.disabled = false
	_arm.position.y = _STANDING_EYE
	position = _stand_at
	velocity = Vector3.ZERO


func is_resting() -> bool:
	return _resting


func look_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw))


func is_outside() -> bool:
	return not _inside


## 站在升降架上，丧尸够不着。
func is_high() -> bool:
	return not _inside and position.y > 1.2


func set_look(state: GameState) -> void:
	model.set_look("zombie_hero" if state.is_zombie else "hero")
	model.hold(null if state.is_zombie else state.weapon())


func set_flashlight(on: bool) -> void:
	_torch.visible = on


func swing(seconds: float) -> void:
	_swing_left = seconds * Battle.HIT_AT
	model.swing(seconds)


func face(target: Vector3) -> void:
	_facing_left = 0.5
	model.rotation.y = atan2(position.x - target.x, position.z - target.z)


func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, model.rotation.y)


func shake(amount: float) -> void:
	_shake = minf(1.0, maxf(_shake, amount))


func is_moving() -> bool:
	return controls.get_move().length_squared() > 0.02


func view_yaw() -> float:
	return deg_to_rad(_yaw)


func teleport(spot: Vector3, yaw: float, pitch: float) -> void:
	position = spot
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = pitch
	model.rotation.y = deg_to_rad(yaw)


func _process(delta: float) -> void:
	var look := controls.take_look()
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, -75.0 if _inside else -65.0, 75.0 if _inside else 12.0)
	_arm.rotation_degrees = Vector3(_pitch + sway.x, _yaw, sway.y)
	_shake = move_toward(_shake, 0.0, delta * 2.5)
	_camera.h_offset = randf_range(-0.12, 0.12) * _shake
	_camera.v_offset = randf_range(-0.12, 0.12) * _shake

	_clear_view(delta)
	_facing_left -= delta
	var direction := _direction()
	if _inside:
		return
	if _resting:
		model.animate(delta, 0.0)
		return
	if _facing_left <= 0.0 and direction.length_squared() > 0.01:
		var turn := atan2(-direction.x, -direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, turn, minf(1.0, _TURN_SPEED * delta))
	var speed := Vector2(velocity.x, velocity.z).length()
	model.animate(delta, speed)
	_step_left -= delta * speed
	if _step_left <= 0.0 and speed > 1.0:
		_step_left = 2.0
		Sounds.play("step", -14.0, 0.15)


## 背靠着车或者墙的时候，不让自己的后脑勺挡住丧尸。
func _clear_view(delta: float) -> void:
	if _inside or _resting:
		return
	var room := _arm.get_hit_length()
	_lifted = lerpf(_lifted, 1.0 - smoothstep(_TIGHT.x, _TIGHT.y, room), minf(1.0, delta * 8.0))
	_arm.position.y = _STANDING_EYE + _LIFT * _lifted
	model.visible = room > _HIDE_AT


func _physics_process(delta: float) -> void:
	if _resting:
		if controls.get_move().length() > 0.4:
			get_up()
		return
	_swing_left -= delta
	var horizontal := _direction() * (_INSIDE_SPEED if _inside else _WALK_SPEED * (_SWING_WALK if _swing_left > 0.0 else 1.0))
	velocity = Vector3(horizontal.x, velocity.y - _GRAVITY * delta, horizontal.z)
	move_and_slide()


func _direction() -> Vector3:
	var move := controls.get_move()
	return Vector3(move.x, 0, -move.y).rotated(Vector3.UP, deg_to_rad(_yaw))


func _is_blocked(spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1 | Camp.LAYER
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (HEIGHT * 0.5 + 0.02))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
