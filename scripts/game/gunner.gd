class_name Gunner
extends Node3D
## 守在一座炮台后面自己打：拖动瞄准，按住攻击键开火，比自动开火更狠更远。
## 只管镜头和瞄准，开火和伤害在 Battle 里。

const _POWER := 1.6
## 准星离丧尸这么近就算瞄准了，单位是度。
const _ASSIST := 7.0
## 这么久没开火，炮台就自己打，按下攻击键再接过来。
const _IDLE_SECONDS := 3.0
## 低头超过这个角度，镜头就从炮后面探到车顶外沿，看得见贴着车的丧尸；低到后一个角度时完全探出去。
const _PEEK := Vector2(-18.0, -42.0)
const _PEEK_FAR := 5.0
## 最多低头、抬头几度。
const _PITCH := Vector2(-82.0, 12.0)
## 平时的视野，和探出去时放宽到多少度：脚底下也看得见。
const _VIEW := Vector2(62.0, 84.0)

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud
@export var battle: Battle

var state: GameState
## 守着哪座炮台，空的是没有。
var slot := ""

var _yaw := 0.0
var _pitch := 0.0
var _idle := 0.0
var _shake := 0.0
var _camera := Camera3D.new()


func _ready() -> void:
	add_child(_camera)
	_camera.fov = _VIEW.x
	_camera.near = 0.15
	_camera.far = 230.0
	battle.car_struck.connect(func(_at: Vector3, strength: float) -> void: shake(0.5 * strength))
	battle.stomped.connect(func(strength: float) -> void: shake(0.3 * strength))


func start(gun: String) -> void:
	slot = gun
	battle.manned_slot = gun
	_idle = 0.0
	_yaw = rad_to_deg(car.turret(gun).global_rotation.y)
	_pitch = -14.0
	_camera.make_current()
	_aim()


func stop() -> void:
	slot = ""
	battle.manned_slot = ""


## 现在能用的炮台，落地炮架要展开营地才有。
func guns() -> Array[String]:
	return state.build.armed_slots().filter(func(gun: String) -> bool: return car.turret(gun) != null)


## 换到下一座。
func next() -> void:
	var all := guns()
	start(all[(all.find(slot) + 1) % all.size()])


func title() -> String:
	return "%s（%s） %d 级" % [Catalog.MOUNTS[state.build.mounted[slot]]["name"], Catalog.SLOTS[slot], state.build.gun_levels[slot]]


## 一直没开火，炮台正自己打。
func is_auto() -> bool:
	return _idle > _IDLE_SECONDS


## 车挨了一下，炮台上的镜头跟着抖。
func shake(amount: float) -> void:
	if Comfort.shaking:
		_shake = minf(1.6, maxf(_shake, amount))


func tick(firing: bool, delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 2.5)
	_camera.h_offset = randf_range(-0.12, 0.12) * _shake
	_camera.v_offset = randf_range(-0.12, 0.12) * _shake
	var look := controls.take_look()
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, _PITCH.x, _PITCH.y)
	_idle = 0.0 if firing else _idle + delta
	if is_auto() and battle.manned_slot != "":
		hud.show_toast("炮台先自动开火，按住攻击键换你来")
	battle.manned_slot = "" if is_auto() else slot
	_aim()
	if not firing or not battle.gun_ready(slot):
		return
	var target := aimed_at()
	battle.fire_gun(slot, target, target.chest() if target != null else _far_point(), _POWER)


func _aim() -> void:
	var head := car.turret(slot)
	if not is_auto():
		head.rotation.y = deg_to_rad(_yaw) - (head.get_parent() as Node3D).global_rotation.y
	var turn := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0))
	var behind := head.global_position + Vector3.UP * 1.55 + turn.z * 2.3
	var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw))
	var over := head.global_position + Vector3.UP * 2.0 + way * _to_edge(head.global_position, way)
	var peek := smoothstep(_PEEK.x, _PEEK.y, _pitch)
	_camera.transform = Transform3D(turn, behind.lerp(over, peek))
	_camera.fov = lerpf(_VIEW.x, _VIEW.y, peek)


## 从炮台往 way 那边，再走多远就出了车顶。
func _to_edge(from: Vector3, way: Vector3) -> float:
	var far := 0.0
	while far < _PEEK_FAR and car.covers(from + way * far, 0.0):
		far += 0.1
	return far


## 准星指着的丧尸。差得不多就算瞄准了，手机上不用抠那么细。
func aimed_at() -> Zombie:
	var from := _camera.global_position
	var way := -_camera.global_basis.z
	var best: Zombie = null
	var least := _ASSIST
	for foe in battle.foes:
		var gap := foe.chest() - from
		var angle := rad_to_deg(way.angle_to(gap))
		if foe.alive and angle < least and gap.length() < battle.gun_range(slot) * 1.25 + 2.3 and battle.gun_sees(car.turret(slot).global_position, foe):
			least = angle
			best = foe
	return best


## 没瞄着丧尸时，子弹落在准星指着的地面上。
func _far_point() -> Vector3:
	var from := _camera.global_position
	var way := -_camera.global_basis.z
	var reach := battle.gun_range(slot)
	return from + way * minf(reach, from.y / -way.y if way.y < -0.01 else reach)


## 朝世界里的一点瞄准，机器人试玩时用。
func look_at_point(point: Vector3) -> void:
	# 镜头总在炮台朝向的那条线上，方向一次就准；低头时它会往外探，角度多算几遍才对得准。
	var flat := point - car.turret(slot).global_position
	_yaw = rad_to_deg(atan2(-flat.x, -flat.z))
	for i in 10:
		var gap := point - _camera.global_position
		var ahead := gap.dot(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_yaw)))
		_pitch = lerpf(_pitch, clampf(rad_to_deg(atan2(gap.y, ahead)), _PITCH.x, _PITCH.y), 0.6)
		_aim()
