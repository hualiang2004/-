class_name ActorModel
extends Node3D
## 大头小身子的人物，主角、同伴和丧尸共用。由六块拼成，动作全部用代码算。
## 正面朝 -Z，原点在脚底。

const HEAD_Y := 1.24
const _HIP_Y := 0.44
const _SHOULDER := Vector3(0.31, 0.88, 0)
const _ARM := 0.40

## 各个角色的样子。head / body 是额外的零件，加在光头和短上衣上。
const LOOKS: Dictionary[String, Dictionary] = {
	"hero": {"skin": Shapes.SKIN, "top": Shapes.DENIM, "pants": Shapes.DARK_WOOD, "shoes": Shapes.BLACK, "eyes": Shapes.BLACK,
		"head": [
			[Vector3(0, 0.12, 0.05), Vector3(0.66, 0.50, 0.62), Shapes.HAIR, Shapes.BALL],
			[Vector3(-0.16, 0.36, -0.10), Vector3(0.20, 0.26, 0.20), Shapes.HAIR, Shapes.CONE, Vector3(20, 0, 22)],
			[Vector3(0.06, 0.40, -0.04), Vector3(0.24, 0.30, 0.24), Shapes.HAIR, Shapes.CONE, Vector3(10, 0, -12)],
			[Vector3(0.22, 0.30, 0.04), Vector3(0.20, 0.24, 0.20), Shapes.HAIR, Shapes.CONE, Vector3(0, 0, -38)],
			[Vector3(0, 0.17, -0.22), Vector3(0.56, 0.05, 0.16), Shapes.DARK_WOOD],
			[Vector3(-0.12, 0.19, -0.29), Vector3(0.17, 0.09, 0.17), Shapes.YELLOW, Shapes.ROD, Vector3(78, 0, 0)],
			[Vector3(0.12, 0.19, -0.29), Vector3(0.17, 0.09, 0.17), Shapes.YELLOW, Shapes.ROD, Vector3(78, 0, 0)]],
		"body": [
			[Vector3(0, 0.44, 0), Vector3(0.44, 0.14, 0.38), Shapes.RED, Shapes.BALL],
			[Vector3(0.12, 0.30, -0.20), Vector3(0.10, 0.26, 0.05), Shapes.RED],
			[Vector3(0, 0.24, 0.24), Vector3(0.40, 0.40, 0.20), Shapes.RUST],
			[Vector3(0, 0.50, 0.24), Vector3(0.16, 0.46, 0.16), Shapes.CREAM, Shapes.ROD, Vector3(0, 0, 90)],
			[Vector3(0, 0.03, 0), Vector3(0.48, 0.07, 0.36), Shapes.YELLOW]],
		"arm": [[Vector3(0, -0.02, 0), Vector3(0.24, 0.18, 0.26), Shapes.STEEL, Shapes.BALL]]},
	"zombie_hero": {"skin": Shapes.ZOMBIE_SKIN, "top": Shapes.DENIM, "pants": Shapes.DARK_WOOD, "shoes": Shapes.BLACK, "eyes": Shapes.EYE_GLOW,
		"head": [
			[Vector3(0, 0.12, 0.05), Vector3(0.66, 0.50, 0.62), Shapes.HAIR, Shapes.BALL],
			[Vector3(-0.16, 0.36, -0.10), Vector3(0.20, 0.26, 0.20), Shapes.HAIR, Shapes.CONE, Vector3(20, 0, 22)],
			[Vector3(0.22, 0.30, 0.04), Vector3(0.20, 0.24, 0.20), Shapes.HAIR, Shapes.CONE, Vector3(0, 0, -38)],
			[Vector3(0, 0.17, -0.22), Vector3(0.56, 0.05, 0.16), Shapes.DARK_WOOD],
			[Vector3(0.12, 0.19, -0.29), Vector3(0.17, 0.09, 0.17), Shapes.YELLOW, Shapes.ROD, Vector3(78, 0, 0)]],
		"body": [
			[Vector3(0, 0.44, 0), Vector3(0.44, 0.14, 0.38), Shapes.RED, Shapes.BALL],
			[Vector3(0, 0.24, 0.24), Vector3(0.40, 0.40, 0.20), Shapes.RUST]],
		"arm": []},
	"lin": {"skin": Shapes.SKIN, "top": Shapes.LEAF, "pants": Shapes.DENIM, "shoes": Shapes.DARK_WOOD, "eyes": Shapes.BLACK,
		"head": [
			[Vector3(0, 0.10, 0.06), Vector3(0.66, 0.52, 0.62), Shapes.STEEL, Shapes.BALL],
			[Vector3(0, 0.24, 0), Vector3(1.00, 0.05, 1.00), Shapes.YELLOW, Shapes.ROD],
			[Vector3(0, 0.36, 0), Vector3(0.52, 0.26, 0.52), Shapes.YELLOW, Shapes.ROD],
			[Vector3(0, 0.27, 0), Vector3(0.54, 0.06, 0.54), Shapes.RED, Shapes.ROD]],
		"body": [[Vector3(0, 0.16, -0.17), Vector3(0.38, 0.40, 0.05), Shapes.CREAM]],
		"arm": []},
	"can": {"skin": Shapes.SKIN, "top": Shapes.ORANGE, "pants": Shapes.DARK_STEEL, "shoes": Shapes.BLACK, "eyes": Shapes.BLACK,
		"head": [
			[Vector3(0, 0.13, 0.05), Vector3(0.66, 0.48, 0.62), Shapes.DARK_WOOD, Shapes.BALL],
			[Vector3(0, 0.20, -0.06), Vector3(0.68, 0.10, 0.66), Shapes.BLUE],
			[Vector3(0, 0.17, -0.42), Vector3(0.44, 0.04, 0.24), Shapes.BLUE]],
		"body": [[Vector3(0, 0.12, -0.17), Vector3(0.36, 0.30, 0.05), Shapes.BLUE],
			[Vector3(-0.24, 0.05, 0), Vector3(0.12, 0.18, 0.22), Shapes.RUST]],
		"arm": []},
	"walker": {"skin": Shapes.ZOMBIE_SKIN, "top": Shapes.CLOTH, "pants": Shapes.ASPHALT, "shoes": Shapes.DARK_WOOD, "eyes": Shapes.EYE_GLOW,
		"head": [
			[Vector3(0, 0.16, 0.08), Vector3(0.62, 0.40, 0.54), Shapes.DARK_WOOD, Shapes.BALL],
			[Vector3(0, -0.18, -0.24), Vector3(0.22, 0.10, 0.08), Shapes.BLACK]],
		"body": [[Vector3(0.10, 0.22, -0.17), Vector3(0.16, 0.20, 0.03), Shapes.ZOMBIE_SKIN]], "arm": []},
	"worker": {"skin": Shapes.ZOMBIE_SKIN, "top": Shapes.DENIM, "pants": Shapes.DARK_STEEL, "shoes": Shapes.BLACK, "eyes": Shapes.EYE_GLOW,
		"head": [
			[Vector3(0, 0.18, 0.02), Vector3(0.70, 0.44, 0.68), Shapes.ORANGE, Shapes.BALL],
			[Vector3(0, 0.16, -0.06), Vector3(0.80, 0.05, 0.86), Shapes.ORANGE, Shapes.ROD],
			[Vector3(0, 0.36, 0.02), Vector3(0.12, 0.12, 0.56), Shapes.YELLOW],
			[Vector3(0, -0.18, -0.24), Vector3(0.24, 0.10, 0.08), Shapes.BLACK]],
		"body": [[Vector3(-0.13, 0.24, 0), Vector3(0.09, 0.46, 0.36), Shapes.YELLOW],
			[Vector3(0.13, 0.24, 0), Vector3(0.09, 0.46, 0.36), Shapes.YELLOW]], "arm": []},
	"runner": {"skin": Shapes.ZOMBIE_SKIN, "top": Shapes.PURPLE, "pants": Shapes.STEEL, "shoes": Shapes.RED, "eyes": Shapes.EYE_GLOW,
		"head": [
			[Vector3(0, 0.12, 0.10), Vector3(0.70, 0.60, 0.62), Shapes.PURPLE, Shapes.BALL],
			[Vector3(0, -0.18, -0.25), Vector3(0.26, 0.12, 0.08), Shapes.BLACK]],
		"body": [[Vector3(0, 0.44, 0.06), Vector3(0.44, 0.16, 0.40), Shapes.PURPLE, Shapes.BALL]], "arm": []},
	"fat": {"skin": Shapes.ZOMBIE_SKIN, "top": Shapes.CREAM, "pants": Shapes.DENIM, "shoes": Shapes.BLACK, "eyes": Shapes.EYE_GLOW,
		"head": [
			[Vector3(0, 0.24, 0.02), Vector3(0.44, 0.12, 0.40), Shapes.HAIR, Shapes.BALL],
			[Vector3(0, -0.18, -0.24), Vector3(0.30, 0.13, 0.08), Shapes.BLACK]],
		"body": [[Vector3(0, 0.18, -0.06), Vector3(0.80, 0.60, 0.72), Shapes.CREAM, Shapes.BALL],
			[Vector3(0, 0.06, -0.30), Vector3(0.40, 0.18, 0.24), Shapes.ZOMBIE_SKIN, Shapes.BALL]], "arm": []},
	"brute": {"skin": Shapes.RUST, "top": Shapes.YELLOW, "pants": Shapes.YELLOW, "shoes": Shapes.BLACK, "eyes": Shapes.BAD_GLOW,
		"head": [
			[Vector3(0, 0.04, 0.05), Vector3(0.74, 0.70, 0.66), Shapes.YELLOW, Shapes.BALL],
			[Vector3(0, -0.20, -0.26), Vector3(0.26, 0.20, 0.20), Shapes.BLACK, Shapes.ROD, Vector3(80, 0, 0)]],
		"body": [[Vector3(0, 0.26, 0.02), Vector3(0.74, 0.60, 0.52), Shapes.YELLOW, Shapes.BALL],
			[Vector3(0, 0.30, 0.32), Vector3(0.40, 0.50, 0.26), Shapes.STEEL, Shapes.ROD]],
		"arm": [[Vector3(0, -0.08, 0), Vector3(0.36, 0.40, 0.36), Shapes.YELLOW, Shapes.BALL]]},
}

enum Pose { NORMAL, REACH, AIM }

var pose := Pose.NORMAL
## 手里的东西挂在这里，自身 +Z 是武器前方。
var hand := Node3D.new()

var _hips := Node3D.new()
var _head := Node3D.new()
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _meshes: Array[MeshInstance3D] = []
var _walk := 0.0
var _swing_left := 0.0
var _swing_total := 1.0
var _swing_side := 1.0
var _flash := 0.0

static var _flash_material: StandardMaterial3D
static var _shared: Dictionary[String, ArrayMesh] = {}


func _init(look := "hero") -> void:
	add_child(_hips)
	_hips.position.y = _HIP_Y
	_hips.add_child(_head)
	_head.position.y = HEAD_Y - _HIP_Y
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.12, _HIP_Y, 0)
		add_child(leg)
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = _SHOULDER * Vector3(side, 1, 1) - Vector3(0, _HIP_Y, 0)
		_hips.add_child(arm)
		_arms.append(arm)
	_arms[1].add_child(hand)
	hand.position = Vector3(0, -_ARM, 0)
	set_look(look)
	Shapes.add_blob_shadow(self, 0.42)


func set_look(look: String) -> void:
	for mesh in _meshes:
		mesh.free()
	_meshes.clear()
	var info := LOOKS[look]
	var skin: Color = info["skin"]
	var head: Array = [
		[Vector3.ZERO, Vector3(0.62, 0.60, 0.56), skin, Shapes.BALL],
		[Vector3(-0.13, 0.00, -0.265), Vector3(0.11, 0.14, 0.05), info["eyes"], Shapes.BALL],
		[Vector3(0.13, 0.00, -0.265), Vector3(0.11, 0.14, 0.05), info["eyes"], Shapes.BALL],
		[Vector3(-0.31, -0.02, 0), Vector3(0.08, 0.14, 0.12), skin, Shapes.BALL],
		[Vector3(0.31, -0.02, 0), Vector3(0.08, 0.14, 0.12), skin, Shapes.BALL]]
	var body: Array = [
		[Vector3(0, 0.24, 0), Vector3(0.44, 0.50, 0.32), info["top"]],
		[Vector3(0, 0.02, 0), Vector3(0.42, 0.14, 0.32), info["pants"]]]
	var arm: Array = [
		[Vector3(0, -0.13, 0), Vector3(0.17, 0.30, 0.17), info["top"], Shapes.ROD],
		[Vector3(0, -0.32, 0), Vector3(0.14, 0.16, 0.14), skin, Shapes.ROD],
		[Vector3(0, -_ARM, 0), Vector3(0.18, 0.16, 0.18), skin, Shapes.BALL]]
	var leg: Array = [
		[Vector3(0, -0.17, 0), Vector3(0.19, 0.34, 0.20), info["pants"], Shapes.ROD],
		[Vector3(0, -0.38, -0.04), Vector3(0.20, 0.12, 0.30), info["shoes"]]]
	_add(_head, look + "head", head + info["head"])
	_add(_hips, look + "body", body + info["body"])
	for i in 2:
		_add(_arms[i], look + "arm", arm + info["arm"])
		_add(_legs[i], look + "leg", leg)


func hold(weapon: Assembly) -> void:
	for child in hand.get_children():
		child.queue_free()
	if weapon != null and not weapon.pieces.is_empty():
		hand.add_child(Shapes.assembly(weapon))


## speed 是移动速度，步子快慢跟着它变。
func animate(delta: float, speed: float) -> void:
	_walk += delta * minf(speed, 6.0) * 2.6
	var stride := clampf(speed / 3.0, 0.0, 1.0)
	var step := sin(_walk * 1.6) * 0.75 * stride
	_legs[0].rotation.x = step
	_legs[1].rotation.x = -step
	_hips.position.y = _HIP_Y + absf(cos(_walk * 1.6)) * 0.05 * stride + sin(Time.get_ticks_msec() * 0.003) * 0.006
	_head.rotation.z = sin(_walk * 0.8) * 0.05 * stride

	var left := -step * 0.8
	var right := step * 0.8
	var twist := 0.0
	var hand_turn := Basis.from_euler(Vector3(-0.5, PI, 0))
	match pose:
		Pose.REACH:
			left = 1.35 + sin(_walk * 1.1) * 0.12
			right = 1.45 - sin(_walk * 1.3) * 0.12
			_head.rotation.z = sin(_walk * 0.6) * 0.16
			_head.rotation.x = -0.10
		Pose.AIM:
			left = 1.15
			right = PI * 0.5
			hand_turn = Basis.from_euler(Vector3(PI * 0.5, 0, 0)) * Basis.from_euler(Vector3(0, 0, PI))
	if _swing_left > 0.0:
		_swing_left -= delta
		# 前三分之一举起，后面快速砸下。
		var t := 1.0 - maxf(_swing_left, 0.0) / _swing_total
		var lift := smoothstep(0.0, 0.32, t)
		var fall := smoothstep(0.32, 0.62, t)
		var recover := smoothstep(0.70, 1.0, t)
		right = lerpf(lerpf(lerpf(right, 2.9, lift), 0.35, fall), right, recover)
		left = lerpf(left, 1.0, lift * (1.0 - recover))
		twist = (0.55 * lift - 1.1 * fall) * (1.0 - recover) * _swing_side
	_arms[0].rotation.x = left
	_arms[1].rotation.x = right
	_arms[0].rotation.z = -0.10 if pose != Pose.AIM else 0.35
	_arms[1].rotation.z = 0.10
	_hips.rotation.y = twist
	hand.basis = hand_turn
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
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(color, 0.55)
	_flash = 0.10
	_set_overlay(_flash_material)


## 倒地，然后沉进地里。
func fall_down() -> void:
	set_process(false)
	var tween := create_tween()
	tween.tween_property(self, "rotation:x", PI * 0.48, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(1.6)
	tween.tween_property(self, "position:y", position.y - 0.8, 0.8)


func _set_overlay(material: Material) -> void:
	for mesh in _meshes:
		mesh.material_overlay = material


func _add(parent: Node3D, key: String, parts: Array) -> void:
	if not _shared.has(key):
		_shared[key] = Shapes.merge(parts, false)
	_meshes.append(Shapes.add_mesh(parent, _shared[key]))
