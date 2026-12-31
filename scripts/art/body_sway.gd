class_name BodySway
extends RefCounted
## 主角身上的惯性：起步往前倾，急停往后仰、上身和胳膊再甩一下，转身时头先转、肩膀跟上；
## 落地往下一蹲，腿弯多少由两段骨头反推，脚踩在地面实际的高低上。头发、背包、领巾各自是一个小摆。
## 引擎自带的 SpringBoneSimulator3D 试过，转角没有上限，跳起来头发会翻过去，所以自己算。
## 都叠在 ActorModel 挑好的动作上面，只看人在世界里怎么动，不用别人告诉它。

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
const _ARM: Array[int] = [4, 10]
const _FORE: Array[int] = [5, 11]
const _LEG: Array[int] = [7, 13]
const _SHIN: Array[int] = [8, 14]
const _FOOT: Array[int] = [9, 15]
## 一步挪这么远就是传送，不算惯性。
const _JUMPED := 1.5
## 脚往上下找地面找多远，再远就当悬空。
const _STEP := 0.42
## 会甩的骨头：挂在哪根骨头上，尖朝哪边，每秒晃几下，多久停，多容易甩，最多转多少弧度。
const _LOOSE: Dictionary[String, Array] = {
	"hair_F": [_HEAD, Vector3(0, -1, -0.8), 2.7, 0.30, 0.006, 0.12],
	"hair_B": [_HEAD, Vector3(0, -1, 0.8), 2.3, 0.24, 0.012, 0.30],
	"hair_L": [_HEAD, Vector3(-0.8, -1, 0), 2.5, 0.25, 0.010, 0.22],
	"hair_R": [_HEAD, Vector3(0.8, -1, 0), 2.6, 0.25, 0.010, 0.22],
	"pack": [_CHEST, Vector3(0, -1, 0.7), 2.4, 0.30, 0.005, 0.16],
	"tail": [_CHEST, Vector3(-0.6, -0.5, 1), 2.0, 0.22, 0.022, 0.90],
}
## 迎面的风有多大。
const _WIND := 3.0


## 一个会过冲、会晃几下再停住的量。
class Spring:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO

	## hz 是每秒晃几下，damp 小于 1 会过冲。
	func follow(target: Vector3, hz: float, damp: float, delta: float) -> Vector3:
		var stiff := hz * TAU
		speed += ((target - at) * stiff * stiff - speed * 2.0 * damp * stiff) * delta
		at += speed * delta
		return at


## 脚下有没有踩着东西。跳起来和落下时由外面改成 false，落地的轻重按下落的快慢算。
var grounded := true
## 腾空几成。
var air := 0.0
## 刚落地，从 1 往下掉，动作里的落地姿势按它混。
var landing := 0.0
## 这一跳离地多久了。
var aloft := 0.0

var _skeleton: Skeleton3D
var _loose: Array[Spring] = []
var _loose_bones := PackedInt32Array()
## 头和胸上一帧在世界里的位置、速度。
var _spots: Dictionary[int, Vector3] = {}
var _speeds: Dictionary[int, Vector3] = {}
var _was := Vector3.INF
var _facing := 0.0
var _velocity := Vector3.ZERO
var _fall := 0.0
var _touching := true
var _lean := Spring.new() ## 胯：x 前后，z 左右
var _torso := Spring.new() ## 上身比胯慢半拍
var _swing := Spring.new() ## 胳膊再慢半拍，y 是往外张开
var _lag := Spring.new() ## y 是肩膀比胯落后多少
var _dip := Spring.new() ## y 是蹲下去多少
var _ground: Array[float] = [0.0, 0.0]
var _slope: Array[Vector3] = [Vector3.UP, Vector3.UP]


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for title: String in _LOOSE:
		_loose.append(Spring.new())
		_loose_bones.append(skeleton.find_bone(title))


## 变成丧尸、坐下、藏起来的时候不算。
func rest() -> void:
	_was = Vector3.INF


## 打出去、挨一下的时候推上身一把，push 是人自己的方向，-Z 朝前。
func shove(push: Vector3) -> void:
	_torso.speed += Vector3(push.z, 0, -push.x)
	_swing.speed += Vector3(push.z, 0, -push.x) * 0.6


## 急闪这种一下子窜出去的动作自己带着前倾后仰，惯性别再叠一遍。头发和背包照甩。
func hush() -> void:
	for spring: Spring in [_lean, _torso, _swing]:
		spring.at *= 0.5
		spring.speed = Vector3.ZERO


## 每帧先看人是怎么动的。actor 是站在地上的那个节点。
func watch(actor: Node3D, delta: float) -> void:
	delta = clampf(delta, 0.001, 0.05)
	var place := actor.global_transform
	if _was == Vector3.INF or _was.distance_to(place.origin) > _JUMPED:
		_was = place.origin
		_facing = place.basis.get_euler().y
		_velocity = Vector3.ZERO
		_spots.clear()
	var before := _velocity
	_velocity = _velocity.lerp((place.origin - _was) / delta, 1.0 - exp(-delta * 16.0))
	_was = place.origin
	var pull := (place.basis.inverse() * (_velocity - before) / delta).limit_length(40.0)
	var turned := angle_difference(_facing, place.basis.get_euler().y)
	_facing = place.basis.get_euler().y
	_land(delta)
	# 半帧半帧地算，掉帧时弹簧不会炸开。
	_lag.at.y = clampf(_lag.at.y - turned, -0.7, 0.7)
	for half in 2:
		var part := delta * 0.5
		_lean.follow(Vector3(pull.z * 0.014, 0, -pull.x * 0.013).limit_length(0.36), 2.6, 0.55, part)
		_torso.follow(Vector3(-pull.z * 0.015, 0, pull.x * 0.013).limit_length(0.42), 2.1, 0.36, part)
		_swing.follow(Vector3(pull.z * 0.036, clampf(-_fall * 0.04, -0.04, 0.20) * air, -pull.x * 0.010).limit_length(0.7), 1.9, 0.30, part)
		_lag.follow(Vector3.ZERO, 2.6, 0.42, part)
		_dip.follow(Vector3.ZERO, 2.8, 0.50, part)


func _land(delta: float) -> void:
	if grounded:
		if not _touching:
			var hard := clampf(-_fall * 0.16, 0.15, 1.0)
			landing = hard
			_dip.speed.y = -1.1 * hard
			_torso.speed.x -= 2.6 * hard
			_swing.speed.y += 1.6 * hard
		aloft = 0.0
		_fall = 0.0
	else:
		_fall = _velocity.y
		aloft += delta
	_touching = grounded
	air = move_toward(air, 0.0 if grounded else 1.0, delta * (9.0 if grounded else 12.0))
	landing = move_toward(landing, 0.0, delta * 2.6)


## 把惯性加到 turns 上，返回新的胯的位移。busy 是上半身正忙着瞄准、挥武器几成，胳膊就少甩一点。
func bend(actor: Node3D, turns: Array[Quaternion], hips: Vector3, busy: float, delta: float) -> Vector3:
	# 先记下动作里两只脚该在哪儿，身子怎么歪脚都不离开那里。
	var root := _skeleton.get_bone_rest(_HIPS).origin
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var soles: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
	for i in 2:
		var turn := turns[_HIPS] * turns[_LEG[i]]
		var at := root + hips + turns[_HIPS] * _offset(_LEG[i]) + turn * _offset(_SHIN[i])
		turn *= turns[_SHIN[i]]
		ankles[i] = at + turn * _offset(_FOOT[i])
		soles[i] = turn * turns[_FOOT[i]]
	var free := 1.0 - busy
	var spread := maxf(_swing.at.y, -0.04) * free
	turns[_HIPS] = _tip(_lean.at) * turns[_HIPS]
	turns[_SPINE] = Quaternion(Vector3.UP, _lag.at.y * 0.40 * free) * _tip(_torso.at * 0.45) * turns[_SPINE]
	turns[_CHEST] = Quaternion(Vector3.UP, _lag.at.y * 0.45 * free) * _tip(_torso.at * 0.55 - _lean.at * 0.45) * turns[_CHEST]
	# 头尽量端平，转身时先看过去。
	turns[_HEAD] = Quaternion(Vector3.UP, -_lag.at.y * 0.95) * _tip(_torso.at * 0.35 - _lean.at * 0.4) * turns[_HEAD]
	for i in 2:
		var out := -spread if i == 0 else spread
		turns[_ARM[i]] = Quaternion(Vector3.BACK, out + _swing.at.z * free) * Quaternion(Vector3.RIGHT, _swing.at.x * free) * turns[_ARM[i]]
		# 小臂只往前弯，往后甩的时候伸直就停住。
		turns[_FORE[i]] = Quaternion(Vector3.RIGHT, maxf(_swing.at.x, -0.05) * 0.7 * free) * turns[_FORE[i]]
	var down := 1.0 - air
	_feel_ground(actor, ankles, delta)
	hips.y += maxf(_dip.at.y, -0.17) * down + minf(minf(_ground[0], _ground[1]), 0.0) * down
	# 身子往前倾，胯往后坐一点，重心还在脚上。
	hips += Vector3(_lean.at.z, 0, _lean.at.x) * Vector3(-0.10, 0, -0.10) * down
	for i in 2:
		if down <= 0.0:
			break
		var tilt := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, _slope[i]), down * (1.0 - smoothstep(0.12, 0.24, ankles[i].y)))
		_plant(turns, i, root + hips, ankles[i] + Vector3.UP * _ground[i], tilt * soles[i], down)
	return hips


## 头发、背包、领巾。身子的骨头都摆好以后再算，头和胸怎么晃它们就怎么跟。
func dangle(delta: float) -> void:
	delta = clampf(delta, 0.001, 0.05)
	var forces: Dictionary[int, Vector3] = {}
	for holder: int in [_HEAD, _CHEST]:
		var place := _skeleton.global_transform * _skeleton.get_bone_global_pose(holder)
		var speed := Vector3.ZERO
		if _spots.has(holder):
			speed = (place.origin - _spots[holder]) / delta
		else:
			_speeds[holder] = speed
		var push := (_speeds[holder] - speed) / delta
		_spots[holder] = place.origin
		_speeds[holder] = speed
		forces[holder] = place.basis.orthonormalized().inverse() * (push.limit_length(45.0) - speed * _WIND)
	for i in _loose.size():
		var feel: Array = _LOOSE.values()[i]
		var tip: Vector3 = feel[1]
		var limit: float = feel[5]
		var target := (tip.cross(forces[feel[0]]) * float(feel[4])).limit_length(limit * 1.5)
		for half in 2:
			_loose[i].follow(target, feel[2], feel[3], delta * 0.5)
		# 越甩越费劲，不会超过 limit。
		var angle := _loose[i].at.length()
		var turn := Quaternion.IDENTITY
		if angle > 0.001:
			turn = Quaternion(_loose[i].at / angle, limit * tanh(angle / limit))
		_skeleton.set_bone_pose_rotation(_loose_bones[i], turn)


## 腿的两段骨头转到脚踝正好落在 ankle，膝盖还朝原来的方向弯。
func _plant(turns: Array[Quaternion], i: int, root: Vector3, ankle: Vector3, sole: Quaternion, weight: float) -> void:
	var thigh := _offset(_SHIN[i])
	var calf := _offset(_FOOT[i])
	var hip := root + turns[_HIPS] * _offset(_LEG[i])
	var upper := turns[_HIPS] * turns[_LEG[i]]
	var lower := upper * turns[_SHIN[i]]
	var knee := hip + upper * thigh
	var to := ankle - hip
	var far := clampf(to.length(), absf(thigh.length() - calf.length()) + 0.01, (thigh.length() + calf.length()) * 0.998)
	to = to.normalized()
	var along := (thigh.length_squared() - calf.length_squared() + far * far) / (2.0 * far)
	var side := (knee - hip).slide(to)
	# 腿几乎伸直时看不出膝盖朝哪边，往前弯。
	side = (side + turns[_HIPS] * Vector3(0, 0, -0.03)).slide(to).normalized()
	var bent := hip + to * along + side * sqrt(maxf(thigh.length_squared() - along * along, 0.0))
	upper = Quaternion((upper * thigh).normalized(), (bent - hip).normalized()) * upper
	lower = Quaternion((lower * calf).normalized(), (hip + to * far - bent).normalized()) * lower
	turns[_LEG[i]] = turns[_LEG[i]].normalized().slerp((turns[_HIPS].inverse() * upper).normalized(), weight)
	turns[_SHIN[i]] = turns[_SHIN[i]].normalized().slerp((upper.inverse() * lower).normalized(), weight)
	turns[_FOOT[i]] = turns[_FOOT[i]].normalized().slerp((lower.inverse() * sole).normalized(), weight)


## 两只脚底下的地面比人站的地方高多少、朝哪边斜。
func _feel_ground(actor: Node3D, ankles: Array[Vector3], delta: float) -> void:
	var place := actor.global_transform
	var space := actor.get_world_3d().direct_space_state
	for i in 2:
		var height := 0.0
		var slope := Vector3.UP
		if grounded and space != null:
			var foot := place * Vector3(ankles[i].x, 0, ankles[i].z)
			var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * _STEP, foot - Vector3.UP * _STEP, 1)
			var hit := space.intersect_ray(query)
			# 抵着墙和家具时射线会打在侧面和里面，太陡的不算。
			if not hit.is_empty() and hit["normal"].y > 0.6:
				height = hit["position"].y - place.origin.y
				slope = (place.basis.inverse() * hit["normal"]).normalized()
		var quick := 1.0 - exp(-delta * 18.0)
		_ground[i] = lerpf(_ground[i], height, quick)
		_slope[i] = _slope[i].lerp(slope, quick).normalized()


func _offset(bone: int) -> Vector3:
	return _skeleton.get_bone_rest(bone).origin


## x 是前后（正的往后仰），z 是左右。
static func _tip(by: Vector3) -> Quaternion:
	return Quaternion.from_euler(Vector3(by.x, 0, by.z))
