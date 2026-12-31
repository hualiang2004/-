class_name CorpseLoad
extends RefCounted
## 扛尸体：尸体趴着、搭在肩上、丢进榨油口的样子，和扛的人那几段动作。
## 尸体的骨头不靠动作文件，按每根骨头该朝哪儿现算，各种丧尸和变异狼共用；晃荡是单摆，扛的人一动它就慢半拍跟着甩。
## 扛着时尸体的节点和扛的人站在同一处，位置和歪斜全记在胯骨上，放下时直接交给 Ragdoll 接着摔。

enum Stage { LIFT, CARRY, TOSS }

const LIFT_SECONDS := 0.8
const TOSS_SECONDS := 0.9
const TOSS_BIG_SECONDS := 1.0
## 丢的动作做到第几成脱手，从脱手到整个没进口子要多久。
const _LET_GO := 0.46
const _FLY := 0.36
const _SINK := 0.34

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
const _ARM: Array[int] = [4, 10]
const _LEG: Array[int] = [7, 13]
const _BONES := 16
## 搭在肩上时每节身子绕左右方向转多少度：0 是站直背对着，90 是平趴，180 是头朝下。
const _FOLD: Dictionary[int, float] = {0: 88.0, 1: 116.0, 2: 142.0, 3: 158.0}
## 横在背上时两头垂得少一点。
const _FOLD_BIG: Dictionary[int, float] = {0: 78.0, 1: 94.0, 2: 112.0, 3: 134.0}
## 狼的脊梁本来就是平的，扛的时候只转个身，两头往下垂。
const _FOLD_BEAST: Dictionary[int, float] = {0: -34.0, 1: 14.0, 2: 44.0, 3: 66.0}
## 趴着的几种样子：头往哪边扭；左右大臂、小臂从身侧往外张多少度；左右大腿往外张、膝盖弯多少度。
const _PRONE: Array[Array] = [
	[70.0, [150.0, 95.0], [28.0, 12.0], [10.0, 4.0], [38.0, 62.0]],
	[-64.0, [24.0, 10.0], [118.0, 40.0], [30.0, 48.0], [8.0, 6.0]],
	[58.0, [92.0, 150.0], [72.0, 120.0], [14.0, 10.0], [16.0, 24.0]],
]

static var _girths: Dictionary[String, float] = {}

var stage := Stage.LIFT
var body: ActorModel
var heavy := false
## 尸体已经脱手。
var gone := false

var _age := 0.0
var _mouth := Vector3.ZERO ## 榨油口，世界坐标
var _from: Array[Quaternion] = [] ## 扛起或脱手那一刻每根骨头的转向
var _from_hips := Transform3D.IDENTITY ## 那一刻胯骨在世界里的位置
var _size := 1.0
var _was := Vector3.INF ## 肩膀上一帧在哪儿
var _speed := Vector3.ZERO
var _sway := BodySway.Spring.new() ## x 前后甩，z 左右甩，y 上下颠


func _init(corpse: ActorModel) -> void:
	body = corpse
	heavy = girth(corpse) > 0.20 and not corpse.is_beast()
	_size = corpse.global_basis.get_scale().y
	corpse.calm()
	_remember()


## 每帧在扛的人的骨头摆好以后调。尸体要是中途没了就返回 false。
func follow(actor: ActorModel, delta: float) -> bool:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return false
	_age += delta
	var bones := actor.skeleton()
	var place := bones.global_transform
	place.basis = place.basis.orthonormalized()
	var shoulder := _seat(actor, bones, place)
	_feel(shoulder.origin, place.basis, delta)
	body.global_transform = Transform3D(place.basis.scaled(Vector3.ONE * _size), actor.global_position)
	if stage == Stage.TOSS and _age >= _toss_seconds() * _LET_GO:
		_fall_in(place)
		return true
	_drape(shoulder)
	if stage == Stage.LIFT:
		var t := _age / LIFT_SECONDS
		_blend(t)
		_grab(actor, bones, smoothstep(0.12, 0.28, t) * (1.0 - smoothstep(0.58, 0.80, t)))
		if t >= 1.0:
			stage = Stage.CARRY
	if stage != Stage.TOSS:
		_hold(actor, bones, smoothstep(0.62, 0.9, _age / LIFT_SECONDS) if stage == Stage.LIFT else 1.0)
	else:
		_hold(actor, bones, 1.0 - smoothstep(0.22, 0.36, _age / _toss_seconds()))
	return true


## 往 mouth 丢。
func toss(mouth: Vector3) -> void:
	stage = Stage.TOSS
	_mouth = mouth
	_age = 0.0
	gone = false


## 丢的动作和尸体都收完了。
func is_done() -> bool:
	return stage == Stage.TOSS and _age >= maxf(_toss_seconds(), _toss_seconds() * _LET_GO + _FLY + _SINK)


func age() -> float:
	return _age


func _toss_seconds() -> float:
	return TOSS_BIG_SECONDS if heavy else TOSS_SECONDS


## 肚子压在哪儿、朝哪边：普通的压在右肩上、上身垂在背后，胖子横在后脖子和背上。
func _seat(_actor: ActorModel, bones: Skeleton3D, place: Transform3D) -> Transform3D:
	var chest := bones.get_bone_global_pose(_CHEST)
	var thick := girth(body) * _size
	var turn := place.basis * Basis(Basis.IDENTITY.get_rotation_quaternion().slerp(chest.basis.get_rotation_quaternion(), 0.8))
	var left := place * bones.get_bone_global_pose(_ARM[0]).origin
	var right := place * bones.get_bone_global_pose(_ARM[1]).origin
	if heavy:
		return Transform3D(turn * Basis(Vector3.UP, PI * 0.5), left.lerp(right, 0.5) + turn * Vector3(0, 0.06 + thick * 0.55, 0.10 + thick * 0.62))
	return Transform3D(turn, right.lerp(left, 0.14) + turn * Vector3(0, 0.09 + thick, 0.0))


## 肩膀怎么动，搭着的身子就慢半拍往反方向甩。
func _feel(at: Vector3, facing: Basis, delta: float) -> void:
	if delta <= 0.0:
		return
	var speed := (at - _was) / delta if _was != Vector3.INF and at.distance_to(_was) < 1.0 else Vector3.ZERO
	var push := facing.inverse() * ((speed - _speed) / delta).limit_length(40.0)
	_was = at
	_speed = speed
	for half in 2:
		_sway.follow(Vector3(push.z, push.y, -push.x) * (0.007 if heavy else 0.011), 1.5 if heavy else 1.9, 0.30, minf(delta, 0.05) * 0.5)
	_sway.at = _sway.at.limit_length(0.5)


## 搭着：身子折过去，胳膊、腿、脑袋朝地上垂。
func _drape(seat: Transform3D) -> void:
	var beast := body.is_beast()
	var fold := _FOLD_BIG if heavy else _FOLD
	var bend := _FOLD_BEAST if beast else fold
	var base := seat.basis * Basis(Vector3.UP, PI)
	var turns: Dictionary[int, Quaternion] = {}
	var tail := 0.0
	for bone: int in [_HIPS, _SPINE, _CHEST, _HEAD]:
		tail += 0.45
		# seat 里 +Z 是上身垂下去的那边。
		var ahead := deg_to_rad(bend[bone]) + (_sway.at.x + _sway.at.y * 0.8) * (tail if bone != _HIPS else -0.2)
		var turn := seat.basis * Basis(Vector3.BACK, _sway.at.z * tail) * Basis(Vector3.RIGHT, ahead) * seat.basis.inverse() * base
		turns[bone] = turn.get_rotation_quaternion()
	var down := Vector3.DOWN
	var hang := (down + seat.basis * Vector3(-_sway.at.z, 0, -_sway.at.x) * 1.5).normalized()
	for i in 2:
		var out := seat.basis.x * (0.16 if i == 0 else -0.16)
		_dangle(turns, _ARM[i], turns[_CHEST], (hang + out + seat.basis.z * 0.10).normalized(), (hang + out * 0.3).normalized())
		var thigh := (down + seat.basis.z * (-0.55 if not beast else -0.10) + out * (0.7 if heavy else 0.35)).normalized()
		_dangle(turns, _LEG[i], turns[_HIPS], thigh, (hang + seat.basis.z * (-0.75 if not beast else 0.0) + out * 0.3).normalized())
	_apply(turns)
	# 肚子那一点落在肩膀上。
	var bones := body.skeleton()
	var belly := bones.get_bone_global_pose(_HIPS).origin.lerp(bones.get_bone_global_pose(_SPINE).origin, 0.75)
	_move_hips(seat.origin - bones.global_transform * belly)


## 一条胳膊或腿：上一截朝 upper，下一截朝 lower，手脚顺着。
func _dangle(turns: Dictionary[int, Quaternion], bone: int, parent: Quaternion, upper: Vector3, lower: Vector3) -> void:
	var bones := body.skeleton()
	var one := bones.get_bone_rest(bone + 1).origin.normalized()
	var two := bones.get_bone_rest(bone + 2).origin.normalized()
	turns[bone] = _swing_to(parent * one, upper) * parent
	turns[bone + 1] = _swing_to(turns[bone] * two, lower) * turns[bone]
	turns[bone + 2] = turns[bone + 1]


static func _swing_to(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.999:
		return Quaternion(from.cross(Vector3.RIGHT).normalized(), PI)
	return Quaternion(from.normalized(), to.normalized())


## turns 是 16 根骨头在世界里的转向，没给的跟着上一根走。
func _apply(turns: Dictionary[int, Quaternion]) -> void:
	var bones := body.skeleton()
	var world := bones.global_transform.basis.get_rotation_quaternion().inverse()
	for bone in bones.get_bone_count():
		if not turns.has(bone):
			bones.set_bone_pose_rotation(bone, Quaternion.IDENTITY)
	for bone in turns:
		if bone == _HIPS:
			bones.set_bone_pose_rotation(bone, (world * turns[bone]).normalized())
	for bone: int in [_SPINE, _CHEST, _HEAD, 4, 5, 6, 10, 11, 12, 7, 8, 9, 13, 14, 15]:
		var above := bones.get_bone_global_pose(bones.get_bone_parent(bone)).basis.get_rotation_quaternion()
		bones.set_bone_pose_rotation(bone, (above.inverse() * world * turns[bone]).normalized())


func _move_hips(by: Vector3) -> void:
	var bones := body.skeleton()
	bones.set_bone_pose_position(_HIPS, bones.get_bone_pose_position(_HIPS) + bones.global_transform.basis.inverse() * by)


func _remember() -> void:
	var bones := body.skeleton()
	_from.clear()
	for i in bones.get_bone_count():
		_from.append(bones.get_bone_pose_rotation(i))
	_from_hips = bones.global_transform * bones.get_bone_global_pose(_HIPS)


## 从地上到肩上：先被抄住，跟着起身甩上去，胳膊腿比身子慢半拍。
func _blend(t: float) -> void:
	var bones := body.skeleton()
	var up := smoothstep(0.26, 0.74, t)
	var turn := smoothstep(0.30, 0.80, t)
	var world := bones.global_transform
	var goal := world * bones.get_bone_global_pose(_HIPS)
	var at := _from_hips.origin.lerp(goal.origin, turn)
	# 先往上提，再往肩上翻。
	at.y = lerpf(_from_hips.origin.y, goal.origin.y, up) + 0.16 * sin(PI * up)
	var spin := _from_hips.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), turn)
	bones.set_bone_pose_rotation(_HIPS, world.basis.get_rotation_quaternion().inverse() * spin)
	bones.set_bone_pose_position(_HIPS, world.affine_inverse() * at)
	for i in range(1, bones.get_bone_count()):
		var late := 0.0 if i in [_SPINE, _CHEST] else 0.10
		bones.set_bone_pose_rotation(i, _from[i].slerp(bones.get_bone_pose_rotation(i), smoothstep(0.24 + late, 0.84 + late, t)))


## 扛起来那一下，两只手抓在尸体的胸口和大腿上。
func _grab(actor: ActorModel, bones: Skeleton3D, weight: float) -> void:
	if weight <= 0.0:
		return
	var it := body.skeleton()
	var chest := it.global_transform * it.get_bone_global_pose(_CHEST).origin
	var thigh := it.global_transform * it.get_bone_global_pose(_HIPS).origin
	var place := bones.global_transform
	# 哪只手离哪头近就抓哪头。
	var left := place * bones.get_bone_global_pose(_ARM[0]).origin
	if left.distance_squared_to(chest) > left.distance_squared_to(thigh):
		var swap := chest
		chest = thigh
		thigh = swap
	actor.reach(0, chest, weight)
	actor.reach(1, thigh, weight)


## 扛稳以后手抓着哪儿：普通的右手箍住两条大腿；胖子左手拽小腿，右手拽胳膊。
func _hold(actor: ActorModel, _bones: Skeleton3D, weight: float) -> void:
	if weight <= 0.0:
		return
	var it := body.skeleton()
	var spot := func(bone: int) -> Vector3: return it.global_transform * it.get_bone_global_pose(bone).origin
	if heavy:
		actor.reach(0, (spot.call(_LEG[0] + 1) as Vector3).lerp(spot.call(_LEG[1] + 1), 0.5), weight)
		actor.reach(1, (spot.call(_ARM[1] + 1) as Vector3).lerp(spot.call(_ARM[0] + 1), 0.5), weight)
	else:
		var thighs := (spot.call(_LEG[0]) as Vector3).lerp(spot.call(_LEG[1]), 0.5)
		var knees := (spot.call(_LEG[0] + 1) as Vector3).lerp(spot.call(_LEG[1] + 1), 0.5)
		var facing := actor.global_basis.orthonormalized()
		actor.reach(1, thighs.lerp(knees, 0.7) - facing.z * 0.07 * _size, weight)


## 脱手以后：划一道弧飞到口子上方，头朝下栽进去，腿最后没进去。
func _fall_in(place: Transform3D) -> void:
	if not gone:
		gone = true
		_remember()
	var since := _age - _toss_seconds() * _LET_GO
	var t := clampf(since / _FLY, 0.0, 1.0)
	var sink := clampf((since - _FLY) / _SINK, 0.0, 1.0)
	var bones := body.skeleton()
	# 笔直倒栽：胯在口子正上方，上身已经进去一截。
	var toward := _mouth - place.origin
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.05 else -place.basis.z
	var side := Vector3.UP.cross(-toward).normalized()
	var upside := Basis(side, Vector3.DOWN, side.cross(Vector3.DOWN)).orthonormalized()
	if body.is_beast():
		upside = upside * Basis(Vector3.RIGHT, PI * 0.5)
	var turns: Dictionary[int, Quaternion] = {}
	for bone: int in [_HIPS, _SPINE, _CHEST, _HEAD]:
		turns[bone] = upside.get_rotation_quaternion()
	for i in 2:
		var out := side * (0.10 if i == 0 else -0.10)
		_dangle(turns, _ARM[i], turns[_CHEST], (Vector3.DOWN + out).normalized(), Vector3.DOWN)
		var flail := 0.35 * (1.0 - sink) * (1.0 if i == 0 else 0.4)
		_dangle(turns, _LEG[i], turns[_HIPS], (Vector3.UP + out * 1.6 - toward * flail).normalized(), (Vector3.UP - toward * flail * 2.2).normalized())
	_apply(turns)
	var world := bones.global_transform
	var turned := smoothstep(0.0, 1.0, t)
	var goal := upside.get_rotation_quaternion()
	var spin := _from_hips.basis.get_rotation_quaternion().slerp(goal, turned)
	bones.set_bone_pose_rotation(_HIPS, world.basis.get_rotation_quaternion().inverse() * spin)
	for i in range(1, bones.get_bone_count()):
		var late := 0.25 if i >= 7 and i < 10 or i >= 13 and i < 16 else 0.0
		bones.set_bone_pose_rotation(i, _from[i].slerp(bones.get_bone_pose_rotation(i), smoothstep(late, 0.9 + late, t + sink)))
	var above := _mouth + Vector3.UP * 0.42 * _size
	var at := _from_hips.origin.lerp(above, t)
	at.y += 0.42 * 4.0 * t * (1.0 - t) * 0.6
	at.y -= (1.55 * _size + 0.1) * sink * sink
	bones.set_bone_pose_position(_HIPS, world.affine_inverse() * at)
	# 胖子和狼往里挤的时候收窄一点，不从桶边露出来。
	var narrow := lerpf(1.0, minf(1.0, 0.17 / maxf(girth(body) * _size, 0.01)), smoothstep(0.0, 0.5, sink))
	bones.set_bone_pose_scale(_HIPS, Vector3(narrow, 1, narrow) if not body.is_beast() else Vector3(narrow, narrow, 1))
	if sink >= 1.0:
		body.visible = false


## 直接摆成趴在地上的样子，读档和倒地动作放完以后用。kind 是第几种趴法，normal 是脚下的坡，世界坐标。
static func lay(corpse: ActorModel, kind: int, normal: Vector3) -> void:
	var bones := corpse.skeleton()
	var size := bones.global_basis.get_scale().y
	var slope := bones.global_basis.get_rotation_quaternion().inverse() * normal.normalized()
	var tilt := Quaternion(Vector3.UP, slope)
	for i in bones.get_bone_count():
		bones.set_bone_pose_rotation(i, Quaternion.IDENTITY)
	var thick := girth(corpse)
	if corpse.is_beast():
		_lay_beast(bones, tilt, kind, thick)
		return
	var way: Array = _PRONE[posmod(kind, _PRONE.size())]
	var flat := tilt * Quaternion(Vector3.RIGHT, -PI * 0.5)
	bones.set_bone_pose_rotation(_HIPS, flat)
	bones.set_bone_pose_position(_HIPS, tilt * Vector3(0, thick * 0.92, bones.get_bone_rest(_HIPS).origin.y - 0.75))
	# 肚子厚的人胸口和腿往下耷拉，贴住地面。
	var sag := clampf((thick - 0.13) * 2.4, 0.0, 0.5)
	bones.set_bone_pose_rotation(_SPINE, Quaternion(Vector3.RIGHT, -sag * 0.6))
	bones.set_bone_pose_rotation(_HEAD, Quaternion(Vector3.UP, deg_to_rad(way[0])) * Quaternion(Vector3.RIGHT, 0.10))
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var arm: Array = way[1 + i]
		var leg: Array = way[3 + i]
		# 趴着时身前是地，胳膊腿都贴着地面往外张；胳膊往下沉一点够着地。
		var reach := func(degrees: float, low: float) -> Vector3:
			return Vector3(out * sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), -low).normalized()
		var chest := Quaternion(Vector3.RIGHT, -sag * 0.6)
		var upper: Vector3 = chest.inverse() * (reach.call(arm[0], 0.10 + sag) as Vector3)
		var one := bones.get_bone_rest(_ARM[i] + 1).origin.normalized()
		var two := bones.get_bone_rest(_ARM[i] + 2).origin.normalized()
		var shoulder := _swing_to(one, upper)
		bones.set_bone_pose_rotation(_ARM[i], shoulder)
		bones.set_bone_pose_rotation(_ARM[i] + 1, shoulder.inverse() * _swing_to(shoulder * two, chest.inverse() * (reach.call(arm[1], 0.02) as Vector3)) * shoulder)
		var thigh := Quaternion(Vector3.BACK, out * deg_to_rad(leg[0])) * Quaternion(Vector3.UP, -out * deg_to_rad(leg[0]) * 1.2) * Quaternion(Vector3.RIGHT, sag * 0.5)
		bones.set_bone_pose_rotation(_LEG[i], thigh)
		bones.set_bone_pose_rotation(_LEG[i] + 1, Quaternion(Vector3.BACK, -out * deg_to_rad(leg[1])))
		bones.set_bone_pose_rotation(_LEG[i] + 2, Quaternion(Vector3.RIGHT, -1.05))
	if size <= 0.0:
		push_error("尸体的大小是 0")


## 狼侧躺着，四条腿耷拉在一边。
static func _lay_beast(bones: Skeleton3D, tilt: Quaternion, kind: int, thick: float) -> void:
	var side := -1.0 if posmod(kind, 2) == 0 else 1.0
	bones.set_bone_pose_rotation(_HIPS, tilt * Quaternion(Vector3.BACK, side * 1.45))
	bones.set_bone_pose_position(_HIPS, tilt * Vector3(0, thick * 0.86, bones.get_bone_rest(_HIPS).origin.z))
	bones.set_bone_pose_rotation(_SPINE, Quaternion(Vector3.RIGHT, 0.10))
	bones.set_bone_pose_rotation(_HEAD, Quaternion(Vector3.RIGHT, -0.35) * Quaternion(Vector3.BACK, side * 0.12))
	var fold: Array[float] = [0.55, 0.15, -0.35, -0.05]
	for i in 4:
		var bone: int = [4, 10, 7, 13][i]
		bones.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, fold[i]))
		bones.set_bone_pose_rotation(bone + 1, Quaternion(Vector3.RIGHT, -0.35 if i < 2 else 0.25))


## 趴着时肚子离胯骨多厚，按模型量，一种只量一次。胖子的肚子比别人厚一倍多。
static func girth(corpse: ActorModel) -> float:
	var mesh := corpse.shape()
	var title := mesh.resource_path
	if not _girths.has(title):
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var front := corpse.skeleton().get_bone_global_rest(_HIPS).origin
		var depths: Array[float] = []
		for i in points.size():
			if ids[i * 4] <= _SPINE:
				depths.append(absf(points[i].x - front.x) if corpse.is_beast() else front.z - points[i].z)
		depths.sort()
		_girths[title] = clampf(depths[int(depths.size() * 0.92)], 0.08, 0.40) if not depths.is_empty() else 0.13
	return _girths[title]
