class_name Raider
extends Zombie
## 一个掠夺者。会站岗、会挡、会躲在掩体后面、会绕到侧面；谁冲谁躲由 Stronghold 派。
## 算在 Battle.foes 里，挨打、炮台瞄准、掉东西都和丧尸走同一套。数值见 Raiders。

enum Role { GUARD, RUSH, FLANK, COVER, SHOOT, PATCH, BACK, YIELD, FLEE, CHECK }

const _BOLT_LOCK := 0.18
const _HIGH := 4.0

var role := Role.GUARD
var hold: Stronghold
## CREWS 里第几个。
var number := 0
## 站岗的地方，+Z 是脸朝的方向。
var post := Transform3D.IDENTITY
## 在瞭望台上。
var high := false
## 看见人的程度，到 1 就喊出声。
var aware := 0.0
## 知道有人来了。
var awake := false
## 睡在铺上的，sleeper 是本来就在睡，asleep 是这会儿睡着。
var sleeper := false:
	set(value):
		sleeper = value
		asleep = value
var asleep := false
var _choke_left := 0.0
var _cough_left := 0.0
## 正躲着的掩体或者要绕去的地方，没有是 INF。
var spot := Vector3.INF
var spot_face := Vector3.FORWARD
var blocks := Raiders.BLOCKS
## 不冲人，去砸门，见 Posse。
var chore := false

var _heard := Vector3.INF
var _heard_left := 0.0
var _look_clock := randf() * 9.0
var _rest := 0.0
var _lean_side := 1.0
var _blind := 0.0
var _whistle_rest := 0.0
var _prey: Zombie
var _prey_look := 0.0
var _yielded := 0.0
var _block_back := 0.0
var _patch_left := 0.0
var _patched := false
var _shout_left := 0.0
var _move_rest := 0.0
var _down_left := -1.0
## 盾牌还要歪几秒，见 Raiders.SHIELD_OPEN。
var _open_left := 0.0
## 过去看一眼的地方，脸朝哪儿，看几秒。
var _look_at := Vector3.ZERO
var _look_left := 0.0
var _look_pace := 1.0
var _heavy := false
## 验收时看：换过几次掩体，从侧后方来过没有。
var moved := 0


func _init(battle: Battle, foe_kind: String, camp: Stronghold, index: int) -> void:
	super(battle, foe_kind, camp.info["health"])
	hold = camp
	number = index
	_model.pose = ActorModel.Pose.NORMAL


func is_blade() -> bool:
	return kind != "raider_bow"


func is_chief() -> bool:
	return Raiders.is_chief(kind)


## 门正顶在身前，正面打不进去。
func is_shielded() -> bool:
	return kind == "raider_shield" and _open_left <= 0.0 and not is_out()


## 门被打歪了，露空几秒。
func knock_open(seconds: float) -> void:
	_open_left = maxf(_open_left, seconds)
	_model.stagger_shield(seconds)
	_windup = ""
	stunned = maxf(stunned, minf(seconds, 0.8))


func is_out() -> bool:
	return role in [Role.YIELD, Role.FLEE]


func speed() -> float:
	return _info["speed"] * (1.5 if role == Role.FLEE else Raiders.PATCH_SPEED if role == Role.PATCH else 1.0) * (0.5 if spiked else 1.0)


func damage() -> float:
	return _info["damage"] * hold.info["damage"]


## 听见动静：离得近的直接知道，远的转过来看。
func alert() -> void:
	if not is_out():
		if asleep:
			hold.rouse()
		hold.wake(self)


func hear(at: Vector3) -> void:
	if not awake:
		_heard = at
		_heard_left = 3.0


func wake_up() -> void:
	if awake or is_out():
		return
	awake = true
	hunting = true
	_get_up()
	_rest = randf_range(0.2, 0.8)
	role = Role.SHOOT if kind == "raider_bow" else Role.COVER


func calm_down() -> void:
	if is_out():
		return
	awake = false
	hunting = false
	aware = 0.0
	_patched = false
	spot = Vector3.INF
	role = Role.BACK


func tick(delta: float) -> void:
	_rest -= delta
	_whistle_rest -= delta
	_block_back -= delta
	_open_left -= delta
	if _block_back <= 0.0:
		blocks = Raiders.BLOCKS
	_choke(delta)
	if alive:
		super(delta)


## 从铺上起来。
func _get_up() -> void:
	if asleep:
		asleep = false
		_model.transform = Transform3D.IDENTITY


func is_choking() -> bool:
	return _choke_left > 0.0


## 站在浓雾里又没戴面罩：咳得直不起腰，不还手，一直掉血。头目自己戴着面罩。
func _choke(delta: float) -> void:
	_choke_left -= delta
	if not alive or high or is_chief() or Mire.poison(Vector2(position.x, position.z)) < Raiders.GAS_CHOKE:
		return
	_choke_left = 0.3
	_cough_left -= delta
	if _cough_left > 0.0:
		return
	_cough_left = 1.0
	if randf() < 0.6:
		Sounds.play_at("cough", chest(), -2.0, 0.12)
	_get_up()
	_battle.damage(self, Raiders.GAS_HURT, Vector3.ZERO, true)


## 白天人坐在车里时，没打起来就照样站岗。
func amble(delta: float) -> void:
	tick(delta)


func daze(seconds: float) -> void:
	super(seconds)
	if is_shielded():
		knock_open(seconds)
	if not awake:
		alert()


func _think(delta: float) -> void:
	if _down_left > 0.0:
		_climb_down(delta)
		return
	if is_choking() and not is_out():
		_windup = ""
		_model.pose = ActorModel.Pose.COVER
		_model.lean = 0.0
		return
	if asleep:
		_model.pose = ActorModel.Pose.LIE
		_model.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.30, -0.8))
		return
	if _windup != "":
		_wind_up(delta)
		return
	match role:
		Role.GUARD:
			_guard(delta)
			return
		Role.BACK:
			_go_back(delta)
			return
		Role.CHECK:
			_check(delta)
			return
		Role.YIELD:
			_model.pose = ActorModel.Pose.SURRENDER
			_yielded += delta
			if _yielded > Raiders.YIELD_SECONDS:
				run_off()
			return
		Role.FLEE:
			_model.pose = ActorModel.Pose.FLEE
			_walk_to(spot, _flat(spot), delta)
			if _flat(spot) < 2.0 or _yielded > 25.0:
				hold.gone(self)
			_yielded += delta
			return
	_fight(delta)


# ---- 站岗 ----

func _guard(delta: float) -> void:
	if hold.is_lurking():
		_model.pose = ActorModel.Pose.COVER
		_model.lean = 0.0
	else:
		_model.pose = ActorModel.Pose.STOP if hold.is_stopping_car() and kind == "raider_blade" else ActorModel.Pose.NORMAL
	_look_clock += delta
	_heard_left -= delta
	var way := post.basis.z.rotated(Vector3.UP, sin(_look_clock * 0.5) * (0.15 if hold.is_lurking() else 0.45))
	if _heard_left > 0.0:
		way = _heard - position
	elif hold.is_stopping_car():
		way = _battle.car.position - position
	_face(position + way, delta * 0.5)
	if _near_prey(delta) != null and _flat(_prey.position) < hold.prey_near():
		_fight_prey(delta)
		return
	if hold.is_lurking() and _flat(post.origin) > 1.0:
		# 跳出去打完丧尸，再躲回来。
		_walk_to(post.origin, _flat(post.origin), delta)
	_watch(delta)


## 留神跟前有没有人，看够了就喊。
func _watch(delta: float) -> void:
	var seen := hold.can_be_seen() and Raiders.notices(position, -basis.z, _battle.player.position, hold.pace, _battle.sight_share * hold.eyesight()) \
		and _battle.can_see(chest() + Vector3.UP * 0.5, _battle.player.position + Vector3.UP * 1.1)
	aware = clampf(aware + (delta if seen else -delta * 0.5) / Raiders.NOTICE, 0.0, 1.0)
	if aware >= 1.0:
		hold.shout(self)


## 吹一声哨，吹完全营地都出来。返回吹不吹得了。
func whistle(seconds: float) -> bool:
	if not alive or is_out() or stunned > 0.0:
		return false
	_begin("whistle", seconds, position - basis.z)
	_model.pose = ActorModel.Pose.WHISTLE
	return true


## 过去看一眼：走到 spot，朝着 to 看一会儿，再回自己的岗。
func send_to(at: Vector3, to: Vector3, seconds: float, pace := 1.0) -> void:
	role = Role.CHECK
	spot = at
	_look_at = to
	_look_left = seconds
	_look_pace = pace


func _check(delta: float) -> void:
	_model.pose = ActorModel.Pose.NORMAL
	if _near_prey(delta) != null and _flat(_prey.position) < 7.0:
		_fight_prey(delta)
		return
	var far := _flat(spot)
	_heard_left -= delta
	if _heard_left > 0.0:
		_face(_heard, delta * 0.5)
	elif far > 0.7:
		_walk_to(spot, far, delta * _look_pace)
	else:
		_face(_look_at, delta * 0.6)
		_look_left -= delta
		if _look_left <= 0.0:
			spot = Vector3.INF
			role = Role.BACK
	_watch(delta)


func _go_back(delta: float) -> void:
	_model.pose = ActorModel.Pose.NORMAL
	_watch(delta)
	if awake:
		return
	var far := _flat(post.origin)
	if far < 0.7 or high:
		role = Role.GUARD
		health = max_health
		if sleeper:
			sleeper = true
			rotation.y = atan2(-post.basis.z.x, -post.basis.z.z)
		return
	_walk_to(post.origin, far, delta)


# ---- 打 ----

func _fight(delta: float) -> void:
	if _near_prey(delta) != null and (not hold.can_be_hit() or _flat(_prey.position) < _flat(hold.aim_at()) or _flat(_prey.position) < 2.5):
		_fight_prey(delta)
		return
	if chore:
		_batter(delta)
		return
	if not hold.can_be_hit():
		_model.pose = ActorModel.Pose.NORMAL
		return
	if is_chief() and _whistle_rest <= 0.0 and hold.has_sleepers():
		_whistle_rest = Raiders.WHISTLE_REST
		_begin("whistle", Raiders.WHISTLE_SECONDS, position - basis.z)
		_model.pose = ActorModel.Pose.WHISTLE
		return
	_shout_left -= delta
	if _shout_left <= 0.0:
		_shout_left = Raiders.SHOUT_AGAIN * randf_range(0.8, 1.2)
		hold.call_near(self)
	if kind == "raider_bow":
		_shoot_it_out(delta)
		return
	if not _patched and kind != "raider_shield" and health < max_health * Raiders.PATCH_AT:
		_patched = true
		if hold.find_cover(self):
			role = Role.PATCH
			_patch_left = Raiders.PATCH_SECONDS
	if role == Role.PATCH:
		_patch_up(delta)
		return
	var target := hold.aim_at()
	var far := _flat(target)
	if far < _info["reach"] + (0.6 if hold.is_at_car() else 0.0) and _sees(target):
		_melee(target, delta)
		return
	match role:
		Role.RUSH:
			_model.pose = ActorModel.Pose.NORMAL
			_walk_to(target, far, delta)
		_:
			_take_place(delta)


## 走到门前，一下一下砸。
func _batter(delta: float) -> void:
	var door := (hold as Posse).door_at(self)
	var far := _flat(door)
	_model.pose = ActorModel.Pose.NORMAL
	if far > 0.7:
		_walk_to(door, far, delta)
		return
	_face(door + Vector3.LEFT * 2.0, delta * 1.4)
	if _rest <= 0.0:
		_begin("hack", _info["windup"], door + Vector3.LEFT * 2.0)


## 够得着了：歇够了就砍，没歇够就举刀挡着。
func _melee(target: Vector3, delta: float) -> void:
	_face(target, delta * (Raiders.SHIELD_TURN if kind == "raider_shield" else 1.4))
	if kind == "raider_shield":
		# 顶着门慢慢转过来，正对着人才推得出去。
		if _rest <= 0.0 and (-basis.z).angle_to((target - position) * Vector3(1, 0, 1)) < 0.7:
			_begin("hack", _info["windup"], target)
		return
	if _rest <= 0.0:
		_model.pose = ActorModel.Pose.NORMAL
		_begin("hack", _info["windup"], target)
	elif blocks > 0 and not hold.is_at_car():
		_model.pose = ActorModel.Pose.BLOCK
	else:
		_model.pose = ActorModel.Pose.NORMAL


## 退到掩体后面缠绷带，缠完回来接着打。
func _patch_up(delta: float) -> void:
	var far := _flat(spot)
	if far > 0.6:
		_model.pose = ActorModel.Pose.NORMAL
		_walk_to(spot, far, delta)
		_patch_left -= delta * 0.25
	else:
		_model.pose = ActorModel.Pose.COVER
		_model.lean = 0.0
		_face(position + spot_face, delta)
		_patch_left -= delta
	if _patch_left <= 0.0:
		role = Role.COVER
		if far < 0.7:
			health = minf(max_health, health + max_health * Raiders.PATCH_HEAL)


## 走到派给自己的地方，到了就蹲着等。
func _take_place(delta: float) -> void:
	if spot == Vector3.INF:
		_model.pose = ActorModel.Pose.NORMAL
		_face(hold.aim_at(), delta)
		return
	var far := _flat(spot)
	if far > 0.6:
		_model.pose = ActorModel.Pose.NORMAL
		_walk_to(spot, far, delta)
		return
	_model.pose = ActorModel.Pose.COVER
	_model.lean = 0.0
	_face(position + spot_face if role == Role.COVER else hold.aim_at(), delta)


## 弩手：找一处看得见人的掩体，缩一会儿、探出去射一箭。人贴近了换地方，站不住就边退边射。
func _shoot_it_out(delta: float) -> void:
	var target := hold.aim_at()
	var far := _flat(target)
	if hold.is_car_passing():
		_model.pose = ActorModel.Pose.NORMAL
		_model.lean = 0.0
		_face(target, delta * 1.5)
		if _rest <= 0.0 and far < Raiders.PASS_REACH:
			if hold.sees_car(chest() + Vector3.UP * 0.35):
				_begin("bolt", _info["windup"] * 0.7, target)
				_rest = _windup_left + Raiders.PASS_REST
			else:
				_rest = 0.2
		return
	if high:
		_model.pose = ActorModel.Pose.NORMAL
		_face(target, delta)
		if far < 4.5 and hold.alone_up(self):
			_down_left = 1.0
		elif _rest <= 0.0 and far < _info["reach"]:
			if _sees(target):
				_begin("bolt", _info["windup"], target)
			else:
				_rest = 0.4
		return
	_move_rest -= delta
	if _move_rest <= 0.0 and (far < Raiders.TOO_CLOSE and _rest < 1.8 or _blind > 1.5):
		if hold.find_cover(self):
			_move_rest = Raiders.STAY_SECONDS
			_blind = 0.0
			moved += 1
			_rest = maxf(_rest, 0.5)
	if spot != Vector3.INF and _flat(spot) > 0.6:
		_model.pose = ActorModel.Pose.NORMAL
		_model.lean = 0.0
		_walk_to(spot, _flat(spot), delta)
		return
	_face(target, delta)
	_model.pose = ActorModel.Pose.COVER if spot != Vector3.INF else ActorModel.Pose.NORMAL
	if _rest > 0.35:
		_model.lean = 0.0
		return
	_model.lean = _lean_side
	if _rest > 0.0:
		return
	if far < _info["reach"] and _sees(target):
		_blind = 0.0
		if hold.take_aim():
			_begin("bolt", _info["windup"], target)
		else:
			_rest = 0.2
	else:
		_blind += 0.5
		_rest = 0.5
		_lean_side = -_lean_side


func _climb_down(delta: float) -> void:
	_down_left -= delta
	var foot := hold.tower_foot(self)
	position = position.lerp(foot, minf(1.0, delta / maxf(_down_left + delta, 0.01)))
	if _down_left <= 0.0:
		_down_left = -1.0
		high = false
		position = foot
		hold.find_cover(self)


func _sees(target: Vector3) -> bool:
	return hold.is_at_car() or _battle.can_see(chest() + Vector3.UP * 0.35, target + Vector3.UP * 1.0)


# ---- 丧尸也来了 ----

func _near_prey(delta: float) -> Zombie:
	_prey_look -= delta
	if _prey_look <= 0.0:
		_prey_look = 0.4
		_prey = null
		var best := maxf(9.0 if is_blade() else 14.0, hold.prey_near())
		for foe in _battle.foes:
			if foe.alive and not foe is Raider and not foe is Boss and _flat(foe.position) < best:
				best = _flat(foe.position)
				_prey = foe
	if _prey != null and (not is_instance_valid(_prey) or not _prey.alive):
		_prey = null
	return _prey


func _fight_prey(delta: float) -> void:
	var far := _flat(_prey.position)
	_model.pose = ActorModel.Pose.NORMAL
	if not is_blade():
		_face(_prey.position, delta)
		if _rest <= 0.0:
			_begin("bolt", _info["windup"], _prey.position)
		return
	if high:
		return
	if far > _info["reach"]:
		_walk_to(_prey.position, far, delta)
	else:
		_face(_prey.position, delta)
		if _rest <= 0.0:
			_begin("hack", _info["windup"], _prey.position)


# ---- 出手 ----

func _begin(move: String, seconds: float, target: Vector3) -> void:
	_windup = move
	_windup_left = seconds
	_aim = target
	_rest = seconds + float(_info["pause"])
	match move:
		"hack":
			if kind == "raider_miner":
				# 一下重砸、一下反手，轮着来。
				_heavy = not _heavy
				_model.swing(seconds / Battle.HIT_AT, "pound" if _heavy else "backhand")
			else:
				_model.swing(seconds / Battle.HIT_AT)
		"bolt":
			# 弩先亮一下。
			_model.pose = ActorModel.Pose.AIM
			_model.flash(Color(1.0, 0.75, 0.25))
			Sounds.play_at("tap", chest(), 2.0, 0.1)
		"whistle":
			Sounds.play_at("whistle", chest(), 6.0, 0.02)


func _wind_up(delta: float) -> void:
	_windup_left -= delta
	if _windup == "bolt" and _windup_left > _BOLT_LOCK:
		_aim = _prey.position if _prey != null and is_instance_valid(_prey) and not hold.can_be_hit() else hold.aim_at()
	if _windup != "whistle":
		_face(_aim, delta * (Raiders.SHIELD_TURN if kind == "raider_shield" else 1.5))
	if _windup_left > 0.0:
		return
	var move := _windup
	_windup = ""
	match move:
		"hack":
			_hack()
		"bolt":
			_model.swing(0.3)
			hold.loose(self, chest() + Vector3.UP * 0.35 - basis.z * 0.5, _aim + Vector3.UP * (0.9 if not hold.is_at_car() else 1.2))
			_lean_side = -_lean_side
		"whistle":
			_model.pose = ActorModel.Pose.NORMAL
			hold.rally()


func _hack() -> void:
	if _prey != null and is_instance_valid(_prey) and _prey.alive and _flat(_prey.position) < _info["reach"] + 0.5:
		hold.brawl(_prey, damage() * _info["foe"], _prey.position - position)
		return
	if chore:
		(hold as Posse).door_struck(self, damage())
		return
	if hold.is_at_car():
		if _battle.car.distance_to(position) < _info["reach"] + 0.9:
			_battle.car_bitten(self, damage())
		return
	var player := _battle.player
	var way := (player.position - position) * Vector3(1, 0, 1)
	if kind in ["raider_shield", "raider_miner"] and way.length() > 0.6 and (-basis.z).angle_to(way) > 1.0:
		# 推和砸只管正前方，绕到旁边就落空。
		return
	if player.is_outside() and not player.is_high() and absf(player.position.y - position.y) < 1.6 and _flat(player.position) < _info["reach"] + 0.35:
		_battle.player_bitten(self, damage(), 0.0)
		if kind == "raider_shield" or kind == "raider_miner" and not _heavy:
			player.push_back(way, Raiders.SHIELD_PUSH)


# ---- 挨打 ----

func take(amount: float, from: Vector3, pierce: bool, mine: bool) -> float:
	var way := (from * Vector3(1, 0, 1)).normalized()
	if asleep and mine and not _battle.shooting:
		return health + 1.0
	var front := way != Vector3.ZERO and way.dot(-basis.z.normalized()) < -0.35
	if role in [Role.GUARD, Role.CHECK, Role.BACK] and not awake and mine and not front and way != Vector3.ZERO and not _battle.shooting:
		# 背后偷袭。
		if not is_chief():
			return health + 1.0
		hold.shout.call_deferred(self)
		return max_health * Raiders.BOSS_STAB
	if mine and _windup == "whistle":
		_windup = ""
		_model.pose = ActorModel.Pose.NORMAL
	if not awake and not is_out() and not _battle.brawling:
		# 被丧尸咬了自己会还手，不把全营地都喊起来。
		hold.shout.call_deferred(self)
	if role == Role.PATCH and mine and _flat(spot) < 0.7:
		# 正缠着挨了一下，白缠了。
		role = Role.RUSH
	if is_shielded():
		if _battle.smashing or not front and way != Vector3.ZERO and mine:
			knock_open(Raiders.SHIELD_OPEN)
			return amount
		if front:
			if mine:
				Sounds.play_at("clank", chest(), 0.0, 0.1)
				_battle.effects.burst(chest() - basis.z * 0.5, Shapes.WARM_GLOW, 3, 0.05)
			return amount * Raiders.SHIELD_FRONT
		return amount
	if front and mine and not pierce and not _battle.shooting and is_blade() and kind != "raider_shield" and awake and stunned <= 0.0 and _windup == "" and blocks > 0 and not is_choking():
		blocks -= 1
		_block_back = 5.0
		Sounds.play_at("clank", chest(), 0.0, 0.1)
		_battle.effects.burst(chest() - basis.z * 0.4, Shapes.WARM_GLOW, 4, 0.05)
		if blocks == 0:
			daze(Raiders.OPEN_SECONDS)
			_rest = maxf(_rest, Raiders.OPEN_SECONDS + 0.4)
		return amount * Raiders.BLOCKED
	return amount


func shove(direction: Vector3, power: float) -> void:
	if not high:
		super(direction, power)


func give_up() -> void:
	role = Role.YIELD
	hunting = false
	awake = false
	_windup = ""
	_yielded = 0.0
	_model.drop_arms()
	_model.pose = ActorModel.Pose.SURRENDER


func run_off() -> void:
	role = Role.FLEE
	_yielded = 0.0
	spot = hold.way_off(position)


func die() -> void:
	super()
	hold.fell(self)


func _groan() -> void:
	_groan_left = 99.0


## 没打起来时在窄道上迎面碰上，各往右边让一步，不然会顶在那儿谁也过不去。
func _apart(way: Vector3) -> Vector3:
	var push := super(way)
	return push + way.cross(Vector3.UP) * 0.9 if not awake and push.dot(way) < -0.3 else push


func _step(offset: Vector3) -> void:
	if not high:
		super(offset)
