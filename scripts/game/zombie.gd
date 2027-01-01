class_name Zombie
extends Node3D
## 一只丧尸。自己找路、咬人、砸车、放本事；受伤和死亡由 Battle 处理。

const _SIGHT := 9.5
## 白天人坐在车里时，闲逛的离车至少这么远，一开门不会撞个满怀。
const _KEEP_OFF := 8.0
const _GIVE_UP := 28.0
const _ATTACK_SECONDS := 1.0
## 被震开的滑出去以后每秒慢下来多少。
const _SLOWING := 14.0
## 抬手到咬下来有多久，来得及退开。
const _WINDUP := 0.34

var kind: String
var health: float
var alive := true
var max_health: float
## 精英：又大又硬，发红光。
var elite := false
## 夜里尸潮的一员，盯着车不放。
var raider := false
## 出手轻重，精英更狠。
var strength := 1.0
## 发现目标了没有。
var hunting := false
## 多久以前挨过打，血条只在挨打后显示一会儿。
var hurt_left := 0.0
var stunned := 0.0
## 正踩在地刺上，走不快。
var spiked := false
var burning := 0.0
var radius := 0.35
## 一开始待在哪里。
var home := Vector3.ZERO
## 跟着一大群赶路，要走到哪里，路过什么都不看；挨了打才停下。INF 是没有。见 Wayside。
var heading := Vector3.INF
## 闲着时围着这里转，伸手去够。INF 是没有。
var lure := Vector3.INF

var _battle: Battle
var _info: Dictionary
var _model: ActorModel
var _path := PackedVector2Array()
var _next_path := 0.0
var _cooldown := 0.0
var _push := Vector3.ZERO
## 被震开的速度，见 throw_back。
var _toss := Vector3.ZERO
var _wander := Vector3.ZERO
var _wander_left := 0.0
var _groan_left := randf_range(2.0, 14.0)
## 正在摆架势的招式：bite 和 Foes 里的各种本事，空的是没有。
var _windup := ""
var _windup_left := 0.0
var _aim := Vector3.ZERO
var _aims_car := false
## 正在啃第几片护栏，-1 不是护栏。
var _aims_panel := -1
## 正在砸修车铺的门板。
var _aims_door := false
## 正在咬的掠夺者。
var _aims_man: Raider
## 刚被打断过，这段时间里打不断。
var _poise := 0.0
var _skill_left := randf_range(0.5, 3.0)
var _leap := Vector3.ZERO
var _leap_left := 0.0
var _leap_hit := false
## 被变成丧尸的玩家打了以后，会还手一阵子。
var _grudge := 0.0


## tough 是血量倍数。
func _init(battle: Battle, foe_kind: String, tough := 1.0, is_elite := false) -> void:
	_battle = battle
	kind = foe_kind
	_info = Foes.info(kind)
	elite = is_elite
	health = _info["health"] * tough * (Foes.ELITE["health"] if elite else 1.0)
	max_health = health
	strength = Foes.ELITE["damage"] if elite else 1.0
	_model = ActorModel.new(kind if ActorModel.LOOKS.has(kind) else _info["look"])
	_model.pose = ActorModel.Pose.REACH
	add_child(_model)
	var size: float = _info["scale"] * (Foes.ELITE["scale"] if elite else 1.0)
	scale = Vector3.ONE * size
	radius *= size
	if elite:
		_model.set_aura(Color(1.0, 0.14, 0.05, 0.6))


func chest() -> Vector3:
	return position + Vector3.UP * 0.85 * scale.y


func alert() -> void:
	hunting = true
	heading = Vector3.INF


func is_marching() -> bool:
	return heading != Vector3.INF


## 跟着大群往前走，不看人也不看车。
func _march(delta: float) -> void:
	hunting = false
	var left := _flat(heading)
	if left > 0.6:
		_walk_to(heading, left, delta)


func tick(delta: float) -> void:
	if not alive:
		return
	if burning > 0.0:
		burning -= delta
		_battle.damage(self, 9.0 * delta, Vector3.ZERO, true)
		if not alive:
			return
	_cooldown -= delta
	_skill_left -= delta
	hurt_left -= delta
	_grudge -= delta
	_poise -= delta
	_push = _push.move_toward(Vector3.ZERO, delta * 14.0)
	var before := position
	if _push.length_squared() > 0.01:
		_step(_push * delta)
	if _toss != Vector3.ZERO:
		var slower := _toss.move_toward(Vector3.ZERO, delta * _SLOWING)
		_step((_toss + slower) * 0.5 * delta)
		_toss = slower
	if stunned > 0.0:
		stunned -= delta
		_land()
		_model.animate(delta, 0.0)
		return
	if is_marching():
		_march(delta)
	else:
		_think(delta)
	_model.animate(delta, minf((position - before).length() / maxf(delta, 0.001), 4.0))


## 只闲逛，见了什么都不理。走到车跟前就掉头。
func amble(delta: float) -> void:
	hunting = false
	_windup = ""
	if _leap_left > 0.0:
		_leap_left = 0.0
		_model.position.y = 0.0
	hurt_left -= delta
	stunned = maxf(0.0, stunned - delta)
	var before := position
	if stunned <= 0.0 and is_marching():
		_march(delta)
	elif stunned <= 0.0:
		if _battle.car.distance_to(position) < _KEEP_OFF:
			_wander = ((position - _battle.car.nearest_point(position)) * Vector3(1, 0, 1)).normalized()
			_wander_left = 2.0
		_stroll(delta)
	_model.animate(delta, minf((position - before).length() / maxf(delta, 0.001), 4.0))


func _think(delta: float) -> void:
	if _windup != "":
		_wind_up(delta)
		return
	if _leap_left > 0.0:
		_fly(delta)
		return
	var night := _battle.is_night()
	var player := _battle.player.position
	var gap := _flat(player)
	var car_gap := _battle.car.distance_to(position)
	var sight := _SIGHT * (1.5 if night else 1.0)
	# 站在升降架上的人够不着，只能去啃车和护栏。
	var high := _battle.player.is_high()
	var outside := _battle.player.is_outside() and not _battle.driving and not high
	var raids_car := raider and _battle.raids_car()
	# 人变成丧尸以后别的都当是同类，只有巢穴里的照咬。
	var sees_player: bool = outside and (hunting or not _battle.screened.is_valid() or not _battle.screened.call(position)) and (not _battle.state.is_zombie or _grudge > 0.0 or Foes.NESTERS.has(kind)) \
		and gap < (60.0 if raider and not raids_car else (_GIVE_UP if hunting else sight * _battle.sight_share))
	# 开着车经过，或者夜里人躲在车里，附近的丧尸会朝车扑过来。
	var sees_car := raids_car or not outside and (_battle.driving or night or high) and not _battle.state.is_zombie \
		and not _battle.hush and car_gap < (_GIVE_UP if hunting else sight + 4.0)
	var man := _battle.raider_near(position, sight)
	if man != null and (not sees_player or _flat(man.position) < gap):
		hunting = true
		if _flat(man.position) > _reach(false) + 0.1:
			_walk_to(man.position, _flat(man.position), delta)
		else:
			_face(man.position, delta)
			if _cooldown <= 0.0:
				_start_windup("bite", man.position, false, _WINDUP)
				_aims_man = man
		return
	if not sees_player and not sees_car:
		# 人和车都够不着，就去追在外面砍树的伙伴。
		var mate: Vector3 = _battle.mate_out.call() if _battle.mate_out.is_valid() else Vector3.INF
		if mate != Vector3.INF and _flat(mate) < _SIGHT and not _battle.camp.separates(position, mate):
			if not hunting:
				_notice()
			if _flat(mate) > radius + 0.6:
				_walk_to(mate, _flat(mate), delta)
			else:
				_face(mate, delta)
			return
		hunting = false
		_stroll(delta)
		return
	if not hunting:
		_notice()
	_groan_left -= delta
	if _groan_left <= 0.0 and minf(gap, car_gap) < 20.0:
		_groan()

	# 尸潮主要冲着车去，人离得近才会咬人。
	var wants_car := sees_car and (not sees_player or raids_car and gap > 5.0)
	var target := _battle.car.nearest_point(position) if wants_car else player
	var distance := _flat(target)
	if not wants_car and _battle.shop.separates(position, target):
		_break_door(delta)
		return
	if _battle.camp.separates(position, target):
		_break_in(target, distance, wants_car, delta)
		return
	if _skill_ready(_battle.player.position if high and _info.get("skill", "") == "spit" else target, distance, wants_car and not high):
		return
	# 隔着墙或大件东西咬不到，得绕过去。
	if distance < _reach(wants_car) and (wants_car or _battle.can_see(chest(), player + Vector3.UP * 0.9)):
		_face(target, delta)
		if _cooldown <= 0.0:
			_start_windup("bite", target, wants_car, _WINDUP)
		return
	_walk_to(target, distance, delta)


## 护栏挡着：附近有口子就钻过去，没有就啃最近的一片。吐酸和尖叫隔着护栏照用。
func _break_in(target: Vector3, distance: float, wants_car: bool, delta: float) -> void:
	var camp := _battle.camp
	var skill: String = _info.get("skill", "")
	if skill in ["spit", "scream"] and _skill_ready(_battle.player.position if _battle.player.is_high() else target, distance, wants_car and not _battle.player.is_high()):
		return
	var gap: Variant = camp.gap_near(position)
	if gap != null:
		_walk_to(gap, _flat(gap), delta)
		return
	var index := camp.nearest_panel(position)
	if index < 0:
		_walk_to(target, distance, delta)
		return
	var edge := camp.panel_point(index, position)
	var away := _flat(edge)
	if skill in ["slam", "burst"] and _skill_ready(edge, away, true):
		return
	if away < _reach(true) + 0.1:
		_face(edge, delta)
		if _cooldown <= 0.0:
			_start_windup("bite", edge, true, _WINDUP)
			_aims_panel = index
		return
	# 走到护栏跟前，不往护栏里面找路。
	_walk_to(edge + (position - edge).normalized() * 0.6, away, delta)


## 人躲在修车铺里：走到门口砸门板。
func _break_door(delta: float) -> void:
	var door := Shop.at("door")
	var step := Shop.doorstep()
	if Shop.is_inside(position):
		step = door + (door - step)
	var away := _flat(door)
	if away < _reach(false) + 0.35:
		_face(door, delta)
		if _cooldown <= 0.0:
			_start_windup("bite", door, false, _WINDUP)
			_aims_door = true
		return
	_walk_to(step, _flat(step), delta)


func _flat(at: Vector3) -> float:
	return Vector2(at.x - position.x, at.z - position.z).length()


func _reach(car: bool) -> float:
	return radius + (0.55 if car else 0.75)


## 刚发现目标。狼会把同伴都叫上。
func _notice() -> void:
	hunting = true
	_groan()
	if _info.get("pack", false):
		_battle.call_pack(self)


# ---- 出手：先摆架势，躲得开 ----

func _start_windup(move: String, target: Vector3, at_car: bool, seconds: float) -> void:
	_windup = move
	_windup_left = seconds
	_aim = target
	_aims_car = at_car
	_aims_panel = -1
	_aims_door = false
	_aims_man = null
	_cooldown = _ATTACK_SECONDS + seconds
	_model.swing(seconds / Battle.HIT_AT, move)


## 有本事的先用本事。返回是不是正在用。
func _skill_ready(target: Vector3, distance: float, at_car: bool) -> bool:
	if _skill_left > 0.0 or stunned > 0.0:
		return false
	match _info.get("skill", ""):
		"leap":
			if distance > 2.2 and distance < 5.5 and _battle.can_see(chest(), target + Vector3.UP * 0.9):
				_skill_left = 5.0
				_start_windup("leap", target, at_car, 0.40)
				return true
		"spit":
			if distance > 3.0 and distance < 10.0 and _battle.can_see(chest(), target + Vector3.UP * 0.9):
				_skill_left = 3.6
				_start_windup("spit", target, at_car, 0.55)
				return true
		"scream":
			if distance < 12.0:
				_skill_left = 13.0
				_start_windup("scream", target, at_car, 0.70)
				return true
		"slam":
			if distance < 2.4 + radius:
				_skill_left = 5.5
				_start_windup("slam", target, at_car, 0.75)
				return true
		"burst":
			if distance < 1.4 + radius:
				_skill_left = 9.0
				_start_windup("burst", target, at_car, 0.70)
				return true
	return false


func _wind_up(delta: float) -> void:
	_face(_aim, delta)
	# 准备放大招时一闪一闪，提醒快躲。
	if _windup != "bite" and fmod(_windup_left, 0.16) < delta:
		_model.flash(Color(1.0, 0.45, 0.1))
	_windup_left -= delta
	if _windup_left > 0.0:
		return
	var move := _windup
	_windup = ""
	match move:
		"bite":
			_bite()
		"leap":
			_leap_left = 0.45
			_leap_hit = false
			_leap = (_aim - position) * Vector3(1, 0, 1)
			_leap = _leap.normalized() * minf(_leap.length() + 0.6, 5.5) / _leap_left
		"spit":
			_battle.spit(self, _battle.player.position if not _aims_car else _aim, damage())
		"scream":
			Sounds.play_at("snarl1", chest(), 6.0, 0.05)
			_battle.scream(self)
		"slam":
			_battle.slam(self, damage() * 1.2)
		"burst":
			_battle.damage(self, 99999.0, Vector3.ZERO, true)


func _bite() -> void:
	if _aims_man != null:
		if is_instance_valid(_aims_man) and _aims_man.alive and _flat(_aims_man.position) < _reach(false) + 0.35:
			_battle.brawling = true
			_battle.damage(_aims_man, damage(), _aims_man.position - position)
			_battle.brawling = false
	elif _aims_panel >= 0:
		_battle.fence_bitten(self, _aims_panel, damage())
	elif _aims_door:
		_battle.door_bitten(self, damage())
	elif _aims_car:
		if _battle.car.distance_to(position) < _reach(true) + 0.3:
			_battle.car_bitten(self, damage())
	elif _battle.player.is_outside() and not _battle.player.is_high() and _flat(_battle.player.position) < _reach(false) + 0.35:
		_battle.player_bitten(self, damage(), _info["bite"])


## 扑在半空。
func _fly(delta: float) -> void:
	_leap_left -= delta
	_step(_leap * delta)
	_model.position.y = sin(clampf(1.0 - _leap_left / 0.45, 0.0, 1.0) * PI) * 0.7
	if not _leap_hit:
		if _aims_car and _battle.car.distance_to(position) < _reach(true):
			_leap_hit = true
			_battle.car_bitten(self, damage())
		elif not _aims_car and _battle.player.is_outside() and _flat(_battle.player.position) < radius + 0.6:
			_leap_hit = true
			_battle.player_bitten(self, damage(), _info["bite"])
	if _leap_left <= 0.0:
		_land()


## 落地，手上的招式也断了。
func _land() -> void:
	_windup = ""
	_leap_left = 0.0
	_model.position.y = 0.0


func damage() -> float:
	return _info["damage"] * strength * (Foes.NIGHT["damage"] if _battle.is_night() else 1.0)


func speed() -> float:
	if is_marching():
		return Roadside.HERD_PACE
	return _info["speed"] * (Foes.NIGHT["speed"] if _battle.is_night() else 1.0) * (0.5 if spiked else 1.0)


## 身上的护甲挡掉一部分，最多六成。
func armored(amount: float) -> float:
	return maxf(amount * 0.4, amount - float(_info.get("armor", 0.0)))


func provoke() -> void:
	_grudge = 8.0
	hunting = true


## 被电麻、砸晕。
func daze(seconds: float) -> void:
	stunned = maxf(stunned, seconds)


## 挨了一下，实际掉多少血。push 是从哪边打来的，pierce 无视护甲，mine 是玩家亲手打的。
func take(amount: float, _push_from: Vector3, pierce: bool, _mine: bool) -> float:
	if is_marching():
		alert()
	return amount if pierce else armored(amount)


## 打退。power 是冲量，胖的不容易动。
func shove(direction: Vector3, power: float) -> void:
	if power < 0.05:
		return
	# 站稳了以后打不断抬手，也推不远，不能一直把它顶在外面。
	var steady := _poise > 0.0
	_push = Vector3(direction.x, 0, direction.z).normalized() * power * float(_info["push"]) * (0.3 if steady else 1.0)
	_model.knock(_push)
	# 打得够重能打退一次，还能打断抬手；大块头一直打不断。
	if _push.length() > 2.0 and not steady:
		if _windup == "bite":
			_windup = ""
			_cooldown = maxf(_cooldown, 0.5)
		_poise = Foes.POISE_NIGHT if _battle.is_night() else Foes.POISE_DAY


## 被震开：直直退出去 meters 米，再晕着站一会儿，手上的招式也断了。
func throw_back(way: Vector3, meters: float, seconds: float) -> void:
	_land()
	_toss = Vector3(way.x, 0, way.z).normalized() * sqrt(2.0 * _SLOWING * meters)
	_model.knock(_toss)
	daze(seconds)


func flash(color: Color) -> void:
	_model.flash(color)
	_model.flinch()


func die() -> void:
	alive = false
	_land()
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
	direction = (direction + _apart(direction)).limit_length(1.0)
	_step(direction * speed() * delta)
	_face(position + direction, delta)


## 挤着别人时往旁边让多少。
func _apart(_way: Vector3) -> Vector3:
	return _battle.spacing(self)


func _stroll(delta: float) -> void:
	if lure != Vector3.INF:
		_paw(delta)
		return
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander_left = randf_range(1.5, 5.0)
		_wander = Vector3.ZERO if randf() < 0.5 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	if _wander != Vector3.ZERO:
		_step(_wander * 0.5 * delta)
		_face(position + _wander, delta)


## 够不着的东西就在上面：围过去，隔一会儿伸手抓一把。
func _paw(delta: float) -> void:
	var left := _flat(lure)
	if left > 2.4 or _battle.world.grid.is_free(position + (lure - position).normalized() * WalkGrid.CELL) and left > 1.2:
		_walk_to(lure, left, delta)
		return
	_face(lure, delta)
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander_left = randf_range(1.4, 4.0)
		_model.swing(0.9)


## 走一步，撞到东西就贴着滑过去。
func _step(offset: Vector3) -> void:
	var grid := _battle.world.grid
	if not grid.is_free(position):
		# 卡在障碍里时直接走出来。
		position += (grid.way_out(position) - position).normalized() * offset.length()
		position.y = _battle.world.height(position)
		return
	if grid.is_free(position + offset):
		position += offset
	elif grid.is_free(position + Vector3(offset.x, 0, 0)):
		position.x += offset.x
	elif grid.is_free(position + Vector3(0, 0, offset.z)):
		position.z += offset.z
	position.y = _battle.world.height(position)


func _face(target: Vector3, delta: float) -> void:
	var facing := atan2(position.x - target.x, position.z - target.z)
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, 7.0 * delta))


func _groan() -> void:
	_groan_left = randf_range(6.0, 16.0)
	Sounds.play_at("growl%d" % randi_range(1, 4), chest(), -2.0, 0.2)
