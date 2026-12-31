class_name Lair
extends Node3D
## 一处丧尸巢穴在场上怎么演：睡着的、在外头晃荡的、会吐丧尸的巢穴、倒油点火、能关的大门、打掉以后安静下来。
## 数值见 NestRules，站位见 Nests，屋子见 CarWash。

## 打掉了，loot 是拿到什么。
signal cleared(at: Vector3, loot: String)

const _COME := 75.0
const _LEAVE := 100.0
const _HANDY := 1.5
const _SLIDE := 3.2 ## 门一秒滑几米
const _SPREAD := 0.12 ## 火沿着油往里烧，隔几秒着一处
## 火和烟隔几秒算一次伤。
const _BEAT := 0.5

var id := "wash"
var state: GameState:
	set(value):
		state = value
		_drop()
		_health = Foes.NEST["health"]
		_gone.clear()
		_day = -1
var car: Car
var world: World
var battle: Battle
var effects: Effects
var player: Player

var heart: NestHeart
## 第几处 -> 哪一只。睡着的从 0 数，在外头晃的从 100 数。
var sleepers: Dictionary[int, Sleeper] = {}
var strays: Dictionary[int, Zombie] = {}
## 巢穴吐出来、还没倒下的。
var spat: Array[Zombie] = []
var angry := false
var shut := false
## 火还要烧几秒，没着是 0。
var burning := 0.0
var pace := 0.0

var _health := 0.0
## 今天已经打掉的，明天又满了。
var _gone: Dictionary[int, bool] = {}
var _day := -1
var _spit_left := 0.0
var _spat_count := 0
var _halved := false
var _was := Vector3.INF
var _door: Node3D
var _door_body: StaticBody3D
var _solid := false
var _oil: Array[Vector3] = []
var _slick: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _light: OmniLight3D
var _burn_beat := 0.0


func _init(which := "wash") -> void:
	id = which


func setup(main_car: Car, main_world: World, main_battle: Battle, main_effects: Effects, main_player: Player) -> void:
	car = main_car
	world = main_world
	battle = main_battle
	effects = main_effects
	player = main_player
	battle.heard.connect(_on_noise)


func center() -> Vector3:
	return Nests.points(id, "nest")[0].origin


func is_quiet() -> bool:
	return NestRules.is_quiet(state, id)


## 屋里还是屋外。
func is_inside(at: Vector3) -> bool:
	var here := Nests.pose(id).affine_inverse() * at
	return absf(here.x) < 4.8 and here.z < 0.0 and here.z > -27.0


## 人在黑屋子里，隔着墙看不见。已经追着人的不算。
func screens(at: Vector3) -> bool:
	return state != null and player.is_outside() and is_inside(player.position) != is_inside(at) \
		and not battle.can_see(at + Vector3.UP * 1.2, player.position + Vector3.UP * 1.2)


func tick(delta: float) -> void:
	var far := battle.focus().distance_to(center())
	if far > _LEAVE or not world.is_loaded(WorldMap.index_at(center())):
		if _door != null:
			_drop()
		_heal(delta)
		return
	if _door == null:
		if far > _COME:
			_heal(delta)
			return
		_put_door()
		_put_oil()
	_slide_door(delta)
	_forget_dead()
	if is_quiet():
		return
	if _day != state.clock.day and far > NestRules.AWAY:
		_new_day()
	_fill()
	_listen(delta)
	if far > NestRules.AWAY:
		angry = false
		_heal(delta)
	if burning > 0.0:
		_burn(delta)
	if angry:
		_run_spit(delta)


## 全收走。油已经倒了的，回来还在地上。
func _drop() -> void:
	if battle != null:
		for foe: Variant in sleepers.values() + strays.values() + spat + [heart]:
			if is_instance_valid(foe) and foe in battle.foes:
				battle.drop_out(foe)
	sleepers.clear()
	strays.clear()
	spat.clear()
	heart = null
	angry = false
	burning = 0.0
	_was = Vector3.INF
	if _solid:
		_set_solid(false)
	for child in get_children():
		child.queue_free()
	_door = null
	_door_body = null
	_light = null
	_oil.clear()
	_slick.clear()
	_flames.clear()
	shut = false


func _new_day() -> void:
	_day = state.clock.day
	_gone.clear()
	for i in sleepers:
		battle.drop_out(sleepers[i])
	sleepers.clear()


## 倒下的今天不再补；走丢、被收走的还补上。
func _forget_dead() -> void:
	for crowd: Dictionary in [sleepers, strays]:
		for i: int in crowd.keys():
			var foe: Variant = crowd[i]
			if not is_instance_valid(foe) or not foe in battle.foes:
				if is_instance_valid(foe) and not (foe as Zombie).alive:
					_gone[i] = true
				crowd.erase(i)
	for i in range(spat.size() - 1, -1, -1):
		if not is_instance_valid(spat[i]) or not spat[i] in battle.foes:
			spat.remove_at(i)
	if not is_instance_valid(heart) or not heart in battle.foes:
		heart = null


func _fill() -> void:
	if _day < 0:
		_day = state.clock.day
	var tough := Foes.toughness(state.danger())
	if heart == null:
		heart = battle.enlist_foe(NestHeart.new(battle, self), center() + Nests.pose(id).basis.z * (Hive.HEART.x - 0.04))
		heart.rotation.y = Nests.pose(id).basis.get_euler().y - PI * 0.5
		heart.health = _health
	_health = heart.health
	var beds := Nests.points(id, "doze") + Nests.points(id, "huddle")
	var kinds := Nests.kinds(id, "doze") + Nests.kinds(id, "huddle")
	var standing := Nests.points(id, "doze").size()
	for i in beds.size():
		if sleepers.has(i) or _gone.has(i):
			continue
		var one := Sleeper.new(battle, kinds[i], tough, ActorModel.Pose.DOZE if i < standing else ActorModel.Pose.HUDDLE)
		battle.enlist_foe(one, beds[i].origin)
		# 站位表里 +Z 是脸，丧尸的脸是 -Z。
		one.rotation.y = beds[i].basis.get_euler().y + PI
		sleepers[i] = one
	var spots := Nests.points(id, "wander")
	for i in spots.size():
		if strays.has(100 + i) or _gone.has(100 + i) or spots[i].origin.distance_to(battle.focus()) < 22.0:
			continue
		strays[100 + i] = battle.post(["walker", "walker", "worker"][i % 3], spots[i].origin)


# ---- 睡着的 ----

func _listen(delta: float) -> void:
	var at := player.position
	if _was != Vector3.INF and delta > 0.0 and at.distance_to(_was) < 1.5:
		pace = lerpf(pace, minf(8.0, Vector2(at.x - _was.x, at.z - _was.z).length() / delta), minf(1.0, delta * 6.0))
	_was = at
	if not player.is_outside() or battle.driving:
		return
	for i in sleepers:
		var one := sleepers[i]
		if not one.asleep:
			continue
		var away := one.position.distance_to(at)
		if away < NestRules.EARS and pace > NestRules.LOUD_PACE and not state.is_zombie:
			_rouse_room(one)
			continue
		var face := one.position + Vector3.UP * (1.45 if one.kind != "huddle" else 0.9) - one.basis.z * 0.25
		one.shine(delta, away < NestRules.LIGHT_REACH and (-one.basis.z).dot((at - one.position).normalized()) > 0.1 \
			and player.shines_on(face) and battle.can_see(player.position + Vector3.UP * 1.35, face))


## 跑步吵起来一只，它一叫，同一间屋子的全醒。
func _rouse_room(caller: Sleeper) -> void:
	for i in sleepers:
		if _room(sleepers[i].home) == _room(caller.home):
			sleepers[i].alert()


## 第几间，从大门数。
func _room(at: Vector3) -> int:
	return floori(-(Nests.pose(id).affine_inverse() * at).z / Nests.ROOM)


## 枪声这种传得远的，隔着墙也全吵醒。
func _on_noise(at: Vector3, distance: float) -> void:
	if state == null or distance < NestRules.LOUD or at.distance_to(center()) > distance + 10.0:
		return
	for i in sleepers:
		if is_instance_valid(sleepers[i]) and sleepers[i].alive:
			sleepers[i].alert()


func asleep_count() -> int:
	return sleepers.values().filter(func(one: Sleeper) -> bool: return is_instance_valid(one) and one.alive and one.asleep).size()


# ---- 巢穴 ----

## 挨打了，开始往外吐。
func anger(by_hand: bool) -> void:
	if not angry:
		angry = true
		_spit_left = NestRules.SPIT_FIRST
	if by_hand:
		battle.noise.call_deferred(heart.position, NestRules.THUD)


func _run_spit(delta: float) -> void:
	if heart == null:
		return
	if not _halved and heart.health < heart.max_health * 0.5:
		_halved = true
		_spit_out("wiper", 0.0)
	_spit_left -= delta
	if _spit_left > 0.0:
		return
	_spit_left = NestRules.SPIT_EVERY
	for i in NestRules.SPIT:
		_spit_out(NestRules.SPIT_KINDS[_spat_count % NestRules.SPIT_KINDS.size()], -1.0 if i % 2 == 0 else 1.0)
		_spat_count += 1


## 从裂口里挤出来，滑开一截，晃一下才扑过来。
func _spit_out(kind: String, side: float) -> void:
	if spat.size() >= NestRules.SPIT_LIMIT:
		return
	var turn := Nests.pose(id).basis
	var way := (turn.z + turn.x * side * 0.8).normalized()
	var at := world.grid.way_out(heart.position + way * 1.3)
	var one := battle.enlist_foe(Zombie.new(battle, kind, Foes.toughness(state.danger())), at)
	one.rotation.y = atan2(-way.x, -way.z)
	one.alert()
	one.throw_back(way, 1.2, 0.8)
	spat.append(one)
	Sounds.play_at("splash", heart.chest(), 0.0, 0.15)
	effects.burst(heart.chest(), Shapes.RED, 6, 0.10)


## 没人在跟前，慢慢长回去。
func _heal(delta: float) -> void:
	var most: float = Foes.NEST["health"]
	if _health >= most or state == null or is_quiet() or burning > 0.0:
		return
	_health = minf(most, _health + most * delta / NestRules.HEAL_SECONDS)
	_halved = _halved and _health < most * 0.5
	if is_instance_valid(heart):
		heart.health = _health


func fall() -> void:
	angry = false
	_put_out()
	var loot := NestRules.clear(state, id)
	var from := heart.chest()
	for i: int in NestRules.CRYSTALS["blue"]:
		effects.collect(Effects.crystal_mesh("blue"), from, player, i * 0.1)
	world.refresh_landmarks()
	cleared.emit(from, loot)


# ---- 油和火 ----

func handy(at: Vector3) -> String:
	if state == null or _door == null:
		return ""
	if not is_quiet() and heart != null and burning <= 0.0:
		if not NestRules.has_oil(state, id) and _is_by(at, "pour"):
			return "倒油 %d" % NestRules.OIL
		if NestRules.has_oil(state, id) and _is_by(at, "light"):
			return "点火"
	return ("开门" if shut else "关门") if _is_by(at, "handle") else ""


## 返回做不成的原因，成了是空的。
func use(at: Vector3) -> String:
	match handy(at):
		"点火":
			_ignite()
		"关门", "开门":
			shut = not shut
			Sounds.play_at("open", _door.position, -4.0, 0.1)
		"":
			return ""
		_:
			var short := NestRules.oil_problem(state)
			if short != "":
				return short
			NestRules.pour(state, id)
			player.stand_still(NestRules.POUR_SECONDS)
			player.face(center())
			Sounds.play_at("splash", player.position, -8.0, 0.1)
			_put_oil()
	return ""


func _is_by(at: Vector3, kind: String) -> bool:
	return Nests.points(id, kind).any(func(spot: Transform3D) -> bool: return Vector2(at.x - spot.origin.x, at.z - spot.origin.z).length() < _HANDY)


## 油从巢穴脚下一路淌到门外。
func _put_oil() -> void:
	if not NestRules.has_oil(state, id) or not _oil.is_empty():
		return
	var line := PackedVector3Array([Nests.points(id, "light")[0].origin])
	for stop in Nests.points(id, "path").slice(1):
		line.append(stop.origin)
	line.append(Nests.points(id, "pour")[0].origin + (center() - Nests.points(id, "pour")[0].origin) * 0.6)
	for i in line.size() - 1:
		var steps := maxi(1, roundi(line[i].distance_to(line[i + 1]) / 1.2))
		for j in steps:
			var at := line[i].lerp(line[i + 1], float(j) / steps)
			at.y = world.height(at)
			_oil.append(at)
			var spill := Shapes.model([[Vector3(0, 0.055, 0), Vector3(1.0 + 0.3 * (j % 2), 0.012, 0.8), Color(0.05, 0.045, 0.05), Shapes.ROD]])
			add_child(spill)
			spill.position = at
			spill.rotation.y = i * 1.3 + j * 0.9
			_slick.append(spill)


func _ignite() -> void:
	burning = NestRules.BURN_SECONDS
	_burn_beat = 0.0
	state.flags.erase(id + "_oil")
	player.model.swing(0.5)
	Sounds.play_at("flame", _oil[0], 4.0)
	_light = OmniLight3D.new()
	_light.light_color = Shapes.FIRE_GLOW
	_light.light_energy = 3.0
	_light.omni_range = 12.0
	add_child(_light)
	# 火光冲天，连外头晃荡的一起招来。
	battle.noise(_oil[0], NestRules.FIRE_NOISE)


func _burn(delta: float) -> void:
	burning -= delta
	var since := NestRules.BURN_SECONDS - burning
	while _flames.size() < _oil.size() and _flames.size() * _SPREAD < since:
		var fire := Shapes.model([
			[Vector3(0, 0.42, 0), Vector3(0.62, 0.84, 0.62), Shapes.FIRE_GLOW, Shapes.CONE],
			[Vector3(0.16, 0.30, 0.10), Vector3(0.36, 0.56, 0.36), Shapes.WARM_GLOW, Shapes.CONE]])
		add_child(fire)
		fire.position = _oil[_flames.size()]
		_flames.append(fire)
	var low := clampf(burning / 3.0, 0.15, 1.0)
	for i in _flames.size():
		_flames[i].scale = Vector3(low, low * (1.0 + 0.22 * sin(since * 11.0 + i * 1.7)), low)
	if not _flames.is_empty():
		_light.position = _flames[mini(_flames.size() - 1, _flames.size() / 2)].position + Vector3.UP * 1.2
	_light.light_energy = 3.0 * low + 0.4 * sin(since * 13.0)
	_burn_beat -= delta
	if _burn_beat <= 0.0:
		_burn_beat = _BEAT
		_scorch()
	# 火烧到巢穴脚下才疼，从那时起匀着烧掉六成。
	if heart != null and _flames.size() == _oil.size():
		heart.scorched = true
		battle.damage(heart, heart.max_health * NestRules.BURN_SHARE * delta / (NestRules.BURN_SECONDS - (_oil.size() - 1) * _SPREAD), Vector3.ZERO, true)
		if heart != null:
			heart.scorched = false
	if burning <= 0.0:
		_put_out()


func _scorch() -> void:
	for foe: Zombie in battle.foes.duplicate():
		if not foe.alive or foe == heart:
			continue
		if _is_in_fire(foe.position, foe.radius):
			foe.burning = maxf(foe.burning, NestRules.FIRE_STICKS)
		# 大门关着，屋里全是烟，没站在火边的也一直掉血。
		if _solid and is_inside(foe.position):
			battle.damage(foe, foe.max_health * NestRules.SMOKE_SHARE * _BEAT / NestRules.BURN_SECONDS, Vector3.ZERO, true)
	if player.is_outside() and not battle.driving and not player.is_airborne() and _is_in_fire(player.position, 0.0):
		battle.player_hurt(NestRules.FIRE_HURTS * _BEAT)


func _is_in_fire(at: Vector3, room: float) -> bool:
	return _flames.any(func(fire: Node3D) -> bool: return Vector2(at.x - fire.position.x, at.z - fire.position.z).length() < NestRules.FIRE_REACH + room)


func _put_out() -> void:
	burning = 0.0
	for one in _flames + _slick:
		one.queue_free()
	_flames.clear()
	_slick.clear()
	_oil.clear()
	if _light != null:
		_light.queue_free()
		_light = null


# ---- 大门 ----

func _put_door() -> void:
	_door = Shapes.model(CarWash.door_parts())
	add_child(_door)
	_door.transform = _door_pose(CarWash.DOOR_OPEN)
	_door_body = StaticBody3D.new()
	add_child(_door_body)
	_door_body.transform = _door_pose(0.0)


func _door_pose(along: float) -> Transform3D:
	var pose := Nests.pose(id)
	pose.origin.y = world.height(pose.origin)
	return pose * Transform3D(Basis.IDENTITY, Vector3(along, 0, CarWash.DOOR_RAIL))


func _slide_door(delta: float) -> void:
	var goal := _door_pose(0.0 if shut else CarWash.DOOR_OPEN).origin
	if shut and not _solid and _in_doorway():
		# 有人卡在门口，门合不上。
		return
	_door.position = _door.position.move_toward(goal, _SLIDE * delta)
	if shut != _solid and (not shut or _door.position.distance_to(goal) < 0.7):
		_set_solid(shut)


func _in_doorway() -> bool:
	var turn := Nests.pose(id).affine_inverse()
	var stuck := func(at: Vector3) -> bool:
		var here := turn * at
		return absf(here.x) < CarWash.DOOR.x * 0.5 + 0.2 and absf(here.z - 0.2) < 0.55
	return player.is_outside() and stuck.call(player.position) or battle.foes.any(func(foe: Zombie) -> bool: return foe.alive and stuck.call(foe.position))


func _set_solid(on: bool) -> void:
	_solid = on
	var size := Vector3(CarWash.DOOR.x + 0.1, CarWash.DOOR.y, 0.16)
	world.grid.block_box(_door_pose(0.0), AABB(Vector3(-size.x * 0.5, 0, -0.45), Vector3(size.x, size.y, 0.55)), 1 if on else -1)
	if on:
		Sounds.play_at("clank", _door.position, 0.0)
		Shapes.add_blocker(_door_body, Vector3(0, size.y * 0.5, 0), size)
	else:
		for child in _door_body.get_children():
			child.queue_free()
