class_name Gunner
extends Node3D
## 守在一座炮台后面自己打：拖动瞄准，按住攻击键开火，比自动开火更狠更远。
## 只管镜头和瞄准，开火和伤害在 Battle 里。

const _POWER := 1.6
## 准星离丧尸这么近就算瞄准了，单位是度。
const _ASSIST := 7.0
## 这么久没开火，炮台就自己打，按下攻击键再接过来。
const _IDLE_SECONDS := 3.0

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
var _camera := Camera3D.new()


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 62.0
	_camera.near = 0.15
	_camera.far = 230.0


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


func tick(firing: bool, delta: float) -> void:
	var look := controls.take_look()
	_yaw -= look.x
	_pitch = clampf(_pitch - look.y, -55.0, 12.0)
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
	_camera.transform = Transform3D(turn, head.global_position + Vector3.UP * 1.55 + turn.z * 2.3)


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
	for i in 3:
		var gap := point - _camera.global_position
		_yaw = rad_to_deg(atan2(-gap.x, -gap.z))
		_pitch = rad_to_deg(atan2(gap.y, Vector2(gap.x, gap.z).length()))
		_aim()
