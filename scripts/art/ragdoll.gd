class_name Ragdoll
extends Node3D
## 倒地用的真物理：身子拆成 11 块刚体，关节只能往人能弯的方向弯，摔在坡上会滚，撞着墙会挡住。
## 每帧把刚体的朝向抄回骨架。摔稳了就把刚体收走，姿势留在骨架上。
## 骨架用的是 ActorModel 那 16 根，锁骨、手指这些保持倒下前的样子。

## 同时最多几个人这样倒，再多就放倒地动作，手机撑得住。
const LIMIT := 5
## 摔多久算摔稳。
const SECONDS := 2.2
## 倒下那一刻关节最多弯到允许范围的几成，留一点余量，一动不会又顶到头。
const _WITHIN := 0.9
## 每块身体最快多少米每秒、每秒最多转多少弧度。真人摔倒到不了这么快，超过就是关节在乱弹。
const _FASTEST := 8.0
const _SPINNIEST := 18.0
## 从倒下前的姿势过渡到刚体的姿势要多久。
const _EASE := 0.12

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
## 每块刚体：接在哪块上，那一头是哪根骨头（-1 是没有），多粗，多重，关节怎么弯。
## 关节 [往外能摆多少弧度, 能拧多少]；膝盖和胳膊肘是 [最小, 最大, 0]，绕左右方向转，正的往前弯。
const _LUMPS: Dictionary[int, Array] = {
	_HIPS: [-1, _CHEST, 0.115, 16.0, []],
	_CHEST: [_HIPS, _HEAD, 0.125, 20.0, [0.55, 0.45]],
	_HEAD: [_CHEST, -1, 0.115, 5.0, [0.60, 0.70]],
	4: [_CHEST, 5, 0.050, 4.0, [1.45, 0.60]],
	10: [_CHEST, 11, 0.050, 4.0, [1.45, 0.60]],
	5: [4, 6, 0.040, 3.4, [0.0, 2.3, 0]],
	11: [10, 12, 0.040, 3.4, [0.0, 2.3, 0]],
	7: [_HIPS, 8, 0.075, 8.0, [1.15, 0.35]],
	13: [_HIPS, 14, 0.075, 8.0, [1.15, 0.35]],
	8: [7, 9, 0.060, 5.0, [-2.3, 0.0, 0]],
	14: [13, 15, 0.060, 5.0, [-2.3, 0.0, 0]],
}

static var _falling := 0

var _skeleton: Skeleton3D
var _scale := 1.0
var _bodies: Dictionary[int, RigidBody3D] = {}
var _joints: Array[RID] = []
var _age := 0.0
## 倒下前骨架每根骨头的转向。
var _before: Array[Quaternion] = []


## 脚下有实地、同时倒的人不多，才值得用物理。
static func fits(skeleton: Skeleton3D) -> bool:
	if _falling >= LIMIT or not skeleton.is_inside_tree() or not skeleton.is_visible_in_tree():
		return false
	var from := skeleton.global_position + Vector3.UP * 0.6
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1)
	return not skeleton.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## speed 是倒下时整个人的速度，push 是最后那一下往哪边打、多重，主要打在上身。
func _init(skeleton: Skeleton3D, speed: Vector3, push: Vector3) -> void:
	_skeleton = skeleton
	top_level = true
	tree_entered.connect(_build.bind(speed, push), CONNECT_ONE_SHOT)


func _exit_tree() -> void:
	_falling -= 1
	for joint in _joints:
		PhysicsServer3D.free_rid(joint)
	_joints.clear()


func _build(speed: Vector3, push: Vector3) -> void:
	_falling += 1
	global_transform = Transform3D.IDENTITY
	var place := _skeleton.global_transform
	_scale = place.basis.get_scale().y
	place.basis = place.basis.orthonormalized()
	for bone in _LUMPS:
		_bodies[bone] = _body(bone, place)
	for bone in _LUMPS:
		if _LUMPS[bone][0] >= 0:
			_joint(bone)
	for i in _skeleton.get_bone_count():
		_before.append(_skeleton.get_bone_pose_rotation(i))
	var turns: Dictionary[int, Quaternion] = {}
	for bone in _LUMPS:
		var above: int = _LUMPS[bone][0]
		var turn := place.basis.get_rotation_quaternion() * _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
		var at := place.origin + place.basis * _skeleton.get_bone_global_pose(bone).origin * _scale
		if above >= 0:
			# 驼背、伸手的姿势会弯过关节的范围，直接交给物理引擎会被一把弹飞，先收回来，再按关节接好位置。
			turn = turns[above] * _within(bone, turns[above].inverse() * turn)
			at = _bodies[above].global_position + turns[above] * _apart(bone)
		turns[bone] = turn
		var body := _bodies[bone]
		body.global_transform = Transform3D(Basis(turn), at)
		var share := {_CHEST: 1.0, _HEAD: 1.25, _HIPS: 0.55}.get(bone, 0.35 if bone in [7, 8, 13, 14] else 0.9) as float
		body.linear_velocity = speed + push * share
	# 每次倒得都不太一样：腿先软，身子歪向一边。
	_bodies[_CHEST].angular_velocity = place.basis * Vector3(randf_range(-0.8, 0.8), randf_range(-1.6, 1.6), randf_range(-1.0, 1.0))
	for knee: int in [8, 14]:
		_bodies[knee].angular_velocity = place.basis * Vector3(randf_range(-5.0, -2.0), 0, 0)


func _body(bone: int, place: Transform3D) -> RigidBody3D:
	var lump := _LUMPS[bone]
	var at := _skeleton.get_bone_global_rest(bone).origin
	var to := at + Vector3(0, 0.13, -0.01)
	if lump[1] >= 0:
		to = _skeleton.get_bone_global_rest(lump[1]).origin
	var along := (to - at) * _scale
	var body := RigidBody3D.new()
	body.mass = lump[3]
	body.collision_layer = 0
	body.collision_mask = 1
	body.angular_damp = 2.6
	body.linear_damp = 0.15
	body.continuous_cd = true
	var skin := PhysicsMaterial.new()
	skin.friction = 0.9
	body.physics_material_override = skin
	var shape := CapsuleShape3D.new()
	shape.radius = float(lump[2]) * _scale
	shape.height = maxf(along.length() + shape.radius, shape.radius * 2.05)
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position = along * 0.5
	holder.quaternion = Quaternion(Vector3.UP, along.normalized())
	body.add_child(holder)
	add_child(body)
	body.global_transform = Transform3D(place.basis, place.origin + place.basis * at * _scale)
	return body


## 用 Joint3D 节点接的话，关节的零点会变成倒下那一刻的姿势，膝盖就伸不直。
## 所以直接告诉物理引擎：身子摆正时这个关节在两块刚体上各在哪里。
func _joint(bone: int) -> void:
	var lump := _LUMPS[bone]
	var bend: Array = lump[4]
	var above: int = lump[0]
	var apart := _apart(bone)
	var joint := PhysicsServer3D.joint_create()
	_joints.append(joint)
	var a := _bodies[above].get_rid()
	var b := _bodies[bone].get_rid()
	if bend.size() == 3:
		# 铰链绕自己的 Z 转，让它朝左右方向。
		var side := Basis(Vector3.UP, -PI * 0.5)
		PhysicsServer3D.joint_make_hinge(joint, a, Transform3D(side, apart), b, Transform3D(side, Vector3.ZERO))
		PhysicsServer3D.hinge_joint_set_flag(joint, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		PhysicsServer3D.hinge_joint_set_param(joint, PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER, bend[0])
		PhysicsServer3D.hinge_joint_set_param(joint, PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER, bend[1])
	else:
		# 锥形关节的轴是自己的 X，顺着骨头。
		var along := Basis(_along(bone))
		PhysicsServer3D.joint_make_cone_twist(joint, a, Transform3D(along, apart), b, Transform3D(along, Vector3.ZERO))
		PhysicsServer3D.cone_twist_joint_set_param(joint, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, bend[0])
		PhysicsServer3D.cone_twist_joint_set_param(joint, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, bend[1])


## 身子摆正时，这块刚体的关节离上一块的原点多远。
func _apart(bone: int) -> Vector3:
	var above: int = _LUMPS[bone][0]
	return (_skeleton.get_bone_global_rest(bone).origin - _skeleton.get_bone_global_rest(above).origin) * _scale


## 锥形关节的轴朝哪边：自己的 X 顺着骨头。
func _along(bone: int) -> Quaternion:
	return Quaternion(Vector3.RIGHT, (_bodies[bone].get_child(0) as CollisionShape3D).position.normalized())


## 把这块身体相对上一块的转向收进关节允许的范围。
func _within(bone: int, turn: Quaternion) -> Quaternion:
	var bend: Array = _LUMPS[bone][4]
	if bend.size() == 3:
		return Quaternion(Vector3.RIGHT, clampf(_twist(turn), bend[0] * _WITHIN, bend[1] * _WITHIN))
	var along := _along(bone)
	var local := along.inverse() * turn * along
	var swing := local * Quaternion(Vector3.RIGHT, _twist(local)).inverse()
	if swing.w < 0.0:
		swing = -swing
	var wide := swing.get_angle()
	if wide > bend[0] * _WITHIN:
		swing = Quaternion.IDENTITY.slerp(swing, bend[0] * _WITHIN / wide)
	var twist := clampf(_twist(local), -bend[1] * _WITHIN, bend[1] * _WITHIN)
	return (along * swing * Quaternion(Vector3.RIGHT, twist) * along.inverse()).normalized()


## 绕自己的 X 转了多少弧度。
static func _twist(turn: Quaternion) -> float:
	return wrapf(2.0 * atan2(turn.x, turn.w), -PI, PI)


func _physics_process(_delta: float) -> void:
	for body: RigidBody3D in _bodies.values():
		body.linear_velocity = body.linear_velocity.limit_length(_FASTEST)
		body.angular_velocity = body.angular_velocity.limit_length(_SPINNIEST)


func _process(delta: float) -> void:
	_age += delta
	copy()
	if _age >= SECONDS:
		queue_free()


## 把刚体的朝向抄到骨架上。中间那两节腰分着转，脖子跟着头转一半。
func copy() -> void:
	var place := _skeleton.global_transform
	var back := place.basis.orthonormalized().inverse()
	var turns: Dictionary[int, Quaternion] = {}
	for bone in _bodies:
		turns[bone] = (back * _bodies[bone].global_basis).get_rotation_quaternion()
	_skeleton.set_bone_pose_position(_HIPS, back * (_bodies[_HIPS].global_position - place.origin) / _scale)
	_skeleton.set_bone_pose_rotation(_HIPS, turns[_HIPS])
	for bone: int in [_CHEST, _HEAD, 4, 10, 5, 11, 7, 13, 8, 14]:
		_bend(bone, turns[bone])
	if _age < _EASE:
		for i in _before.size():
			_skeleton.set_bone_pose_rotation(i, _before[i].slerp(_skeleton.get_bone_pose_rotation(i), smoothstep(0.0, _EASE, _age)))


func _bend(bone: int, turn: Quaternion) -> void:
	var mid := _skeleton.get_bone_parent(bone)
	if bone == _CHEST:
		var hips := _skeleton.get_bone_pose_rotation(_HIPS)
		var part := Quaternion.IDENTITY.slerp(hips.inverse() * turn, 0.5)
		var waist := _skeleton.get_bone_parent(mid)
		if waist != _HIPS:
			_skeleton.set_bone_pose_rotation(waist, Quaternion.IDENTITY)
		_skeleton.set_bone_pose_rotation(mid, part)
	elif bone == _HEAD and mid != _CHEST:
		var chest := _skeleton.get_bone_global_pose(_CHEST).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(mid, Quaternion.IDENTITY.slerp(chest.inverse() * turn, 0.5))
	var above := _skeleton.get_bone_global_pose(mid).basis.get_rotation_quaternion()
	var local := (above.inverse() * turn).normalized()
	var bend: Array = _LUMPS[bone][4]
	if bend.size() == 3:
		# 身子重重压上来那一下，引擎会让关节超一点，画出来的不能反着弯。
		local = Quaternion(Vector3.RIGHT, clampf(_twist(local), bend[0], bend[1]))
	_skeleton.set_bone_pose_rotation(bone, local)
