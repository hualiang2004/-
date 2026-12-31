class_name RaiderActs
## 掠夺者的架势和手里的家伙。架势由 ActorModel.pose 选，这里只管怎么摆。

## 手里拿什么，左手扶在哪（在手里的坐标，+Z 是往前伸的方向），出手用哪几个动作。
const ARMS: Dictionary[String, Dictionary] = {
	"raid_machete": {"swings": ["slash", "chop"]},
	"raid_crossbow": {"swings": ["shoot"], "grip": Vector3(0, 0.0, 0.26), "stance": "ready", "muzzle": 0.55},
	"raid_hammer": {"swings": ["chop", "reap"], "grip": Vector3(0, 0, -0.22), "stance": "breathe"},
	"raid_saw": {"swings": ["chop", "reap"], "grip": Vector3(0, 0, -0.26), "stance": "breathe"},
	"raid_door": {"swings": ["shove"]},
}
## 站在主角旁边该有多大，生成的人把模型的 scale 设成这个。头目比主角高出一大截。
const SIZES: Dictionary[String, float] = {"raider_blade": 1.12, "raider_bow": 1.10, "raider_boss": 1.36, "raider_shield": 1.14, "raider_miner": 1.38, "raider_logger": 1.30}
const POSES: Array[ActorModel.Pose] = [
	ActorModel.Pose.STOP, ActorModel.Pose.BLOCK, ActorModel.Pose.COVER, ActorModel.Pose.WHISTLE, ActorModel.Pose.SURRENDER, ActorModel.Pose.FLEE,
]
## 这几种架势左手有别的事，不扶家伙。
const FREE_HAND: Array[ActorModel.Pose] = [ActorModel.Pose.STOP, ActorModel.Pose.WHISTLE, ActorModel.Pose.SURRENDER, ActorModel.Pose.FLEE]

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
const _ARM_L := 4
const _LEG_L := 7
const _ARM_R := 10
const _LEG_R := 13


## 盖在站和走的动作上面。moving 是走动的成分，还在走时腿不动它。
static func pose(actor: ActorModel, moving: float) -> void:
	var clock := actor._clock
	match actor.pose:
		ActorModel.Pose.STOP:
			# 左手掌心朝前挡住路，右手的刀垂着。
			actor._play("stop", clock, 1.0, _SPINE, _LEG_L)
			_turn(actor, _HEAD, Vector3.UP, 0.10 * sin(clock * 0.9))
		ActorModel.Pose.BLOCK:
			var hold := 0.42 + 0.03 * sin(clock * 3.0)
			actor._play("block", hold, 1.0, _SPINE, _LEG_L)
			actor._play("block", hold, 1.0, _ARM_R, _LEG_R)
			_legs(actor, "block", hold, 1.0 - moving)
		ActorModel.Pose.COVER:
			_legs(actor, "crouch", clock, 1.0 - moving)
			actor._play("sneak", actor._stride * 2.0, moving)
			actor._play("crouch", clock, 1.0 - moving, _SPINE, _LEG_L)
		ActorModel.Pose.WHISTLE:
			# 左手把哨子塞进嘴里，挺胸仰头，吹得一鼓一鼓。
			var puff := maxf(sin(clock * 9.0), 0.0)
			_turn(actor, _CHEST, Vector3.RIGHT, 0.12 + 0.05 * puff)
			_turn(actor, _HEAD, Vector3.RIGHT, 0.10 + 0.05 * puff)
		ActorModel.Pose.SURRENDER:
			var shake := 0.03 * sin(clock * 11.0)
			for side in 2:
				actor._bend_arm(side, 2.35 + shake, -0.25, 0.75)
			_turn(actor, _HEAD, Vector3.RIGHT, -0.22)
			_turn(actor, _CHEST, Vector3.RIGHT, -0.06 + 0.015 * sin(clock * 5.0))
		ActorModel.Pose.FLEE:
			# 埋头猛跑，隔一会儿回头看一眼。
			var clip := actor._clip("flee")
			actor._play("flee", actor._stride * clip["seconds"], moving)
			var back := smoothstep(0.75, 0.95, sin(clock * 1.7))
			_turn(actor, _HEAD, Vector3.UP, 0.95 * back)
			_turn(actor, _CHEST, Vector3.UP, 0.35 * back)


## 探身：胯往那边挪，腰再歪过去，头还是正的。瞄准的动作盖过腰和胸，所以排在它后面。
static func lean_out(actor: ActorModel) -> void:
	var lean := actor.lean
	actor._hips += Vector3(lean * 0.20, 0.10 * absf(lean), 0)
	for bone in [_SPINE, _CHEST]:
		_turn(actor, bone, Vector3.BACK, -0.26 * lean)
	_turn(actor, _HEAD, Vector3.BACK, 0.34 * lean)
	for leg in [_LEG_L, _LEG_R]:
		_turn(actor, leg, Vector3.BACK, 0.20 * lean)


## 没瞄准时弩端在胸口下面，不挡脸。蹲着和跑着本来就低。
static func lower_arms(actor: ActorModel) -> void:
	if actor.pose == ActorModel.Pose.NORMAL or actor.pose == ActorModel.Pose.AIM:
		var down := (1.0 - smoothstep(0.0, 1.0, actor._raised)) * (1.0 - smoothstep(0.05, 0.7, actor._speed))
		for arm in [_ARM_L, _ARM_R]:
			_turn(actor, arm, Vector3.RIGHT, -0.62 * down)


## 左手伸到嘴边。
static func blow(actor: ActorModel) -> void:
	var mouth := actor._skeleton.get_bone_global_pose(_HEAD) * Vector3(-0.02, 0.0, -0.20)
	actor._stretch_arm(mouth - actor._skeleton.get_bone_global_pose(_ARM_L).origin, 0.09, 1.0)


static func _legs(actor: ActorModel, title: String, time: float, weight: float) -> void:
	actor._play(title, time, weight, _HIPS, _SPINE)
	actor._play(title, time, weight, _LEG_L, _ARM_R)
	actor._play(title, time, weight, _LEG_R, actor._BONES)


static func _turn(actor: ActorModel, bone: int, axis: Vector3, angle: float) -> void:
	actor._turns[bone] = Quaternion(axis, angle) * actor._turns[bone]


## 家伙脱手掉在脚边，在地上弹一下躺平。
static func drop(actor: ActorModel) -> void:
	for thing: Node3D in actor.hand.get_children():
		thing.reparent(actor)
		var side := Vector3(0.42, 0.05, -0.30)
		var flat := Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI * 0.5)
		if actor._shield != null:
			# 车门往前拍在地上，正面朝天。
			side = Vector3(0.12, 0.12, -0.85)
			flat = Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, PI)
		var fall := actor.create_tween().set_parallel()
		fall.tween_property(thing, "position:x", side.x, 0.55)
		fall.tween_property(thing, "position:z", side.z, 0.55)
		fall.tween_property(thing, "position:y", side.y, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		fall.tween_property(thing, "quaternion", flat.get_rotation_quaternion(), 0.40)
