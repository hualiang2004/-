class_name Zombie
extends Node3D
## 一只丧尸。自己找路、咬人、砸车；受伤和死亡由 Battle 处理。

const _SIGHT := 9.5
const _GIVE_UP := 28.0
const _ATTACK_SECONDS := 1.25

var kind: String
var health: float
var alive := true
## 被惊动了才会追；守夜时一直是 true。
var hunting := false
var stunned := 0.0
var burning := 0.0
var radius := 0.35
## 一开始待在哪里。
var home := Vector3.ZERO

var _battle: Battle
var _info: Dictionary
var _model: ActorModel
var _path := PackedVector2Array()
var _next_path := 0.0
var _cooldown := 0.0
var _push := Vector3.ZERO
var _wander := Vector3.ZERO
var _wander_left := 0.0
var _groan_left := randf_range(2.0, 14.0)
## 被变成丧尸的玩家打了以后，会还手一阵子。
var _grudge := 0.0


func _init(battle: Battle, foe_kind: String) -> void:
	_battle = battle
	kind = foe_kind
	_info = Foes.ALL[kind]
	health = _info["health"]
	_model = ActorModel.new(kind)
	_model.pose = ActorModel.Pose.REACH
	add_child(_model)
	scale = Vector3.ONE * _info["scale"]
	radius *= _info["scale"]


func chest() -> Vector3:
	return position + Vector3.UP * 0.85 * scale.y


func alert() -> void:
	hunting = true


func tick(delta: float) -> void:
	if not alive:
		return
	if burning > 0.0:
		burning -= delta
		_battle.damage(self, 9.0 * delta, Vector3.ZERO, true)
		if not alive:
			return
	_cooldown -= delta
	_grudge -= delta
	_push = _push.move_toward(Vector3.ZERO, delta * 14.0)
	var before := position
	if _push.length_squared() > 0.01:
		_step(_push * delta)
	if stunned > 0.0:
		stunned -= delta
		_model.animate(delta, 0.0)
		return
	_think(delta)
	var speed := (position - before).length() / maxf(delta, 0.001)
	_model.animate(delta, minf(speed, 4.0))


func _think(delta: float) -> void:
	var player := _battle.player.position
	var gap := Vector2(player.x - position.x, player.z - position.z).length()
	# 开着车经过时，附近的丧尸会朝车扑过来。
	var chases_car := _battle.driving and not _battle.state.is_zombie and _battle.car.distance_to(position) < _SIGHT + 4.0
	var ignores_player := not chases_car and (_battle.state.is_zombie and _grudge <= 0.0 or not _battle.player.is_outside())
	if _battle.driving:
		player = _battle.car.position
		gap = _battle.car.distance_to(position)
	if not _battle.is_night():
		if not hunting:
			if not ignores_player and gap < _SIGHT:
				hunting = true
				_groan()
			else:
				_stroll(delta)
				return
		elif gap > _GIVE_UP or ignores_player:
			hunting = false
			return
	_groan_left -= delta
	if _groan_left <= 0.0 and gap < 20.0:
		_groan()

	# 守夜时主要冲着车去，人离得近才会咬人。
	var wants_car := _battle.driving or _battle.is_night() and (ignores_player or gap > 5.0)
	var target := _battle.car.nearest_point(position) if wants_car else player
	var distance := Vector2(target.x - position.x, target.z - position.z).length()
	var reach := radius + (0.55 if wants_car else 0.75)
	# 隔着墙或大件东西咬不到，得绕过去。
	if distance < reach and (wants_car or _battle.can_see(chest(), player + Vector3.UP * 0.9)):
		_face(target, delta)
		if _cooldown <= 0.0:
			_cooldown = _ATTACK_SECONDS
			_model.swing(0.5)
			if wants_car:
				_battle.car_bitten(self, _info["damage"])
			else:
				_battle.player_bitten(self, _info["damage"], _info["bite"])
		return
	_walk_to(target, distance, delta)


func provoke() -> void:
	_grudge = 8.0
	hunting = true


## 打退。power 是冲量，胖的不容易动。
func shove(direction: Vector3, power: float) -> void:
	_push = Vector3(direction.x, 0, direction.z).normalized() * power * float(_info["push"])
	_cooldown = maxf(_cooldown, 0.35)


func flash(color: Color) -> void:
	_model.flash(color)


func die() -> void:
	alive = false
	_model.fall_down()
	var tween := create_tween()
	tween.tween_interval(2.8)
	tween.tween_callback(queue_free)


func _walk_to(target: Vector3, distance: float, delta: float) -> void:
	_next_path -= delta
	if _next_path <= 0.0:
		_next_path = randf_range(0.5, 0.9) + distance * 0.02
		_path = _battle.world.grid.path(position, target)
		if _path.size() > 1:
			_path.remove_at(0)
	var goal := Vector2(target.x, target.z)
	if not _path.is_empty():
		goal = _path[0]
		if goal.distance_to(Vector2(position.x, position.z)) < 0.4:
			_path.remove_at(0)
	var direction := Vector3(goal.x - position.x, 0, goal.y - position.z).normalized()
	direction = (direction + _battle.spacing(self)).limit_length(1.0)
	_step(direction * float(_info["speed"]) * delta)
	_face(position + direction, delta)


func _stroll(delta: float) -> void:
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander_left = randf_range(1.5, 5.0)
		_wander = Vector3.ZERO if randf() < 0.5 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	if _wander != Vector3.ZERO:
		_step(_wander * 0.5 * delta)
		_face(position + _wander, delta)


## 走一步，撞到东西就贴着滑过去。
func _step(offset: Vector3) -> void:
	var grid := _battle.world.grid
	if not grid.is_free(position):
		# 卡在障碍里时直接走出来。
		position += (grid.way_out(position) - position).normalized() * offset.length()
		return
	if grid.is_free(position + offset):
		position += offset
	elif grid.is_free(position + Vector3(offset.x, 0, 0)):
		position.x += offset.x
	elif grid.is_free(position + Vector3(0, 0, offset.z)):
		position.z += offset.z


func _face(target: Vector3, delta: float) -> void:
	var facing := atan2(position.x - target.x, position.z - target.z)
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, 7.0 * delta))


func _groan() -> void:
	_groan_left = randf_range(6.0, 16.0)
	Sounds.play("groan1" if randf() < 0.5 else "groan2", -10.0, 0.2)
