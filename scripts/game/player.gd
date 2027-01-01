class_name Player
extends CharacterBody3D
## 玩家和摄像机。车内第一人称，车外第三人称，没有手动切换。

## 蹚水迈了一步。
signal splashed

const HEIGHT := 1.7

const _STANDING_EYE := 1.50
const _WALK_SPEED := 4.6
const _INSIDE_SPEED := 1.8
const _GRAVITY := 15.0
const _FOLLOW_DISTANCE := 5.2
## 起跳多快，跳得到膝盖高，大半秒落地。镜头跟着升起几成。
const _JUMP_SPEED := 5.0
const _JUMP_VIEW := 0.5
## 跳的时候前面有东西挡着，多高以内、多远以内能翻过去。墙和营地护栏太高，翻不过。
const _LEAP_HEIGHT := 1.2
const _LEAP_REACH := 2.4
## 离挡路的东西这么近才起翻，已经往下落得这么快就来不及了。
const _LEAP_NEAR := 0.6
const _LEAP_LATE := -2.5
## 量落点时离地这么高，坡面本身才不算挡路。
const _LEAP_SKIM := 0.15
## 急闪前面这么远的地方比脚下低这么多，就是台子边或者悬崖边。
const _EDGE := Vector2(0.45, 0.6)
const _TURN_SPEED := 12.0
## 抡家伙的时候整下都站不稳，一边退一边打甩不开几只围上来的。打首领时只慢到打中为止，留出躲招的余地。
const _SWING_WALK := 0.3
const _BOSS_WALK := 0.6
## 背后有东西挡着，镜头被顶到这么近就抬高，从头顶上看过去；再近就先不画人，免得头发挡住屏幕。
const _TIGHT := Vector2(1.6, 3.4)
const _LIFT := 0.85
const _HIDE_AT := 1.3
## 进了屋镜头收近到多远，离墙和天花板留多少。
const _ROOM_DISTANCE := 3.4
const _ROOM_GAP := 0.35
const _OUTSIDE_RADIUS := 0.3
const _INSIDE_RADIUS := 0.2
## 连着几拍走不动就算卡住了。
const _STUCK := 4
const _PUSH_SECONDS := 0.22

@export var controls: TouchControls

## 车内颠簸，单位是度。只晃镜头，不动车和人。
var sway := Vector2.ZERO
var model: ActorModel
## 头顶上的屋顶，露天是 null。由 Main 每帧更新。
var shelter: ZonePlan.Roof
## 脚下的地面有多高，由 Main 每帧更新。
var ground := 0.0
## 蹚水时走得慢，1 是干地。
var wade := 1.0
## 硬撑时走得快，过后走得慢，1 是平常。
var pace := 1.0
## 急闪撞上丧尸时能走多少，见 Battle.slide_past。
var crowd := Callable()
## 问别处的地面有多高，见 World.height。没接上就当是平地。
var surface := Callable()

var _inside := false
## 正坐着或者躺着，推摇杆就起身。
var _resting := false
var _stand_at := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _shape := CapsuleShape3D.new()
## 想走却一点没动，连着几拍了。
var _stuck := 0
## 正被人顶着往后退：一秒几米，还剩几秒。
var _pushed := Vector3.ZERO
var _push_left := 0.0
var _collider := CollisionShape3D.new()
var _arm := SpringArm3D.new()
var _camera := Camera3D.new()
var _shake := 0.0
var _facing_left := 0.0
var _step_left := 0.0
var _swing_left := 0.0
var _swing_walk := 1.0
## 跳起来离地多高、往上多快。只有身子和镜头升起来，碰撞的胶囊还贴着地；翻矮东西时另外按 _leap_* 走。
var _air := 0.0
var _rise := 0.0
## 正翻过矮东西：从哪儿到哪儿，要几秒，过了几秒。要几秒是 0 就是没在翻。
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_span := 0.0
var _leap_time := 0.0
## 急闪：往哪边、一共冲多远、要几秒、还剩几秒。_rooted 是跺脚前站着不动的那一会儿。
var _dash_way := Vector3.ZERO
var _dash_reach := 0.0
var _dash_span := 1.0
var _dash_left := 0.0
var _rooted := 0.0
## 镜头抬高了几成。
var _lifted := 0.0
## 镜头换成屋里的样子换了几成，现在离人多远。
var _indoors := 0.0
var _reach := _FOLLOW_DISTANCE
## 手电筒挂在人身上，进了车跟着人一起藏起来。
var _torch := SpotLight3D.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | Camp.LAYER
	# 比丧尸找路的陡坡放宽一点，走在坎边上不会卡住；上下坡一样快，下坡时脚不离地。
	floor_max_angle = deg_to_rad(Relief.STEEP + 4.0)
	floor_constant_speed = true
	floor_snap_length = 0.35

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
	_camera.rotation.x = 0.0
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
	_reach = _FOLLOW_DISTANCE
	_arm.spring_length = _reach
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
	_stand_at = (_leap_to if is_leaping() else position) if not _resting else _stand_at
	_resting = true
	_collider.disabled = true
	_arm.position.y = 0.0
	teleport(eye, rad_to_deg(atan2(-ahead.x, -ahead.z)), pitch)


## 在车外躺下，例如修车铺里的草床。镜头还在身后。
func lie_down(at: Vector3, yaw: float) -> void:
	_stand_at = _leap_to if is_leaping() else position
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
	return not _inside and position.y - ground > 1.2


func set_look(state: GameState) -> void:
	model.set_look("zombie_hero" if state.is_zombie else "hero")
	if state.tool != "" and not state.is_zombie:
		model.hold_tool(Tech.tool_model(state.lit, state.tool))
	else:
		model.hold(null if state.is_zombie else state.weapon())
	model.wear(state.worn.get("head", ""), state.worn.get("body", ""))


func set_flashlight(on: bool) -> void:
	_torch.visible = on


## 手电照不照得到那一点，中间有没有东西挡着另外看。
func shines_on(at: Vector3) -> bool:
	return _torch.visible and (-_torch.global_basis.z).angle_to(at - _torch.global_position) < deg_to_rad(_torch.spot_angle * 0.7)


## skill 是干活的招式，空的就是打架；nimble 是跟前有首领。
func swing(seconds: float, skill := "", nimble := false) -> void:
	_swing_left = seconds if skill == "" and not nimble else seconds * Battle.HIT_AT
	_swing_walk = _BOSS_WALK if nimble or skill != "" else _SWING_WALK
	model.swing(seconds, skill)


func face(target: Vector3) -> void:
	_facing_left = 0.5
	model.rotation.y = atan2(position.x - target.x, position.z - target.z)


func facing() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, model.rotation.y)


func shake(amount: float) -> void:
	if Comfort.shaking:
		_shake = minf(1.0, maxf(_shake, amount))


func is_moving() -> bool:
	return controls.get_move().length_squared() > 0.02


func view_yaw() -> float:
	return deg_to_rad(_yaw)


## 抬头是正的，低头是负的，单位是度。
func view_pitch() -> float:
	return _pitch


## 跳一下。车里、躺着、还没落地都跳不了，返回跳起来没有。
func jump() -> bool:
	if _inside or _resting or is_airborne() or not is_on_floor() or is_dashing() or _rooted > 0.0:
		return false
	_rise = _JUMP_SPEED
	_air = 0.001
	Sounds.play("swing", -12.0, 0.2)
	_try_leap()
	return true


## 推着摇杆就是推的方向，没推就是身后，急闪用。
func heading() -> Vector3:
	return _direction().normalized() if is_moving() else -facing()


## 朝 way 冲出去，seconds 秒走完 meters 米，前快后慢。撞墙、撞上丧尸、到了台子边都会停。
func dash(way: Vector3, meters: float, seconds: float) -> void:
	_dash_way = way
	_dash_reach = meters
	_dash_span = seconds
	_dash_left = seconds
	_swing_left = 0.0
	# 冲的时候不转身，步子才对得上方向。
	_facing_left = seconds


func is_dashing() -> bool:
	return _dash_left > 0.0


## 站着不动这么久。
func stand_still(seconds: float) -> void:
	_rooted = seconds
	_swing_left = 0.0


func is_airborne() -> bool:
	return _air > 0.0


## 面前有篱笆、栅栏、箱子这类矮东西，对面又站得下，就翻过去。落点先量好，不会卡在中间。
func _try_leap() -> void:
	var way := _direction()
	way = way.normalized() if way.length_squared() > 0.01 else facing()
	var from := position
	if from.y - _floor_at(from) > 0.5:
		# 站在升降架这些高处，照常跳就行。
		return
	var hit := false
	var land := 0.0
	var step := 0.1
	while step <= _LEAP_REACH:
		var spot := from + way * step
		if Water.depth(Vector2(spot.x, spot.z)) > 0.0:
			break
		spot.y = _floor_at(spot)
		var blocked := _is_blocked(spot + Vector3.UP * _LEAP_SKIM)
		if not hit and step > _LEAP_NEAR and not blocked:
			return
		if blocked and land > 0.0:
			break
		hit = hit or blocked
		if hit and not blocked:
			land = step
			# 过去以后再往前带半步，跑着跳的带得远些。
			if land - _LEAP_NEAR > 0.6 and not is_moving():
				break
		step += 0.1
	if land <= 0.0:
		return
	var to := from + way * land
	to.y = _floor_at(to) + 0.02
	# 对面太陡，落下去也站不住。
	if absf(to.y - from.y) > land * tan(deg_to_rad(Relief.STEEP)):
		return
	var lift := _clear_height(from, to - from)
	if lift > _LEAP_HEIGHT:
		return
	_rise = maxf(_rise, sqrt(2.0 * _GRAVITY * maxf(0.0, lift + 0.1 - _air)))
	_leap_from = from
	_leap_to = to
	_leap_span = (_rise + sqrt(_rise * _rise + 2.0 * _GRAVITY * _air)) / _GRAVITY
	_leap_time = 0.0
	velocity = Vector3.ZERO


## 抬多高才能一路平着过去，过不去就是很大的数。
func _clear_height(from: Vector3, move: Vector3) -> float:
	var lift := 0.2
	while lift <= _LEAP_HEIGHT:
		var clear := true
		var count := ceili(move.length() / 0.2)
		for i in count + 1:
			if _is_blocked(from + move * i / count + Vector3.UP * lift):
				clear = false
				break
		if clear:
			return lift
		lift += 0.1
	return INF


func is_leaping() -> bool:
	return _leap_span > 0.0


func _floor_at(at: Vector3) -> float:
	return surface.call(at) if surface.is_valid() else ground


func _fly(delta: float) -> void:
	if is_airborne():
		_rise -= _GRAVITY * delta
		_air += _rise * delta
		if _air <= 0.0:
			if is_leaping():
				position = _leap_to
			_drop_down()
			Sounds.play("step", -6.0, 0.15)
	model.position.y = _air
	# 腾空和落地的姿势由模型自己接上。
	model.stand(not is_airborne())


func _drop_down() -> void:
	_dash_left = 0.0
	_rooted = 0.0
	_air = 0.0
	_rise = 0.0
	_leap_span = 0.0
	model.position.y = 0.0


func teleport(spot: Vector3, yaw: float, pitch: float) -> void:
	_drop_down()
	position = spot
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = pitch
	model.rotation.y = deg_to_rad(yaw)


func _process(delta: float) -> void:
	var look := controls.take_look()
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, -75.0 if _inside else -65.0, 75.0 if _inside else lerpf(12.0, 40.0, _indoors))
	_arm.rotation_degrees = Vector3((_pitch if _inside else _room_pitch(delta)) + sway.x, _yaw, sway.y)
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
	_fly(delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	model.animate(delta, speed)
	_step_left -= delta * speed
	if _step_left <= 0.0 and speed > 1.0 and not is_airborne():
		_step_left = 2.0
		if wade < 1.0:
			_step_left = 1.5
			Sounds.play("splash", -10.0, 0.18)
			splashed.emit()
		else:
			Sounds.play("step", -14.0, 0.15)


## 在屋顶底下，镜头不伸出屋子，也不高过天花板；低头抬头时只有镜头自己转。返回镜头杆的俯仰。
func _room_pitch(delta: float) -> float:
	_indoors = move_toward(_indoors, 1.0 if shelter != null else 0.0, delta * 4.0)
	var wanted := _FOLLOW_DISTANCE
	var low := _pitch
	if shelter != null:
		if shelter.closed:
			var behind := shelter.room_behind(position, -look_direction(), _ROOM_GAP)
			# 刚跨进门时镜头留在门外，走深了再跟进来；背后是窗户就不行。
			wanted = _ROOM_DISTANCE if behind < 2.0 and _door_behind(behind + 1.2) else clampf(behind, 0.4, _ROOM_DISTANCE)
		var spare := shelter.ceiling - _ROOM_GAP - _arm.position.y
		low = clampf(_pitch, -rad_to_deg(asin(clampf(spare / _reach, 0.0, 1.0))), 5.0)
	_reach = lerpf(_reach, wanted, 1.0 - exp(-6.0 * delta))
	_arm.spring_length = _reach
	low = lerpf(_pitch, low, _indoors)
	_camera.rotation_degrees.x = _pitch - low
	return low


## 背后贴着地面的地方通不通：门是通的，窗台不通。
func _door_behind(reach: float) -> bool:
	var from := position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from - look_direction() * reach, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## 背靠着车或者墙的时候，不让自己的后脑勺挡住丧尸。
func _clear_view(delta: float) -> void:
	if _inside or _resting:
		return
	var room := _arm.get_hit_length()
	_lifted = lerpf(_lifted, 1.0 - smoothstep(_TIGHT.x, _TIGHT.y, room), minf(1.0, delta * 8.0))
	_arm.position.y = _STANDING_EYE + _LIFT * _lifted + _air * _JUMP_VIEW
	model.visible = room > _HIDE_AT


func _physics_process(delta: float) -> void:
	if _resting:
		if controls.get_move().length() > 0.4:
			get_up()
		return
	_swing_left -= delta
	if is_airborne() and not is_leaping() and _rise > _LEAP_LATE and is_moving():
		# 起跳早了，跑到跟前再翻也行。
		_try_leap()
	if is_leaping():
		_leap_time = minf(_leap_time + delta, _leap_span)
		position = _leap_from.lerp(_leap_to, _leap_time / _leap_span)
		# 身子前倾和腿的动作按这个快慢来。
		velocity = (_leap_to - _leap_from) / _leap_span
		return
	var horizontal := _direction() * (_INSIDE_SPEED if _inside else _WALK_SPEED * wade * pace * (_swing_walk if _swing_left > 0.0 else 1.0))
	_rooted -= delta
	if _rooted > 0.0:
		horizontal = Vector3.ZERO
	elif is_dashing():
		horizontal = _rush(delta)
	_push_left -= delta
	if _push_left > 0.0:
		horizontal = _pushed
	velocity = Vector3(horizontal.x, velocity.y - _GRAVITY * delta, horizontal.z)
	var from := position
	move_and_slide()
	# 贴着树干、墙角站稳以后，move_and_slide 有时哪边都走不动，只说碰着地。抬高一厘米就好了。
	_stuck = _stuck + 1 if horizontal.length() > 0.5 and not is_on_wall() and position.distance_to(from) < 0.0005 else 0
	if _stuck >= _STUCK:
		_stuck = 0
		position.y += 0.01


## 被顶退 meters 米，挡着东西就停。
func push_back(way: Vector3, meters: float) -> void:
	_pushed = (way * Vector3(1, 0, 1)).normalized() * meters / _PUSH_SECONDS
	_push_left = _PUSH_SECONDS


## 急闪这一拍走多快：从平均的两倍慢慢降到零，加起来正好那么远。脚步的动作照这条曲线配的，见 HeroSkills。
func _rush(delta: float) -> Vector3:
	var step := minf(delta, _dash_left)
	var gone := 1.0 - (_dash_left - step * 0.5) / _dash_span
	_dash_left -= delta
	var move := _dash_way * _dash_reach / _dash_span * 2.0 * (1.0 - gone) * step
	if crowd.is_valid():
		move = crowd.call(position, move)
	if _is_edge(move):
		_dash_left = 0.0
		return Vector3.ZERO
	return move / delta


## 再往前就要踩空了。
func _is_edge(move: Vector3) -> bool:
	if move.length() < 0.001:
		return false
	var spot := position + move + move.normalized() * _EDGE.x
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.0, spot + Vector3.DOWN * _EDGE.y, collision_mask)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _direction() -> Vector3:
	var move := controls.get_move()
	return Vector3(move.x, 0, -move.y).rotated(Vector3.UP, deg_to_rad(_yaw))


func _is_blocked(spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1 | Camp.LAYER
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (HEIGHT * 0.5 + 0.02))
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
