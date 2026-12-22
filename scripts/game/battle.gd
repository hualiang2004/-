class_name Battle
extends Node3D
## 所有打斗：玩家出手、丧尸、炮塔、队友和守夜的波次。

signal player_down
signal car_destroyed
signal night_won
signal wave_started(index: int, total: int)

const _TURRET_RANGE := 20.0
const _TURRET_SECONDS := 0.24
const _TURRET_DAMAGE := 8.0
## 炮塔打一发用多少弹药。打光以后只能慢慢点射。
const _TURRET_AMMO := 0.2
const _EMPTY_SLOWDOWN := 3.0
const _WAVE_GAP := 5.0
const _SPAWN_DISTANCE := 27.0
const _MAX_ACTIVE := 26

@export var player: Player
@export var car: Car
@export var world: World
@export var effects: Effects

var state: GameState
## 玩家正在开车，丧尸会朝车跑过来。
var driving := false
var foes: Array[Zombie] = []

var _waves: Array[int] = []
var _wave := -1
var _boss_last := false
var _night := false
var _to_spawn: Array[String] = []
var _spawn_left := 0.0
var _gap_left := 0.0
var _attack_left := 0.0
var _ammo_debt := 0.0
var _turret_left: Dictionary[String, float] = {}
var _mate: ActorModel
var _mate_left := 0.0


func is_night() -> bool:
	return _night


# ---- 场面 ----

func clear() -> void:
	for foe in foes:
		foe.queue_free()
	foes.clear()
	_to_spawn.clear()
	_waves.clear()
	_wave = -1
	_night = false
	effects.clear()
	if _mate != null:
		_mate.queue_free()
		_mate = null


## 白天在区域里游荡的丧尸。打掉的不会马上回来，离开或过夜以后才换一批。
func populate(plan: ZonePlan) -> void:
	clear()
	for foe in plan.foes:
		_spawn(foe.kind, foe.position)


## 上车以后丧尸不再追，走开一些，免得一下车就被围住。
func calm() -> void:
	for foe in foes:
		foe.hunting = false
		if car.distance_to(foe.position) < 12.0:
			foe.position = foe.home
	foes = foes.filter(func(foe: Zombie) -> bool:
		if car.distance_to(foe.position) >= 8.0:
			return true
		foe.queue_free()
		return false)


## 车撞上丧尸：越快越狠。返回撞倒几只。
func run_over(speed: float) -> int:
	var killed := 0
	for foe in foes:
		if not foe.alive or not car.covers(foe.position, foe.radius):
			continue
		var side := foe.position - car.position
		if absf(speed) > 3.0:
			damage(foe, absf(speed) * 14.0 + state.build.thorns(), side.normalized() * 6.0)
			Sounds.play("hit", -2.0)
			effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 5)
			killed += int(not foe.alive)
			if not "ram" in state.build.mounted.values():
				hurt_car(1.0)
		# 没撞死的推到车外面。
		foe.position = car.push_out(foe.position, foe.radius)
	return killed


## 白天车不会彻底坏掉，只有守夜才会输。
func hurt_car(amount: float) -> void:
	state.car_health -= amount
	if state.car_health > 0.0:
		return
	if _night:
		state.car_health = 0.0
		car_destroyed.emit()
	else:
		state.car_health = 1.0


func start_night() -> void:
	clear()
	_night = true
	_waves = state.night_waves()
	_boss_last = state.flags.has("synth") and not state.flags.has("vaccine")
	_wave = -1
	_gap_left = 3.0
	if state.flags.has("can_joined"):
		_mate = ActorModel.new("can")
		_mate.pose = ActorModel.Pose.AIM
		add_child(_mate)
		_mate.position = car.to_global(Vector3(-car.half_width() - 1.2, 0, 1.0))
		var gun := Weapon.new()
		gun.add("nailer", -1, Transform3D.IDENTITY)
		gun.add("pipe", 0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE), Vector3(0, 0.03, 0.24)))
		_mate.hold(gun)


func waves_left() -> String:
	return "第 %d / %d 波，还剩 %d 只" % [_wave + 1, _waves.size(), foes.size() + _to_spawn.size()]


## 声响把附近的丧尸引过来。
func noise(at: Vector3, distance: float) -> void:
	if state.is_zombie:
		return
	for foe in foes:
		if foe.position.distance_to(at) < distance:
			foe.alert()


func hunting_count() -> int:
	return foes.filter(func(foe: Zombie) -> bool: return foe.hunting).size()


func tick(delta: float) -> void:
	_attack_left -= delta
	for foe in foes.duplicate():
		if foe.alive:
			foe.tick(delta)
	_run_turrets(delta)
	_run_mate(delta)
	if _night:
		_run_waves(delta)


## 让挤在一起的丧尸散开。
func spacing(self_foe: Zombie) -> Vector3:
	var push := Vector3.ZERO
	for other in foes:
		if other == self_foe:
			continue
		var away := self_foe.position - other.position
		var room := self_foe.radius + other.radius + 0.1
		if absf(away.x) < room and absf(away.z) < room:
			var distance := maxf(away.length(), 0.05)
			if distance < room:
				push += away / distance * (room - distance) * 2.0
	return push


# ---- 玩家 ----

## 按住攻击键时每帧调用。有枪有弹药、目标够远就开枪，贴脸就砸。
func player_attack() -> void:
	if _attack_left > 0.0 or not player.is_outside():
		return
	var weapon := state.weapon()
	var gun := weapon.is_gun() and not state.is_zombie and state.supplies["ammo"] > 0
	var close := nearest(player.position, weapon.reach() + 0.4, false)
	if gun and close == null:
		var target := nearest(player.position, weapon.fire_range(), true)
		if target != null:
			_attack_left = weapon.fire_seconds()
			player.face(target.position)
			_shoot(weapon, player.model.hand, target, player.position + Vector3.UP * 0.95, 1.0)
			_spend_ammo(weapon.ammo_per_shot())
			noise(player.position, 24.0)
			return
	_attack_left = state.swing_seconds()
	player.swing(_attack_left)
	Sounds.play("swing", -6.0)
	var target := close if close != null else nearest(player.position, weapon.reach() + 1.4, false)
	if target != null:
		player.face(target.position)
	# 等手挥下来再算打中。
	get_tree().create_timer(minf(_attack_left * 0.45, 0.32), false).timeout.connect(_land_swing)


## 枪能不能打到东西，用来决定准星和提示。
func locked_target() -> Zombie:
	var weapon := state.weapon()
	if state.is_zombie or not weapon.is_gun() or state.supplies["ammo"] <= 0:
		return nearest(player.position, state.weapon().reach() + 1.4, false)
	return nearest(player.position, weapon.fire_range(), true)


func nearest(from: Vector3, distance: float, need_sight: bool) -> Zombie:
	var best: Zombie = null
	var best_distance := distance
	for foe in foes:
		if not foe.alive:
			continue
		var gap := foe.position.distance_to(from) - foe.radius
		if gap < best_distance and (not need_sight or can_see(from + Vector3.UP * 1.2, foe.chest())):
			best = foe
			best_distance = gap
	return best


func can_see(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func damage(foe: Zombie, amount: float, push: Vector3, quiet := false) -> void:
	if not foe.alive:
		return
	foe.health -= amount
	if not quiet:
		foe.flash(Color.WHITE)
		foe.shove(push, push.length())
		effects.number(foe.chest() + Vector3.UP * 0.7, str(roundi(amount)), Color(1, 0.92, 0.55) if amount < 40 else Color(1, 0.5, 0.2))
	elif randf() < 0.2:
		effects.ember(foe.position + Vector3.UP * 0.5)
	if foe.health <= 0.0:
		_kill(foe)


func player_bitten(foe: Zombie, amount: float, bite: float) -> void:
	state.hurt(amount, bite)
	player.shake(0.5)
	player.model.flash(Color(1, 0.15, 0.1))
	effects.burst(player.position + Vector3.UP, Shapes.RED, 4, 0.07)
	Sounds.play("hurt", -4.0)
	Sounds.buzz(60)
	if state.health <= 0.0:
		player_down.emit()
	elif foe.alive and foe.position.distance_to(player.position) < 0.2:
		foe.shove(foe.position - player.position, 2.0)


func car_bitten(foe: Zombie, amount: float) -> void:
	Sounds.play("car_hit", -6.0)
	effects.burst(car.nearest_point(foe.position) + Vector3.UP * 0.8, Shapes.STEEL, 3, 0.06)
	var thorns := state.build.thorns()
	if thorns > 0.0:
		damage(foe, thorns, foe.position - car.nearest_point(foe.position))
	hurt_car(amount)


func _land_swing() -> void:
	if state == null or not player.is_outside():
		return
	var weapon := state.weapon()
	var amount := state.melee_damage()
	var reach := 1.7 if state.is_zombie else weapon.reach()
	var forward := player.facing()
	var hits := 0
	for foe in foes:
		var offset := foe.position - player.position
		offset.y = 0.0
		var distance := offset.length() - foe.radius
		if distance > reach or distance > 0.5 and forward.dot(offset.normalized()) < 0.25:
			continue
		if not can_see(player.position + Vector3.UP * 1.1, foe.chest()):
			continue
		if state.is_zombie:
			foe.provoke()
		_elements(foe, weapon)
		damage(foe, amount * randf_range(0.9, 1.1), offset.normalized() * (3.0 + weapon.weight() * 0.5))
		effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 5)
		hits += 1
		if hits >= 3:
			break
	if hits > 0:
		Sounds.play("hit", -2.0)
		Sounds.buzz(25)
		player.shake(0.12 + minf(amount, 80.0) * 0.004)
		if weapon.weight() > 3.0:
			Sounds.play("clank", -8.0)


## 电、火、震晕三种附加效果。
func _elements(foe: Zombie, weapon: Weapon) -> void:
	if weapon.shock() > 0.0:
		foe.stunned = maxf(foe.stunned, 0.25 + weapon.shock() * 0.05)
		effects.arc(foe.chest() + Vector3(0.3, 0.5, 0), foe.position)
		Sounds.play("zap", -8.0)
	if weapon.fire() > 0.0:
		foe.burning = maxf(foe.burning, 1.5 + weapon.fire() * 0.25)
	if weapon.stun() > 0.0:
		foe.stunned = maxf(foe.stunned, weapon.stun())


## 每根枪管各打一次。hand 是武器所在的节点，枪口位置跟着它走。
func _shoot(weapon: Weapon, holder: Node3D, target: Zombie, fallback: Vector3, power: float) -> void:
	for muzzle in weapon.muzzles():
		var core := Components.CORES[muzzle.core]
		var from := holder.global_transform * muzzle.pose.origin if holder != null else fallback
		var aim := target.chest()
		match muzzle.core:
			"flame":
				Sounds.play("flame", -6.0)
				effects.flame(from, aim)
				for foe in foes:
					var offset := foe.position - target.position
					if offset.length() < 1.3:
						foe.burning = maxf(foe.burning, 2.0)
						damage(foe, core["damage"] * power, Vector3.ZERO, true)
			"shock":
				Sounds.play("zap", -4.0)
				var chained := 0
				var before := from
				for foe in _by_distance(target.position):
					if chained >= 3 or foe.position.distance_to(target.position) > 4.5:
						break
					effects.arc(before, foe.chest())
					before = foe.chest()
					foe.stunned = maxf(foe.stunned, 0.8)
					damage(foe, core["damage"] * power * (1.0 - chained * 0.25), Vector3.ZERO)
					chained += 1
			_:
				Sounds.play("shotgun" if muzzle.core == "shotgun" else "nail", -5.0)
				var shots: int = core["shots"]
				var dealt: Dictionary[Zombie, float] = {}
				for i in shots:
					var spread: float = core["spread"]
					var direction := (aim - from).normalized() \
						.rotated(Vector3.UP, deg_to_rad(randf_range(-spread, spread)))
					var foe := _hit_by_ray(from, direction, weapon.fire_range() if holder != null else 24.0)
					var end := foe.chest() if foe != null else from + direction * 14.0
					effects.tracer(from, end, Shapes.WARM_GLOW, 0.03)
					if foe != null:
						dealt[foe] = dealt.get(foe, 0.0) + float(core["damage"]) * power
				for foe in dealt:
					if weapon.fire() > 0.0:
						foe.burning = maxf(foe.burning, 1.5)
					damage(foe, dealt[foe], (foe.position - from).normalized() * (4.0 if shots > 1 else 1.2))
	player.shake(0.06)


## 子弹沿途第一个碰到的丧尸。
func _hit_by_ray(from: Vector3, direction: Vector3, distance: float) -> Zombie:
	var flat := Vector2(direction.x, direction.z).normalized()
	var best: Zombie = null
	var best_along := distance
	for foe in foes:
		if not foe.alive:
			continue
		var offset := Vector2(foe.position.x - from.x, foe.position.z - from.z)
		var along := offset.dot(flat)
		if along > 0.0 and along < best_along and absf(offset.cross(flat)) < foe.radius + 0.1:
			best = foe
			best_along = along
	return best


func _by_distance(at: Vector3) -> Array[Zombie]:
	var sorted: Array[Zombie] = foes.filter(func(foe: Zombie) -> bool: return foe.alive)
	sorted.sort_custom(func(a: Zombie, b: Zombie) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return sorted


func _spend_ammo(amount: float) -> void:
	_ammo_debt += amount
	var whole := floori(_ammo_debt)
	_ammo_debt -= whole
	state.supplies["ammo"] = maxi(0, state.supplies["ammo"] - whole)


func _kill(foe: Zombie) -> void:
	foe.die()
	# 马上从名单里去掉：倒下的模型过一会儿会被释放，留在名单里会让游戏崩溃。
	# 换一个新数组，不影响正在遍历旧数组的地方。
	foes = foes.filter(func(other: Zombie) -> bool: return other != foe)
	state.kills += 1
	effects.burst(foe.chest(), Shapes.ZOMBIE_SKIN, 9, 0.13)
	# 身上偶尔有能用的东西。
	var luck := randf()
	if luck < 0.22:
		_drop(foe, {"ammo": 4})
	elif luck < 0.30:
		_drop(foe, {"food": 1})
	elif luck < 0.34:
		_drop(foe, {"medkit": 1})


func _drop(foe: Zombie, amounts: Dictionary) -> void:
	state.gain_supplies(amounts)
	effects.number(foe.chest() + Vector3.UP * 1.1, "+" + GameState.describe_supplies(amounts), Color(0.6, 1.0, 0.7))
	Sounds.play("pickup", -10.0)


func _spawn(kind: String, at: Vector3) -> Zombie:
	var foe := Zombie.new(self, kind)
	foe.health *= Foes.toughness(state.nights)
	add_child(foe)
	foe.position = Vector3(at.x, 0, at.z)
	foe.home = foe.position
	foe.rotation.y = randf() * TAU
	foes.append(foe)
	return foe


# ---- 车和队友 ----

func _run_turrets(delta: float) -> void:
	var racked := state.build.placed.any(func(item: CarBuild.Placement) -> bool: return item.id == "ammo")
	var faster := 1.4 if racked else 1.0
	if state.supplies["ammo"] <= 0:
		faster /= _EMPTY_SLOWDOWN
	var thrift := 0.5 if racked else 1.0
	var first := true
	for slot in state.build.slots_with("turret"):
		var custom := state.turret_weapon if first else -1
		first = false
		var turret := car.turret(slot)
		if turret == null:
			continue
		_turret_left[slot] = _turret_left.get(slot, 0.0) - delta
		var weapon: Weapon = state.weapons[custom] if custom >= 0 and custom < state.weapons.size() else null
		var target := nearest(turret.global_position, maxf(_TURRET_RANGE, weapon.fire_range() if weapon != null else 0.0), true)
		if target == null:
			continue
		var aim := target.chest() - turret.global_position
		turret.rotation.y = lerp_angle(turret.rotation.y, atan2(-aim.x, -aim.z), minf(1.0, delta * 9.0))
		if _turret_left[slot] > 0.0:
			continue
		if weapon != null:
			_turret_left[slot] = weapon.fire_seconds() / faster
			_shoot(weapon, turret.get_node("Gun"), target, turret.global_position, 1.35)
			_spend_ammo(weapon.ammo_per_shot() * 0.5 * thrift)
		else:
			_turret_left[slot] = _TURRET_SECONDS / faster
			_spend_ammo(_TURRET_AMMO * thrift)
			effects.tracer(turret.global_transform * Vector3(0, 0.42, -1.1), target.chest(), Shapes.WARM_GLOW)
			Sounds.play("nail", -10.0)
			damage(target, _TURRET_DAMAGE, aim.normalized() * 0.8)


func _run_mate(delta: float) -> void:
	if _mate == null:
		return
	_mate.animate(delta, 0.0)
	_mate_left -= delta
	var target := nearest(_mate.position, 16.0, true)
	if target == null:
		return
	var aim := target.position - _mate.position
	_mate.rotation.y = lerp_angle(_mate.rotation.y, atan2(-aim.x, -aim.z), minf(1.0, delta * 8.0))
	if _mate_left <= 0.0:
		_mate_left = 0.5
		effects.tracer(_mate.position + Vector3.UP * 0.9, target.chest(), Shapes.WARM_GLOW)
		Sounds.play("nail", -14.0)
		damage(target, 9.0, aim.normalized())


# ---- 守夜 ----

func _run_waves(delta: float) -> void:
	if not _to_spawn.is_empty():
		_spawn_left -= delta
		if _spawn_left <= 0.0 and foes.size() < _MAX_ACTIVE:
			_spawn_left = 0.55
			_spawn(_to_spawn.pop_front(), _spawn_point()).alert()
		return
	if not foes.is_empty():
		return
	if _wave + 1 >= _waves.size():
		_night = false
		night_won.emit()
		return
	_gap_left -= delta
	if _gap_left > 0.0:
		return
	_wave += 1
	_gap_left = _WAVE_GAP
	_to_spawn = Foes.wave(state.nights, _wave, _waves[_wave], _boss_last and _wave == _waves.size() - 1)
	Sounds.play("horde", -2.0)
	wave_started.emit(_wave, _waves.size())


## 从四周的空地冒出来，走得到车边才算数。
func _spawn_point() -> Vector3:
	for attempt in 20:
		var angle := randf() * TAU
		var at := car.position + Vector3(cos(angle) * 0.8, 0, sin(angle)) * _SPAWN_DISTANCE
		if world.grid.is_free(at) and world.grid.path(at, car.nearest_point(at)).size() > 3:
			return at
	return Vector3(0, 0, car.position.z + _SPAWN_DISTANCE * (-1.0 if car.position.z > 0.0 else 1.0))
