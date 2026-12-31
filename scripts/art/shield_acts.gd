class_name ShieldActs
extends RefCounted
## 盾牌手：两手攥着车门顶在身前。门的位置跟着两只手走；推撞时跟着手冲出去；
## 被打歪时右手脱开，门甩到左边，前面露空。规则那边用 ActorModel.stagger_shield(秒) 打歪，用 shield_open() 问露了几成。

const DOOR := "raid_door"
const _SPINE := 1
const _LEG_L := 7
const _ARM_R := 10
const _LEG_R := 13
const _HANDS: Array[int] = [6, 12]
## 打歪用多少秒甩开，最后用多少秒端回来。
const _FLING := 0.12
const _RECOVER := 0.45

var open := 0.0 ## 门歪开几成，0 挡得严严实实，1 整个露出来
var _left := 0.0
var _since := 9.0


func stagger(seconds: float) -> void:
	_left = maxf(_left, seconds)
	if _since > 0.6 or open < 0.5:
		_since = 0.0


## 盖在站和走的动作上面，走动时腿照走。
func guard(actor: ActorModel, delta: float) -> void:
	_since += delta
	_left = maxf(_left - delta, 0.0)
	open = move_toward(open, 1.0 if _left > _RECOVER else 0.0, delta / (_FLING if _left > _RECOVER else _RECOVER))
	if actor.pose in [ActorModel.Pose.SURRENDER, ActorModel.Pose.FLEE, ActorModel.Pose.LIE, ActorModel.Pose.WHISTLE]:
		return
	var still := 1.0 - smoothstep(0.05, 0.7, actor._speed)
	_cover(actor, "ward", actor._clock, 1.0, still)
	if open > 0.0:
		_cover(actor, "ajar", minf(_since, 1.2), smoothstep(0.0, 1.0, open), still)
		if _since > 1.0:
			# 站不稳，来回晃着找重心。
			var sway := sin(actor._clock * 5.0) * 0.06 * open
			actor._turns[_SPINE] = Quaternion(Vector3.BACK, sway) * actor._turns[_SPINE]


static func _cover(actor: ActorModel, title: String, time: float, weight: float, still: float) -> void:
	actor._play(title, time, weight, _SPINE, _LEG_L)
	actor._play(title, time, weight, _ARM_R, _LEG_R)
	actor._play(title, time, weight * still, 0, _SPINE)
	actor._play(title, time, weight * still, _LEG_L, _ARM_R)
	actor._play(title, time, weight * still, _LEG_R, ActorModel._BONES)


## 门挂在骨架上，两手当中。身子前后仰得再厉害，门也只跟着歪一点，不会戳进地里。
func carry(actor: ActorModel) -> void:
	if actor.hand.get_child_count() == 0:
		return
	var bones := actor._skeleton
	var left := bones.get_bone_global_pose(_HANDS[0])
	var right := bones.get_bone_global_pose(_HANDS[1])
	var ahead := -bones.get_bone_global_pose(2).basis.z
	var yaw := atan2(-ahead.x, -ahead.z)
	var pitch := clampf(asin(clampf(ahead.y, -1.0, 1.0)), -0.5, 0.5)
	var shut := Transform3D(Basis(Vector3.UP, yaw * 0.45) * Basis(Vector3.RIGHT, pitch * 0.35 + 0.05), (left.origin + right.origin) * 0.5 + Vector3(0, 0, -0.13))
	var flung := Basis(Vector3.UP, 1.25 + yaw * 0.3) * Basis(Vector3.BACK, 0.22) * Basis(Vector3.RIGHT, 0.10)
	var wide := Transform3D(flung, left.origin + flung * Vector3(0.17, 0.0, -0.09))
	var k := smoothstep(0.0, 1.0, open)
	shut = shut.interpolate_with(wide, k)
	shut.origin.y = maxf(shut.origin.y, 0.62)
	shut.origin.z = lerpf(minf(shut.origin.z, -0.44), shut.origin.z, k) # 收得再紧，膝盖也不能从门里穿出去
	actor.hand.transform = shut
