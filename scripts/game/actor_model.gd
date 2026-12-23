class_name ActorModel
extends Node3D
## 大头小身子的人物，主角、同伴和丧尸共用。每人十块网格：头、身体，上臂、前臂、大腿、小腿各一对，
## 模型在 assets/models，动作全部用代码算。正面朝 -Z，原点在脚底。

const _HIP_Y := 0.52
const _HEAD := Vector3(0, 0.75, 0) ## 头的中心，从胯算起
const _SHOULDER := Vector3(0.175, 0.41, 0)
const _LEG_X := 0.085
const _ELBOW := Vector3(0, -0.17, 0)
const _KNEE := Vector3(0, -0.19, 0)
const _PALM := Vector3(0, -0.21, -0.03)
const _BEAST_Y := 0.40
const _BEAST_HEAD := Vector3(0, 0.26, -0.46)

## 各个角色的样子。models 是模型名字的后缀，有几个就随机挑一个；shoulder 是胖子把肩膀撑宽多少；
## beast 是四条腿的。
const LOOKS: Dictionary[String, Dictionary] = {
	"hero": {"models": ["hero"]},
	"zombie_hero": {"models": ["zombie_hero"]},
	"lin": {"models": ["lin"]},
	"can": {"models": ["can"]},
	"walker": {"models": ["walker", "walker_b"]},
	"worker": {"models": ["worker"]},
	"runner": {"models": ["runner"]},
	"spitter": {"models": ["spitter"]},
	"screamer": {"models": ["screamer"]},
	"bomber": {"models": ["bomber"], "shoulder": 0.04},
	"riot": {"models": ["riot"], "shoulder": 0.03},
	"fat": {"models": ["fat"], "shoulder": 0.08},
	"brute": {"models": ["brute"], "shoulder": 0.13},
	"wolf": {"models": ["wolf"], "beast": true},
}

## SIT 坐着握方向盘，LIE 躺平。
enum Pose { NORMAL, REACH, AIM, SIT, LIE }

var pose := Pose.NORMAL
## 手里的东西挂在这里，自身 +Z 是武器前方。
var hand := Node3D.new()

var _hips := Node3D.new()
var _head := Node3D.new()
## 左右各一条，0 是左。
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _walk := 0.0
var _swing_left := 0.0
var _swing_total := 1.0
var _swing_side := 1.0
var _flash := 0.0
## 四条腿的，前腿就是“胳膊”。
var _beast := false
## 一直罩着的颜色，精英丧尸用。
var _aura: ShaderMaterial

static var _flash_material: ShaderMaterial


func _init(look := "hero") -> void:
	_beast = LOOKS[look].get("beast", false)
	add_child(_hips)
	_hips.position.y = _HIP_Y
	_hips.add_child(_head)
	_head.position = _HEAD
	var shoulder: float = _SHOULDER.x + LOOKS[look].get("shoulder", 0.0)
	for side: float in [-1.0, 1.0]:
		_legs.append(_joint(self, Vector3(side * _LEG_X, _HIP_Y - 0.02, 0)))
		_shins.append(_joint(_legs[-1], _KNEE))
		_arms.append(_joint(_hips, Vector3(side * shoulder, _SHOULDER.y, 0)))
		_forearms.append(_joint(_arms[-1], _ELBOW))
	if _beast:
		_hips.position.y = _BEAST_Y
		_head.position = _BEAST_HEAD
		for i in 2:
			_legs[i].position = Vector3(i * 0.24 - 0.12, _BEAST_Y, 0.30)
			_arms[i].position = Vector3(i * 0.26 - 0.13, 0, -0.28)
	_forearms[1].add_child(hand)
	hand.position = _PALM
	set_look(look)
	Shapes.add_blob_shadow(self, 0.42)


func set_look(look: String) -> void:
	for mesh in _meshes:
		mesh.free()
	_meshes.clear()
	var models: Array = LOOKS[look]["models"]
	var title: String = models[randi() % models.size()]
	_add(_head, "head_" + title)
	_add(_hips, "body_" + title)
	for i in 2:
		_add(_legs[i], "leg_" + title)
		_add(_shins[i], "foot_" + title)
		_add(_arms[i], ("leg_" if _beast else "arm_") + title)
		_add(_forearms[i], ("foot_" if _beast else "hand_") + title)


## 一直发光，精英丧尸用。
func set_aura(color: Color) -> void:
	_aura = _rim(color, 0.0)
	_set_overlay(null)


func hold(weapon: Weapon) -> void:
	for child in hand.get_children():
		child.queue_free()
	if weapon != null and not weapon.is_empty():
		hand.add_child(WeaponModels.build(weapon))


## speed 是移动速度，步子快慢跟着它变。
func animate(delta: float, speed: float) -> void:
	_walk += delta * minf(speed, 6.0) * 2.6
	var stride := clampf(speed / 3.0, 0.0, 1.0)
	var phase := _walk * 1.6
	var step := sin(phase) * 0.72 * stride
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = step * side
		# 腿往前摆的时候膝盖弯起来，落地时伸直。
		_shins[i].rotation.x = -maxf(0.0, cos(phase) * side) * 1.05 * stride - 0.06
	var breath := sin(Time.get_ticks_msec() * 0.003)
	_hips.position.y = (_BEAST_Y if _beast else _HIP_Y) + absf(cos(phase)) * 0.05 * stride + breath * 0.005
	_head.rotation.z = sin(_walk * 0.8) * 0.05 * stride

	if _beast:
		_animate_beast(delta, step)
		return

	# 上臂抬多高、前臂弯多少，左右各一个。
	var lift := Vector2(-step, step) * 0.85
	var bend := Vector2.ONE * (0.25 + 0.75 * stride)
	var spread := Vector2(-0.12, 0.12)
	var twist := 0.0
	var lean := -0.10 * stride
	var grip := Basis.from_euler(Vector3(-0.5, PI, 0))
	match pose:
		Pose.REACH:
			lift = Vector2(1.25 + sin(_walk * 1.1) * 0.14, 1.38 - sin(_walk * 1.3) * 0.14)
			bend = Vector2(0.30, 0.18 + sin(_walk * 0.7) * 0.12)
			lean = -0.14
			_head.rotation.z = sin(_walk * 0.6) * 0.16
			_head.rotation.x = 0.06
		Pose.AIM:
			lift = Vector2(1.10, 0.62)
			bend = Vector2(0.42, 0.95)
			spread = Vector2(0.52, 0.20)
		Pose.SIT:
			lift = Vector2(1.05, 1.05)
			bend = Vector2(0.45, 0.45)
			spread = Vector2(0.16, -0.16)
			for i in 2:
				_legs[i].rotation.x = 1.42
				_shins[i].rotation.x = -1.15
		Pose.LIE:
			lift = Vector2(0.05, 0.05)
			bend = Vector2(0.15, 0.15)
	if _swing_left > 0.0:
		_swing_left -= delta
		# 前三分之一举起，后面快速砸下。
		var t := 1.0 - maxf(_swing_left, 0.0) / _swing_total
		var raised := smoothstep(0.0, 0.32, t)
		var fall := smoothstep(0.32, 0.62, t)
		var recover := smoothstep(0.70, 1.0, t)
		lift.y = lerpf(lerpf(lerpf(lift.y, 2.6, raised), 0.55, fall), lift.y, recover)
		bend.y = lerpf(lerpf(lerpf(bend.y, 1.0, raised), 0.15, fall), bend.y, recover)
		lift.x = lerpf(lift.x, 1.0, raised * (1.0 - recover))
		twist = (0.55 * raised - 1.1 * fall) * (1.0 - recover) * _swing_side
		lean -= 0.22 * fall * (1.0 - recover)
	for i in 2:
		_arms[i].rotation = Vector3(lift[i], 0, spread[i])
		_forearms[i].rotation.x = bend[i]
	_hips.rotation = Vector3(lean, twist, 0)
	if pose == Pose.AIM and _swing_left <= 0.0:
		# 不管胳膊怎么弯，枪口都朝正前方。
		grip = (_hips.basis * _arms[1].basis * _forearms[1].basis).inverse() * Basis(Vector3.UP, PI)
	hand.basis = grip
	_fade_flash(delta)


## 四条腿对角迈步；咬人时头往前一探。
func _animate_beast(delta: float, step: float) -> void:
	for i in 2:
		_arms[i].rotation.x = -_legs[i].rotation.x
		_forearms[i].rotation.x = -absf(step) * 0.5
	var bite := 0.0
	if _swing_left > 0.0:
		_swing_left -= delta
		bite = sin((1.0 - maxf(_swing_left, 0.0) / _swing_total) * PI)
	_head.position = _BEAST_HEAD + Vector3(0, -0.10, -0.18) * bite
	_head.rotation.x = bite * 0.5
	_fade_flash(delta)


func _fade_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_set_overlay(null)


func swing(seconds: float) -> void:
	_swing_total = clampf(seconds, 0.25, 0.8)
	_swing_left = _swing_total
	_swing_side = -_swing_side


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
	tween.tween_property(self, "rotation:x", PI * 0.48, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(1.6)
	tween.tween_property(self, "position:y", position.y - 0.8, 0.8)


static func _rim(color: Color, base: float) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://scripts/shaders/rim.gdshader")
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("base", base)
	return result


func _set_overlay(material: Material) -> void:
	for mesh in _meshes:
		mesh.material_overlay = material if material != null else _aura


func _add(parent: Node3D, title: String) -> void:
	var part := Shapes.add_mesh(parent, Sculpts.mesh(title))
	# 丧尸一来就是几十只，影子里少画手臂看不出来。
	if parent in _arms or parent in _forearms:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if title.ends_with("_hero") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meshes.append(part)


static func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = at
	return joint
