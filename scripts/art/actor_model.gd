class_name ActorModel
extends Node3D
## 人物，主角、同伴和丧尸共用。每人一张带骨骼的网格，在 assets/people，由 tools/art/people.py 捏出来。
## 动作来自 assets/people/moves.res，这里负责挑动作、混合和过渡。正面朝 -Z，原点在脚底。

## 挥一下的时候，在全程的哪一刻打中。伤害、声音和火花都等到这一刻。
const HIT_AT := 0.45

## 各个角色用哪几个模型，有几个就随机挑一个。
const LOOKS: Dictionary[String, Dictionary] = {
	"hero": {"models": ["hero"]},
}

## 每种武器怎么挥，几个动作轮着来。没列出来的用 _FISTS。
const _SWINGS: Dictionary[String, Array] = {
	"club": ["chop", "slash"], "mace": ["chop", "slash"], "baton": ["slash", "chop"], "machete": ["slash", "chop"],
	"axe": ["heavy", "slash"], "hammer": ["heavy"], "greatsword": ["reap", "heavy"], "scythe": ["reap"],
	"chainsaw": ["reap"], "spear": ["stab"], "staff": ["stab", "reap"],
}
const _FISTS: Array = ["punch"]

const _HIPS := 0
const _SPINE := 1
const _CHEST := 2
const _HEAD := 3
const _ARM: Array[int] = [4, 10]
const _FORE: Array[int] = [5, 11]
const _HAND: Array[int] = [6, 12]
const _LEG: Array[int] = [7, 13]
const _BONES := 16
## 一只胳膊自然垂下的方向，人的左边。骨骼摆正时胳膊就朝这儿。
const _DOWN := Vector3(-0.6157, -0.7880, 0)

## 武器是照 1.7 米的人做的，拿在手里缩一点。
const _WEAPON_SCALE := 0.86

## SIT 坐着握方向盘，LIE 躺平。
enum Pose { NORMAL, REACH, AIM, SIT, LIE }

var pose := Pose.NORMAL
## 手里的东西挂在这里，自身 +Z 是武器前方。
var hand := Node3D.new()

var _skeleton := Skeleton3D.new()
var _mesh := MeshInstance3D.new()
var _hips_rest := Vector3.ZERO
var _turns: Array[Quaternion] = []
var _hips := Vector3.ZERO

var _speed := 0.0
var _stride := 0.0
var _clock := randf() * 5.0
var _raised := 0.0 ## 举枪或伸手举到几成
var _swings: Array = _FISTS
var _swing: Dictionary = {}
var _swing_index := 0
var _swing_left := 0.0
var _swing_total := 1.0
var _flinch := 1.0
var _flinch_clip := "hit"
var _facing := 0.0
var _tilt := 0.0
var _flash := 0.0
## 一直罩着的颜色，精英丧尸用。
var _aura: ShaderMaterial

static var _moves: Dictionary[String, Dictionary] = {}
static var _skins: Dictionary[String, Skin] = {}
static var _paints: Dictionary[String, ShaderMaterial] = {}
static var _flash_material: ShaderMaterial


func _init(look := "hero") -> void:
	add_child(_skeleton)
	_skeleton.add_child(_mesh)
	_skeleton.add_child(hand)
	_turns.resize(_BONES)
	set_look(look)
	Shapes.add_blob_shadow(self, 0.36)


func _ready() -> void:
	animate(0.0, 0.0)


func set_look(look: String) -> void:
	var models: Array = LOOKS.get(look, LOOKS["hero"])["models"]
	var title: String = models[randi() % models.size()]
	var mesh: ArrayMesh = load("res://assets/people/%s.res" % title)
	if _skeleton.get_bone_count() == 0:
		for bone: Array in mesh.get_meta("bones"):
			var i := _skeleton.add_bone(bone[0])
			var at := Vector3(bone[2], bone[3], bone[4])
			if bone[1] != "":
				_skeleton.set_bone_parent(i, _skeleton.find_bone(bone[1]))
				at -= _skeleton.get_bone_global_rest(_skeleton.find_bone(bone[1])).origin
			_skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
			_skeleton.set_bone_pose_position(i, at)
		_hips_rest = _skeleton.get_bone_rest(_HIPS).origin
	if not _skins.has(title):
		_skins[title] = _skeleton.create_skin_from_rest_transforms()
	if not _paints.has(title):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/shaders/person.gdshader")
		paint.set_shader_parameter("look", load("res://assets/people/%s.png" % title))
		paint.set_shader_parameter("bumps", load("res://assets/people/%s_n.png" % title))
		_paints[title] = paint
	_mesh.mesh = mesh
	_mesh.skin = _skins[title]
	_mesh.skeleton = NodePath("..")
	_mesh.material_override = _paints[title]


## 一直发光，精英丧尸用。
func set_aura(color: Color) -> void:
	_aura = _rim(color, 0.0)
	_set_overlay(null)


func hold(weapon: Weapon) -> void:
	for child in hand.get_children():
		child.queue_free()
	_swings = _FISTS
	if weapon != null and not weapon.is_empty():
		hand.add_child(WeaponModels.build(weapon))
		_swings = _SWINGS.get(weapon.kind(), _FISTS)


## speed 是移动速度，步子快慢跟着它变。
func animate(delta: float, speed: float) -> void:
	_clock += delta
	# 起步和停下都有个过程，不会一帧就换姿势。
	_speed = lerpf(_speed, speed, 1.0 - exp(-delta * 11.0))
	_walk(delta)
	_raise(delta)
	_strike(delta)
	_react(delta)
	for i in _BONES:
		_skeleton.set_bone_pose_rotation(i, _turns[i])
	_skeleton.set_bone_pose_position(_HIPS, _hips_rest + _hips)
	_place_hand()
	_fade_flash(delta)


## 站、走、跑按速度混在一起。走和跑都从左脚最靠前开始，脚步对得上。
func _walk(delta: float) -> void:
	if pose == Pose.SIT or pose == Pose.LIE:
		_play("sit" if pose == Pose.SIT else "idle", _clock)
		_hips = Vector3.ZERO
		if pose == Pose.SIT:
			_reach_arms(1.0, 0.55, 0.45, 0.10)
		return
	var walk := _move("walk")
	var run := _move("run")
	var moving := smoothstep(0.05, 0.7, _speed)
	var running := smoothstep(1.5, 3.2, _speed)
	var length := lerpf(walk["pace"] * walk["seconds"], run["pace"] * run["seconds"], running)
	_stride = fposmod(_stride + delta * _speed / length, 1.0)
	if moving < 1.0:
		_play("idle" if _swings == _FISTS else "two", _clock)
	if moving > 0.0:
		if running < 1.0:
			_play("walk", _stride * walk["seconds"], moving)
		if running > 0.0:
			_play("run", _stride * run["seconds"], running if moving >= 1.0 else moving * running)
	# 原来的动作是给宽肩膀的人做的，胳膊往里收一点。
	for i in 2:
		_turns[_ARM[i]] = Quaternion(Vector3.BACK, (0.24 if i == 0 else -0.24) * (1.0 - 0.5 * running)) * _turns[_ARM[i]]
	# 转弯的时候身子往里倒一点。
	var turned := angle_difference(_facing, rotation.y) / maxf(delta, 0.001)
	_facing = rotation.y
	_tilt = lerpf(_tilt, clampf(turned * _speed * 0.008, -0.20, 0.20), 1.0 - exp(-delta * 7.0))
	_turns[_HIPS] = Quaternion(Vector3.BACK, _tilt) * _turns[_HIPS]
	_turns[_HEAD] = Quaternion(Vector3.BACK, -_tilt * 0.6) * _turns[_HEAD]


## 举枪、丧尸伸手。只管上半身，腿照走。
func _raise(delta: float) -> void:
	var up := pose == Pose.AIM or pose == Pose.REACH
	_raised = move_toward(_raised, 1.0 if up else 0.0, delta * 6.0)
	if _raised <= 0.0 or pose == Pose.SIT or pose == Pose.LIE:
		return
	var weight := smoothstep(0.0, 1.0, _raised)
	if pose == Pose.REACH:
		_reach_arms(weight, 0.12 + sin(_clock * 2.1) * 0.10, 0.02 + sin(_clock * 1.7 + 1.0) * 0.12, 0.06)
		_turns[_HEAD] *= Quaternion(Vector3.BACK, sin(_clock * 1.3) * 0.16 * weight)
	else:
		_play("aim", 0.5, weight, _SPINE, _LEG[0])
		_play("aim", 0.5, weight, _ARM[1], _LEG[1])


## 两只胳膊往前伸，left、right 是各往下垂多少，wide 是分开多少。
func _reach_arms(weight: float, left: float, right: float, wide: float) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var rest := Vector3(_DOWN.x * -side, _DOWN.y, 0)
		var drop := left if i == 0 else right
		var aim := Vector3(side * wide, -drop, -1).normalized()
		_turns[_ARM[i]] = _turns[_ARM[i]].slerp(Quaternion(rest, aim), weight)
		_turns[_FORE[i]] = _turns[_FORE[i]].slerp(Quaternion(rest, (rest + Vector3(-side * 0.18, 0.30, 0)).normalized()), weight)


## 挥武器：起手、打中、收招。走动时腿不停，站着时全身一起使劲。
func _strike(delta: float) -> void:
	if _swing_left <= 0.0:
		return
	_swing_left -= delta
	var t := 1.0 - maxf(_swing_left, 0.0) / _swing_total
	var land: float = _swing["land"]
	# 动作里打中的那一刻对准 HIT_AT，打中后顿一下再收。
	var at := pow(t / HIT_AT, 1.25) * land if t < HIT_AT else lerpf(land, 1.0, pow((t - HIT_AT) / (1.0 - HIT_AT), 1.35))
	var weight := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.76, 1.0, t))
	var legs := weight * (1.0 - smoothstep(0.3, 1.4, _speed))
	var time: float = at * _swing["seconds"]
	_play(_swing["name"], time, weight, _SPINE, _LEG[0])
	_play(_swing["name"], time, weight, _ARM[1], _LEG[1])
	_play(_swing["name"], time, legs, _HIPS, _SPINE)
	_play(_swing["name"], time, legs, _LEG[0], _ARM[1])
	_play(_swing["name"], time, legs, _LEG[1], _BONES)


## 挨打往后一缩，叠在别的动作上面。
func _react(delta: float) -> void:
	if _flinch >= 1.0:
		return
	_flinch += delta / 0.42
	var clip := _move(_flinch_clip)
	var last: int = clip["frames"] - 1
	var frame := mini(int(minf(_flinch, 1.0) * last), last)
	var turns: Array[Quaternion] = clip["poses"]
	var weight := 1.0 - smoothstep(0.55, 1.0, _flinch)
	for i in _LEG[1]:
		if i < _LEG[0] or i >= _ARM[1]:
			_turns[i] *= Quaternion.IDENTITY.slerp(turns[i].inverse() * turns[frame * _BONES + i], weight)


## 把动作在 time 秒的样子按 weight 混进来，只管 from 到 to 之间的骨头。
func _play(title: String, time: float, weight := 1.0, from := 0, to := _BONES) -> void:
	if weight <= 0.0:
		return
	var clip := _move(title)
	var last: int = clip["frames"] - 1
	var at := clampf(time / clip["seconds"], 0.0, 1.0) * last if not clip["loop"] else fposmod(time / clip["seconds"], 1.0) * last
	var frame := mini(int(at), last - 1)
	var part := at - frame
	var turns: Array[Quaternion] = clip["poses"]
	var now := frame * _BONES
	var next := now + _BONES
	if weight >= 1.0:
		for i in range(from, to):
			_turns[i] = turns[now + i].slerp(turns[next + i], part)
	else:
		for i in range(from, to):
			_turns[i] = _turns[i].slerp(turns[now + i].slerp(turns[next + i], part), weight)
	if from == _HIPS:
		var steps: Array[Vector3] = clip["steps"]
		_hips = _hips.lerp(steps[frame].lerp(steps[frame + 1], part), weight)


func _place_hand() -> void:
	if hand.get_child_count() == 0:
		return
	var wrist := _skeleton.get_bone_global_pose(_HAND[1])
	# 手心里握住的地方，武器从虎口伸出去，刃口朝手指那边。
	var out := Vector3(-_DOWN.x, _DOWN.y, 0)
	var palm := Vector3(_DOWN.y, _DOWN.x, 0)
	var grip := Basis(Vector3.FORWARD.cross(out), -out, Vector3.FORWARD)
	var turn := (wrist.basis * grip).orthonormalized()
	hand.position = wrist * (out * 0.052 + palm * 0.020)
	if pose == Pose.AIM and _swing_left <= 0.0:
		# 不管胳膊怎么弯，枪口都朝正前方。
		turn = turn.slerp(Basis(Vector3.UP, PI), smoothstep(0.0, 1.0, _raised))
	hand.basis = turn.scaled(Vector3.ONE * _WEAPON_SCALE)


## seconds 是整个动作的时长，含收招。打中在 HIT_AT 那一刻。
func swing(seconds: float) -> void:
	_swing_total = clampf(seconds, 0.3, 1.6)
	_swing_left = _swing_total
	_swing_index += 1
	_swing = _move(_swings[_swing_index % _swings.size()])


## 挨打时身子一缩。
func flinch() -> void:
	if _flinch < 0.35:
		return
	_flinch = 0.0
	_flinch_clip = "hit" if randf() < 0.5 else "hit_b"


func flash(color: Color) -> void:
	if _flash_material == null:
		_flash_material = _rim(color, 0.10)
	_flash_material.set_shader_parameter("tint", Color(color, 0.6))
	_flash = 0.10
	_set_overlay(_flash_material)


## 倒地，然后沉进地里。
func fall_down() -> void:
	set_process(false)
	var tween := create_tween()
	tween.tween_method(_topple, 0.0, 1.0, 0.75)
	tween.tween_interval(1.3)
	tween.tween_property(self, "position:y", position.y - 0.6, 0.8)


func _topple(t: float) -> void:
	_play("die", t * _move("die")["seconds"], smoothstep(0.0, 0.2, t))
	for i in _BONES:
		_skeleton.set_bone_pose_rotation(i, _turns[i])
	_skeleton.set_bone_pose_position(_HIPS, _hips_rest + _hips)
	_place_hand()


func _fade_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_overlay(null)


static func _move(title: String) -> Dictionary:
	if not _moves.has(title):
		var clip: Dictionary = (load("res://assets/people/moves.res") as Resource).get_meta(title).duplicate()
		var turns: PackedFloat32Array = clip["turns"]
		var steps: PackedFloat32Array = clip["hips"]
		var poses: Array[Quaternion] = []
		for i in range(0, turns.size(), 4):
			poses.append(Quaternion(turns[i], turns[i + 1], turns[i + 2], turns[i + 3]).normalized())
		var moved: Array[Vector3] = []
		for i in range(0, steps.size(), 3):
			moved.append(Vector3(steps[i], steps[i + 1], steps[i + 2]))
		clip["poses"] = poses
		clip["steps"] = moved
		clip["name"] = title
		_moves[title] = clip
	return _moves[title]


static func _rim(color: Color, base: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/shaders/rim.gdshader")
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("base", base)
	return result


func _set_overlay(material: Material) -> void:
	_mesh.material_overlay = material if material != null else _aura
