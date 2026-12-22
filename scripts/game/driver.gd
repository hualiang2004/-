class_name Driver
extends Node3D
## 自己开车：左手打方向，右手踩油门和刹车。镜头在车后面，看得见自己改的车。
## 在区域里车真的在走，会撞开杂物、撞飞丧尸；在公路上车留在原点附近，路往后滚。

## 撞到了能捡的东西。in_zone 时 index 是物件编号，否则是 Roadside 里的第几件。
signal picked(prop: String, from: Vector3)
## 开到了区域边上的公路口。
signal reached_edge

enum Mode { OFF, ZONE, ROAD }

const TOP_SPEED := 12.0
const _ENGINE_BONUS := 1.5
const _REVERSE := 4.5
const _PULL := 7.5
const _BRAKE := 20.0
const _ROLL := 4.0
const _STEER := 34.0
const _STEER_SPEED := 130.0
const _WHEELBASE := 2.5
## 这么快才能把杂物撞开。
const _SMASH_SPEED := 3.5
const _RAM_SPEED := 7.0

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud
@export var world: World
@export var road: Road
@export var battle: Battle
@export var effects: Effects

var state: GameState
var mode := Mode.OFF
## 前进是正数，单位米每秒。
var speed := 0.0

var _steer := 0.0
var _look := Vector2.ZERO
var _look_left := 0.0
var _view_yaw := 0.0
var _shake := 0.0
var _bump_left := 0.0
var _camera := Camera3D.new()
var _shape := BoxShape3D.new()


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 60.0
	_camera.near = 0.2
	_camera.far = 230.0


func start(new_mode: Mode) -> void:
	mode = new_mode
	speed = 0.0
	_steer = 0.0
	_look = Vector2.ZERO
	_view_yaw = car.rotation.y
	battle.driving = mode == Mode.ZONE
	if mode == Mode.ZONE:
		car.camp.stow()
		world.lift_car()
	_camera.make_current()
	_aim_camera(1.0)


## 停下。区域里车就留在这儿。
func stop() -> void:
	if mode == Mode.ZONE:
		state.car_pose = car.transform
		world.park_car(car.transform, car.outline_box())
	mode = Mode.OFF
	speed = 0.0
	battle.driving = false


func top_speed() -> float:
	return TOP_SPEED + state.build.levels["engine"] * _ENGINE_BONUS


func tick_zone(delta: float) -> void:
	_turn_view(delta)
	_bump_left -= delta
	var gas := hud.is_held("gas") or Input.is_physical_key_pressed(KEY_W)
	var brake := hud.is_held("brake") or Input.is_physical_key_pressed(KEY_S)
	if brake:
		speed = move_toward(speed, 0.0 if speed > 0.1 else -_REVERSE, (_BRAKE if speed > 0.1 else _PULL) * delta)
	elif gas:
		speed = move_toward(speed, top_speed(), (_PULL if speed >= 0.0 else _BRAKE) * delta)
	else:
		speed = move_toward(speed, 0.0, _ROLL * delta)
	# 越快方向越稳。
	var limit := _STEER * (1.0 - 0.5 * clampf(speed / TOP_SPEED, 0.0, 1.0))
	_steer = move_toward(_steer, controls.get_move().x * limit, _STEER_SPEED * delta)

	var steps := maxi(1, ceili(absf(speed) * delta / 0.3))
	for i in steps:
		if not _advance(delta / steps):
			break
	battle.run_over(speed)
	_aim_camera(delta)


## 返回撞停了没有。
func _advance(delta: float) -> bool:
	if absf(speed) < 0.01:
		return true
	var turned := car.transform.rotated_local(Vector3.UP, -speed / _WHEELBASE * tan(deg_to_rad(_steer)) * delta)
	var next := turned.translated_local(Vector3.FORWARD * speed * delta)
	if absf(next.origin.z) > ZonePlan.HALF_Z - 7.0 and absf(next.origin.x) < ZonePlan.ROAD_HALF + 3.0 \
			and absf(next.origin.z) > absf(car.position.z):
		speed = 0.0
		reached_edge.emit()
		return false
	if _fits(next):
		car.transform = next.orthonormalized()
		for id in world.soft_spots_under(car.transform, car.outline_box()):
			_smash(id)
		return true
	# 蹭着墙时顺着滑过去，正面撞上才停。
	var move := next.origin - car.position
	for slide: Transform3D in [Transform3D(turned.basis, car.position), car.transform.translated(Vector3(move.x, 0, 0)), car.transform.translated(Vector3(0, 0, move.z))]:
		if _fits(slide) and not slide.origin.is_equal_approx(car.position):
			car.transform = slide.orthonormalized()
			speed *= 1.0 - minf(1.0, delta * 3.0)
			return true
	_bump()
	return false


func _bump() -> void:
	var hard := absf(speed)
	speed *= -0.25
	if _bump_left > 0.0 or hard < 2.0:
		return
	_bump_left = 0.5
	_shake = minf(1.0, hard * 0.08)
	Sounds.play("car_hit", -6.0)
	Sounds.buzz(40)
	if hard > 6.0 and not _has_ram():
		battle.hurt_car(hard - 5.0)


## 车放在这里会不会撞上东西。撞得开的顺手撞开。
func _fits(pose: Transform3D) -> bool:
	var box := car.outline_box()
	_shape.size = Vector3(box.size.x - 0.1, 0.9, box.size.z - 0.1)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.exclude = [car.shell_rid()]
	query.transform = pose.translated_local(Vector3(0, 0.75, box.get_center().z))
	var smashed: Array[int] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 24):
		var id := world.spot_of_shape(hit["shape"])
		if id < 0 or not _can_smash(world.plan.spots[id].prop):
			return false
		smashed.append(id)
	for id in smashed:
		_smash(id)
	return true


func _can_smash(prop: String) -> bool:
	if prop in Props.HEAVY:
		return _has_ram() and absf(speed) > _RAM_SPEED
	return absf(speed) > _SMASH_SPEED


func _has_ram() -> bool:
	return "ram" in state.build.mounted.values()


func _smash(id: int) -> void:
	if state.taken[world.plan.index].has(id):
		return
	var spot := world.plan.spots[id]
	world.remove_spot(id)
	if spot.hidden != "":
		state.build.gain_found(spot.hidden)
	speed *= 0.6 if spot.prop in Props.HEAVY else 0.9
	_shake = maxf(_shake, 0.3)
	battle.noise(spot.position, Props.ALL[spot.prop]["noise"])
	_break_apart(spot.prop, spot.position)


func _break_apart(prop: String, at: Vector3) -> void:
	for part: Array in Props.ALL[prop]["parts"].slice(0, 5):
		effects.burst(at + Vector3.UP * 0.6, part[2], 3, 0.14)
	Sounds.play("break", -4.0)
	Sounds.buzz(30)
	picked.emit(prop, at + Vector3.UP * 0.6)


# ---- 公路 ----

func tick_road(delta: float, flow: GameFlow, roadside: Roadside) -> void:
	_turn_view(delta)
	var gas := hud.is_held("gas") or Input.is_physical_key_pressed(KEY_W)
	var brake := hud.is_held("brake") or Input.is_physical_key_pressed(KEY_S)
	# 松开油门就按平常的车速往前走。
	road.advance(flow.tick_cruise(delta, 0.0 if brake else (GameFlow.MANUAL_BOOST if gas else 0.7)))
	speed = flow.speed
	_steer = move_toward(_steer, controls.get_move().x * 13.0, 60.0 * delta)
	car.rotation_degrees.y = -_steer * clampf(speed / 6.0, 0.0, 1.0)
	car.position.x = clampf(car.position.x + speed * sin(-car.rotation.y) * delta, -Roadside.HALF_ROAD, Roadside.HALF_ROAD)
	for i in roadside.touching(car.position.x, car.half_width(), car.outer_front(), car.outer_back()):
		_hit_thing(i, flow, roadside)
	_aim_camera(delta)


func _hit_thing(index: int, flow: GameFlow, roadside: Roadside) -> void:
	var thing := roadside.things[index]
	var at := road.thing_position(index)
	match thing.kind:
		Roadside.Kind.FOE:
			if speed < 3.0:
				return
			thing.taken = true
			state.kills += 1
			effects.burst(at + Vector3.UP * 0.9, Shapes.ZOMBIE_SKIN, 9, 0.13)
			Sounds.play("hit")
			Sounds.buzz(30)
			_shake = 0.35
			flow.slow_down(0.92)
			if not _has_ram():
				battle.hurt_car(1.0)
			road.knock(index, speed)
		Roadside.Kind.WRECK:
			thing.taken = true
			_shake = 0.9
			Sounds.play("car_hit")
			battle.hurt_car(2.0 if _has_ram() else 8.0)
			flow.slow_down(0.7 if _has_ram() else 0.35)
			road.knock(index, speed)
			_break_apart(thing.prop, at)
		_:
			thing.taken = true
			_break_apart(thing.prop, at)


# ---- 镜头 ----

func _turn_view(delta: float) -> void:
	var look := controls.take_look()
	if look.length_squared() > 0.0:
		_look_left = 1.5
		_look -= look
		_look.y = clampf(_look.y, -40.0, 14.0)
	else:
		_look_left -= delta
		if _look_left < 0.0 and absf(speed) > 1.0:
			_look = _look.lerp(Vector2.ZERO, minf(1.0, delta * 3.0))


func _aim_camera(delta: float) -> void:
	_view_yaw = lerp_angle(_view_yaw, car.rotation.y * (0.35 if mode == Mode.ROAD else 1.0), minf(1.0, delta * 4.5))
	_shake = move_toward(_shake, 0.0, delta * 2.0)
	var box := car.outline_box()
	var turn := Basis.from_euler(Vector3(deg_to_rad(-17.0 + _look.y), _view_yaw + deg_to_rad(_look.x), 0))
	var center := car.position + Vector3.UP * (box.end.y * 0.75)
	var distance := box.size.z * 0.5 + 5.2 + absf(speed) * 0.09
	var from := center + turn.z * distance
	if mode == Mode.ZONE:
		var query := PhysicsRayQueryParameters3D.create(center, from, 1, [car.shell_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			from = center + turn.z * maxf(2.0, center.distance_to(hit["position"]) - 0.3)
	_camera.transform = Transform3D(turn, from + turn.y * 0.6)
	_camera.h_offset = randf_range(-0.12, 0.12) * _shake
	_camera.v_offset = randf_range(-0.12, 0.12) * _shake
