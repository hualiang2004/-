class_name Driver
extends Node3D
## 开车：左手打方向，右手踩油门和刹车，镜头在车后面，看得见自己改的车。
## 会撞开杂物、撞飞丧尸。也能沿着马路自己开到地图上标的地方。

signal picked(prop: String, from: Vector3)
## 自动开到了，或者开不下去了。reason 是给玩家看的原因，空的是到了。
signal route_ended(reason: String)
## 自动开的时候倒了几次都出不去。
signal stranded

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
const _CRUSH_SECONDS := 0.5
## 没油了只能慢慢挪。
const _EMPTY_SPEED := 3.0
## 自动开的时候看着前面多远打方向、按最高速度的几成开。
const _LOOK_AHEAD := 7.0
const _CRUISE := 0.85
## 挪回马路时，前面几米内也不能有撞不开的东西，不然一开又顶在同一处。
const _CLEAR_AHEAD: Array[float] = [3.0, 6.0, 9.0, 12.0]
## 自动开顶住了墙，每次倒几秒，最多试几次。
const _BACK_SECONDS := 1.8
const _BACK_TRIES := 2
## 车最多能停在多陡的坡上，单位是度。再陡就上不去。人能走的见 Relief.STEEP。
const TOO_STEEP := 35.0
## 上坡最多慢几成；快到上不去的地方时，每秒减这么多速度，慢慢停下。
const _CLIMB_DRAG := 0.45
const _EASE_OFF := 14.0
## 离马路这么近才能自动开。
const ROAD_REACH := 28.0

@export var car: Car
@export var controls: TouchControls
@export var hud: Hud
@export var world: World
@export var battle: Battle
@export var effects: Effects

var state: GameState
var active := false
## 前进是正数，单位米每秒。
var speed := 0.0
## 自动开要经过的点，空的是玩家自己开。
var route := PackedVector3Array()
## 这一趟开了多少米。
var travelled := 0.0

var _steer := 0.0
var _look := Vector2.ZERO
var _look_left := 0.0
var _view_yaw := 0.0
## 车头朝上朝下多少度，镜头慢慢跟过去。
var _view_pitch := 0.0
var _shake := 0.0
var _bump_left := 0.0
## 刚说过上不去，过一会儿再说。
var _told_left := 0.0
var _stuck := 0.0
var _back_left := 0.0
var _backed := 0
var _backed_at := 0.0
var _camera := Camera3D.new()
var _shape := BoxShape3D.new()
## 营地大门撞了几下，隔多久才算下一下。
const _GATE_SPEED := 3.0
var _gate_hits := 0
var _gate_left := 0.0


func _ready() -> void:
	add_child(_camera)
	_camera.fov = 60.0
	_camera.near = 0.2
	_camera.far = 230.0


## with_view 为真时镜头在车后面，假的是人坐在车里、车自己开。
func start(with_view := true) -> void:
	if not active:
		speed = 0.0
		_steer = 0.0
	active = true
	_look = Vector2.ZERO
	_view_yaw = car.rotation.y
	_view_pitch = _pitch()
	battle.driving = true
	car.camp.stow()
	world.lift_car()
	if with_view:
		_camera.make_current()
		_aim_camera(1.0)


## 停下，车就留在这儿。
func stop() -> void:
	if active:
		state.car_pose = car.transform
		world.park_car(car.parked_blocks())
	active = false
	route.clear()
	speed = 0.0
	battle.driving = false


# ---- 自动开 ----

func is_auto() -> bool:
	return not route.is_empty()


## 为什么不能自动开到那里，能开返回空。
func route_problem(to: Vector3) -> String:
	var way := WorldMap.route(car.position, to)
	if WorldMap.crosses_tunnel(way) and not _tunnel_open():
		return "去那边要穿过采石岭隧道，先把堵路的废车切开"
	if WorldMap.crosses(way, LateRoad.GATE) and not state.flags.has("mire_road"):
		return "去沼泽的路上横着三棵大树，先用电锯锯开"
	# 路线只记平面位置，山口上的马路有十几米高，所以都按平面算远近。
	if _flat(way[0] - car.position).length() > ROAD_REACH:
		return "先把车开到马路上，才能自动巡航"
	if route_length(way) < 12.0:
		return "已经在附近了"
	return ""


func _tunnel_open() -> bool:
	return state.flags.has("tunnel")


func set_route(to: Vector3) -> void:
	route = WorldMap.route(car.position, to)
	_stuck = 0.0
	_back_left = 0.0
	_backed = 0


func route_left() -> float:
	return _flat(car.position - route[0]).length() + route_length(route) if is_auto() else 0.0


static func route_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## 沿着路线打方向和给油，返回想要的车速。
func _follow_route(delta: float) -> float:
	while route.size() > 1 and _flat(route[0] - car.position).length() < _LOOK_AHEAD:
		route.remove_at(0)
	var way := car.transform.basis.inverse() * _flat(route[0] - car.position)
	var left := route_left()
	if route.size() == 1 and (left < 2.5 or left < _LOOK_AHEAD and way.z > 0.0):
		route.clear()
		speed = 0.0
		route_ended.emit("")
		return 0.0
	var angle := atan2(way.x, -way.z)
	_steer = move_toward(_steer, clampf(rad_to_deg(atan(2.0 * _WHEELBASE * sin(angle) / _LOOK_AHEAD)), -_STEER, _STEER), _STEER_SPEED * delta)
	# 目标在身后时先原地慢慢掉头。
	if absf(angle) > 1.9:
		_steer = _STEER * signf(angle)
	if _back_left > 0.0:
		# 倒车时反着打方向，车头才会转向要去的那边。
		_back_left -= delta
		_steer = -_STEER * signf(angle) * 0.8
		return -_REVERSE * 0.8
	var wanted := top_speed() * _CRUISE * hud.cruise_pace() * clampf(1.15 - absf(angle), 0.35, 1.0)
	return minf(wanted, 2.0 + left * 0.6)


## 院子里转不开身，把车挪回最近的马路上，车头朝着要去的那边，接着开。
func put_on_road() -> void:
	var way := WorldMap.route(car.position, route[-1])
	var ahead := 0.0
	while way.size() > 1:
		var heading := _flat(way[1] - way[0])
		if heading.length() < 1.0 or ahead > heading.length():
			ahead = maxf(0.0, ahead - heading.length())
			way.remove_at(0)
			continue
		var pose := Transform3D(Basis.looking_at(heading.normalized()), way[0] + heading.normalized() * ahead)
		if ahead <= 60.0 and (_CLEAR_AHEAD.any(func(far: float) -> bool: return _is_blocked(pose.translated_local(Vector3.FORWARD * far))) or not _fits(pose)):
			ahead += 4.0
			continue
		car.put(pose)
		state.trail.reset(pose)
		car.tow.arrange()
		route = way
		speed = 0.0
		_stuck = 0.0
		_back_left = 0.0
		return
	_give_up("前面过不去，自己开一段吧")


func _give_up(reason: String) -> void:
	route.clear()
	speed = 0.0
	route_ended.emit(reason)


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0, way.z)


# ---- 开 ----

func top_speed() -> float:
	var full := state.build.top_speed() if state.fuel > 0.0 else _EMPTY_SPEED
	return full * (1.0 - _CLIMB_DRAG * clampf(_pitch() / TOO_STEEP, 0.0, 1.0))


## 车头朝上多少度，朝下是负数。
func _pitch() -> float:
	return rad_to_deg(asin(clampf(-car.transform.basis.z.y, -1.0, 1.0)))


## 停在这里有多陡。大山一律算陡壁，只能走上去。
func _steepness(pose: Transform3D) -> float:
	var box := car.outline_box()
	for z: float in [box.position.z, box.end.z]:
		if world.is_mountain(pose * Vector3(0, 0, z)):
			return 90.0
	return Footing.tilt(pose)


## 从现在的地方挪过去，是不是太陡。已经在陡的地方时，往缓处走总是可以的。
func _is_too_steep(pose: Transform3D) -> bool:
	var there := _steepness(pose)
	return there > TOO_STEEP and there > maxf(TOO_STEEP, _steepness(car.transform))


## 顺着现在的方向盘往前看一段，快到上不去的地方就提前慢下来，到跟前正好停住。
func _ease_off() -> void:
	const LOOK := 0.5
	var way := signf(speed)
	var pose := Footing.flat(car.transform)
	var clear := 0.0
	for i in ceili((speed * speed / (2.0 * _EASE_OFF) + LOOK) / LOOK):
		if not _is_too_steep(car.settled(_rolled(pose, way * LOOK))):
			pose = _rolled(pose, way * LOOK)
			clear += LOOK
			continue
		# 就在这半米里，再对半找几次，停得才平顺。
		var step := LOOK
		for j in 4:
			step *= 0.5
			if not _is_too_steep(car.settled(_rolled(pose, way * step))):
				pose = _rolled(pose, way * step)
				clear += step
		speed = way * minf(absf(speed), sqrt(2.0 * _EASE_OFF * clear))
		if clear < 0.1:
			_stop_at_slope()
		return


## 按现在的方向盘再开 distance 米，倒车是负数。平地上算，不管高低。
func _rolled(pose: Transform3D, distance: float) -> Transform3D:
	return pose.rotated_local(Vector3.UP, -distance / _WHEELBASE * tan(deg_to_rad(_steer))).translated_local(Vector3.FORWARD * distance)


func tick(delta: float) -> void:
	_bump_left -= delta
	_gate_left -= delta
	_told_left -= delta
	if is_auto():
		var wanted := _follow_route(delta)
		if not is_auto():
			return
		speed = move_toward(speed, wanted, (_PULL if wanted > speed else _BRAKE) * 0.6 * delta)
	else:
		_steer_by_hand(delta)
	if not car.tow.is_hitched() or speed > 0.0:
		_ease_off()

	var before := car.position
	var steps := maxi(1, ceili(absf(speed) * delta / 0.3))
	for i in steps:
		if not _advance(delta / steps):
			break
	var moved := before.distance_to(car.position)
	travelled += moved
	if moved > 0.0 and not state.burn_fuel(moved):
		speed = minf(speed, _EMPTY_SPEED)
	battle.run_over(speed)
	if _backed > 0 and travelled - _backed_at > 40.0:
		_backed = 0
	var pushing := is_auto() or hud.is_held("gas") or hud.is_held("brake")
	_stuck = _stuck + delta if pushing and moved < delta * 0.4 else 0.0
	if is_auto():
		if _stuck > 1.0:
			# 车头顶着墙，先倒一段再走，试过几次都不行才停下。
			_stuck = 0.0
			_back_left = 0.0 if _back_left > 0.0 else _BACK_SECONDS
			_backed += 1
			_backed_at = travelled
			# 挂着车厢只能顺着原路退，再试也是一样。
			if _backed > (1 if car.tow.is_hitched() else _BACK_TRIES):
				_backed = 0
				stranded.emit()


func _steer_by_hand(delta: float) -> void:
	var gas := hud.is_held("gas") or Input.is_physical_key_pressed(KEY_W)
	var brake := hud.is_held("brake") or Input.is_physical_key_pressed(KEY_S)
	if brake:
		speed = move_toward(speed, 0.0 if speed > 0.1 else -_REVERSE, (_BRAKE if speed > 0.1 else _PULL) * delta)
	elif gas:
		speed = move_toward(speed, top_speed(), (_PULL if speed >= 0.0 else _BRAKE) * delta)
	else:
		speed = move_toward(speed, 0.0, _ROLL * delta)
	# 越快方向越稳。
	var limit := _STEER * (1.0 - 0.5 * clampf(speed / Catalog.TOP_SPEED, 0.0, 1.0))
	_steer = move_toward(_steer, controls.get_move().x * limit, _STEER_SPEED * delta)


## 返回还能不能往前走。
func _advance(delta: float) -> bool:
	if absf(speed) < 0.01:
		return true
	if speed < 0.0 and car.tow.is_hitched():
		return _back_up(-speed * delta)
	var here := Footing.flat(car.transform)
	var next := _rolled(here, speed * delta)
	# 前面那一格还没摆好，等一下再开进去。
	if not world.is_loaded(WorldMap.index_at(next.translated_local(Vector3.FORWARD * signf(speed) * 5.0).origin)):
		speed *= 0.5
		return false
	if _is_too_steep(car.settled(next)):
		_stop_at_slope()
		return false
	if _fits(next):
		_put_car(next)
		return true
	# 蹭着墙时顺着滑过去，正面撞上才停。
	var move := next.origin - here.origin
	for slide: Transform3D in [Transform3D(next.basis, here.origin), here.translated(Vector3(move.x, 0, 0)), here.translated(Vector3(0, 0, move.z))]:
		if not slide.origin.is_equal_approx(here.origin) and not _is_too_steep(car.settled(slide)) and _fits(slide):
			_put_car(slide)
			speed *= 1.0 - minf(1.0, delta * 3.0)
			return true
	_bump()
	return false


## 车挪到新位置，后面的车厢跟过来，压着的东西都碾掉。
func _put_car(pose: Transform3D) -> void:
	car.put(pose)
	if speed > 0.0:
		car.tow.follow()
	else:
		car.tow.back_free()
	_roll_over()


func _roll_over() -> void:
	for block: Array in car.solids():
		for id in world.soft_spots_under(block[0], block[1]):
			_smash(id)
	for i in car.tow.bodies.size() if car.tow.is_hitched() else 0:
		for hit: Array in car.tow.blocks_at(i, car.tow.bodies[i].transform):
			var id := world.spot_of_shape(hit[0], hit[1])
			if id >= 0:
				_smash(id)


## 挂着车厢倒车：方向盘不管用，顺着开过来的路退回去。退到没走过的地方要看会不会撞墙。
func _back_up(distance: float) -> bool:
	var pose: Variant = car.tow.retrace(distance)
	if pose == null:
		speed = 0.0
		if _bump_left <= 0.0:
			_bump_left = 0.5
			Sounds.play("car_hit", -8.0)
		return false
	car.put(pose)
	car.tow.arrange()
	_roll_over()
	return true


## 开到上不去的地方：停住，不算撞，不掉血。
func _stop_at_slope() -> void:
	speed = 0.0
	if _told_left > 0.0:
		return
	_told_left = 6.0
	hud.show_toast("坡太陡，车上不去")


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


## 车放在这里会碰到哪些东西。脚下的地不算，见 _is_too_steep。
func _touching(pose: Transform3D) -> Array[Dictionary]:
	var box := car.outline_box()
	_shape.size = Vector3(box.size.x - 0.1, 0.9, box.size.z - 0.1)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.exclude = car.rids()
	query.transform = car.settled(pose).translated_local(Vector3(0, 0.75, box.get_center().z))
	return get_world_3d().direct_space_state.intersect_shape(query, 24).filter(func(hit: Dictionary) -> bool:
		return world.spot_of_shape(hit["collider"], hit["shape"]) != World.GROUND)


## 有没有墙、路障、报废车这些撞不开的。只看不撞。
func _is_blocked(pose: Transform3D) -> bool:
	return _touching(pose).any(func(hit: Dictionary) -> bool:
		var id := world.spot_of_shape(hit["collider"], hit["shape"])
		return id < 0 or world.spot(id).prop in Props.ROOTED or world.spot(id).prop in Props.HEAVY and not _has_ram())


## 车放在这里会不会撞上东西。撞得开的顺手撞开。
func _fits(pose: Transform3D) -> bool:
	var smashed: Array[int] = []
	for hit in _touching(pose):
		var id := world.spot_of_shape(hit["collider"], hit["shape"])
		if id < 0 or not _can_smash(world.spot(id).prop):
			return false
		smashed.append(id)
	for id in smashed:
		_smash(id)
	return true


func _can_smash(prop: String) -> bool:
	if prop == "camp_gate" and not _has_ram() and absf(speed) > _GATE_SPEED:
		# 没装防撞刺，要多撞几下。
		if _gate_left <= 0.0:
			_gate_left = 0.8
			_gate_hits += 1
			battle.hurt_car(Raiders.GATE_HURT)
			battle.noise(car.position, 30.0)
		if _gate_hits >= Raiders.GATE_HITS:
			_gate_hits = 0
			return true
		return false
	if prop in Props.ROOTED:
		return false
	if prop in Props.HEAVY:
		return _has_ram() and absf(speed) > _RAM_SPEED
	# 顶住小东西不动了，慢慢也能碾过去，免得一起步就被车边的油桶卡死。
	return absf(speed) > _SMASH_SPEED or _stuck > _CRUSH_SECONDS


func _has_ram() -> bool:
	return "ram" in state.build.mounted.values()


func _smash(id: int) -> void:
	if not world.has_spot(id):
		return
	var spot := world.spot(id)
	world.remove_spot(id)
	if spot.hidden != "":
		state.build.gain_found(spot.hidden)
	speed *= 0.6 if spot.prop in Props.HEAVY else 0.9
	_shake = maxf(_shake, 0.3)
	battle.noise(spot.position, Props.ALL[spot.prop]["noise"])
	for part: Array in Props.ALL[spot.prop]["parts"].slice(0, 5):
		effects.burst(spot.position + Vector3.UP * 0.6, part[2], 3, 0.14)
	Sounds.play("break", -4.0)
	Sounds.buzz(30)
	picked.emit(spot.prop, spot.position + Vector3.UP * 0.6)


# ---- 镜头 ----

## 镜头在车后面时每帧调用。
func tick_view(delta: float) -> void:
	var look := controls.take_look()
	if look.length_squared() > 0.0:
		_look_left = 1.5
		_look -= look
		_look.y = clampf(_look.y, -40.0, 14.0)
	else:
		_look_left -= delta
		if _look_left < 0.0 and absf(speed) > 1.0:
			_look = _look.lerp(Vector2.ZERO, minf(1.0, delta * 3.0))
	_aim_camera(delta)


func heading() -> float:
	return _view_yaw + deg_to_rad(_look.x)


func _aim_camera(delta: float) -> void:
	_view_yaw = lerp_angle(_view_yaw, car.rotation.y, minf(1.0, delta * 4.5))
	_shake = move_toward(_shake, 0.0, delta * 2.0)
	_view_pitch = lerpf(_view_pitch, _pitch(), minf(1.0, delta * 3.0))
	var box := car.outline_box()
	var turn := Basis.from_euler(Vector3(deg_to_rad(-17.0 - minf(9.0, car.tow.length() * 1.2) + _look.y + _view_pitch * 0.7), heading(), 0))
	var center := car.position + Vector3.UP * (box.end.y * 0.75)
	# 后面挂着车厢时退远一点、抬高一点，不然满屏都是车厢屁股。
	var tail := car.tow.length()
	var distance := box.size.z * 0.5 + 5.2 + tail * 0.75 + absf(speed) * 0.09
	var from := center + turn.z * distance
	var query := PhysicsRayQueryParameters3D.create(center, from, 1, car.rids())
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		from = center + turn.z * maxf(2.0, center.distance_to(hit["position"]) - 0.3)
	_camera.transform = Transform3D(turn, from + turn.y * 0.6)
	var jitter := 0.12 * _shake if Comfort.shaking else 0.0
	_camera.h_offset = randf_range(-jitter, jitter)
	_camera.v_offset = randf_range(-jitter, jitter)
